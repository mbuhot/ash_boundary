defmodule TowerShop.Components.Confirmation do
  @moduledoc "The message that says what went into the basket, and the way on to checkout."

  use Hologram.Component

  alias Hologram.UI.Link
  alias TowerShop.Pages

  prop :notice, :string, default: nil
  prop :tone, :string, default: "notice"

  @doc "Renders the confirmation, hidden until there is one."
  @impl Hologram.Component
  def template do
    ~HOLO"""
    <p class={@tone <> " toast"} hidden={@notice == nil}>
      <span role="status">{@notice}</span>
      {%if @tone == "notice"}
        <Link to={Pages.CheckoutPage} class="go">Go to checkout</Link>
      {/if}
      <button
        class="shut"
        aria-label="Dismiss"
        $focus={action: :hold_notice, target: "page"}
        $blur={action: :release_notice, target: "page"}
        $click={action: :dismiss_notice, target: "page"}
      >×</button>
    </p>
    """
  end
end
