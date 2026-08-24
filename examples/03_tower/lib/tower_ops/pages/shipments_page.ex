defmodule TowerOps.Pages.ShipmentsPage do
  @moduledoc "Where every order has got to."

  use TowerOps.Page, section: :shipments

  alias Tower.Api
  alias TowerOps.Format
  alias TowerOps.Input
  alias TowerOps.Pages

  route "/ops/shipments"
  layout TowerOps.Layout

  @doc "Loads every shipment."
  @impl Hologram.Page
  def init(_params, component, server) do
    actor = get_stash(server, :actor)

    {put_state(
       component,
       Map.merge(
         Map.put(Chrome.state(actor, "Shipments"), :search, ""),
         board(actor, "")
       )
     ), server}
  end

  @doc "Renders what is waiting and what has gone."
  @impl Hologram.Page
  def template do
    ~HOLO"""
    <h1>Shipments</h1>

    <form class="toolbar" $submit={command: :find}>
      <div class="field">
        <label>
          Search
          <input name="search" type="search" value={@search} placeholder="Order, carrier or tracking" />
        </label>
      </div>
      <button type="submit">Search</button>
    </form>

    <h2>Packing <span class="meta">{Format.count_label(length(@unsent), "1 order", "#{length(@unsent)} orders")}</span></h2>
    {%if @unsent == []}
      <p class="empty">Every paid order has a label.</p>
    {%else}
      <div class="scroller"><table>
        <thead>
          <tr><th>Order</th><th>Customer</th><th>Contents</th><th class="price">Goods</th></tr>
        </thead>
        <tbody>
          {%for order <- @unsent}
            <tr>
              <td class="reference">
                <Link to={Pages.OrderPage, id: order.id}>{order.reference}</Link>
              </td>
              <td>{order.customer}</td>
              <td>{Format.count_label(order.line_count, "1 line", "#{order.line_count} lines")}</td>
              <td class="price">{Money.dollars(order.total_cents)}</td>
            </tr>
          {/for}
        </tbody>
      </table></div>
    {/if}

    <h2>
      Labelled, waiting for the carrier
      <span class="meta">{Format.count_label(length(@labelled), "1 order", "#{length(@labelled)} orders")}</span>
    </h2>
    {%if @labelled == []}
      <p class="empty">Nothing is waiting for a pickup.</p>
    {%else}
      <div class="scroller"><table>
        <thead>
          <tr><th>Order</th><th>Customer</th><th>Carrier</th><th>Tracking</th></tr>
        </thead>
        <tbody>
          {%for shipment <- @labelled}
            <tr>
              <td class="reference">
                <Link to={Pages.OrderPage, id: shipment.order_id}>{shipment.reference}</Link>
              </td>
              <td>{shipment.customer}</td>
              <td>{shipment.carrier}</td>
              <td>{shipment.tracking_number}</td>
            </tr>
          {/for}
        </tbody>
      </table></div>
    {/if}

    <h2>Sent <span class="meta">{Format.count_label(@total, "1 order", "#{@total} orders")}</span></h2>
    {%if @shipments == []}
      <p class="empty">Nothing has been sent yet.</p>
    {%else}
      <div class="scroller"><table>
        <thead>
          <tr>
            <th>Order</th><th>Customer</th><th>Carrier</th><th>Tracking</th>
            <th>Delivered</th><th>Status</th>
          </tr>
        </thead>
        <tbody>
          {%for shipment <- @shipments}
            <tr>
              <td class="reference">
                <Link to={Pages.OrderPage, id: shipment.order_id}>{shipment.reference}</Link>
              </td>
              <td>{shipment.customer}</td>
              <td>{shipment.carrier}</td>
              <td>{shipment.tracking_number}</td>
              <td>{shipment.delivered}</td>
              <td>{label(shipment.status)}</td>
            </tr>
          {/for}
        </tbody>
      </table></div>

      {%if @pages > 1}
        <nav class="pages" aria-label="Pages of sent shipments">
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

  @carriers ["Meridian courier", "Parcel co", "Southbound freight"]

  @doc "The shape every tracking number on file takes."
  @spec tracking_pattern() :: String.t()
  def tracking_pattern, do: "[A-Z]{3}[0-9]{7}"

  @doc "Every carrier the store hands parcels to."
  @spec carriers() :: [String.t()]
  def carriers, do: @carriers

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
    sent =
      Api.list_orders_in_shipment_state!([:shipped, :delivered], %{search: search},
        actor: actor,
        page: [limit: @per_page, offset: (page - 1) * @per_page, count: true]
      )

    %{
      search: search,
      page: page,
      pages: Format.pages(sent.count, @per_page),
      total: sent.count,
      shipments: Enum.map(sent.results, &shown/1),
      labelled:
        [:pending]
        |> Api.list_orders_in_shipment_state!(%{search: search}, actor: actor)
        |> Enum.map(&shown/1),
      unsent:
        %{search: search}
        |> Api.list_unsent_orders!(actor: actor)
        |> Enum.map(&shown/1)
    }
  end

  defp shown(order) do
    order
    |> Map.take([:id, :reference, :line_count, :total_cents, :carrier, :tracking_number])
    |> Map.merge(%{
      order_id: order.id,
      customer: order.customer_name || "-",
      status: order.shipment_status,
      delivered: Format.date(order.delivered_at)
    })
  end

  @doc "What a shipment status is called on screen."
  @spec label(atom()) :: String.t()
  def label(nil), do: "-"
  def label(:delivered), do: "Delivered"
  def label(:shipped), do: "On its way"
  def label(:pending), do: "Label made"
end
