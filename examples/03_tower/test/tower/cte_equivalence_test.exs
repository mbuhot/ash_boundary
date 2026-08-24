defmodule Tower.CteEquivalenceTest do
  @moduledoc """
  Scratch check: the CTE spelling of each report returns what the subquery spelling does.
  """

  use Tower.DataCase, async: true

  import Ecto.Query
  import Tower.QueryUtils

  alias Tower.Catalog
  alias Tower.Core
  alias Tower.Loyalty
  alias Tower.Payments
  alias Tower.Reporting.Reads.CategoryDeliveryTimes
  alias Tower.Reporting.Reads.StandingRefundRates
  alias Tower.Repo
  alias Tower.Shipping

  defp cte_refund_rate(opts) do
    refunded_customers =
      from refund in "refunds",
        join: order in "orders",
        on: order.id == refund.order_id,
        distinct: true,
        select: %{customer_id: order.customer_id}

    "standings"
    |> with_cte("standings", as: ^ecto(Loyalty.query_to_list_standings(%{}, opts), opts))
    |> with_cte("vip_standings", as: ^ecto(Loyalty.query_to_list_vip_standings(%{}, opts), opts))
    |> with_cte("refunds", as: ^ecto(Payments.query_to_list_refunds(%{}, opts), opts))
    |> with_cte("orders", as: ^ecto(Core.query_to_list_orders(%{}, opts), opts))
    |> with_cte("refunded_customers", as: ^refunded_customers)
    |> join(:left, [s], v in "vip_standings", on: v.customer_id == s.customer_id)
    |> join(:left, [s, _v], r in "refunded_customers", on: r.customer_id == s.customer_id)
    |> group_by([_s, v, _r], matched?(v.customer_id))
    |> order_by([_s, _v, _r], desc: selected_as(:vip?))
    |> select([s, v, r], %{
      vip?: selected_as(matched?(v.customer_id), :vip?),
      customers: count(s.customer_id),
      refunded_customers: count(r.customer_id)
    })
  end

  defp cte_delivery_times(opts) do
    order_products =
      from line in "order_lines",
        distinct: true,
        select: %{order_id: line.order_id, product_id: line.product_id}

    "delivered_shipments"
    |> with_cte("delivered_shipments",
      as: ^ecto(Shipping.query_to_list_delivered_shipments(%{}, opts), opts)
    )
    |> with_cte("orders", as: ^ecto(Core.query_to_list_orders(%{}, opts), opts))
    |> with_cte("order_lines", as: ^ecto(Core.query_to_list_order_lines(%{}, opts), opts))
    |> with_cte("product_details",
      as: ^ecto(Catalog.query_to_list_product_details(%{}, opts), opts)
    )
    |> with_cte("order_products", as: ^order_products)
    |> join(:inner, [sh], o in "orders", on: o.id == sh.order_id)
    |> join(:inner, [_sh, o], l in "order_products", on: l.order_id == o.id)
    |> join(:inner, [_sh, _o, l], d in "product_details", on: d.product_id == l.product_id)
    |> group_by([_sh, _o, _l, d], d.category)
    |> order_by([_sh, _o, _l, _d], desc: selected_as(:average_working_days))
    |> select([sh, o, _l, d], %{
      category: d.category,
      average_working_days:
        selected_as(
          type(avg(working_days_between(sh.delivered_at, o.inserted_at)), :float),
          :average_working_days
        )
    })
  end

  setup do
    admin = actor(:admin)
    catalog_manager = actor(:catalog_manager)
    shipping = actor(:shipping_coordinator)
    returns = actor(:returns_handler)

    product = Core.create_product!(%{}, actor: catalog_manager)

    Catalog.publish_product_details!(
      %{
        product_id: product.id,
        name: "Keyboard",
        description: "Loud",
        category: "peripherals",
        price_cents: 12_000
      },
      actor: catalog_manager
    )

    vip = actor(:customer, Core.create_customer!(%{}, actor: admin).id)
    vip_order = Core.create_order!(vip.customer_id, %{}, actor: vip)
    Core.add_order_line!(vip_order.id, product.id, 1, 200_000, %{}, actor: vip)
    Loyalty.enroll_customer!(%{customer_id: vip.customer_id}, actor: admin)
    Payments.charge_order!(%{order_id: vip_order.id, amount_cents: 200_000}, actor: vip)
    Payments.refund_order!(%{order_id: vip_order.id, amount_cents: 200_000}, actor: returns)

    standard = actor(:customer, Core.create_customer!(%{}, actor: admin).id)
    standard_order = Core.create_order!(standard.customer_id, %{}, actor: standard)
    Core.add_order_line!(standard_order.id, product.id, 1, 1_000, %{}, actor: standard)
    Loyalty.enroll_customer!(%{customer_id: standard.customer_id}, actor: admin)

    %{order_id: vip_order.id, carrier: "C", tracking_number: "T-1"}
    |> Shipping.ship_order!(actor: shipping)
    |> Shipping.mark_shipped!(%{}, actor: shipping)
    |> Shipping.mark_delivered!(
      %{delivered_at: DateTime.add(vip_order.inserted_at, 60, :second)},
      actor: shipping
    )

    %{scope: %{actor: actor(:analyst), authorize?: true}}
  end

  test "the two spellings of the refund report agree", %{scope: scope} do
    opts = Ash.Scope.to_opts(scope)

    subqueries =
      scope
      |> StandingRefundRates.query()
      |> Repo.all()
      |> Enum.map(&Map.take(&1, [:vip?, :customers, :refunded_customers]))

    ctes = opts |> cte_refund_rate() |> Repo.all()

    assert subqueries == ctes
    assert [%{vip?: true, customers: 1, refunded_customers: 1} | _] = ctes
  end

  test "the two spellings of the delivery report agree", %{scope: scope} do
    opts = Ash.Scope.to_opts(scope)

    subqueries =
      scope
      |> CategoryDeliveryTimes.query()
      |> Repo.all()
      |> Enum.map(&Map.take(&1, [:category, :average_working_days]))

    ctes = opts |> cte_delivery_times() |> Repo.all()

    assert subqueries == ctes
    assert [%{category: "peripherals"}] = ctes
  end

  test "a customer's policies still reach every CTE", %{scope: _scope} do
    customer = actor(:customer, Ecto.UUID.generate())
    opts = Ash.Scope.to_opts(%{actor: customer, authorize?: true})

    {sql, params} = Ecto.Adapters.SQL.to_sql(:all, Repo, cte_refund_rate(opts))

    assert Ecto.UUID.dump!(customer.customer_id) in params
    assert String.starts_with?(sql, "WITH")
  end
end
