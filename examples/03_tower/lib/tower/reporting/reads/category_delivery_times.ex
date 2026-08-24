defmodule Tower.Reporting.Reads.CategoryDeliveryTimes do
  @moduledoc """
  Supplies the rows for `Tower.Reporting.CategoryDeliveryTime`.

  `query/2` is public for callers that want the query rather than the rows.
  """

  import Ecto.Query
  import Tower.QueryUtils

  alias Tower.Catalog
  alias Tower.Core
  alias Tower.Reporting.CategoryDeliveryTime
  alias Tower.Reporting.Reads.ProductSales
  alias Tower.Shipping

  @doc """
  Swaps the placeholder source for the composed query.

  Everything else about the read - filter, sort, limit, offset, pagination - is left to
  Ash, which has already applied it to `data_layer_query`.
  """
  @spec modify(Ash.Query.t(), Ecto.Query.t()) :: {:ok, Ecto.Query.t()}
  def modify(ash_query, data_layer_query) do
    days = Ash.Query.get_argument(ash_query, :since_days)
    composed = ash_query |> scope() |> query(days)

    substitute(ash_query, data_layer_query, composed)
  end

  @doc """
  The same rows `read/4` returns, as a query rather than results.

  `scope` is anything implementing `Ash.Scope.ToOpts`, including the context a manual
  read is given. The query is already narrowed to what that actor may see.
  """
  @spec query(Ash.Scope.t(), pos_integer() | nil) :: Ecto.Query.t()
  def query(scope, since_days \\ nil) do
    opts = Ash.Scope.to_opts(scope)

    shipments = ecto(Shipping.query_to_list_delivered_shipments(%{}, opts), opts)
    orders = ecto(Core.query_to_list_orders(%{}, opts), opts)
    product_details = ecto(Catalog.query_to_list_product_details(%{}, opts), opts)

    delivered =
      from shipment in subquery(shipments),
        join: order in subquery(orders),
        as: :order,
        on: order.id == shipment.order_id,
        join: line in subquery(order_products(opts)),
        on: line.order_id == order.id,
        join: details in subquery(product_details),
        on: details.product_id == line.product_id,
        group_by: details.category,
        order_by: [desc: selected_as(:average_working_days)],
        select: %CategoryDeliveryTime{
          category: details.category,
          deliveries: count(shipment.order_id, :distinct),
          average_working_days:
            selected_as(
              type(
                avg(working_days_between(shipment.delivered_at, order.inserted_at)),
                :float
              ),
              :average_working_days
            )
        }

    ProductSales.within(delivered, since_days)
  end

  defp order_products(opts) do
    order_lines = ecto(Core.query_to_list_order_lines(%{}, opts), opts)

    from line in subquery(order_lines),
      distinct: true,
      select: %{order_id: line.order_id, product_id: line.product_id}
  end
end
