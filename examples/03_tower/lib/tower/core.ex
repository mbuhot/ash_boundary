defmodule Tower.Core do
  @moduledoc """
  The identities every other domain hangs its facts on.

  A resource here carries an id, a creation timestamp, and the foreign keys tying the
  anchors together, and nothing else. A customer's name, a product's price and an
  order's payment status each belong to the domain that owns them, not here.
  """

  use Ash.Domain, extensions: [AshBoundary]

  authorization do
    require_actor? true
    authorize :always
  end

  boundary do
    deps [Tower.Repo]
    exports [Tower.Core.Actor, Tower.Core.Role]
  end

  resources do
    resource Tower.Core.Customer do
      define :create_customer, action: :create
      define :get_customer, action: :read, get_by: [:id]
      define :list_customers, action: :read
      define :delete_customer, action: :destroy
    end

    resource Tower.Core.Product do
      define :create_product, action: :create
      define :get_product, action: :read, get_by: [:id]
      define :list_products, action: :read
      define :delete_product, action: :destroy
    end

    resource Tower.Core.Order do
      define :create_order, action: :create, args: [:customer_id]
      define :get_order, action: :read, get_by: [:id]
      define :list_orders, action: :read
      define :order_with_total, action: :with_total, args: [:order_id]
      define :backdate_order, action: :backdate
      define :delete_order, action: :destroy
    end

    resource Tower.Core.OrderLine do
      define :add_order_line,
        action: :create,
        args: [:order_id, :product_id, :quantity, :unit_price_cents]

      define :list_order_lines, action: :read
      define :delete_order_line, action: :destroy
    end
  end
end
