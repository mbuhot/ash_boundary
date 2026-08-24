defmodule Tower.Api.Reads.Reviews do
  @moduledoc """
  Supplies the rows for `Tower.Api.Review`.

  `query/1` is public for callers that want the query rather than the rows.
  """

  import Ecto.Query
  import Tower.QueryUtils

  alias Tower.Api.Review
  alias Tower.Reviews

  @doc """
  Swaps the placeholder source for the composed query.

  Everything else about the read - filter, sort, limit, offset - is left to Ash, which
  has already applied it to `data_layer_query`.
  """
  @spec modify(Ash.Query.t(), Ecto.Query.t()) :: {:ok, Ecto.Query.t()}
  def modify(ash_query, data_layer_query) do
    composed = ash_query |> scope() |> query()

    substitute(ash_query, data_layer_query, composed)
  end

  @doc """
  The same rows `Tower.Api.Review` returns, as a query.

  `scope` is anything implementing `Ash.Scope.ToOpts`. The query is already narrowed to
  what that actor may see.
  """
  @spec query(Ash.Scope.t()) :: Ecto.Query.t()
  def query(scope) do
    opts = Ash.Scope.to_opts(scope)

    reviews = ecto(Reviews.query_to_list_reviews(%{}, opts), opts)

    from review in subquery(reviews),
      select: %Review{
        id: review.id,
        product_id: review.product_id,
        customer_id: review.customer_id,
        reviewer_name: review.reviewer_name,
        reviewed_at: review.reviewed_at,
        rating: review.rating,
        comment: review.comment
      }
  end
end
