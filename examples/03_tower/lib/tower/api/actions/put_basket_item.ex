defmodule Tower.Api.Actions.PutBasketItem do
  @moduledoc "Implements `Tower.Api.BasketItem.put/2`."

  use Ash.Resource.Actions.Implementation

  alias Tower.Api
  alias Tower.Api.Actions.RemoveBasketItem
  alias Tower.Baskets

  @doc "Delegates to `Baskets`, then reads the line back priced. Wanting none removes it."
  @impl true
  def run(input, _opts, context) do
    %{customer_id: customer_id, product_id: product_id, quantity: quantity} = input.arguments

    if quantity < 1 do
      RemoveBasketItem.run(input, [], context)
    else
      with {:ok, _item} <-
             Baskets.put_item(
               %{customer_id: customer_id, product_id: product_id, quantity: quantity},
               scope: context
             ) do
        {:ok, line(customer_id, product_id, context)}
      end
    end
  end

  @doc false
  def line(customer_id, product_id, context) do
    case Api.basket_item(customer_id, product_id, %{}, scope: context) do
      {:ok, line} -> line
      _none -> nil
    end
  end
end
