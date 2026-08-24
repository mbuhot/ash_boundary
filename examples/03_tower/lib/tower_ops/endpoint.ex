defmodule TowerOps.Endpoint do
  @moduledoc "The console's HTTP endpoint, bound to the loopback interface."

  use Phoenix.Endpoint, otp_app: :tower

  plug Plug.Static, at: "/", from: :tower, gzip: false, only: ["hologram", "ops.css"]

  plug Plug.Parsers,
    parsers: [:urlencoded, :multipart, :json],
    pass: ["*/*"],
    json_decoder: Jason

  plug Plug.MethodOverride
  plug Plug.Head

  plug Plug.Session,
    store: :cookie,
    key: "_tower_ops",
    signing_salt: "tower_ops",
    same_site: "Strict",
    max_age: 60 * 60 * 8

  plug Tower.Address, error_html: TowerOps.ErrorHTML
  plug TowerOps.OwnPages
  plug TowerOps.Export
  plug Hologram.Router
  plug :not_found

  defp not_found(%{state: :unset} = conn, _opts) do
    {:safe, page} = TowerOps.ErrorHTML.render("404.html", %{})

    conn
    |> Plug.Conn.put_resp_content_type("text/html")
    |> Plug.Conn.send_resp(404, page)
  end

  defp not_found(conn, _opts), do: conn
end
