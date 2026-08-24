defmodule TowerOps.Pages.RefundsPage do
  @moduledoc "What customers have asked to be given back, and what has been charged."

  use TowerOps.Page, section: :refunds

  alias Tower.Api
  alias TowerOps.Format
  alias TowerOps.Input
  alias TowerOps.Pages

  route "/ops/refunds"
  layout TowerOps.Layout

  @doc "Loads the queue of requests and the money held against each order."
  @impl Hologram.Page
  def init(_params, component, server) do
    actor = get_stash(server, :actor)

    {put_state(
       component,
       Map.merge(
         Map.put(Chrome.state(actor, "Refunds"), :search, ""),
         board(actor, "")
       )
     ), server}
  end

  @doc "Renders the queue and the balances."
  @impl Hologram.Page
  def template do
    ~HOLO"""
    <h1>Refunds</h1>

    <form class="toolbar" $submit={command: :find}>
      <div class="field">
        <label>
          Search
          <input name="search" type="search" value={@search} placeholder="Order or customer" />
        </label>
      </div>
      <button type="submit">Search</button>
    </form>

    <h2>
      Waiting to be settled
      {%if @waiting > 0}
        <span class="meta">
          {Format.count_label(@waiting, "1 request", "#{@waiting} requests")}
          {%if @waiting > length(@requests)}
            , showing the {length(@requests)} asked for first
          {/if}
        </span>
      {/if}
    </h2>
    {%if @requests == []}
      <p class="empty">Nothing is waiting.</p>
    {%else}
      <div class="scroller"><table>
        <thead>
          <tr>
            <th>Order</th><th>Customer</th><th>Asked</th><th>Reason</th>
            <th class="price">Refundable</th>
          </tr>
        </thead>
        <tbody>
          {%for request <- @requests}
            <tr>
              <td class="reference">
                <Link to={Pages.OrderPage, id: request.order_id}>{request.reference}</Link>
              </td>
              <td>{request.customer}</td>
              <td>{request.asked}</td>
              <td>{request.reason}</td>
              <td class="price">{Money.dollars(request.outstanding_cents)}</td>
            </tr>
          {/for}
        </tbody>
      </table></div>
    {/if}

    <h2>Charges <span class="meta">{Format.count_label(@total, "1 order", "#{@total} orders")}</span></h2>
    {%if @balances == []}
      <p class="empty">Nobody has paid for anything yet.</p>
    {%else}
      <div class="scroller"><table>
        <thead>
          <tr>
            <th>Order</th><th>Customer</th><th>Placed</th><th class="price">Delivery</th>
            <th class="price">Charged</th><th class="price">Refunded</th><th>State</th>
          </tr>
        </thead>
        <tbody>
          {%for balance <- @balances}
            <tr>
              <td class="reference">
                <Link to={Pages.OrderPage, id: balance.order_id}>{balance.reference}</Link>
              </td>
              <td>{balance.customer}</td>
              <td>{balance.placed}</td>
              <td class="price">{Money.dollars(balance.delivery_cents)}</td>
              <td class="price">{Money.dollars(balance.charged_cents)}</td>
              <td class="price">{Money.dollars(balance.refunded_cents)}</td>
              <td>
                {%if balance.pending?}
                  Request waiting
                {%else}
                  {state(balance.charged_cents, balance.refunded_cents)}
                {/if}
              </td>
            </tr>
          {/for}
        </tbody>
      </table></div>

      {%if @pages > 1}
        <nav class="pages" aria-label="Pages of charges">
          <button
            disabled={@page == 1}
            $click={command: :turn, params: %{page: @page - 1, search: @search}}
          >Previous</button>
          <span class="meta">Page {@page} of {@pages}</span>
          <button
            disabled={@page == @pages}
            $click={command: :turn, params: %{page: @page + 1, search: @search}}
          >Next</button>
        </nav>
      {/if}
    {/if}
    """
  end

  @doc "Narrowing both tables to what was typed."
  @impl Hologram.Page
  def command(name, params, server)

  def command(:find, params, server) do
    put_action(
      server,
      :found,
      board(get_stash(server, :actor), Input.text(params.event["search"]))
    )
  end

  def command(:turn, params, server) do
    put_action(server, :found, board(get_stash(server, :actor), params.search, params.page))
  end

  @doc "Redrawing the narrowed tables."
  @impl Hologram.Page
  def action(:found, params, component) do
    put_state(component, Map.delete(params, :event))
  end

  @per_page 15

  defp board(actor, search, page \\ 1) do
    asking =
      Api.list_orders_awaiting_refund!(%{search: search},
        actor: actor,
        page: [limit: @per_page, count: true]
      )

    charged =
      Api.list_charged_orders!(%{search: search},
        actor: actor,
        page: [limit: @per_page, offset: (page - 1) * @per_page, count: true]
      )

    %{
      search: search,
      page: page,
      pages: Format.pages(charged.count, @per_page),
      total: charged.count,
      requests: Enum.map(asking.results, &request/1),
      waiting: asking.count,
      balances: Enum.map(charged.results, &balance/1)
    }
  end

  defp request(order) do
    %{
      order_id: order.id,
      reference: order.reference,
      customer: order.customer_name || "-",
      reason: order.refund_reason,
      asked: Format.date(order.refund_requested_at),
      outstanding_cents: order.outstanding_cents
    }
  end

  defp balance(order) do
    order
    |> Map.take([:charged_cents, :refunded_cents, :outstanding_cents, :delivery_cents])
    |> Map.merge(%{
      order_id: order.id,
      reference: order.reference,
      customer: order.customer_name || "-",
      placed: Format.date(order.placed_at),
      pending?: order.refund_status == :pending
    })
  end

  @doc "What has happened to the money on an order."
  @spec state(integer(), integer()) :: String.t()
  def state(0, 0), do: "Not charged"
  def state(charged, refunded) when refunded >= charged, do: "Fully refunded"
  def state(_charged, refunded) when refunded > 0, do: "Partly refunded"
  def state(_charged, _refunded), do: "Charged"
end
