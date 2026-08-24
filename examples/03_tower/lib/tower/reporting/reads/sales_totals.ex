defmodule Tower.Reporting.Reads.SalesTotals do
  @moduledoc """
  Supplies the row for `Tower.Reporting.SalesTotal`.

  `query/2` is public for callers that want the query rather than the row.
  """

  import Ecto.Query
  import Tower.QueryUtils

  alias Tower.Catalog
  alias Tower.Reporting.Reads.ProductSales
  alias Tower.Reporting.SalesTotal

  @doc "Swaps the placeholder source for the composed query."
  @spec modify(Ash.Query.t(), Ecto.Query.t()) :: {:ok, Ecto.Query.t()}
  def modify(ash_query, data_layer_query) do
    days = Ash.Query.get_argument(ash_query, :since_days)
    composed = ash_query |> scope() |> query(days)

    substitute(ash_query, data_layer_query, composed)
  end

  @doc """
  One row totalling what `Tower.Reporting.ProductSale` breaks down, as a query.

  Orders and products are counted distinctly, so an order holding three products counts
  once and a product nobody bought still counts as listed. A `since_days` of nil covers
  every order there has ever been.
  """
  @spec query(Ash.Scope.t(), pos_integer() | nil) :: Ecto.Query.t()
  def query(scope, since_days \\ nil) do
    opts = Ash.Scope.to_opts(scope)

    details = ecto(Catalog.query_to_list_product_details(%{}, opts), opts)

    from detail in subquery(details),
      left_join: line in subquery(ProductSales.paid_lines(opts, since_days)),
      on: line.product_id == detail.product_id,
      select: %SalesTotal{
        since_days: type(^(since_days || 0), :integer),
        products: count(detail.name, :distinct),
        units: type(coalesce(sum(line.quantity), 0), :integer),
        orders: count(line.order_id, :distinct),
        revenue_cents: type(coalesce(sum(line.line_total_cents), 0), :integer)
      }
  end
end
