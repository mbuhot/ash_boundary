defmodule Tower.Reporting.Reads.OrderLineExports do
  @moduledoc """
  Supplies the rows for `Tower.Reporting.OrderLineExport`.

  `query/1` is public for callers that want the query rather than the rows.
  """

  import Ecto.Query
  import Tower.QueryUtils

  alias Tower.Accounts
  alias Tower.Catalog
  alias Tower.Core
  alias Tower.Loyalty
  alias Tower.Payments
  alias Tower.Reporting.OrderLineExport
  alias Tower.Reporting.Reads.ProductSales
  alias Tower.Reviews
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

    order_lines = ecto(Core.query_to_list_order_lines(%{}, opts), opts)

    orders =
      %{}
      |> Core.query_to_list_orders(opts)
      |> Ash.Query.load([:reference])
      |> ecto(opts)

    profiles = ecto(Accounts.query_to_list_profiles(%{}, opts), opts)
    product_details = ecto(Catalog.query_to_list_product_details(%{}, opts), opts)

    standings =
      Loyalty.query_to_list_standings(%{}, opts)
      |> Ash.Query.load([:vip?, :lifetime_spend_cents])
      |> ecto(opts)

    lines =
      from line in subquery(order_lines),
        join: order in subquery(orders),
        as: :order,
        on: order.id == line.order_id,
        left_join: profile in subquery(profiles),
        on: profile.customer_id == order.customer_id,
        left_join: standing in subquery(standings),
        on: standing.customer_id == order.customer_id,
        left_join: details in subquery(product_details),
        on: details.product_id == line.product_id,
        left_join:
          charge in subquery(money_by_order(Payments.query_to_list_charges(%{}, opts), opts)),
        on: charge.order_id == order.id,
        left_join:
          refund in subquery(money_by_order(Payments.query_to_list_refunds(%{}, opts), opts)),
        on: refund.order_id == order.id,
        left_join: shipment in subquery(one_shipment_per_order(opts)),
        on: shipment.order_id == order.id,
        left_join: review in subquery(one_review_per_customer_product(opts)),
        on: review.customer_id == order.customer_id and review.product_id == line.product_id,
        order_by: [asc: order.inserted_at, asc: line.id],
        select: %OrderLineExport{
          order_line_id: line.id,
          order_id: order.id,
          reference: order.reference,
          ordered_at: order.inserted_at,
          customer_id: order.customer_id,
          customer_name: profile.name,
          customer_email: profile.email,
          vip?: standing.vip?,
          lifetime_spend_cents: standing.lifetime_spend_cents,
          product_id: line.product_id,
          product_name: details.name,
          product_category: details.category,
          catalog_price_cents: details.price_cents,
          quantity: line.quantity,
          unit_price_cents: line.unit_price_cents,
          line_total_cents: line.line_total_cents,
          charged_cents: charge.total_cents,
          refunded_cents: refund.total_cents,
          shipment_status: shipment.status,
          carrier: shipment.carrier,
          tracking_number: shipment.tracking_number,
          delivered_at: shipment.delivered_at,
          delivery_seconds:
            type(epoch_seconds_between(shipment.delivered_at, order.inserted_at), :integer),
          review_rating: review.rating
        }

    ProductSales.within(lines, since_days)
  end

  defp money_by_order(ash_query, opts) do
    from row in subquery(ecto(ash_query, opts)),
      group_by: row.order_id,
      select: %{
        order_id: row.order_id,
        total_cents: type(sum(row.amount_cents), :integer)
      }
  end

  defp one_shipment_per_order(opts) do
    shipments = ecto(Shipping.query_to_list_shipments(%{}, opts), opts)

    from shipment in subquery(shipments),
      distinct: shipment.order_id,
      order_by: [asc: shipment.order_id, desc_nulls_last: shipment.delivered_at],
      select: %{
        order_id: shipment.order_id,
        status: shipment.status,
        carrier: shipment.carrier,
        tracking_number: shipment.tracking_number,
        delivered_at: shipment.delivered_at
      }
  end

  defp one_review_per_customer_product(opts) do
    reviews = ecto(Reviews.query_to_list_reviews(%{}, opts), opts)

    from review in subquery(reviews),
      distinct: [review.customer_id, review.product_id],
      order_by: [asc: review.customer_id, asc: review.product_id, desc: review.rating],
      select: %{
        customer_id: review.customer_id,
        product_id: review.product_id,
        rating: review.rating
      }
  end
end
