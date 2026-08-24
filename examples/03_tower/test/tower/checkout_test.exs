defmodule Tower.CheckoutTest do
  use Tower.DataCase, async: true

  alias Tower.Catalog
  alias Tower.Checkout
  alias Tower.Core
  alias Tower.Loyalty
  alias Tower.Payments
  alias Tower.Promotions

  setup do
    admin = actor(:admin)
    catalog_manager = actor(:catalog_manager)

    keyboard = Core.create_product!(%{}, actor: catalog_manager)

    Catalog.publish_product_details!(
      %{
        product_id: keyboard.id,
        name: "Mechanical keyboard",
        description: "Loud",
        category: "peripherals",
        price_cents: 10_000
      },
      actor: catalog_manager
    )

    %{admin: admin, keyboard: keyboard, pricing_manager: actor(:pricing_manager)}
  end

  defp customer(admin, spend_cents) do
    record = Core.create_customer!(%{}, actor: admin)
    who = actor(:customer, record.id)

    if spend_cents > 0 do
      product = Core.create_product!(%{}, actor: actor(:catalog_manager))
      order = Core.create_order!(record.id, %{}, actor: who)
      Core.add_order_line!(order.id, product.id, 1, spend_cents, %{}, actor: who)
    end

    Loyalty.enroll_customer!(%{customer_id: record.id}, actor: admin)
    who
  end

  describe "when an order is promised for" do
    setup %{admin: admin, keyboard: keyboard} do
      buyer = actor(:customer, Core.create_customer!(%{}, actor: admin).id)
      order = Core.create_order!(buyer.customer_id, %{}, actor: buyer)
      Core.add_order_line!(order.id, keyboard.id, 1, 10_000, %{}, actor: buyer)

      %{buyer: buyer, order: order}
    end

    defp placed_on(order, admin, date) do
      Core.backdate_order!(
        order,
        %{inserted_at: DateTime.new!(date, ~T[09:00:00])},
        actor: admin
      )
    end

    defp promised(buyer, order) do
      %{}
      |> Tower.Api.list_orders!(actor: buyer)
      |> Enum.find(&(&1.id == order.id))
    end

    test "an order placed on a Saturday is quoted from the Monday", context do
      %{admin: admin, buyer: buyer, order: order} = context
      placed_on(order, admin, ~D[2026-08-22])

      quoted = promised(buyer, order)

      assert quoted.arrives_from == ~D[2026-08-26]
      assert quoted.arrives_to == ~D[2026-08-28]
    end

    test "an order placed on a Monday runs to the Friday of the next week", context do
      %{admin: admin, buyer: buyer, order: order} = context
      placed_on(order, admin, ~D[2026-08-24])

      quoted = promised(buyer, order)

      assert quoted.arrives_from == ~D[2026-08-27]
      assert quoted.arrives_to == ~D[2026-08-31]
    end
  end

  test "an order is recorded at the price pricing quoted", %{admin: admin, keyboard: keyboard} do
    vip = customer(admin, 150_000)

    order =
      Checkout.place_order!(
        vip.customer_id,
        [%{product_id: keyboard.id, quantity: 2}],
        %{},
        actor: vip
      )

    # 10_000 list, less the 10% VIP discount, times two.
    assert Core.order_with_total!(order.id, %{}, actor: vip).total_cents == 18_000

    assert [charge] = Payments.list_charges!(actor: vip)
    assert charge.amount_cents == 18_000
    assert charge.order_id == order.id
  end

  test "the price is fixed at checkout, not looked up later", context do
    %{admin: admin, keyboard: keyboard, pricing_manager: pricing_manager} = context

    buyer = customer(admin, 1_000)

    order =
      Checkout.place_order!(
        buyer.customer_id,
        [%{product_id: keyboard.id, quantity: 1}],
        %{},
        actor: buyer
      )

    # A promotion announced afterwards must not move an order already placed.
    Promotions.announce_promotion!(
      %{
        code: "TOOLATE50",
        category: nil,
        percent_off: 50,
        starts_at: DateTime.add(DateTime.utc_now(), -60, :second),
        ends_at: DateTime.add(DateTime.utc_now(), 3_600, :second)
      },
      actor: pricing_manager
    )

    assert Core.order_with_total!(order.id, %{}, actor: buyer).total_cents == 10_000
  end

  test "a customer cannot check out on someone else's behalf", %{
    admin: admin,
    keyboard: keyboard
  } do
    mine = customer(admin, 1_000)
    theirs = customer(admin, 1_000)

    assert {:error, %Ash.Error.Forbidden{}} =
             Checkout.place_order(
               theirs.customer_id,
               [%{product_id: keyboard.id, quantity: 1}],
               %{},
               actor: mine
             )
  end
end
