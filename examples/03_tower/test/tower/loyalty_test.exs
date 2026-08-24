defmodule Tower.LoyaltyTest do
  use Tower.DataCase, async: true

  alias Tower.Core
  alias Tower.Loyalty

  setup do
    admin = actor(:admin)
    product = Core.create_product!(%{}, actor: actor(:catalog_manager))

    %{admin: admin, product: product}
  end

  defp enrolled_customer(admin, product, spend_cents) do
    record = Core.create_customer!(%{}, actor: admin)
    customer = actor(:customer, record.id)

    if spend_cents > 0 do
      order = Core.create_order!(record.id, %{}, actor: customer)
      Core.add_order_line!(order.id, product.id, 1, spend_cents, %{}, actor: customer)
    end

    Loyalty.enroll_customer!(%{customer_id: record.id}, actor: admin)

    customer
  end

  test "VIP standing is derived from order history, not stored", %{
    admin: admin,
    product: product
  } do
    big_spender = enrolled_customer(admin, product, 150_000)

    standing =
      Loyalty.customer_standing!(big_spender.customer_id, %{},
        actor: big_spender,
        load: [:lifetime_spend_cents, :vip?]
      )

    assert standing.lifetime_spend_cents == 150_000
    assert standing.vip? == true
  end

  test "a customer under the threshold is not VIP", %{admin: admin, product: product} do
    casual = enrolled_customer(admin, product, 1_000)

    standing =
      Loyalty.customer_standing!(casual.customer_id, %{},
        actor: casual,
        load: [:lifetime_spend_cents, :vip?]
      )

    assert standing.lifetime_spend_cents == 1_000
    assert standing.vip? == false
  end

  test "a customer with no orders at all has zero spend", %{admin: admin, product: product} do
    fresh = enrolled_customer(admin, product, 0)

    standing =
      Loyalty.customer_standing!(fresh.customer_id, %{},
        actor: fresh,
        load: [:lifetime_spend_cents, :vip?]
      )

    assert standing.lifetime_spend_cents == 0
    assert standing.vip? == false
  end

  test "one customer cannot read another's standing", %{admin: admin, product: product} do
    other = enrolled_customer(admin, product, 150_000)
    nosy = enrolled_customer(admin, product, 0)

    # The policy is a filter, so another customer's standing is simply not there.
    assert {:error, %Ash.Error.Invalid{errors: [%Ash.Error.Query.NotFound{}]}} =
             Loyalty.customer_standing(other.customer_id, %{}, actor: nosy)
  end
end
