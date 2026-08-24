defmodule Tower.PageCase do
  @moduledoc """
  Case template for tests that open a page or press a button on one.

  Opening a page runs that page's own middleware chain before `init/3`, so a test sees
  the redirects and refusals a browser would rather than a hand-built server struct.
  """

  use ExUnit.CaseTemplate

  alias Hologram.Component
  alias Hologram.Server

  using do
    quote do
      import Tower.DataCase, only: [actor: 1, actor: 2]
      import Tower.PageCase
    end
  end

  setup tags do
    pid = Ecto.Adapters.SQL.Sandbox.start_owner!(Tower.Repo, shared: not tags[:async])
    on_exit(fn -> Ecto.Adapters.SQL.Sandbox.stop_owner(pid) end)
    :ok
  end

  @doc "A request carrying `session`."
  @spec request(map() | keyword()) :: Server.t()
  def request(session \\ %{}) do
    %Server{session: Map.new(session, fn {key, value} -> {to_string(key), value} end)}
  end

  @doc """
  Opens a page.

  Returns `{:ok, state, server}`, or `{:refused, status, server}` when the page's
  middleware turned the request away before it rendered.
  """
  @spec open(module(), map(), Server.t()) ::
          {:ok, map(), Server.t()} | {:refused, atom() | integer(), Server.t()}
  def open(page, params \\ %{}, server \\ request()) do
    case middleware(page, server) do
      %{status: nil} = admitted ->
        {component, server} = initialize(page, params, admitted)
        {:ok, component.state, server}

      refused ->
        {:refused, refused.status, refused}
    end
  end

  @doc """
  Presses something that talks to the server.

  Runs the page's middleware, then its command, and returns the action the command
  asked the browser to run next.
  """
  @spec submit(module(), atom(), map(), Server.t()) :: {atom(), map(), Server.t()}
  def submit(page, name, params, server \\ request()) do
    server = page.command(name, params, middleware(page, server))

    {server.next_action.name, server.next_action.params, server}
  end

  @doc "What the session holds after a request."
  @spec session(Server.t(), atom() | String.t()) :: any()
  def session(server, key), do: Server.get_session(server, key)

  @doc "Where a refused request was sent instead."
  @spec redirect(Server.t()) :: String.t() | nil
  def redirect(server), do: Server.get_response_header(server, "location")

  @doc """
  The form submission a `$submit` binding delivers.

  Hologram builds the payload from `FormData`, so a field arrives under its name as a
  string, whatever the template called it.
  """
  @spec form(map() | keyword()) :: map()
  def form(fields),
    do: %{event: Map.new(fields, fn {name, value} -> {to_string(name), value} end)}

  @doc "What a `$change` on one control sends, which is the value alone."
  @spec chosen(String.t()) :: map()
  def chosen(value), do: %{event: %{value: value}}

  defp middleware(page, server) do
    Enum.reduce(page.__middleware__(), server, fn {fun, opts}, acc ->
      if acc.status, do: acc, else: fun.(acc, opts)
    end)
  end

  defp initialize(page, params, server) do
    case page.init(params, %Component{}, server) do
      {%Component{} = component, %Server{} = server} -> {component, server}
      %Component{} = component -> {component, server}
    end
  end
end
