defmodule Tower.Checkout.Basket do
  @moduledoc """
  Turning what a customer has chosen into an order they have paid for.

  A basket is not stored: it is passed in, priced, ordered and charged in one call.
  Every line is recorded at the price `Tower.Pricing` quoted at that moment, so a later
  change to the catalog, the customer's standing or a promotion never moves the price
  of an order already placed.
  """

  use Ash.Resource,
    domain: Tower.Checkout,
    authorizers: [Ash.Policy.Authorizer]

  alias Tower.Checkout.Actions.CheckoutBasket
  alias Tower.Checkout.Actions.PlaceOrder

  actions do
    action :place_order, :struct do
      constraints instance_of: Tower.Core.Order
      description "Prices a basket, records it as an order, and charges for it."

      argument :customer_id, :uuid,
        allow_nil?: false,
        description: "Who is buying."

      argument :items, {:array, :map},
        allow_nil?: false,
        description: "What they are buying, as `%{product_id: id, quantity: n}` maps."

      argument :code, :string, description: "A promo code the customer supplied, if any."
      argument :delivery, :string, description: "Which delivery method the customer chose."

      run PlaceOrder
    end

    action :checkout, :struct do
      constraints instance_of: Tower.Core.Order
      description "Turns what the customer has already chosen into a paid order."

      argument :customer_id, :uuid,
        allow_nil?: false,
        description: "Whose basket to check out."

      argument :code, :string, description: "A promo code the customer supplied, if any."
      argument :delivery, :string, description: "Which delivery method the customer chose."

      run CheckoutBasket
    end
  end

  policies do
    bypass actor_attribute_equals(:role, :admin) do
      description "An admin may check out any basket."
      authorize_if always()
    end

    policy action([:place_order, :checkout]) do
      description "A customer may check out their own basket."
      authorize_if expr(^arg(:customer_id) == ^actor(:customer_id))
    end
  end
end
