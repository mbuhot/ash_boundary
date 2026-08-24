defmodule Tower.Api.Actions.RequestRefund do
  @moduledoc "Implements `Tower.Api.Order.request_refund/2`."

  use Ash.Resource.Actions.Implementation

  alias Tower.Accounts
  alias Tower.Api
  alias Tower.Audit
  alias Tower.Payments

  @doc "Delegates to `Payments`, then reads the order back whole."
  @impl true
  def run(input, _opts, context) do
    with {:ok, _request} <-
           Payments.request_refund(
             %{order_id: input.arguments.order_id, reason: input.arguments.reason},
             scope: context
           ),
         {:ok, order} <- Api.get_order(input.arguments.order_id, %{}, scope: context) do
      Audit.record_action!(
        %{
          subject_id: order.id,
          kind: :order,
          subject: order.reference,
          action: "Refund asked for",
          detail: input.arguments.reason,
          by: who(context),
          role: :customer
        },
        scope: context
      )

      {:ok, order}
    end
  end

  defp who(context) do
    case Accounts.profile(context.actor.customer_id, %{}, scope: context) do
      {:ok, %{name: name}} when is_binary(name) -> name
      _none -> "A customer"
    end
  end
end
