defmodule Tower.Api.Reads.Products do
  @moduledoc """
  Supplies the rows for `Tower.Api.Product`.

  `query/3` is public for callers that want the query rather than the rows.
  """

  import Ecto.Query
  import Tower.QueryUtils

  alias Tower.Api.Product
  alias Tower.Catalog
  alias Tower.Core
  alias Tower.Merchandising
  alias Tower.Pricing
  alias Tower.Reviews
  alias Tower.Merchandising.Illustrations

  @doc """
  Swaps the placeholder source for the composed query.

  Everything else about the read - filter, sort, limit, offset, pagination - is left to
  Ash, which has already applied it to `data_layer_query`.
  """
  @spec modify(Ash.Query.t(), Ecto.Query.t()) :: {:ok, Ecto.Query.t()}
  def modify(ash_query, data_layer_query) do
    customer_id = Ash.Query.get_argument(ash_query, :customer_id)
    search = Ash.Query.get_argument(ash_query, :search)
    composed = ash_query |> scope() |> query(customer_id, search)

    substitute(ash_query, data_layer_query, composed)
  end

  @doc """
  Swaps in the same rows, ordered by how near the product they sit beside.

  A product's own category comes first, then everything else, so a thin category is
  topped up from the wider catalog rather than rendering a row of one.
  """
  @spec modify_alongside(Ash.Query.t(), Ecto.Query.t()) :: {:ok, Ecto.Query.t()}
  def modify_alongside(ash_query, data_layer_query) do
    customer_id = Ash.Query.get_argument(ash_query, :customer_id)
    product_id = Ash.Query.get_argument(ash_query, :product_id)
    composed = ash_query |> scope() |> query(customer_id)

    {:ok,
     ash_query
     |> replacing(data_layer_query, composed)
     |> nearest_first(product_id)}
  end

  defp nearest_first(query, product_id) do
    from row in query,
      order_by: [
        asc:
          fragment(
            "(? is distinct from (select category from api_products where id = ?))",
            row.category,
            type(^product_id, :binary_id)
          ),
        desc: row.listed_at,
        asc: row.id
      ]
  end

  @doc """
  The same rows `Tower.Api.Product` returns, as a query.

  `scope` is anything implementing `Ash.Scope.ToOpts`. The query is already narrowed to
  what that actor may see.
  """
  @spec query(Ash.Scope.t(), Ecto.UUID.t() | nil, String.t() | nil) :: Ecto.Query.t()
  def query(scope, customer_id \\ nil, search \\ nil) do
    opts = Ash.Scope.to_opts(scope)

    products = ecto(Core.query_to_list_products(%{}, opts), opts)

    details =
      %{search: search}
      |> Catalog.query_to_list_matching_product_details(opts)
      |> Ash.Query.load([:low_stock?, :out_of_stock?])
      |> ecto(opts)

    quotes = ecto(prices(customer_id, opts), opts)

    from product in subquery(products),
      join: detail in subquery(details),
      on: detail.product_id == product.id,
      left_join: quoted in subquery(quotes),
      on: quoted.product_id == product.id,
      left_join: rating in subquery(ecto(Reviews.query_to_list_product_ratings(%{}, opts), opts)),
      on: rating.product_id == product.id,
      left_join: picture in subquery(pictures(opts)),
      on: picture.product_id == product.id,
      select: %Product{
        id: product.id,
        listed_at: product.inserted_at,
        name: detail.name,
        summary: detail.summary,
        description: detail.description,
        brand: detail.brand,
        sku: detail.sku,
        specifications: detail.specifications,
        in_the_box: detail.in_the_box,
        stock_count: coalesce(detail.stock_count, 0),
        low_stock?: coalesce(detail.low_stock?, false),
        out_of_stock?: coalesce(detail.out_of_stock?, true),
        warranty_months: detail.warranty_months,
        category: detail.category,
        image: coalesce(picture.path, type(^Illustrations.placeholder(), :string)),
        image_alt: coalesce(picture.alt, "Product illustration"),
        price_cents: detail.price_cents,
        payable_cents: coalesce(quoted.payable_cents, detail.price_cents),
        saving_cents:
          type(
            detail.price_cents - coalesce(quoted.payable_cents, detail.price_cents),
            :integer
          ),
        promotion_code: quoted.promotion_code,
        discounted?:
          fragment(
            "(? is not null and ? < ?)",
            quoted.payable_cents,
            quoted.payable_cents,
            detail.price_cents
          ),
        review_count: coalesce(rating.review_count, 0),
        average_rating: rating.average_rating
      }
  end

  defp prices(nil, opts), do: Pricing.query_to_list_prices(%{}, opts)
  defp prices(customer_id, opts), do: Pricing.query_to_quote_for_customer(customer_id, %{}, opts)

  defp pictures(opts) do
    %{}
    |> Merchandising.query_to_list_product_images(opts)
    |> Ash.Query.load([:path])
    |> ecto(opts)
  end
end
