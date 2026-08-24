defmodule Tower.Api.Actions.DeliveryOptions do
  @moduledoc "Implements `Tower.Api.BasketSummary.delivery_options/2`."

  use Ash.Resource.Actions.Implementation

  alias Tower.Api
  alias Tower.Shipping.Rates

  @doc "Asks `Shipping` what each way of sending this basket would cost."
  @impl true
  def run(input, _opts, context) do
    with {:ok, payable} <- payable(input, context) do
      {:ok,
       Enum.map(Rates.methods(), fn method ->
         Map.put(method, :cents, Rates.cost(method.id, payable))
       end)}
    end
  end

  defp payable(input, context) do
    case Api.basket_summary(
           input.arguments.customer_id,
           %{code: input.arguments[:code]},
           scope: context
         ) do
      {:ok, []} -> {:ok, 0}
      {:ok, [summary]} -> {:ok, summary.payable_cents}
      {:error, problem} -> {:error, problem}
    end
  end
end
