defmodule Tower.Reporting.Reads.StandingRefundRates do
  @moduledoc """
  Supplies the rows for `Tower.Reporting.StandingRefundRate`.

  `query/1` is public for callers that want the query rather than the rows.
  """

  import Ecto.Query
  import Tower.QueryUtils

  alias Tower.Core
  alias Tower.Loyalty
  alias Tower.Payments
  alias Tower.Reporting.StandingRefundRate

  @doc """
  Swaps the placeholder source for the composed query.

  Everything else about the read - filter, sort, limit, offset, pagination - is left to
  Ash, which has already applied it to `data_layer_query`.
  """
  @spec modify(Ash.Query.t(), Ecto.Query.t()) :: {:ok, Ecto.Query.t()}
  def modify(ash_query, data_layer_query) do
    composed = ash_query |> scope() |> query()

    substitute(ash_query, data_layer_query, composed)
  end

  @doc """
  The same rows `read/4` returns, as a query rather than results.

  `scope` is anything implementing `Ash.Scope.ToOpts`, including the context a manual
  read is given. The query is already narrowed to what that actor may see.
  """
  @spec query(Ash.Scope.t()) :: Ecto.Query.t()
  def query(scope) do
    opts = Ash.Scope.to_opts(scope)

    customers = ecto(Core.query_to_list_customers(%{}, opts), opts)
    standings = ecto(Loyalty.query_to_list_standings(%{}, opts), opts)
    vip_standings = ecto(Loyalty.query_to_list_vip_standings(%{}, opts), opts)

    from customer in subquery(customers),
      join: enrolled in subquery(standings),
      on: enrolled.customer_id == customer.id,
      left_join: vip in subquery(vip_standings),
      on: vip.customer_id == customer.id,
      left_join: refunded in subquery(refunded_customers(opts)),
      on: refunded.customer_id == customer.id,
      group_by: matched?(vip.customer_id),
      order_by: [desc: selected_as(:vip?)],
      select: %StandingRefundRate{
        vip?: selected_as(matched?(vip.customer_id), :vip?),
        customers: count(customer.id),
        refunded_customers: count(refunded.customer_id)
      }
  end

  defp refunded_customers(opts) do
    refunds = ecto(Payments.query_to_list_refunds(%{}, opts), opts)
    orders = ecto(Core.query_to_list_orders(%{}, opts), opts)

    from refund in subquery(refunds),
      join: order in subquery(orders),
      on: order.id == refund.order_id,
      distinct: true,
      select: %{customer_id: order.customer_id}
  end
end
