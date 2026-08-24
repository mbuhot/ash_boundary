defmodule Tower.Api.Reads.Promotions do
  @moduledoc """
  Supplies the rows for `Tower.Api.Promotion`.

  `query/1` is public for callers that want the query rather than the rows.
  """

  import Ecto.Query
  import Tower.QueryUtils

  alias Tower.Api.Promotion
  alias Tower.Promotions

  @doc "Swaps the placeholder source for the composed query."
  @spec modify(Ash.Query.t(), Ecto.Query.t()) :: {:ok, Ecto.Query.t()}
  def modify(ash_query, data_layer_query) do
    composed = ash_query |> scope() |> query()

    substitute(ash_query, data_layer_query, composed)
  end

  @doc "The promotions running now that need no code, in the order the domain gives them."
  @spec query(Ash.Scope.t()) :: Ecto.Query.t()
  def query(scope) do
    opts = Ash.Scope.to_opts(scope)
    promotions = ecto(Promotions.query_to_list_active_promotions(%{}, opts), opts)

    from promotion in subquery(promotions),
      select: %Promotion{
        code: promotion.code,
        category: promotion.category,
        percent_off: promotion.percent_off,
        ends_at: promotion.ends_at
      }
  end
end
