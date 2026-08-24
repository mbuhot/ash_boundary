defmodule Tower.ApiTest do
  @moduledoc """
  Covers the JSON:API serving each anchor with the satellites' facts attached.
  """

  use Tower.DataCase, async: true

  import Plug.Conn
  import Plug.Test

  alias Tower.Accounts
  alias Tower.Catalog
  alias Tower.Core
  alias Tower.Loyalty
  alias Tower.Payments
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
        price_cents: 10_000
      },
      actor: catalog_manager
    )

    record = Core.create_customer!(%{}, actor: admin)
    buyer = actor(:customer, record.id)

    Accounts.register_profile!(
      %{customer_id: record.id, name: "Ada", email: "ada@example.com"},
      actor: buyer
    )

    order = Core.create_order!(record.id, %{}, actor: buyer)
    Core.add_order_line!(order.id, keyboard.id, 2, 60_000, %{}, actor: buyer)
    Loyalty.enroll_customer!(%{customer_id: record.id}, actor: admin)
    Payments.charge_order!(%{order_id: order.id, amount_cents: 120_000}, actor: buyer)
    Payments.refund_order!(%{order_id: order.id, amount_cents: 20_000}, actor: returns)

    %{order_id: order.id, carrier: "Parcel co", tracking_number: "PC-1"}
    |> Shipping.ship_order!(actor: shipping)
    |> Shipping.mark_shipped!(%{}, actor: shipping)

    Reviews.leave_review!(
      %{customer_id: record.id, product_id: keyboard.id, rating: 4, comment: "Clacky"},
      actor: buyer
    )

    %{admin: admin, analyst: actor(:analyst), buyer: buyer, order: order, product: keyboard}
  end

  defp get(path, actor) do
    :get
    |> conn(path)
    |> put_req_header("accept", "application/vnd.api+json")
    |> put_private(:ash, %{actor: actor})
    |> Tower.Api.Router.call(Tower.Api.Router.init([]))
  end

  defp json(conn), do: Jason.decode!(conn.resp_body)

  test "a customer is served with their profile, standing and order count", %{admin: admin} do
    conn = get("/customers", admin)
    assert conn.status == 200

    assert [%{"type" => "customer", "attributes" => attributes}] = json(conn)["data"]

    assert attributes["name"] == "Ada"
    assert attributes["email"] == "ada@example.com"
    assert attributes["vip?"] == true
    assert attributes["lifetime_spend_cents"] == 120_000
    assert attributes["order_count"] == 1
  end

  test "a product is served with its catalog entry and review scores", %{admin: admin} do
    assert [%{"attributes" => attributes}] = json(get("/products", admin))["data"]

    assert attributes["name"] == "Mechanical keyboard"
    assert attributes["category"] == "peripherals"
    assert attributes["price_cents"] == 10_000
    assert attributes["review_count"] == 1
    assert attributes["average_rating"] == 4.0
  end

  test "an order is served with its money and fulfilment", %{admin: admin, order: order} do
    assert %{"attributes" => attributes, "id" => id} =
             json(get("/orders/#{order.id}", admin))["data"]

    assert id == order.id
    assert attributes["line_count"] == 1
    assert attributes["total_cents"] == 120_000
    assert attributes["charged_cents"] == 120_000
    assert attributes["refunded_cents"] == 20_000
    assert attributes["shipment_status"] == "shipped"
    assert attributes["carrier"] == "Parcel co"
    assert attributes["delivered_at"] == nil
  end

  test "an analyst is served the figures but not the personal data", %{analyst: analyst} do
    assert [%{"attributes" => attributes}] = json(get("/customers", analyst))["data"]

    assert attributes["name"] == nil
    assert attributes["email"] == nil
    assert attributes["vip?"] == true
    assert attributes["order_count"] == 1
  end

  test "a role with no business reading orders is refused", %{order: order} do
    conn = get("/orders/#{order.id}", actor(:catalog_manager))

    assert conn.status == 403
  end

  test "the endpoint filters, sorts and pages like any JSON:API", %{admin: admin} do
    conn = get("/products?filter[category]=peripherals&sort=-price_cents&page[limit]=1", admin)

    assert conn.status == 200
    assert [%{"attributes" => %{"category" => "peripherals"}}] = json(conn)["data"]
  end
end
