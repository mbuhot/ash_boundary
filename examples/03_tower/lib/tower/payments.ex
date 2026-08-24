defmodule Tower.Payments do
  @moduledoc """
  Money taken and given back for a `Core.Order` anchor.

  A refund is capped at what the order came to, so `refund_order/2` fails rather than
  returning more than was ever charged.
  """

  use Ash.Domain, extensions: [AshBoundary]

  authorization do
    require_actor? true
    authorize :always
  end

  boundary do
    deps [Tower.Core, Tower.Money, Tower.QueryUtils, Tower.Repo, Tower.Text]
  end

  resources do
    resource Tower.Payments.Charge do
      define :charge_order, action: :create
      define :list_charges, action: :read
      define :delete_charge, action: :destroy
    end

    resource Tower.Payments.OrderBalance do
      define :list_order_balances, action: :list
      define :list_charged_balances, action: :charged
      define :order_balance, action: :list, args: [:order_id]
    end

    resource Tower.Payments.RefundRequest do
      define :request_refund, action: :create
      define :get_refund_request, action: :read, get_by: [:id]
      define :list_refund_requests, action: :read
      define :list_pending_refund_requests, action: :pending
      define :pending_refund_request_for_order, action: :pending_for_order, args: [:order_id]
      define :approve_refund_request, action: :approve
      define :decline_refund_request, action: :decline
      define :settle_refund_request, action: :settle, args: [:request_id, :outcome]
    end

    resource Tower.Payments.Refund do
      define :refund_order, action: :create
      define :refund_order_in_full, action: :refund_in_full, args: [:order_id]
      define :list_refunds, action: :read
      define :delete_refund, action: :destroy
    end
  end
end
