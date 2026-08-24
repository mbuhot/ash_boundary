defmodule TowerShop.OwnPages do
  @moduledoc """
  Serves the storefront's pages and refuses the console's.

  Both endpoints plug `Hologram.Router`, which resolves every request against one route
  tree built from every page in the application. This is what keeps `/ops` off the
  public port.
  """

  @behaviour Plug

  @impl true
  def init(opts), do: opts

  @impl true
  def call(%{path_info: ["ops" | _rest]} = conn, _opts) do
    {:safe, page} = TowerShop.ErrorHTML.render("404.html", %{})

    conn
    |> Plug.Conn.put_resp_content_type("text/html")
    |> Plug.Conn.send_resp(404, page)
    |> Plug.Conn.halt()
  end

  def call(conn, _opts), do: conn
end
