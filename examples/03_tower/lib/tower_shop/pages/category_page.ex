defmodule TowerShop.Pages.CategoryPage do
  @moduledoc "Everything for sale in one category."

  use TowerShop.Page

  alias Tower.Api
  alias TowerShop.Catalog
  alias TowerShop.Chrome
  alias TowerShop.Pages
  alias TowerShop.Refusal
  alias TowerShop.Components.Catalog, as: CatalogGrid
  alias TowerShop.Components.Confirmation

  route "/category/:category"
  param :category, :string
  layout TowerShop.Layout

  @not_added "We could not add that to your basket."

  @doc "Loads the catalog narrowed to this category."
  @impl Hologram.Page
  def init(params, component, server) do
    actor = get_stash(server, :actor)

    {put_state(
       component,
       Chrome.state(server, Catalog.name(params.category))
       |> Map.merge(%{
         heading: Catalog.name(params.category),
         lede: Catalog.lede(params.category),
         category: params.category,
         sort: "featured",
         search: "",
         categories: Catalog.categories(actor),
         products: Catalog.products(actor, params.category)
       })
       |> Map.merge(TowerShop.Page.confirmation_state())
     ), server}
  end

  @doc "Renders the category."
  @impl Hologram.Page
  def template do
    ~HOLO"""
    <p class="breadcrumb">
      <Link to={Pages.ProductListPage}>Shop</Link> / {@heading}
    </p>
    <h1>{@heading}</h1>
    <p class="lede">{@lede}</p>
    <Confirmation notice={@notice} tone={@notice_tone} />
    <CatalogGrid
      products={@products}
      categories={@categories}
      category={@category}
      sort={@sort}
      search={@search}
    />
    """
  end

  @doc "Adding to the basket, searching the category, and reordering it."
  @impl Hologram.Page
  def command(name, params, server)

  def command(:add_to_basket, params, server) do
    {server, actor} = TowerShop.Shopper.register(server)
    wanted = TowerShop.Basket.quantity_of(actor, params.product_id) + 1

    case Api.put_basket_item(actor.customer_id, params.product_id, wanted, %{}, actor: actor) do
      {:ok, _line} ->
        put_action(server, :added,
          product: TowerShop.Basket.name_of(actor, params.product_id),
          basket_count: Chrome.state(server, "Shop").basket_count
        )

      {:error, problem} ->
        put_action(server, :refused_add, problem: Refusal.sentence(problem, @not_added))
    end
  end

  def command(:sort, params, server) do
    actor = get_stash(server, :actor)

    put_action(server, :sorted,
      sort: params.event.value,
      products: Catalog.products(actor, params.category, params.event.value, params.search)
    )
  end

  def command(:search, params, server) do
    actor = get_stash(server, :actor)
    search = params.event["search"]

    put_action(server, :searched,
      search: search,
      products: Catalog.products(actor, params.category, "featured", search)
    )
  end

  @doc "Confirming the addition, redrawing, and keeping the search box in step."
  @impl Hologram.Page
  def action(name, params, component)

  def action(:sorted, params, component) do
    put_state(component, sort: params.sort, products: params.products)
  end

  def action(:searched, params, component) do
    put_state(component, search: params.search, sort: "featured", products: params.products)
  end

  def action(:typed, params, component) do
    put_state(component, params.field, params.event.value)
  end
end
