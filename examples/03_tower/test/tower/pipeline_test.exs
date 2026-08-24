defmodule Tower.PipelineTest do
  use Tower.DataCase, async: true

  alias Tower.Accounts
  alias Tower.Catalog
  alias Tower.Core
  alias Tower.Payments
  alias Tower.Reviews
  alias Tower.Shipping

  setup do
    admin = actor(:admin)
    catalog_manager = actor(:catalog_manager)

    customer_record = Core.create_customer!(%{}, actor: admin)
    customer = actor(:customer, customer_record.id)
    product = Core.create_product!(%{}, actor: catalog_manager)

    %{
      admin: admin,
      catalog_manager: catalog_manager,
      customer_record: customer_record,
      customer: customer,
      product: product
    }
  end

  test "each step of the pipeline runs as the role whose job it is", context do
    %{catalog_manager: catalog_manager, customer: customer, product: product} = context

    Accounts.register_profile!(
      %{customer_id: customer.customer_id, name: "Ada", email: "ada@example.com"},
      actor: customer
    )

    Catalog.publish_product_details!(
      %{
        product_id: product.id,
        name: "Mechanical keyboard",
        description: "Loud, but honest",
        category: "peripherals",
        price_cents: 12_000
      },
      actor: catalog_manager
    )

    order = Core.create_order!(customer.customer_id, %{}, actor: customer)
    Core.add_order_line!(order.id, product.id, 2, 12_000, %{}, actor: customer)

    assert Core.order_with_total!(order.id, %{}, actor: customer).total_cents == 24_000

    Payments.charge_order!(%{order_id: order.id, amount_cents: 24_000}, actor: customer)

    shipping = actor(:shipping_coordinator)

    shipment =
      Shipping.ship_order!(
        %{order_id: order.id, carrier: "Parcel co", tracking_number: "PC-1"},
        actor: shipping
      )

    shipment = Shipping.mark_shipped!(shipment, %{}, actor: shipping)
    shipment = Shipping.mark_delivered!(shipment, %{}, actor: shipping)
    assert shipment.status == :delivered

    Reviews.leave_review!(
      %{
        customer_id: customer.customer_id,
        product_id: product.id,
        rating: 5,
        comment: "Would clack again"
      },
      actor: customer
    )

    assert [review] = Reviews.product_reviews!(product.id, %{}, actor: customer)
    assert review.rating == 5
  end

  test "a refund cannot exceed what was charged", context do
    %{customer: customer, product: product} = context

    order = Core.create_order!(customer.customer_id, %{}, actor: customer)
    Core.add_order_line!(order.id, product.id, 1, 5_000, %{}, actor: customer)
    Payments.charge_order!(%{order_id: order.id, amount_cents: 5_000}, actor: customer)

    returns = actor(:returns_handler)

    assert {:error, error} =
             Payments.refund_order(%{order_id: order.id, amount_cents: 5_001}, actor: returns)

    assert Exception.message(error) =~ "cannot be more than the order came to"

    assert {:ok, refund} =
             Payments.refund_order(%{order_id: order.id, amount_cents: 5_000}, actor: returns)

    assert refund.amount_cents == 5_000
  end
end
