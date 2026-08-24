defmodule Tower.Catalog do
  @moduledoc "What a product is: its name, description, category and list price."

  use Ash.Domain, extensions: [AshBoundary]

  authorization do
    require_actor? true
    authorize :always
  end

  boundary do
    exports [Tower.Catalog.Categories]
    deps [Tower.Core, Tower.Repo, Tower.Text]
  end

  resources do
    resource Tower.Catalog.ProductDetails do
      define :publish_product_details, action: :create
      define :product_details, action: :for_product, args: [:product_id]
      define :list_product_details, action: :read
      define :list_matching_product_details, action: :matching
      define :list_all_product_details, action: :all_matching
      define :get_product_details, action: :read, get_by: [:id]
      define :list_low_stock_products, action: :low_stock
      define :list_listed_product_details, action: :listed
      define :delist_product, action: :delist
      define :relist_product, action: :relist
      define :receive_stock, action: :receive_stock
      define :reprice_product, action: :reprice
      define :remove_product_details, action: :destroy
    end
  end
end
