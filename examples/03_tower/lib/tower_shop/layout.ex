defmodule TowerShop.Layout do
  @moduledoc "The storefront shell, the part a rebrand replaces."

  use Hologram.Component

  alias Hologram.UI.Link
  alias TowerShop.Chrome
  alias TowerShop.Pages

  prop :page_title, :string, default: "Tower"
  prop :basket_count, :integer, default: 0
  prop :promotion_line, :string, default: nil
  prop :promotion_category, :string, default: nil

  @doc "Wraps a shop page in the storefront chrome."
  @impl Hologram.Component
  def template do
    ~HOLO"""
    <html lang="en">
      <head>
        <meta charset="utf-8" />
        <meta name="viewport" content="width=device-width, initial-scale=1" />
        <title>{@page_title} · Tower</title>
        <link rel="stylesheet" href="/shop.css" />
        <Hologram.UI.Runtime />
      </head>
      <body class="shop">
        <a class="skip" href="#main">Skip to the page</a>
        <header>
          <div class="bar">
          <Link to={Pages.ProductListPage} class="wordmark">Tower</Link>
          <nav>
            <Link to={Pages.ProductListPage}>Shop</Link>
            <Link to={Pages.BasketPage}>
              Basket{%if @basket_count > 0}<span class="basket-count">{@basket_count}</span>{/if}
            </Link>
            {%if @basket_count > 0}
              <Link to={Pages.CheckoutPage}>Checkout</Link>
            {/if}
            <Link to={Pages.OrderListPage}>Orders</Link>
            <Link to={Pages.AccountPage}>Account</Link>
          </nav>
          </div>
        </header>
        <p class="reassurance">
          {%for promise <- Chrome.reassurance()}<span>{promise}</span>{/for}
        </p>
        {%if @promotion_line}
          <p class="promo">
            {%if @promotion_category}
              <Link to={Pages.CategoryPage, category: @promotion_category}>{@promotion_line}</Link>
            {%else}
              <Link to={Pages.ProductListPage}>{@promotion_line}</Link>
            {/if}
          </p>
        {/if}

        <main id="main" tabindex="-1"><slot /></main>

        <footer>
          <div class="columns">
            {%for {heading, lines} <- Chrome.footer()}
              <div>
                <h2>{heading}</h2>
                <ul class="links">
                  {%for {text, target} <- lines}
                    <li>
                      {%if target == nil}
                        {text}
                      {%else}
                        {%if is_tuple(target)}
                          <a href={elem(target, 1)}>{text}</a>
                        {%else}
                          <Link to={target}>{text}</Link>
                        {/if}
                      {/if}
                    </li>
                  {/for}
                </ul>
              </div>
            {/for}
          </div>
          <p class="colophon">{Chrome.colophon()}</p>
        </footer>
      </body>
    </html>
    """
  end
end
