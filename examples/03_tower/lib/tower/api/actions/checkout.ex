defmodule Tower.Api.Actions.Checkout do
  @moduledoc "Implements `Tower.Api.Order.checkout/2`."

  use Ash.Resource.Actions.Implementation

  alias Tower.Api
  alias Tower.Checkout

  @doc "Delegates to `Checkout`, then reads the order back whole."
  @impl true
  def run(input, _opts, context) do
    with {:ok, order} <-
           Checkout.checkout(
             input.arguments.customer_id,
             %{code: input.arguments[:code], delivery: input.arguments[:delivery]},
             scope: context
           ) do
      {:ok, Api.get_order!(order.id, %{}, scope: context)}
    end
  end
end
