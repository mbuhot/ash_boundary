defmodule Tower.Pricing.Reads.PromotionPreviews do
  @moduledoc """
  Supplies the row for `Tower.Pricing.PromotionPreview`.

  `query/3` is public for callers that want the query rather than the row.
  """

  import Ecto.Query
  import Tower.QueryUtils

  alias Tower.Catalog
  alias Tower.Pricing.PromotionPreview

  @doc "Swaps the placeholder source for the composed query."
  @spec modify(Ash.Query.t(), Ecto.Query.t()) :: {:ok, Ecto.Query.t()}
  def modify(ash_query, data_layer_query) do
    category = Ash.Query.get_argument(ash_query, :category)
    percent_off = Ash.Query.get_argument(ash_query, :percent_off)
    days = Ash.Query.get_argument(ash_query, :days)
    composed = ash_query |> scope() |> query(category, percent_off, days)

    substitute(ash_query, data_layer_query, composed)
  end

  @doc "One row saying what a promotion of that depth would do to that category."
  @spec query(Ash.Scope.t(), String.t(), integer(), integer()) :: Ecto.Query.t()
  def query(scope, category, percent_off, days) do
    opts = Ash.Scope.to_opts(scope)
    listed = ecto(Catalog.query_to_list_listed_product_details(%{}, opts), opts)
    ends_at = DateTime.add(DateTime.utc_now(), days, :day)

    from detail in subquery(listed),
      where: detail.category == type(^category, :string),
      select: %PromotionPreview{
        category: type(^category, :string),
        affected: count(detail.product_id),
        ends_at: type(^ends_at, :utc_datetime_usec),
        lowest_cents:
          type(
            min(
              fragment(
                "? - ((? * ?) / 100)",
                detail.price_cents,
                detail.price_cents,
                type(^percent_off, :integer)
              )
            ),
            :integer
          )
      }
  end
end
