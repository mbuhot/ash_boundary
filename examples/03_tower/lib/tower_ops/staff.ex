defmodule TowerOps.Staff do
  @moduledoc """
  Turns the session into the actor a console page runs as, or turns the page away.

  Refusing here keeps a page a role has no business seeing from rendering at all.
  It is not what makes the data safe: the domains' policies decide that, and they
  decide it again for every action the page goes on to call.
  """

  use Hologram.Middleware

  alias Tower.Core
  alias TowerOps.Access
  alias TowerOps.Pages.SignInPage

  @doc "Stashes a staff actor, redirecting to sign-in or refusing the section."
  @impl Hologram.Middleware
  def call(server, opts) do
    case get_session(server, :role) do
      # Sending someone to the other front end's pages is not allowed
      # nil -> put_redirect(server, TowerShop.Pages.ProductListPage)
      nil -> put_redirect(server, SignInPage)
      role -> admit(server, role, Keyword.get(opts, :section))
    end
  end

  defp admit(server, role, nil), do: put_stash(server, :actor, actor(server, role))

  defp admit(server, role, section) do
    if Access.allows?(role, section) do
      put_stash(server, :actor, actor(server, role))
    else
      refuse(server)
    end
  end

  defp refuse(server) do
    {:safe, page} = TowerOps.ErrorHTML.render("403.html", %{})

    server
    |> put_status(:forbidden)
    |> put_response_header("content-type", "text/html; charset=utf-8")
    |> put_response_body(page)
  end

  defp actor(server, role) do
    Core.Actor.new!(role: role, name: get_session(server, :staff))
  end
end
