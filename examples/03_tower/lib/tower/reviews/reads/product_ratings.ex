defmodule Tower.Reviews.Reads.ProductRatings do
  @moduledoc """
  Supplies the rows for `Tower.Reviews.ProductRating`.

  `query/1` is public for callers that want the query rather than the rows.
  """

  import Ecto.Query
  import Tower.QueryUtils

  alias Tower.Reviews
  alias Tower.Reviews.ProductRating

  @doc "Swaps the placeholder source for the composed query."
  @spec modify(Ash.Query.t(), Ecto.Query.t()) :: {:ok, Ecto.Query.t()}
  def modify(ash_query, data_layer_query) do
    composed = ash_query |> scope() |> query()

    substitute(ash_query, data_layer_query, composed)
  end

  @doc "How each product has been rated, one row per product, as a query."
  @spec query(Ash.Scope.t()) :: Ecto.Query.t()
  def query(scope) do
    opts = Ash.Scope.to_opts(scope)
    reviews = ecto(Reviews.query_to_list_reviews(%{}, opts), opts)

    from review in subquery(reviews),
      group_by: review.product_id,
      select: %ProductRating{
        product_id: review.product_id,
        review_count: count(review.id),
        average_rating: type(avg(review.rating), :float)
      }
  end
end
