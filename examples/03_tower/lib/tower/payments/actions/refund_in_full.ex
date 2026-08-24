defmodule Tower.Payments.Actions.RefundInFull do
  @moduledoc "Implements `Tower.Payments.Refund.refund_in_full/2`."

  use Ash.Resource.Actions.Implementation

  alias Tower.Payments

  @doc "Gives back what is left of an order, which `Payments` works out rather than the caller."
  @impl true
  def run(input, _opts, context) do
    [balance] = Payments.order_balance!(input.arguments.order_id, %{}, scope: context)

    {:ok,
     Payments.refund_order!(
       %{
         order_id: input.arguments.order_id,
         amount_cents: balance.outstanding_cents,
         reason: input.arguments.reason
       },
       scope: context
     )}
  end
end
