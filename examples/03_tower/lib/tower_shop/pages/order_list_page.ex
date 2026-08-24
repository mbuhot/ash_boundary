defmodule TowerShop.Pages.OrderListPage do
  @moduledoc "What the visitor has bought."

  use TowerShop.Page

  alias Tower.Api
  alias TowerShop.Chrome
  alias TowerShop.Format
  alias TowerShop.Pages

  route "/orders"
  layout TowerShop.Layout

  @doc "Loads this customer's orders, which the API narrows to them."
  @impl Hologram.Page
  def init(_params, component, server) do
    {put_state(
       component,
       Map.merge(Chrome.state(server, "Orders"), %{orders: orders(get_stash(server, :actor))})
     ), server}
  end

  @doc "Renders the order history."
  @impl Hologram.Page
  def template do
    ~HOLO"""
    <h1>Your orders</h1>
    {%if @orders == []}
      <div class="empty">
        <p>You have not ordered anything yet.</p>
        <Link to={Pages.ProductListPage} class="button primary">See all products</Link>
      </div>
    {%else}
      <ul class="lines">
        {%for order <- @orders}
          <li class="order-row">
            <div>
              <Link to={Pages.OrderPage, id: order.id} class="reference">{order.reference}</Link>
              <div class="meta">
                {Format.date(order.placed_at)} · {Format.count(order.item_count, "item")}
              </div>
            </div>
            <span class="price">{Money.dollars(order.total_cents)}</span>
            <span class="states">
              <span class={"state " <> order.status_class}>{order.status}</span>
              {%if order.partly_refunded?}<span class="state">Partly refunded</span>{/if}
            </span>
          </li>
        {/for}
      </ul>
    {/if}
    """
  end

  defp orders(%{customer_id: nil}), do: []

  defp orders(actor) do
    %{}
    |> Api.list_orders!(actor: actor, query: [load: [:progress, :partly_refunded?]])
    |> Enum.map(fn order ->
      order
      |> Map.take([:id, :reference, :placed_at, :item_count, :total_cents])
      |> Map.merge(status(order.progress))
      |> Map.put(:partly_refunded?, order.partly_refunded?)
    end)
  end

  defp status(:refunded), do: %{status: "Refunded", status_class: ""}
  defp status(:delivered), do: %{status: "Delivered", status_class: ""}
  defp status(:shipped), do: %{status: "On its way", status_class: "now"}
  defp status(_packing), do: %{status: "Packing", status_class: "now"}
end
