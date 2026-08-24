defmodule TowerShop.Components.Catalog do
  @moduledoc "The product grid, with the category and sort controls above it."

  use Hologram.Component

  alias Hologram.UI.Link
  alias Tower.Money
  alias TowerShop.Catalog
  alias TowerShop.Format
  alias TowerShop.Pages

  prop :products, :list, default: []
  prop :categories, :list, default: []
  prop :category, :string, default: nil
  prop :sort, :string, default: "featured"
  prop :search, :string, default: ""

  @doc """
  The extra class a category chip carries when it is the one in force.

  """
  @spec active(boolean()) :: String.t()
  def active(true), do: "on"
  def active(false), do: ""

  @doc "Renders the filters and the grid."
  @impl Hologram.Component
  def template do
    ~HOLO"""
    <div class="toolbar">
      <div class="chips">
        <Link to={Pages.ProductListPage} class={"chip " <> active(is_nil(@category))}>
          All products
        </Link>
        {%for category <- @categories}
          <Link
            to={Pages.CategoryPage, category: category}
            class={"chip " <> active(@category == category)}
          >{Catalog.name(category)}</Link>
        {/for}
      </div>
      <form
        class="find"
        $submit={command: :search, target: "page", params: %{category: @category}}
      >
        <label>
          Search
          <input
            name="search"
            type="search"
            value={@search}
            placeholder="Keyboard, Lumen, cables"
            $change={action: :typed, target: "page", params: %{field: :search}}
          />
        </label>
        <button type="submit">Search</button>
      </form>
      <span class="meta" role="status">{Format.count(length(@products), "product")}</span>
      <label class="check">
        Sort
        <select
          name="sort"
          $change={command: :sort, target: "page", params: %{category: @category, search: @search}}
        >
          <option value="featured" selected={@sort == "featured"}>Featured</option>
          <option value="price_low" selected={@sort == "price_low"}>Price: low to high</option>
          <option value="price_high" selected={@sort == "price_high"}>Price: high to low</option>
          <option value="rated" selected={@sort == "rated"}>Best rated</option>
        </select>
      </label>
    </div>

    {%if @products == []}
      <div class="empty">
        <p>Nothing matches that.</p>
        <Link to={Pages.ProductListPage} class="button primary">See all products</Link>
      </div>
    {%else}
      <ul class="grid">
        {%for product <- @products}
          <li class="card">
            <Link to={Pages.ProductPage, id: product.id}>
              <img src={product.image} alt={product.image_alt} />
            </Link>
            <div class="card-body">
              <Link to={Pages.ProductPage, id: product.id} class="card-name">{product.name}</Link>
              {%if product.review_count > 0}
                <span class="rating">
                  <span class="stars">{Format.stars(product.average_rating)}{%if Format.half?(product.average_rating)}<span class="half">☆</span>{/if}<span class="unfilled">{Format.unfilled(product.average_rating)}</span></span>
                  {Format.rating(product.average_rating)} ({product.review_count})
                </span>
              {%else}
                <span class="rating">Not reviewed yet</span>
              {/if}
              <span class="price">
                {%if product.discounted?}
                  <span class="was">{Money.dollars(product.price_cents)}</span>
                {/if}
                {Money.dollars(product.payable_cents)}
              </span>
              {%if product.discounted?}
                <span><span class="tag">Save {Money.dollars(product.saving_cents)}</span></span>
              {/if}
              <span class={"stock " <> product.stock_class}>{product.stock_label}</span>
              <button
                class="primary"
                $click={command: :add_to_basket, target: "page", params: %{product_id: product.id}}
              >Add to basket</button>
            </div>
          </li>
        {/for}
      </ul>
    {/if}
    """
  end
end
