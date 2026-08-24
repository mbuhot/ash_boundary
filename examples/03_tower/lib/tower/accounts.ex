defmodule Tower.Accounts do
  @moduledoc "Who a customer is: their name, contact details and address."

  use Ash.Domain, extensions: [AshBoundary]

  authorization do
    require_actor? true
    authorize :always
  end

  boundary do
    deps [Tower.Core, Tower.Repo, Tower.Text]
  end

  resources do
    resource Tower.Accounts.Profile do
      define :register_profile, action: :create
      define :profile, action: :for_customer, args: [:customer_id]
      define :save_profile, action: :save
      define :update_profile, action: :update
      define :list_profiles, action: :read
      define :list_delivery_details, action: :for_delivery
      define :remove_profile, action: :destroy
    end

    resource Tower.Accounts.OrderDelivery do
      define :capture_order_delivery, action: :capture
      define :list_order_deliveries, action: :read
      define :list_delivery_addresses, action: :for_delivery
    end
  end
end
