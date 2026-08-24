defmodule TowerOps.Pages.CatalogPage do
  @moduledoc "Everything the shop sells, one row each."

  use TowerOps.Page, section: :catalog

  alias Tower.Api
  alias TowerOps.Format
  alias TowerOps.Input
  alias TowerOps.Pages

  route "/ops/catalog"
  layout TowerOps.Layout

  @per_page 10

  @columns [
    {:name, "Product"},
    {:sku, "SKU"},
    {:category, "Category"},
    {:price_cents, "Price"},
    {:stock_count, "Stock"}
  ]

  @opening %{search: "", showing: "listed", sort: :name, direction: :asc, page: 1}

  @doc "Loads every catalog entry."
  @impl Hologram.Page
  def init(_params, component, server) do
    actor = get_stash(server, :actor)

    {put_state(
       component,
       Map.merge(
         Chrome.state(actor, "Catalog"),
         Map.merge(%{view: @opening}, listing(actor, @opening))
       )
     ), server}
  end

  @doc "Renders the entries."
  @impl Hologram.Page
  def template do
    ~HOLO"""
    <div class="heading">
      <h1>Catalog</h1>
      <Link to={Pages.NewProductPage} class="commit button">List a product</Link>
    </div>

    <form class="toolbar" $submit={command: :find, params: %{view: @view}}>
      <div class="field">
        <label>
          Search
          <input name="search" type="search" value={@view.search} placeholder="Name, brand or SKU" />
        </label>
      </div>
      <div class="field">
        <label>
          Showing
          <select name="showing" $change={command: :show, params: %{view: @view}}>
            <option value="listed" selected={@view.showing == "listed"}>On the storefront</option>
            <option value="delisted" selected={@view.showing == "delisted"}>Delisted</option>
            <option value="all" selected={@view.showing == "all"}>Everything</option>
          </select>
        </label>
      </div>
      <button type="submit">Search</button>
      <a class="go" href={export_link(@view)}>Export CSV</a>
    </form>

    <h2>
      Products
      <span class="meta">{Format.count_label(@total, "1 product", "#{@total} products")}</span>
    </h2>

    {%if @entries == []}
      <p class="empty">Nothing matches that.</p>
    {%else}
      <div class="scroller"><table>
        <thead>
          <tr>
            {%for {column, label} <- @columns}
              <th
                class={heading_class(column)}
                aria-sort={sorted_as(@view.sort == column, @view.direction)}
              >
                <button
                  class="sorter"
                  $click={command: :sort, params: %{column: column, view: @view}}
                >
                  {label}<span class="caret">{caret(@view.sort == column, @view.direction)}</span>
                </button>
              </th>
            {/for}
            <th class="price">Selling at</th>
            <th>State</th>
          </tr>
        </thead>
        <tbody>
          {%for entry <- @entries}
            <tr>
              <td><Link to={Pages.ProductPage, id: entry.id}>{entry.name}</Link></td>
              <td class="uuid">{entry.sku}</td>
              <td>{Access.category(entry.category)}</td>
              <td class="price">{Money.dollars(entry.price_cents)}</td>
              <td class={"price " <> stock_class(entry.low_stock?)}>
                {entry.stock_count}{%if entry.low_stock?} <span class="flag low">low</span>{/if}
              </td>
              <td class="price">
                {%if entry.discounted?}
                  {Money.dollars(entry.payable_cents)}
                  {%if entry.needs_code?}<span class="hint">with code</span>{/if}
                  <span class="tag">{entry.promotion_code}</span>
                {%else}
                  {%if entry.listed?}{Money.dollars(entry.price_cents)}{%else}Not on sale{/if}
                {/if}
              </td>
              <td>
                {%if entry.listed?}
                  <span class="flag on">Listed</span>
                {%else}
                  <span class="flag off">Delisted</span>
                {/if}
              </td>
            </tr>
          {/for}
        </tbody>
      </table></div>

      {%if @pages > 1}
        <nav class="pages" aria-label="Pages of the catalog">
          <button
            disabled={@view.page == 1}
            $click={command: :turn, params: %{page: @view.page - 1, view: @view}}
          >Previous</button>
          <span class="meta">Page {@view.page} of {@pages}</span>
          <button
            disabled={@view.page == @pages}
            $click={command: :turn, params: %{page: @view.page + 1, view: @view}}
          >Next</button>
        </nav>
      {/if}
    {/if}
    """
  end

  @doc "Where the export of what is on screen is served from."
  @spec export_link(map()) :: String.t()
  def export_link(view) do
    "/ops/catalog/export.csv?showing=#{view.showing}&search=#{URI.encode_www_form(view.search)}" <>
      "&sort=#{view.sort}&direction=#{view.direction}"
  end

  @doc "The columns a reader may sort the catalog by."
  @spec columns() :: [{atom(), String.t()}]
  def columns, do: @columns

  @doc "The mark beside the column a table is sorted by."
  @spec caret(boolean(), atom()) :: String.t()
  def caret(false, _direction), do: ""
  def caret(true, :asc), do: " ▲"
  def caret(true, :desc), do: " ▼"

  @doc "What a screen reader is told about a sorted column."
  @spec sorted_as(boolean(), atom()) :: String.t()
  def sorted_as(false, _direction), do: "none"
  def sorted_as(true, :asc), do: "ascending"
  def sorted_as(true, :desc), do: "descending"

  @doc "The class a column heading carries, so figures stay right aligned."
  @spec heading_class(atom()) :: String.t()
  def heading_class(column) when column in [:price_cents, :stock_count], do: "price"
  def heading_class(_column), do: ""

  @doc "The class that colours a shelf the catalog has flagged."
  @spec stock_class(boolean()) :: String.t()
  def stock_class(true), do: "low"
  def stock_class(false), do: ""

  @doc "Narrowing the catalog, ordering it, and turning its pages."
  @impl Hologram.Page
  def command(name, params, server)

  def command(:show, params, server) do
    shown(server, %{params.view | showing: params.event.value, page: 1})
  end

  def command(:find, params, server) do
    shown(server, %{
      params.view
      | search: Input.text(params.event["search"]),
        showing: params.event["showing"],
        page: 1
    })
  end

  def command(:sort, params, server) do
    shown(server, %{params.view | sort: params.column, direction: turned(params), page: 1})
  end

  def command(:turn, params, server) do
    shown(server, %{params.view | page: params.page})
  end

  @doc "Redrawing the catalog the view now asks for."
  @impl Hologram.Page
  def action(:found, params, component) do
    put_state(component, Map.delete(params, :event))
  end

  @doc "The catalog entries one view of it leaves, with what each sells at."
  @spec listing(Tower.Core.Actor.t(), map()) :: map()
  def listing(actor, view) do
    page =
      %{search: view.search, showing: String.to_existing_atom(view.showing)}
      |> Api.list_catalog_entries!(
        actor: actor,
        query: [sort: [{view.sort, view.direction}, {:product_id, :asc}]],
        page: [limit: @per_page, offset: (view.page - 1) * @per_page, count: true]
      )

    %{
      entries: Enum.map(page.results, &shown_entry/1),
      columns: @columns,
      total: page.count,
      pages: Format.pages(page.count, @per_page)
    }
  end

  defp shown_entry(entry) do
    Map.take(entry, [
      :id,
      :name,
      :sku,
      :category,
      :price_cents,
      :stock_count,
      :low_stock?,
      :listed?,
      :payable_cents,
      :promotion_code,
      :needs_code?,
      :discounted?
    ])
  end

  defp shown(server, view) do
    actor = get_stash(server, :actor)

    put_action(server, :found, Map.merge(%{view: view}, listing(actor, view)))
  end

  defp turned(%{column: column, view: %{sort: column, direction: :asc}}), do: :desc
  defp turned(_params), do: :asc
end
