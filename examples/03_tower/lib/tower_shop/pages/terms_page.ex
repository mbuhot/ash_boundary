defmodule TowerShop.Pages.TermsPage do
  @moduledoc "The terms an order is sold under."

  use TowerShop.Page

  alias TowerShop.Chrome
  alias TowerShop.Pages

  route "/terms"
  layout TowerShop.Layout

  @doc "A static page, so it needs nothing but the chrome."
  @impl Hologram.Page
  def init(_params, component, server) do
    {put_state(component, Chrome.state(server, "Terms of sale")), server}
  end

  @doc "Renders the terms of sale."
  @impl Hologram.Page
  def template do
    ~HOLO"""
    <h1>Terms of sale</h1>
    <p class="lede">
      Tower Supply Co, ABN 00 000 000 000, of 12 Warehouse Lane, Melbourne VIC 3000.
    </p>

    <h2>Prices</h2>
    <p>
      Every price on this site is in Australian dollars and includes GST. The price you
      are shown at the checkout is the price you are charged, delivery included.
    </p>

    <h2>When the sale happens</h2>
    <p>
      Your order is an offer to buy. The sale is made when we accept it, which is when we
      send the confirmation. If something is out of stock between those two moments we
      will tell you and refund you in full.
    </p>

    <h2>Delivery and returns</h2>
    <p>
      Delivery costs and times are on the <Link to={Pages.DeliveryPage}>delivery page</Link>.
      Your right to change your mind is on the <Link to={Pages.ReturnsPage}>returns page</Link>.
    </p>

    <h2>Warranty</h2>
    <p>
      Everything we sell carries a two year warranty against manufacturing faults. That is
      in addition to your rights under Australian Consumer Law, which nothing here limits.
    </p>
    """
  end
end
