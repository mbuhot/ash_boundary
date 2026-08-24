defmodule TowerShop.Catalog do
  @moduledoc "The catalog as the storefront's pages render it."

  alias Tower.Api
  alias Tower.Text
  alias Tower.Core
  alias TowerShop.Format

  @doc "Every product on sale, in the chosen order, narrowed by category and by words."
  @spec products(Core.Actor.t(), String.t() | nil, String.t(), String.t()) :: [map()]
  def products(actor, category, sort \\ "featured", search \\ "") do
    %{
      customer_id: actor.customer_id,
      search: Text.typed(search),
      category: category,
      order: ordering(sort)
    }
    |> Api.list_products!(actor: actor)
    |> Enum.map(&card/1)
  end

  @names %{
    "accessories" => "Accessories",
    "audio" => "Audio",
    "cables" => "Cables",
    "displays" => "Displays",
    "lighting" => "Lighting",
    "peripherals" => "Peripherals"
  }

  @ledes %{
    "accessories" => "The things that hold everything else at the right height.",
    "audio" => "Microphones and monitoring for a desk that has to sound good.",
    "cables" => "Rated for what you are plugging into, and built to outlast it.",
    "displays" => "Panels with the resolution and the coating to work in front of all day.",
    "lighting" => "Light that lands on the desk rather than in your eyes.",
    "peripherals" => "What your hands are on for eight hours a day."
  }

  @doc "What a category is called on a page."
  @spec name(String.t()) :: String.t()
  def name(category), do: Map.get(@names, category, category)

  @doc "Every category the storefront names, as slug and label."
  @spec named() :: [{String.t(), String.t()}]
  def named, do: Enum.sort(@names)

  @doc "One line introducing a category."
  @spec lede(String.t()) :: String.t()
  def lede(category), do: Map.get(@ledes, category, "")

  defp ordering(sort) do
    Enum.find(Api.Product.orderings(), :featured, &(to_string(&1) == sort))
  end

  @doc "What to show beside a product, priced for this customer."
  @spec alongside(Core.Actor.t(), Ecto.UUID.t()) :: [map()]
  def alongside(actor, product_id) do
    product_id
    |> Api.products_alongside!(%{customer_id: actor.customer_id}, actor: actor)
    |> Enum.map(&card/1)
  end

  @doc "Every category the catalog has something in."
  @spec categories(Core.Actor.t()) :: [String.t()]
  def categories(actor) do
    %{}
    |> Api.list_categories!(actor: actor)
    |> Enum.map(& &1.name)
  end

  @doc "One product with everything the detail page shows."
  @spec product(Core.Actor.t(), Ecto.UUID.t()) :: map() | nil
  def product(actor, id) do
    case Api.get_product(id, %{customer_id: actor.customer_id}, actor: actor) do
      {:ok, nil} -> nil
      {:ok, product} -> detail(product)
      _other -> nil
    end
  end

  @doc "The name and price fields a basket or order line renders."
  @spec card(map()) :: map()
  def card(product) do
    {stock_class, stock_label} = Format.stock(product)

    product
    |> Map.take([
      :id,
      :name,
      :category,
      :price_cents,
      :payable_cents,
      :saving_cents,
      :promotion_code,
      :discounted?,
      :review_count,
      :average_rating,
      :image,
      :image_alt
    ])
    |> Map.merge(%{stock_class: stock_class, stock_label: stock_label})
  end

  defp detail(product) do
    product
    |> card()
    |> Map.merge(
      Map.take(product, [:summary, :description, :brand, :sku, :warranty_months, :stock_count])
    )
    |> Map.merge(%{
      specifications: Map.to_list(product.specifications || %{}),
      in_the_box: product.in_the_box || []
    })
  end
end
