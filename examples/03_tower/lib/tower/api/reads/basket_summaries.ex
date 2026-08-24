defmodule Tower.Api.Reads.BasketSummaries do
  @moduledoc """
  Supplies the rows for `Tower.Api.BasketSummary`.

  `query/4` is public for callers that want the query rather than the rows.
  """

  import Ecto.Query
  import Tower.QueryUtils
  import Tower.Shipping.Rates, only: [cost_of: 2]

  alias Tower.Api.BasketSummary
  alias Tower.Api.Reads.BasketItems
  alias Tower.Shipping.Rates

  @doc """
  Swaps the placeholder source for the composed query.

  Everything else about the read is left to Ash, which has already applied it to
  `data_layer_query`.
  """
  @spec modify(Ash.Query.t(), Ecto.Query.t()) :: {:ok, Ecto.Query.t()}
  def modify(ash_query, data_layer_query) do
    customer_id = Ash.Query.get_argument(ash_query, :customer_id)
    code = Ash.Query.get_argument(ash_query, :code)
    delivery = Ash.Query.get_argument(ash_query, :delivery)
    composed = ash_query |> scope() |> query(customer_id, code, delivery)

    substitute(ash_query, data_layer_query, composed)
  end

  @doc """
  What a customer's basket comes to, as a query.

  One row per customer, summing the same lines `Tower.Api.BasketItem` returns and adding
  what `Tower.Shipping` charges to send them, so a total can never disagree with the
  lines it is a total of.
  """
  @spec query(Ash.Scope.t(), Ecto.UUID.t(), String.t() | nil, String.t() | nil) ::
          Ecto.Query.t()
  def query(scope, customer_id, code \\ nil, delivery \\ nil) do
    lines = BasketItems.query(scope, customer_id, code)
    rates = Rates.all()
    express? = delivery == "express"

    from line in subquery(lines),
      group_by: line.customer_id,
      select: %BasketSummary{
        customer_id: line.customer_id,
        line_count: count(line.id),
        item_count: type(sum(line.quantity), :integer),
        list_total_cents: type(sum(line.quantity * line.list_price_cents), :integer),
        payable_cents: type(sum(line.line_total_cents), :integer),
        saving_cents:
          type(sum(line.quantity * line.list_price_cents - line.line_total_cents), :integer),
        delivery_cents: cost_of(sum(line.line_total_cents), express?),
        to_free_delivery_cents:
          fragment(
            "greatest(? - ?, 0)::bigint",
            ^rates.free_over_cents,
            type(sum(line.line_total_cents), :integer)
          ),
        total_cents:
          type(sum(line.line_total_cents), :integer) +
            cost_of(sum(line.line_total_cents), express?)
      }
  end
end
