defmodule TowerOps.Pages.SignOutPage do
  @moduledoc "Where a staff member hands the console back."

  use Hologram.Page

  alias Hologram.UI.Link
  alias TowerOps.Pages.SignInPage

  route "/ops/sign-out"
  layout TowerOps.Layout

  @doc "Forgets the session."
  @impl Hologram.Page
  def init(_params, component, server) do
    server =
      server
      |> delete_session(:role)
      |> delete_session(:staff)

    {put_state(component, page_title: "Signed out", sections: [], staff: nil, role_name: nil),
     server}
  end

  @doc "Says the session is over and offers the way back."
  @impl Hologram.Page
  def template do
    ~HOLO"""
    <h1>Signed out</h1>
    <p class="lede">This browser is no longer signed in to the console.</p>
    <p><Link to={SignInPage} class="commit button">Sign in again</Link></p>
    """
  end
end
