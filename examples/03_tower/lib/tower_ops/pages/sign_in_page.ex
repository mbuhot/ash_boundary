defmodule TowerOps.Pages.SignInPage do
  @moduledoc """
  Where staff say who they are.

  The console is authenticated, unlike the shop. Which role someone holds decides
  which sections appear, and the domains decide the rest.
  """

  use Hologram.Page

  alias TowerOps.Access
  alias TowerOps.Pages.DashboardPage

  route "/ops/sign-in"
  layout TowerOps.Layout

  @doc "Offers the roles the console knows about."
  @impl Hologram.Page
  def init(_params, component, server) do
    {put_state(component,
       page_title: "Sign in",
       sections: [],
       staff: nil,
       role_name: nil,
       roles: Access.roles(),
       problem: nil
     ), server}
  end

  @doc "Renders the sign-in form."
  @impl Hologram.Page
  def template do
    ~HOLO"""
    <h1>Sign in</h1>
    <form class="stacked" $submit={command: :sign_in}>
      <div class="field">
        <label>Your name
          <input name="name" required autocomplete="name" />
        </label>
        <span class="hint">Every action you take is recorded against it.</span>
      </div>
      <label>Role
        <select name="role">
          {%for role <- @roles}
            <option value={role}>{Access.name(role)}</option>
          {/for}
        </select>
      </label>
      <button type="submit" class="commit">Sign in</button>
    </form>
    """
  end

  @doc "Records who is signing in, and refuses a session nobody could be held to."
  @impl Hologram.Page
  def command(:sign_in, params, server) do
    role = Enum.find(Access.roles(), &(to_string(&1) == params.event["role"]))

    case named(params.event["name"]) do
      nil ->
        put_action(server, :refused,
          problem: "Give the name your work should be recorded against."
        )

      name ->
        server
        |> put_session(:role, role)
        |> put_session(:staff, name)
        |> put_user_id(to_string(role))
        |> put_action(:signed_in)
    end
  end

  defp named(name) do
    case String.trim(name || "") do
      "" -> nil
      given -> given
    end
  end

  @doc "Opens the console once the role is known, or says why it did not."
  @impl Hologram.Page
  def action(name, params, component)

  def action(:signed_in, _params, component), do: put_page(component, DashboardPage)

  def action(:refused, params, component), do: put_state(component, :problem, params.problem)
end
