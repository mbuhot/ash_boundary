defmodule TowerShop.Pages.ProductPage do
  @moduledoc "One product in full, with what other customers made of it."

  use TowerShop.Page

  alias Tower.Api
  alias TowerShop.Basket
  alias TowerShop.Catalog
  alias TowerShop.Chrome
  alias TowerShop.Components.Confirmation
  alias TowerShop.Format
  alias TowerShop.Pages
  alias TowerShop.Refusal

  route "/products/:id"
  param :id, :string
  layout TowerShop.Layout

  @not_added "We could not add that to your basket."

  @doc "Loads the product, its reviews and a few others from the same category."
  @impl Hologram.Page
  def init(params, component, server) do
    actor = get_stash(server, :actor)
    product = Catalog.product(actor, params.id)

    {put_state(
       component,
       Chrome.state(server, title(product))
       |> Map.merge(%{
         product: product,
         wanted: 1,
         reviews: reviews(actor, product),
         related: related(actor, product)
       })
       |> Map.merge(TowerShop.Page.confirmation_state())
     ), server}
  end

  @doc "Renders the product, or says it is not for sale."
  @impl Hologram.Page
  def template do
    ~HOLO"""
    {%if @product}
      <p class="breadcrumb">
        <Link to={Pages.ProductListPage}>Shop</Link>
        /
        <Link to={Pages.CategoryPage, category: @product.category}>
          {Catalog.name(@product.category)}
        </Link>
        / {@product.name}
      </p>

      <div class="product">
        <div class="headline">
          <h1>{@product.name}</h1>
          {%if @product.review_count > 0}
            <a class="rating" href="#reviews">
              <span class="stars">{Format.stars(@product.average_rating)}{%if Format.half?(@product.average_rating)}<span class="half">☆</span>{/if}<span class="unfilled">{Format.unfilled(@product.average_rating)}</span></span>
              <span class="said">
                {Format.rating(@product.average_rating)} out of 5, from
                {Format.count(@product.review_count, "review")}
              </span>
            </a>
          {%else}
            <span class="rating">Not reviewed yet</span>
          {/if}
          <p class="lede">{@product.summary}</p>
          <div class="gallery">
            <img src={@product.image} alt={@product.image_alt} />
          </div>
        </div>

        <div class="detail">
          <h2>About this product</h2>
          <p>{@product.description}</p>

          {%if @product.specifications != []}
            <h2>Specifications</h2>
            <dl class="specs">
              {%for {name, value} <- @product.specifications}
                <div><dt>{name}</dt><dd>{value}</dd></div>
              {/for}
            </dl>
          {/if}

          {%if @product.in_the_box != []}
            <h2>In the box</h2>
            <ul class="plain">
              {%for item <- @product.in_the_box}<li>{item}</li>{/for}
            </ul>
          {/if}

          <h2 id="reviews">Reviews</h2>
          {%if @reviews == []}
            <div class="empty">
              <p>No reviews yet. Reviews open once your order arrives.</p>
            </div>
          {%else}
            <ul class="reviews">
              {%for review <- @reviews}
                <li class="review">
                  <span class="stars">{Format.stars(review.rating)}{%if Format.half?(review.rating)}<span class="half">☆</span>{/if}<span class="unfilled">{Format.unfilled(review.rating)}</span></span>
                  <p>{review.comment}</p>
                  <span class="meta">
                    {review.reviewer_name} · Verified purchase · {review.written}
                  </span>
                </li>
              {/for}
            </ul>
          {/if}
        </div>

        <aside class="buybox">
          <span class="price">
            {%if @product.discounted?}
              <span class="was">{Money.dollars(@product.price_cents)}</span>
            {/if}
            {Money.dollars(@product.payable_cents)}
          </span>
          {%if @product.discounted?}
            <span><span class="tag">Save {Money.dollars(@product.saving_cents)}</span></span>
          {/if}
          <span class={"stock " <> @product.stock_class}>{@product.stock_label}</span>
          <div class="quantity">
            <button
              aria-label="Fewer"
              $click={:fewer}
            >−</button>
            <output>{@wanted}</output>
            <button
              aria-label="More"
              $click={:more}
            >+</button>
          </div>
          <button
            class="primary primary-lg"
            $click={command: :add_to_basket, params: %{product_id: @product.id, wanted: @wanted}}
          >Add to basket</button>
          <ul class="reassure">
            <li>Free delivery on $100 or more</li>
            <li>30 days to change your mind</li>
            <li>Two year warranty</li>
          </ul>
          <span class="meta">{@product.brand} · {@product.sku}</span>
        </aside>
      </div>

      <div class="buy-bar">
        <span class="price">{Money.dollars(@product.payable_cents)}</span>
        <span class="meta">{Format.count(@wanted, "item")}</span>
        <button
          class="primary"
          $click={command: :add_to_basket, params: %{product_id: @product.id, wanted: @wanted}}
        >Add to basket</button>
      </div>

      {%if @related != []}
        <h2>You might also like</h2>
        <ul class="grid">
          {%for other <- @related}
            <li class="card">
              <Link to={Pages.ProductPage, id: other.id}>
                <img src={other.image} alt={other.image_alt} />
              </Link>
              <div class="card-body">
                <Link to={Pages.ProductPage, id: other.id} class="card-name">{other.name}</Link>
                {%if other.review_count > 0}
                  <span class="rating">
                    <span class="stars">{Format.stars(other.average_rating)}{%if Format.half?(other.average_rating)}<span class="half">☆</span>{/if}<span class="unfilled">{Format.unfilled(other.average_rating)}</span></span>
                    {Format.rating(other.average_rating)} ({other.review_count})
                  </span>
                {%else}
                  <span class="rating">Not reviewed yet</span>
                {/if}
                <span class="price">
                  {%if other.discounted?}
                    <span class="was">{Money.dollars(other.price_cents)}</span>
                  {/if}
                  {Money.dollars(other.payable_cents)}
                </span>
                {%if other.discounted?}
                  <span><span class="tag">Save {Money.dollars(other.saving_cents)}</span></span>
                {/if}
                <span class={"stock " <> other.stock_class}>{other.stock_label}</span>
              </div>
            </li>
          {/for}
        </ul>
      {/if}
    {%else}
      <h1>We do not sell this</h1>
      <p>The product you asked for is not in our catalog.</p>
      <p><Link to={Pages.ProductListPage} class="button primary">See all products</Link></p>
    {/if}
    <Confirmation notice={@notice} tone={@notice_tone} />
    """
  end

  @doc "Adds the chosen number, creating the anchor if this is the first."
  @impl Hologram.Page
  def command(:add_to_basket, params, server) do
    {server, actor} = TowerShop.Shopper.register(server)
    wanted = Basket.quantity_of(actor, params.product_id) + params.wanted

    case Api.put_basket_item(actor.customer_id, params.product_id, wanted, %{}, actor: actor) do
      {:ok, _line} ->
        put_action(server, :added,
          product: Basket.name_of(actor, params.product_id),
          basket_count: Chrome.state(server, "Shop").basket_count
        )

      {:error, problem} ->
        put_action(server, :refused_add, problem: Refusal.sentence(problem, @not_added))
    end
  end

  @doc "Confirming the addition, and changing how many to add."
  @impl Hologram.Page
  def action(name, params, component)

  def action(:more, _params, component) do
    put_state(component, :wanted, component.state.wanted + 1)
  end

  def action(:fewer, _params, component) do
    put_state(component, :wanted, max(component.state.wanted - 1, 1))
  end

  defp title(nil), do: "Not found"
  defp title(product), do: product.name

  defp reviews(_actor, nil), do: []

  defp reviews(actor, product) do
    product.id
    |> Api.reviews_of!(%{}, actor: actor)
    |> Enum.map(fn review ->
      review
      |> Map.take([:id, :rating, :comment])
      |> Map.merge(%{
        reviewer_name: Format.byline(review.reviewer_name),
        written: Format.date(review.reviewed_at)
      })
    end)
  end

  defp related(_actor, nil), do: []
  defp related(actor, product), do: Catalog.alongside(actor, product.id)
end
