defmodule Tower.Payments.Reads.OrderBalances do
  @moduledoc """
  Supplies the rows for `Tower.Payments.OrderBalance`.

  `query/1` is public for callers that want the query rather than the rows.
  """

  import Ecto.Query
  import Tower.QueryUtils

  alias Tower.Payments
  alias Tower.Payments.OrderBalance

  @doc "Swaps the placeholder source for the composed query."
  @spec modify(Ash.Query.t(), Ecto.Query.t()) :: {:ok, Ecto.Query.t()}
  def modify(ash_query, data_layer_query) do
    composed = ash_query |> scope() |> query()

    substitute(ash_query, data_layer_query, composed)
  end

  @doc """
  What has been charged and given back against each order, as a query.

  Both figures are summed in the same statement, so the outstanding amount is never the
  difference of two separately fetched numbers.
  """
  @spec query(Ash.Scope.t()) :: Ecto.Query.t()
  def query(scope) do
    opts = Ash.Scope.to_opts(scope)

    from charge in subquery(by_order(Payments.query_to_list_charges(%{}, opts), opts)),
      full_join: refund in subquery(by_order(Payments.query_to_list_refunds(%{}, opts), opts)),
      on: refund.order_id == charge.order_id,
      select: %OrderBalance{
        order_id: coalesce(charge.order_id, refund.order_id),
        charged_cents: coalesce(charge.total_cents, 0),
        refunded_cents: coalesce(refund.total_cents, 0),
        outstanding_cents: coalesce(charge.total_cents, 0) - coalesce(refund.total_cents, 0)
      }
  end

  defp by_order(ash_query, opts) do
    from row in subquery(ecto(ash_query, opts)),
      group_by: row.order_id,
      select: %{order_id: row.order_id, total_cents: type(sum(row.amount_cents), :integer)}
  end
end
