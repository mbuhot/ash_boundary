defmodule TowerShop.Pages.DeliveryPage do
  @moduledoc "What it costs to send an order, and how long it takes."

  use TowerShop.Page

  alias TowerShop.Chrome

  route "/delivery"
  layout TowerShop.Layout

  @doc "A static page, so it needs nothing but the chrome."
  @impl Hologram.Page
  def init(_params, component, server) do
    {put_state(component, Chrome.state(server, "Delivery")), server}
  end

  @doc "Renders the delivery policy."
  @impl Hologram.Page
  def template do
    ~HOLO"""
    <h1>Delivery</h1>
    <p class="lede">We ship anywhere in Australia.</p>

    <h2>What it costs</h2>
    <dl class="specs">
      <div><dt>Standard</dt><dd>Free on $100 or more, otherwise $9.00. Three to five working days.</dd></div>
      <div><dt>Express</dt><dd>$18.00. Next working day if you order before 2pm.</dd></div>
    </dl>

    <h2>When it leaves us</h2>
    <p>
      Anything ordered before 2pm on a working day is picked and handed to the courier the
      same afternoon. After that it goes the next working day.
    </p>

    <h2>Tracking</h2>
    <p>
      You get an email with a tracking number as soon as the parcel leaves us, and the same
      number appears on your order.
    </p>
    """
  end
end
