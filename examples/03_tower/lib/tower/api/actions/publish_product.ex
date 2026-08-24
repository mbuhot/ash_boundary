defmodule Tower.Api.Actions.PublishProduct do
  @moduledoc "Implements `Tower.Api.Product.publish/2`."

  use Ash.Resource.Actions.Implementation

  alias Tower.Catalog
  alias Tower.Core
  alias Tower.Merchandising

  @doc "Creates the anchor, its details and its illustration, or none of them."
  @impl true
  def run(input, _opts, context) do
    Ash.transaction([Core.Product, Catalog.ProductDetails, Merchandising.ProductImage], fn ->
      with {:ok, product} <- Core.create_product(%{}, scope: context),
           {:ok, details} <- described(product, input.arguments, context),
           {:ok, _illustration} <- illustrated(product, input.arguments, context) do
        details
      else
        {:error, problem} -> Ash.DataLayer.rollback(Core.Product, problem)
      end
    end)
  end

  defp described(product, arguments, context) do
    arguments
    |> Map.take([
      :name,
      :brand,
      :sku,
      :category,
      :summary,
      :description,
      :price_cents,
      :stock_count,
      :warranty_months,
      :specifications,
      :in_the_box
    ])
    |> Map.put(:product_id, product.id)
    |> Catalog.publish_product_details(scope: context)
  end

  defp illustrated(product, arguments, context) do
    Merchandising.illustrate_product(
      %{
        product_id: product.id,
        illustration: arguments.illustration,
        alt: "Illustration of #{arguments.name}"
      },
      scope: context
    )
  end
end
