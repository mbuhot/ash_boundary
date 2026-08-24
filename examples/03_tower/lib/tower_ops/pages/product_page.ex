defmodule TowerOps.Pages.ProductPage do
  @moduledoc "One catalog entry, and the things staff do to it."

  use TowerOps.Page, section: :catalog

  alias Tower.Catalog
  alias Tower.Pricing
  alias TowerOps.Format
  alias TowerOps.Input
  alias TowerOps.Pages
  alias TowerOps.Problem
  alias TowerOps.Record

  route "/ops/catalog/:id"
  param :id, :string
  layout TowerOps.Layout

  @doc "Loads the entry and what it is selling at."
  @impl Hologram.Page
  def init(params, component, server) do
    actor = get_stash(server, :actor)

    {put_state(
       component,
       Map.merge(Map.merge(entry(actor, params.id), Chrome.state(actor, "Catalog")), %{
         id: params.id,
         confirming?: false,
         receiving: nil,
         problem: nil,
         notice: nil
       })
     ), server}
  end

  @doc "Renders the entry, or says it is gone."
  @impl Hologram.Page
  def template do
    ~HOLO"""
    <p class="breadcrumb"><Link to={Pages.CatalogPage}>Catalog</Link> / {@name}</p>

    {%if @found?}
      <h1>{@name}</h1>
      <p class="lede">{@summary}</p>

      <div class="record">
        <dl class="facts">
          <div><dt>SKU</dt><dd>{@sku}</dd></div>
          <div><dt>Brand</dt><dd>{@brand}</dd></div>
          <div><dt>Category</dt><dd>{Access.category(@category)}</dd></div>
          <div><dt>List price</dt><dd>{Money.dollars(@price_cents)}</dd></div>
          <div>
            <dt>Selling at</dt>
            <dd>
              {%if @listed? == false}
                Not on sale
              {%else}
              {%if @discounted?}
                {Money.dollars(@payable_cents)}
                {%if @needs_code?}<span class="hint">with code</span>{/if}
                <span class="tag">{@promotion_code}</span>
              {%else}
                {Money.dollars(@price_cents)}
              {/if}
              {/if}
            </dd>
          </div>
          <div>
            <dt>Stock on hand</dt>
            <dd class={stock_class(@low_stock?)}>{@stock_count}{%if @low_stock?} low{/if}</dd>
          </div>
          <div><dt>Warranty</dt><dd>{@warranty_months} months</dd></div>
        </dl>

        <div class="panels">
          <section class="panel">
            <h2>Price</h2>
            {%if @listed? == false}
              <p class="hint">Not being sold now. A price saved here applies when it is
                listed again.</p>
            {/if}
            <form $submit={command: :reprice, params: %{id: @id}}>
              <div class="field">
                <label>
                New price
                <input
                  class="money"
                  name="price"
                  type="number"
                  min="0.01"
                  step="0.01"
                  value={Money.plain(@price_cents)}
                  required
                />
                </label>
                <span class="hint">In dollars, including GST.</span>
              </div>
              <button type="submit" class="commit">Save price</button>
            </form>
          </section>

          <section class="panel">
            <h2>Stock</h2>
            <form $submit={action: :check_stock}>
              <div class="field">
                <label>
                Received
                <input name="quantity" type="number" min="1" placeholder="0" required />
                </label>
                <span class="hint">Added to the {@stock_count} already on the shelf.</span>
              </div>
              <button type="submit">Receive</button>
            </form>
            {%if @receiving}
              <div class="confirm">
                <p>
                  Receive {@receiving}? That leaves {@stock_count + @receiving} on the shelf.
                  Stock is only ever added here, so a wrong figure stays wrong until someone
                  corrects it in the database.
                </p>
                <div class="actions">
                  <button
                    class="commit"
                    $click={command: :restock, params: %{id: @id, quantity: @receiving}}
                  >Yes, receive {@receiving}</button>
                  <button $click={action: :cancel}>Cancel</button>
                </div>
              </div>
            {/if}
          </section>

          <section class="panel">
            <h2>{%if @listed?}Delist{%else}Delisted{/if}</h2>
            {%if @listed? == false}
              <p class="hint">Taken off the storefront on {@delisted}. Orders already placed
                for it are unaffected.</p>
              <button class="commit" $click={command: :relist, params: %{id: @id}}>
                List it again
              </button>
            {%else}
            <p class="hint">Takes the product off the storefront. It can be listed again.</p>
            <button $click={action: :confirm} disabled={@confirming?}>Delist this product</button>
            {%if @confirming?}
              <div class="confirm">
                <p>
                  Delist {@name}? It stops being sold and disappears from the storefront.
                  Orders already placed for it are not affected, and you can list it again.
                </p>
                <div class="actions">
                  <button class="destroy" $click={command: :delist, params: %{id: @id}}>Yes, delist it</button>
                  <button $click={action: :cancel}>Cancel</button>
                </div>
              </div>
            {/if}
            {/if}
          </section>
        </div>
      </div>

      <h2>
        What has been done to it
        {%if @history.total > 0}
          <span class="meta">
            {Format.count_label(@history.total, "1 entry", "#{@history.total} entries")}
            {%if @history.total > length(@history.entries)}
              , showing the {length(@history.entries)} most recent
            {/if}
          </span>
        {/if}
      </h2>
      {%if @history.entries == []}
        <p class="empty">Nothing since it was listed.</p>
      {%else}
        <div class="scroller"><table>
          <thead>
            <tr><th>When</th><th>Who</th><th>What</th><th>Detail</th></tr>
          </thead>
          <tbody>
            {%for entry <- @history.entries}
              <tr>
                <td>{entry.at}</td>
                <td>{entry.by}<span class="role">{entry.role}</span></td>
                <td>{entry.action}</td>
                <td>{entry.detail}</td>
              </tr>
            {/for}
          </tbody>
        </table></div>
      {/if}
    {%else}
      <h1>Not in the catalog</h1>
      <p>That entry has been delisted, or never existed.</p>
      <p><Link to={Pages.CatalogPage} class="button">Back to the catalog</Link></p>
    {/if}
    """
  end

  @doc "The class that colours a shelf the catalog has flagged."
  @spec stock_class(boolean()) :: String.t()
  def stock_class(true), do: "low"
  def stock_class(false), do: ""

  @doc "Repricing, receiving stock, and taking the product off the storefront."
  @impl Hologram.Page
  def command(name, params, server)

  def command(:reprice, params, server) do
    actor = get_stash(server, :actor)

    with {:ok, cents} <- Input.money(params.event["price"], "Price"),
         priced = %{price_cents: cents},
         {:ok, details} <- Catalog.get_product_details(params.id, %{}, actor: actor),
         false <- cents == details.price_cents,
         {:ok, _repriced} <-
           details
           |> Catalog.reprice_product(priced, actor: actor)
           |> Record.kept(actor,
             subject_id: details.product_id,
             kind: :product,
             subject: details.name,
             action: "Repriced",
             detail:
               "#{Money.dollars(details.price_cents)} to #{Money.dollars(priced.price_cents)}"
           ) do
      reload(server, actor, params.id, "Price saved.")
    else
      true ->
        reload(server, actor, params.id, "That is already the price.")

      {:error, sentence} when is_binary(sentence) ->
        put_action(server, :refused, problem: sentence)

      {:error, problem} ->
        put_action(server, :refused, problem: Problem.sentence(problem))
    end
  end

  def command(:restock, params, server) do
    actor = get_stash(server, :actor)
    arrived = %{quantity: params.quantity}

    with {:ok, details} <- Catalog.get_product_details(params.id, %{}, actor: actor),
         {:ok, _stocked} <-
           details
           |> Catalog.receive_stock(arrived, actor: actor)
           |> Record.kept(actor,
             subject_id: details.product_id,
             kind: :product,
             subject: details.name,
             action: "Received stock",
             detail: "#{arrived.quantity} in, #{details.stock_count + arrived.quantity} on hand"
           ) do
      reload(server, actor, params.id, "Stock received.")
    else
      {:error, problem} -> put_action(server, :refused, problem: Problem.sentence(problem))
    end
  end

  def command(:delist, params, server) do
    actor = get_stash(server, :actor)

    with {:ok, details} <- Catalog.get_product_details(params.id, %{}, actor: actor),
         {:ok, _delisted} <-
           details
           |> Catalog.delist_product(%{}, actor: actor)
           |> Record.kept(actor,
             subject_id: details.product_id,
             kind: :product,
             subject: details.name,
             action: "Delisted",
             detail: "Taken off the storefront"
           ) do
      reload(server, actor, params.id, "Taken off the storefront.")
    else
      {:error, problem} -> put_action(server, :refused, problem: Problem.sentence(problem))
    end
  end

  def command(:relist, params, server) do
    actor = get_stash(server, :actor)

    with {:ok, details} <- Catalog.get_product_details(params.id, %{}, actor: actor),
         {:ok, _listed} <-
           details
           |> Catalog.relist_product(%{}, actor: actor)
           |> Record.kept(actor,
             subject_id: details.product_id,
             kind: :product,
             subject: details.name,
             action: "Listed again",
             detail: "Back on the storefront"
           ) do
      reload(server, actor, params.id, "Back on the storefront.")
    else
      {:error, problem} -> put_action(server, :refused, problem: Problem.sentence(problem))
    end
  end

  @doc "Redrawing after a change, asking before delisting, and reporting a refusal."
  @impl Hologram.Page
  def action(name, params, component)

  def action(:reloaded, params, component) do
    put_state(
      component,
      Map.merge(Map.delete(params, :event), %{confirming?: false, receiving: nil, problem: nil})
    )
  end

  def action(:check_stock, params, component) do
    case Input.whole(params.event["quantity"], "Received") do
      {:ok, quantity} -> put_state(component, receiving: quantity, problem: nil)
      {:error, sentence} -> put_state(component, problem: sentence)
    end
  end

  def action(:confirm, _params, component) do
    put_state(component, confirming?: true, problem: nil)
  end

  def action(:cancel, _params, component) do
    put_state(component, confirming?: false, receiving: nil, problem: nil)
  end

  def action(:refused, params, component) do
    put_state(component, problem: params.problem)
  end

  defp reload(server, actor, id, notice) do
    put_action(server, :reloaded, Map.put(entry(actor, id), :notice, notice))
  end

  defp history(actor, id), do: Record.history(actor, id)

  @blank %{
    found?: false,
    name: "Not found",
    summary: "",
    sku: "",
    brand: "",
    category: nil,
    price_cents: 0,
    stock_count: 0,
    low_stock?: false,
    warranty_months: 0,
    listed?: true,
    delisted: "-",
    history: %{entries: [], total: 0},
    discounted?: false,
    payable_cents: nil,
    promotion_code: nil,
    needs_code?: false
  }

  defp entry(actor, id) do
    case Catalog.get_product_details(id, %{}, actor: actor, query: [load: [:low_stock?]]) do
      {:ok, details} when not is_nil(details) ->
        Map.put(described(details, actor), :history, history(actor, details.product_id))

      _none ->
        @blank
    end
  end

  defp described(details, actor) do
    details
    |> Map.take([
      :name,
      :summary,
      :sku,
      :brand,
      :category,
      :price_cents,
      :stock_count,
      :low_stock?,
      :warranty_months,
      :delisted_at
    ])
    |> Map.merge(%{
      found?: true,
      listed?: is_nil(details.delisted_at),
      delisted: TowerOps.Format.date(details.delisted_at)
    })
    |> Map.merge(selling(details.product_id, actor))
  end

  defp selling(product_id, actor) do
    opts = [actor: actor, not_found_error?: false, query: [load: [:discounted?]]]

    case Pricing.best_price_for(product_id, %{}, opts) do
      {:ok, quoted} when not is_nil(quoted) ->
        quoted
        |> Map.take([:discounted?, :payable_cents, :promotion_code])
        |> Map.put(:needs_code?, quoted.requires_code?)

      _none ->
        %{discounted?: false, payable_cents: nil, promotion_code: nil, needs_code?: false}
    end
  end
end
