defmodule Tower.Api.Reads.Orders do
  @moduledoc """
  Supplies the rows for `Tower.Api.Order`.

  `query/1` is public for callers that want the query rather than the rows.
  """

  import Ecto.Query
  import Tower.QueryUtils

  alias Tower.Api.Order
  alias Tower.Accounts
  alias Tower.Core
  alias Tower.Payments
  alias Tower.Shipping
  alias Tower.Shipping.Rates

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
  The same rows `Tower.Api.Order` returns, as a query.

  `scope` is anything implementing `Ash.Scope.ToOpts`. The query is already narrowed to
  what that actor may see.
  """
  @spec query(Ash.Scope.t()) :: Ecto.Query.t()
  def query(scope) do
    opts = Ash.Scope.to_opts(scope)

    orders =
      %{}
      |> Core.query_to_list_orders(opts)
      |> Ash.Query.load([
        :reference,
        :gst_cents,
        :line_count,
        :item_count,
        :total_cents,
        :list_total_cents
      ])
      |> ecto(opts)

    {soonest, latest} = Rates.window()

    from order in subquery(orders),
      left_join:
        balance in subquery(ecto(Payments.query_to_list_order_balances(%{}, opts), opts)),
      on: balance.order_id == order.id,
      left_join: shipment in subquery(one_shipment_per_order(opts)),
      on: shipment.order_id == order.id,
      left_join: request in subquery(latest_refund_request(opts)),
      on: request.order_id == order.id,
      left_join:
        delivery in subquery(ecto(Accounts.query_to_list_delivery_addresses(%{}, opts), opts)),
      on: delivery.order_id == order.id,
      select: %Order{
        list_total_cents: order.list_total_cents,
        payable_cents: order.total_cents,
        saving_cents: order.list_total_cents - order.total_cents,
        gst_cents: order.gst_cents,
        id: order.id,
        reference: order.reference,
        placed_at: order.inserted_at,
        arrives_from: working_days_after(order.inserted_at, soonest),
        arrives_to: working_days_after(order.inserted_at, latest),
        customer_id: order.customer_id,
        customer_name: delivery.name,
        shipping_address: delivery.shipping_address,
        customer_phone: delivery.phone,
        line_count: order.line_count,
        item_count: order.item_count,
        delivery_cents: order.delivery_cents,
        total_cents: order.total_cents + order.delivery_cents,
        charged_cents: coalesce(balance.charged_cents, 0),
        refunded_cents: coalesce(balance.refunded_cents, 0),
        outstanding_cents: coalesce(balance.outstanding_cents, 0),
        shipment_status: shipment.status,
        carrier: shipment.carrier,
        tracking_number: shipment.tracking_number,
        delivered_at: shipment.delivered_at,
        refund_status: request.status,
        refund_resolution: request.resolution,
        refund_reason: request.reason,
        refund_requested_at: request.requested_at
      }
  end

  defp latest_refund_request(opts) do
    requests = ecto(Payments.query_to_list_refund_requests(%{}, opts), opts)

    from request in subquery(requests),
      distinct: request.order_id,
      order_by: [asc: request.order_id, desc: request.requested_at],
      select: %{
        order_id: request.order_id,
        status: request.status,
        resolution: request.resolution,
        reason: request.reason,
        requested_at: request.requested_at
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
end
