defmodule Tower.Api.Reads.CatalogEntries do
  @moduledoc """
  Supplies the rows for `Tower.Api.CatalogEntry`.

  `query/1` is public for callers that want the query rather than the rows.
  """

  import Ecto.Query
  import Tower.QueryUtils

  alias Tower.Api.CatalogEntry
  alias Tower.Catalog
  alias Tower.Pricing

  defmacrop selling(delisted_at, payable_cents) do
    quote do
      fragment("(case when ? is null then ? end)", unquote(delisted_at), unquote(payable_cents))
    end
  end

  defmacrop listed_only(delisted_at, value) do
    quote do
      fragment("(case when ? is null then ? end)", unquote(delisted_at), unquote(value))
    end
  end

  @doc """
  Swaps the placeholder source for the composed query.

  Everything else about the read - filter, sort, limit, offset, pagination - is left to
  Ash, which has already applied it to `data_layer_query`.
  """
  @spec modify(Ash.Query.t(), Ecto.Query.t()) :: {:ok, Ecto.Query.t()}
  def modify(ash_query, data_layer_query) do
    substitute(ash_query, data_layer_query, query(scope(ash_query)))
  end

  @doc "The same rows the read returns, as a query rather than results."
  @spec query(Ash.Scope.t()) :: Ecto.Query.t()
  def query(scope) do
    opts = Ash.Scope.to_opts(scope)

    details =
      %{}
      |> Catalog.query_to_list_product_details(opts)
      |> Ash.Query.load([:low_stock?])
      |> ecto(opts)

    best =
      Pricing.query_to_list_best_prices(%{}, opts)
      |> Ash.Query.load([:discounted?])
      |> ecto(opts)

    from entry in subquery(details),
      left_join: quoted in subquery(best),
      on: quoted.product_id == entry.product_id,
      select: %CatalogEntry{
        id: entry.id,
        product_id: entry.product_id,
        name: entry.name,
        sku: entry.sku,
        category: entry.category,
        brand: entry.brand,
        price_cents: entry.price_cents,
        stock_count: entry.stock_count,
        low_stock?: fragment("(? and ?)", entry.low_stock?, is_nil(entry.delisted_at)),
        listed?: is_nil(entry.delisted_at),
        delisted_at: entry.delisted_at,
        payable_cents: selling(entry.delisted_at, quoted.payable_cents),
        promotion_code: listed_only(entry.delisted_at, quoted.promotion_code),
        needs_code?: fragment("(? and ?)", is_nil(entry.delisted_at), quoted.requires_code?),
        discounted?: fragment("(? and ?)", is_nil(entry.delisted_at), quoted.discounted?)
      }
  end
end
