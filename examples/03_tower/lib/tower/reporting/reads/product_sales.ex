defmodule Tower.Reporting.Reads.ProductSales do
  @moduledoc """
  Supplies the rows for `Tower.Reporting.ProductSale`.

  `query/2` is public for callers that want the query rather than the rows.
  """

  import Ecto.Query
  import Tower.QueryUtils

  alias Tower.Catalog
  alias Tower.Core
  alias Tower.Payments
  alias Tower.Reporting.ProductSale

  @doc "Swaps the placeholder source for the composed query."
  @spec modify(Ash.Query.t(), Ecto.Query.t()) :: {:ok, Ecto.Query.t()}
  def modify(ash_query, data_layer_query) do
    days = Ash.Query.get_argument(ash_query, :since_days)
    composed = ash_query |> scope() |> query(days)

    substitute(ash_query, data_layer_query, composed)
  end

  @doc """
  What each product has sold, as a query.

  Units and revenue are summed from the order lines themselves, at the prices those
  lines were bought at. A `since_days` of nil covers every order there has ever been.
  """
  @spec query(Ash.Scope.t(), pos_integer() | nil) :: Ecto.Query.t()
  def query(scope, since_days \\ nil) do
    opts = Ash.Scope.to_opts(scope)
    details = ecto(Catalog.query_to_list_product_details(%{}, opts), opts)

    from detail in subquery(details),
      left_join: line in subquery(paid_lines(opts, since_days)),
      on: line.product_id == detail.product_id,
      group_by: [detail.name, detail.category],
      order_by: [desc: selected_as(:revenue_cents)],
      select: %ProductSale{
        name: detail.name,
        category: detail.category,
        units: type(coalesce(sum(line.quantity), 0), :integer),
        orders: count(line.order_id, :distinct),
        revenue_cents:
          selected_as(type(coalesce(sum(line.line_total_cents), 0), :integer), :revenue_cents)
      }
  end

  @doc "Every line on an order somebody paid for, optionally only the recent ones."
  @spec paid_lines(keyword(), pos_integer() | nil) :: Ecto.Query.t()
  def paid_lines(opts, since_days) do
    lines = ecto(Core.query_to_list_order_lines(%{}, opts), opts)

    paid =
      from line in subquery(lines),
        join: order in subquery(paid_orders(opts)),
        as: :order,
        on: order.id == line.order_id,
        select: %{
          product_id: line.product_id,
          order_id: line.order_id,
          quantity: line.quantity,
          line_total_cents: line.line_total_cents
        }

    within(paid, since_days)
  end

  @doc "The orders somebody has paid for, with the date the period is measured against."
  @spec paid_orders(keyword()) :: Ecto.Query.t()
  def paid_orders(opts) do
    orders = ecto(Core.query_to_list_orders(%{}, opts), opts)
    charges = ecto(Payments.query_to_list_charges(%{}, opts), opts)

    from order in subquery(orders),
      join: charge in subquery(charges),
      on: charge.order_id == order.id,
      distinct: true,
      select: %{id: order.id, inserted_at: order.inserted_at}
  end

  @doc "Narrows a query with an `:order` binding to the last `days` days."
  @spec within(Ecto.Query.t(), pos_integer() | nil) :: Ecto.Query.t()
  def within(query, nil), do: query

  def within(query, days) do
    from [order: order] in query, where: order.inserted_at >= ago(^days, "day")
  end
end
