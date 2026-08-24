defmodule Tower.ReportingTest do
  use Tower.DataCase, async: true

  alias Tower.Catalog
  alias Tower.Core
  alias Tower.Loyalty
  alias Tower.Payments
  alias Tower.Reporting
  alias Tower.Shipping

  setup do
    %{
      admin: actor(:admin),
      analyst: actor(:analyst),
      catalog_manager: actor(:catalog_manager),
      returns: actor(:returns_handler),
      shipping: actor(:shipping_coordinator)
    }
  end

  defp customer(admin), do: actor(:customer, Core.create_customer!(%{}, actor: admin).id)

  defp order_worth(customer, product, cents) do
    order = Core.create_order!(customer.customer_id, %{}, actor: customer)
    Core.add_order_line!(order.id, product.id, 1, cents, %{}, actor: customer)
    order
  end

  defp product_in(category, catalog_manager) do
    product = Core.create_product!(%{}, actor: catalog_manager)

    Catalog.publish_product_details!(
      %{
        product_id: product.id,
        name: "Something #{category}",
        description: "In #{category}",
        category: category,
        price_cents: 12_000
      },
      actor: catalog_manager
    )

    product
  end

  defp pay(order, customer) do
    total = Core.order_with_total!(order.id, %{}, actor: customer).total_cents
    Payments.charge_order!(%{order_id: order.id, amount_cents: total}, actor: customer)
    order
  end

  defp backdate(order, admin, days) do
    Core.backdate_order!(
      order,
      %{inserted_at: DateTime.add(order.inserted_at, -days, :day)},
      actor: admin
    )
  end

  defp placed_on(order, admin, date) do
    Core.backdate_order!(order, %{inserted_at: at(date)}, actor: admin)
  end

  defp delivered_on(order, shipping, date) do
    %{order_id: order.id, carrier: "Carrier", tracking_number: "T-#{order.id}"}
    |> Shipping.ship_order!(actor: shipping)
    |> Shipping.mark_shipped!(%{}, actor: shipping)
    |> Shipping.mark_delivered!(%{delivered_at: at(date)}, actor: shipping)
  end

  defp at(date), do: DateTime.new!(date, ~T[09:00:00])

  describe "refund rate by standing" do
    setup %{admin: admin, catalog_manager: catalog_manager, returns: returns} do
      product = Core.create_product!(%{}, actor: catalog_manager)

      # A VIP who refunded.
      vip = customer(admin)
      vip_order = order_worth(vip, product, 200_000)
      Loyalty.enroll_customer!(%{customer_id: vip.customer_id}, actor: admin)
      Payments.charge_order!(%{order_id: vip_order.id, amount_cents: 200_000}, actor: vip)
      Payments.refund_order!(%{order_id: vip_order.id, amount_cents: 200_000}, actor: returns)

      # A VIP who did not.
      happy_vip = customer(admin)
      order_worth(happy_vip, product, 150_000)
      Loyalty.enroll_customer!(%{customer_id: happy_vip.customer_id}, actor: admin)

      # A standard customer who did not.
      standard = customer(admin)
      order_worth(standard, product, 1_000)
      Loyalty.enroll_customer!(%{customer_id: standard.customer_id}, actor: admin)

      %{vip: vip, standard: standard}
    end

    test "an analyst sees every customer", %{analyst: analyst} do
      # VIPs first, ordered by the composed SQL; `:refund_rate` loaded by the action's
      # `prepare build(load: ...)`. Neither is restated here.
      assert [vip_row, standard_row] = Reporting.refund_rates_by_standing!(%{}, actor: analyst)

      assert vip_row.vip? == true
      assert vip_row.customers == 2
      assert vip_row.refunded_customers == 1
      assert vip_row.refund_rate == 0.5

      assert standard_row.vip? == false
      assert standard_row.customers == 1
      assert standard_row.refunded_customers == 0
      assert standard_row.refund_rate == 0.0
    end

    test "a role with no business running reports is refused outright", %{shipping: shipping} do
      assert {:error, %Ash.Error.Forbidden{}} =
               Reporting.refund_rates_by_standing(%{}, actor: shipping)
    end
  end

  test "a report run as one customer counts only that customer's rows", context do
    %{admin: admin, catalog_manager: catalog_manager, returns: returns} = context
    product = Core.create_product!(%{}, actor: catalog_manager)

    mine = customer(admin)
    my_order = order_worth(mine, product, 200_000)
    Loyalty.enroll_customer!(%{customer_id: mine.customer_id}, actor: admin)
    Payments.charge_order!(%{order_id: my_order.id, amount_cents: 200_000}, actor: mine)
    Payments.refund_order!(%{order_id: my_order.id, amount_cents: 200_000}, actor: returns)

    theirs = customer(admin)
    order_worth(theirs, product, 200_000)
    Loyalty.enroll_customer!(%{customer_id: theirs.customer_id}, actor: admin)

    # `Reporting`'s own policy only lets an analyst or an admin in, so a customer
    # cannot run this at all - which is the point: authorization is enforced at every
    # level, not only inside the composed query.
    assert {:error, %Ash.Error.Forbidden{}} = Reporting.refund_rates_by_standing(%{}, actor: mine)

    # Run the same composition directly with the customer as the actor, and every
    # contributing subquery narrows to their rows: one enrolled customer, not two.
    rows =
      %{actor: mine, authorize?: true}
      |> Tower.Reporting.Reads.StandingRefundRates.query()
      |> Tower.Repo.all()

    assert [%{vip?: true, customers: 1, refunded_customers: 1}] = rows
  end

  describe "what is selling" do
    setup %{admin: admin, catalog_manager: catalog_manager} do
      keyboard = product_in("peripherals", catalog_manager)
      monitor = product_in("displays", catalog_manager)
      buyer = customer(admin)

      buyer |> order_worth(keyboard, 12_000) |> pay(buyer)
      buyer |> order_worth(monitor, 40_000) |> pay(buyer) |> backdate(admin, 60)

      %{buyer: buyer}
    end

    test "an analyst sees every product, best selling first", %{analyst: analyst} do
      assert [monitor, keyboard] = Reporting.product_sales!(%{}, actor: analyst)

      assert monitor.category == "displays"
      assert monitor.units == 1
      assert monitor.orders == 1
      assert monitor.revenue_cents == 40_000
      assert keyboard.revenue_cents == 12_000
    end

    test "an order nobody paid for earns the product nothing", context do
      %{admin: admin, analyst: analyst, catalog_manager: catalog_manager} = context
      cable = product_in("cables", catalog_manager)
      order_worth(customer(admin), cable, 1_000)

      rows = Reporting.product_sales!(%{}, actor: analyst)
      cables = Enum.find(rows, &(&1.category == "cables"))

      assert cables.units == 0
      assert cables.orders == 0
      assert cables.revenue_cents == 0
    end

    test "a period leaves out what was ordered before it", %{analyst: analyst} do
      assert [keyboard, monitor] = Reporting.product_sales!(%{since_days: 30}, actor: analyst)

      assert keyboard.category == "peripherals"
      assert keyboard.revenue_cents == 12_000

      # Still listed, having sold nothing inside the period.
      assert monitor.category == "displays"
      assert monitor.revenue_cents == 0
    end

    test "the total agrees with the rows it totals", %{analyst: analyst} do
      assert [total] = Reporting.sales_total!(%{}, actor: analyst)

      assert total.products == 2
      assert total.units == 2
      assert total.orders == 2
      assert total.revenue_cents == 52_000
    end

    test "the total narrows with the same period", %{analyst: analyst} do
      assert [total] = Reporting.sales_total!(%{since_days: 30}, actor: analyst)

      # Both products are still listed; only one sold inside the period.
      assert total.products == 2
      assert total.units == 1
      assert total.revenue_cents == 12_000
    end
  end

  describe "delivery time by category" do
    setup %{admin: admin, catalog_manager: catalog_manager, shipping: shipping} do
      keyboard = product_in("peripherals", catalog_manager)
      monitor = product_in("displays", catalog_manager)

      buyer = customer(admin)

      buyer
      |> order_worth(keyboard, 12_000)
      |> placed_on(admin, ~D[2026-08-03])
      |> delivered_on(shipping, ~D[2026-08-05])

      buyer
      |> order_worth(monitor, 40_000)
      |> placed_on(admin, ~D[2026-08-07])
      |> delivered_on(shipping, ~D[2026-08-10])

      %{buyer: buyer}
    end

    test "an analyst sees every category, slowest first", %{analyst: analyst} do
      assert [peripherals, displays] = Reporting.delivery_times_by_category!(%{}, actor: analyst)

      assert peripherals.category == "peripherals"
      assert peripherals.average_working_days == 2.0

      # Placed on the Friday and delivered on the Monday is one working day, not three.
      assert displays.category == "displays"
      assert displays.average_working_days == 1.0
    end

    test "a shipment that is not delivered yet is left out entirely", context do
      %{admin: admin, analyst: analyst, catalog_manager: catalog_manager, shipping: shipping} =
        context

      cable = product_in("cables", catalog_manager)
      buyer = customer(admin)
      order = order_worth(buyer, cable, 1_000)

      %{order_id: order.id, carrier: "Carrier", tracking_number: "T-undelivered"}
      |> Shipping.ship_order!(actor: shipping)
      |> Shipping.mark_shipped!(%{}, actor: shipping)

      categories =
        %{}
        |> Reporting.delivery_times_by_category!(actor: analyst)
        |> Enum.map(& &1.category)

      refute "cables" in categories
    end
  end
end
