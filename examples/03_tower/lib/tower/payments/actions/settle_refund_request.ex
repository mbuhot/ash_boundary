defmodule Tower.Payments.Actions.SettleRefundRequest do
  @moduledoc "Implements `Tower.Payments.settle_refund_request/3`."

  use Ash.Resource.Actions.Implementation

  alias Tower.Payments

  @doc """
  Approves or declines a request, refunding when approved.

  A refund that will not go through leaves the request waiting, so nothing is marked
  settled that did not settle.
  """
  @impl true
  def run(input, _opts, context) do
    with {:ok, request} <-
           Payments.get_refund_request(input.arguments.request_id, %{}, scope: context) do
      resolution = %{resolution: input.arguments.resolution}

      case input.arguments.outcome do
        :approved -> refund(request, resolution, input.arguments[:amount_cents], context)
        :declined -> Payments.decline_refund_request(request, resolution, scope: context)
      end
    end
  end

  defp refund(request, resolution, amount_cents, context) do
    with {:ok, _refund} <- give_back(request, amount_cents, context) do
      Payments.approve_refund_request(request, resolution, scope: context)
    end
  end

  defp give_back(request, nil, context) do
    Payments.refund_order_in_full(request.order_id, %{reason: request.reason}, scope: context)
  end

  defp give_back(request, amount_cents, context) do
    Payments.refund_order(
      %{order_id: request.order_id, amount_cents: amount_cents, reason: request.reason},
      scope: context
    )
  end
end
