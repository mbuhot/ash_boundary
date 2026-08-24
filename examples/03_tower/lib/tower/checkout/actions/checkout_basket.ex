defmodule Tower.Checkout.Actions.CheckoutBasket do
  @moduledoc "Implements `Tower.Checkout.Basket.checkout/2`."

  use Ash.Resource.Actions.Implementation

  alias Tower.Baskets
  alias Tower.Checkout
  alias Tower.Core

  @doc "Turns a customer's basket into a paid order and empties it."
  @impl true
  def run(input, _opts, context) do
    customer_id = input.arguments.customer_id
    items = Baskets.basket_for!(customer_id, %{}, scope: context)

    if items == [] do
      {:error,
       Ash.Error.Changes.InvalidArgument.exception(
         field: :customer_id,
         message: "there is nothing in the basket"
       )}
    else
      order =
        Checkout.place_order!(
          customer_id,
          Enum.map(items, &%{product_id: &1.product_id, quantity: &1.quantity}),
          %{code: input.arguments[:code], delivery: input.arguments[:delivery]},
          scope: context
        )

      Enum.each(items, &Baskets.remove_item!(&1, %{}, scope: context))

      {:ok, Core.get_order!(order.id, %{}, scope: context)}
    end
  end
end
