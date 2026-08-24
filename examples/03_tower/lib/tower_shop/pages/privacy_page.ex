defmodule TowerShop.Pages.PrivacyPage do
  @moduledoc "What the store keeps about a customer, and why."

  use TowerShop.Page

  alias TowerShop.Chrome

  route "/privacy"
  layout TowerShop.Layout

  @doc "A static page, so it needs nothing but the chrome."
  @impl Hologram.Page
  def init(_params, component, server) do
    {put_state(component, Chrome.state(server, "Privacy")), server}
  end

  @doc "Renders the privacy statement."
  @impl Hologram.Page
  def template do
    ~HOLO"""
    <h1>Privacy</h1>
    <p class="lede">The short version: we keep what an order needs, and nothing else.</p>

    <h2>What we keep</h2>
    <p>
      Your name, email address, phone number and delivery address, because a parcel
      cannot be sent without them. Your order history, because you and we both need to
      be able to look it up. Nothing else.
    </p>

    <h2>What we do not keep</h2>
    <p>
      Card details never reach us. We do not track you across other sites, we do not sell
      or share anything about you, and we do not send marketing you have not asked for.
    </p>

    <h2>Your basket before you have an account</h2>
    <p>
      A cookie on your device holds the basket you build before you give us any details.
      It is only an identifier, and it stops being useful the moment you clear it.
    </p>

    <h2>Asking us</h2>
    <p>
      Write to help@tower.example and we will tell you everything we hold about you, or
      delete it, within thirty days.
    </p>
    """
  end
end
