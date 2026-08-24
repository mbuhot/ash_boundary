defmodule Tower.Api.Reads.Categories do
  @moduledoc """
  Supplies the rows for `Tower.Api.Category`.

  `query/1` is public for callers that want the query rather than the rows.
  """

  import Ecto.Query
  import Tower.QueryUtils

  alias Tower.Api.Category
  alias Tower.Catalog

  @doc "Swaps the placeholder source for the composed query."
  @spec modify(Ash.Query.t(), Ecto.Query.t()) :: {:ok, Ecto.Query.t()}
  def modify(ash_query, data_layer_query) do
    composed = ash_query |> scope() |> query()

    substitute(ash_query, data_layer_query, composed)
  end

  @doc "Every category the catalog has something in, in name order, as a query."
  @spec query(Ash.Scope.t()) :: Ecto.Query.t()
  def query(scope) do
    opts = Ash.Scope.to_opts(scope)
    details = ecto(Catalog.query_to_list_product_details(%{}, opts), opts)

    from detail in subquery(details),
      where: not is_nil(detail.category),
      distinct: true,
      order_by: detail.category,
      select: %Category{name: detail.category}
  end
end
