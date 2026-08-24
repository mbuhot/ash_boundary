defmodule TowerShop.Pages.ReturnsPage do
  @moduledoc "What happens if a customer changes their mind or something arrives broken."

  use TowerShop.Page

  alias TowerShop.Chrome

  route "/returns"
  layout TowerShop.Layout

  @doc "A static page, so it needs nothing but the chrome."
  @impl Hologram.Page
  def init(_params, component, server) do
    {put_state(component, Chrome.state(server, "Returns")), server}
  end

  @doc "Renders the returns policy."
  @impl Hologram.Page
  def template do
    ~HOLO"""
    <h1>Returns</h1>
    <p class="lede">Thirty days to change your mind, and we pay the postage.</p>

    <h2>Changing your mind</h2>
    <p>
      Send anything back within thirty days of it arriving and we refund what you paid for
      it. It needs to be in a state we could sell it in again.
    </p>

    <h2>If it arrived broken</h2>
    <p>
      Open your order and ask for a refund, telling us what happened. Someone reads every
      one of those. We do not ask you to send a faulty item back before we refund it.
    </p>

    <h2>Warranty</h2>
    <p>
      Everything we sell carries a two year warranty against manufacturing faults, which is
      on top of your rights under Australian Consumer Law and does not replace them.
    </p>
    """
  end
end
