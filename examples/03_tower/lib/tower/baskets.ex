defmodule Tower.Baskets do
  @moduledoc "What a customer has chosen but not yet bought."

  use Ash.Domain, extensions: [AshBoundary]

  authorization do
    require_actor? true
    authorize :always
  end

  boundary do
    deps [Tower.Core, Tower.Repo]
  end

  resources do
    resource Tower.Baskets.Item do
      define :put_item, action: :put
      define :remove_item, action: :destroy
      define :list_items, action: :read
      define :basket_for, action: :for_customer, args: [:customer_id]
      define :basket_lines_for_product, action: :for_product, args: [:customer_id, :product_id]
    end
  end
end
