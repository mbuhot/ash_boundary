defmodule Tower.PricingTest do
  use Tower.DataCase, async: true

  alias Tower.Catalog
  alias Tower.Core
  alias Tower.Loyalty
  alias Tower.Pricing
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

    %{
      admin: admin,
      catalog_manager: catalog_manager,
      pricing_manager: actor(:pricing_manager),
      keyboard: keyboard
    }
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

  defp quote_for(who, product) do
    who.customer_id
    |> Pricing.quote_for_customer!(%{}, actor: who)
    |> Enum.find(&(&1.product_id == product.id))
  end

  test "a standard customer pays the list price", %{admin: admin, keyboard: keyboard} do
    standard = customer(admin, 1_000)

    assert %{
             list_price_cents: 10_000,
             loyalty_discount_cents: 0,
             promotion_discount_cents: 0,
             promotion_code: nil,
             payable_cents: 10_000
           } = quote_for(standard, keyboard)
  end

  test "a VIP gets the loyalty discount", %{admin: admin, keyboard: keyboard} do
    vip = customer(admin, 150_000)

    assert %{loyalty_discount_cents: 1_000, payable_cents: 9_000} = quote_for(vip, keyboard)
  end

  test "a running promotion stacks with the loyalty discount", context do
    %{admin: admin, keyboard: keyboard, pricing_manager: pricing_manager} = context

    Promotions.announce_promotion!(
      %{
        code: "PERIPHERALS15",
        category: "peripherals",
        percent_off: 15,
        starts_at: DateTime.add(DateTime.utc_now(), -60, :second),
        ends_at: DateTime.add(DateTime.utc_now(), 3_600, :second)
      },
      actor: pricing_manager
    )

    vip = customer(admin, 150_000)

    assert %{
             loyalty_discount_cents: 1_000,
             promotion_discount_cents: 1_500,
             promotion_code: "PERIPHERALS15",
             payable_cents: 7_500
           } = quote_for(vip, keyboard)
  end

  test "a promotion that has not started is not applied", context do
    %{admin: admin, keyboard: keyboard, pricing_manager: pricing_manager} = context

    Promotions.announce_promotion!(
      %{
        code: "LATER",
        category: nil,
        percent_off: 25,
        starts_at: DateTime.add(DateTime.utc_now(), 3_600, :second),
        ends_at: DateTime.add(DateTime.utc_now(), 7_200, :second)
      },
      actor: pricing_manager
    )

    standard = customer(admin, 1_000)

    assert %{promotion_code: nil, payable_cents: 10_000} = quote_for(standard, keyboard)
  end

  test "a storewide promotion applies to a product with no category match", context do
    %{admin: admin, keyboard: keyboard, pricing_manager: pricing_manager} = context

    Promotions.announce_promotion!(
      %{
        code: "STOREWIDE20",
        category: nil,
        percent_off: 20,
        starts_at: DateTime.add(DateTime.utc_now(), -60, :second),
        ends_at: DateTime.add(DateTime.utc_now(), 3_600, :second)
      },
      actor: pricing_manager
    )

    standard = customer(admin, 1_000)

    assert %{promotion_code: "STOREWIDE20", payable_cents: 8_000} = quote_for(standard, keyboard)
  end

  test "one customer cannot ask what another would pay", %{admin: admin} do
    mine = customer(admin, 1_000)
    theirs = customer(admin, 150_000)

    assert {:error, %Ash.Error.Forbidden{}} =
             Pricing.quote_for_customer(theirs.customer_id, %{}, actor: mine)
  end
end
