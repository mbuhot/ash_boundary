defmodule Tower.Shipping do
  @moduledoc "How an order reaches the customer."

  use Ash.Domain, extensions: [AshBoundary]

  authorization do
    require_actor? true
    authorize :always
  end

  boundary do
    deps [Tower.Core, Tower.Repo, Tower.Text]
    exports [Tower.Shipping.Address, Tower.Shipping.Rates]
  end

  resources do
    resource Tower.Shipping.Shipment do
      define :ship_order, action: :create
      define :mark_shipped, action: :mark_shipped
      define :mark_delivered, action: :mark_delivered
      define :get_shipment, action: :read, get_by: [:id]
      define :shipment_for_order, action: :for_order, args: [:order_id]
      define :list_shipments, action: :read
      define :list_shipments_by_progress, action: :by_progress
      define :list_shipments_gone, action: :gone
      define :list_shipments_awaiting_pickup, action: :awaiting_pickup
      define :list_delivered_shipments, action: :delivered
      define :delete_shipment, action: :destroy
    end
  end
end
