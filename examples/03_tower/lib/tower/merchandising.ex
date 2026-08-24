defmodule Tower.Merchandising do
  @moduledoc "How a product is presented: the picture that stands for it."

  use Ash.Domain, extensions: [AshBoundary]

  authorization do
    require_actor? true
    authorize :always
  end

  boundary do
    exports [Tower.Merchandising.Illustrations]
    deps [Tower.Core, Tower.Repo]
  end

  resources do
    resource Tower.Merchandising.ProductImage do
      define :illustrate_product, action: :create
      define :product_image, action: :for_product, args: [:product_id]
      define :list_product_images, action: :read
      define :remove_product_image, action: :destroy
    end
  end
end
