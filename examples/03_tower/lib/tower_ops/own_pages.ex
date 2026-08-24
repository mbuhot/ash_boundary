defmodule TowerOps.OwnPages do
  @moduledoc """
  Serves the console's pages and refuses the storefront's.

  The mirror of `TowerShop.OwnPages`: one route tree serves both front ends, so each
  endpoint says which part of it belongs to that port.
  """

  @behaviour Plug

  @impl true
  def init(opts), do: opts

  @impl true
  def call(%{path_info: ["ops" | _rest]} = conn, _opts), do: conn

  def call(%{path_info: ["hologram" | _rest]} = conn, _opts), do: conn

  def call(conn, _opts) do
    {:safe, page} = TowerOps.ErrorHTML.render("404.html", %{})

    conn
    |> Plug.Conn.put_resp_content_type("text/html")
    |> Plug.Conn.send_resp(404, page)
    |> Plug.Conn.halt()
  end
end
