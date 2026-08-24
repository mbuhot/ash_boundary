defmodule Tower.OrderLineExportTest do
  use Tower.DataCase, async: true

  alias Tower.Accounts
  alias Tower.Catalog
  alias Tower.Core
  alias Tower.Loyalty
  alias Tower.Payments
  alias Tower.Reporting
  alias Tower.Reviews
  alias Tower.Shipping

  setup do
    admin = actor(:admin)
    catalog_manager = actor(:catalog_manager)
    shipping = actor(:shipping_coordinator)
    returns = actor(:returns_handler)

    keyboard = Core.create_product!(%{}, actor: catalog_manager)

    Catalog.publish_product_details!(
      %{
        product_id: keyboard.id,
        name: "Mechanical keyboard",
        description: "Loud",
        category: "peripherals",
        price_cents: 12_000
      },
      actor: catalog_manager
    )

    # A VIP who bought two of one product, had it delivered, reviewed it, and got
    # part of it refunded.
    vip = actor(:customer, Core.create_customer!(%{}, actor: admin).id)

    Accounts.register_profile!(
      %{customer_id: vip.customer_id, name: "Ada", email: "ada@example.com"},
      actor: vip
    )

    order = Core.create_order!(vip.customer_id, %{}, actor: vip)
    Core.add_order_line!(order.id, keyboard.id, 2, 100_000, %{}, actor: vip)
    Loyalty.enroll_customer!(%{customer_id: vip.customer_id}, actor: admin)
    Payments.charge_order!(%{order_id: order.id, amount_cents: 200_000}, actor: vip)
    Payments.refund_order!(%{order_id: order.id, amount_cents: 50_000}, actor: returns)

    %{order_id: order.id, carrier: "Parcel co", tracking_number: "PC-1"}
    |> Shipping.ship_order!(actor: shipping)
    |> Shipping.mark_shipped!(%{}, actor: shipping)
    |> Shipping.mark_delivered!(
      %{delivered_at: DateTime.add(order.inserted_at, 3_600, :second)},
      actor: shipping
    )

    Reviews.leave_review!(
      %{customer_id: vip.customer_id, product_id: keyboard.id, rating: 4, comment: "Clacky"},
      actor: vip
    )

    %{admin: admin, analyst: actor(:analyst), vip: vip, order: order, product: keyboard}
  end

  test "one row carries what every domain knows about that order line", context do
    %{admin: admin, order: order, product: product, vip: vip} = context

    assert [row] = Reporting.export_order_lines!(%{}, actor: admin)

    assert row.order_id == order.id
    assert row.reference == Ash.load!(order, :reference, actor: admin).reference
    assert row.reference =~ ~r/^TWR-\d{5}$/
    assert row.customer_id == vip.customer_id
    assert row.product_id == product.id

    assert row.customer_name == "Ada"
    assert row.customer_email == "ada@example.com"

    assert row.vip? == true
    assert row.lifetime_spend_cents == 200_000

    assert row.product_name == "Mechanical keyboard"
    assert row.product_category == "peripherals"
    assert row.catalog_price_cents == 12_000

    assert row.quantity == 2
    assert row.unit_price_cents == 100_000
    assert row.line_total_cents == 200_000

    assert row.charged_cents == 200_000
    assert row.refunded_cents == 50_000

    assert row.shipment_status == :delivered
    assert row.carrier == "Parcel co"
    assert row.tracking_number == "PC-1"
    assert row.delivery_seconds == 3_600

    assert row.review_rating == 4
  end

  test "an analyst gets the numbers but no personal data", %{analyst: analyst} do
    assert [row] = Reporting.export_order_lines!(%{}, actor: analyst)

    # `Accounts.Profile`'s policy admits no staff role, so the left join finds
    # nothing and the personal columns come back empty - on the same row that still
    # carries every figure an analyst is entitled to.
    assert row.customer_name == nil
    assert row.customer_email == nil

    assert row.line_total_cents == 200_000
    assert row.vip? == true
    assert row.review_rating == 4
  end

  test "a customer exports their own rows and nobody else's", context do
    %{admin: admin, product: product, vip: vip} = context

    other = actor(:customer, Core.create_customer!(%{}, actor: admin).id)
    other_order = Core.create_order!(other.customer_id, %{}, actor: other)
    Core.add_order_line!(other_order.id, product.id, 1, 5_000, %{}, actor: other)

    assert [mine] = Reporting.export_order_lines!(%{}, actor: vip)
    assert mine.customer_id == vip.customer_id
    assert mine.customer_name == "Ada"

    assert [theirs] = Reporting.export_order_lines!(%{}, actor: other)
    assert theirs.customer_id == other.customer_id
    assert theirs.line_total_cents == 5_000
    # No profile registered, and no standing enrolled.
    assert theirs.customer_name == nil
    assert theirs.vip? == nil
  end

  test "an order line with nothing attached still exports one row", context do
    %{admin: admin, analyst: analyst} = context

    bare_product = Core.create_product!(%{}, actor: actor(:catalog_manager))
    buyer = actor(:customer, Core.create_customer!(%{}, actor: admin).id)
    bare_order = Core.create_order!(buyer.customer_id, %{}, actor: buyer)
    Core.add_order_line!(bare_order.id, bare_product.id, 1, 700, %{}, actor: buyer)

    rows = Reporting.export_order_lines!(%{}, actor: analyst)
    assert length(rows) == 2

    bare = Enum.find(rows, &(&1.order_id == bare_order.id))

    assert bare.line_total_cents == 700
    assert bare.product_name == nil
    assert bare.charged_cents == nil
    assert bare.shipment_status == nil
    assert bare.delivery_seconds == nil
    assert bare.review_rating == nil
  end

  test "the export is one statement, sorted oldest order first", %{analyst: analyst} do
    query =
      Tower.Reporting.Reads.OrderLineExports.query(%{actor: analyst, authorize?: true})

    {sql, _params} = Ecto.Adapters.SQL.to_sql(:all, Tower.Repo, query)

    refute String.contains?(sql, ";")
    assert sql =~ "ORDER BY"
  end
end
