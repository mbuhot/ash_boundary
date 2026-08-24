defmodule TowerShop.Endpoint do
  @moduledoc "The storefront's HTTP endpoint, bound to every interface."

  use Phoenix.Endpoint, otp_app: :tower

  plug Plug.Static, at: "/", from: :tower, gzip: false, only: ["hologram", "img", "shop.css"]

  plug Plug.Parsers,
    parsers: [:urlencoded, :multipart, :json],
    pass: ["*/*"],
    json_decoder: Jason

  plug Plug.MethodOverride
  plug Plug.Head

  plug Plug.Session,
    store: :cookie,
    key: "_tower_shop",
    signing_salt: "tower_shop",
    same_site: "Lax",
    max_age: 60 * 60 * 24 * 30

  plug Tower.Address, error_html: TowerShop.ErrorHTML
  plug :json_api
  plug TowerShop.OwnPages
  plug Hologram.Router
  plug :not_found

  defp json_api(%{path_info: ["api" | rest]} = conn, _opts) do
    conn
    |> Plug.Conn.fetch_session()
    |> then(&Plug.Conn.put_private(&1, :ash, %{actor: TowerShop.Shopper.actor_for(&1)}))
    |> Plug.forward(rest, Tower.Api.Router, Tower.Api.Router.init([]))
  end

  defp json_api(conn, _opts), do: conn

  defp not_found(%{state: :unset} = conn, _opts) do
    {:safe, page} = TowerShop.ErrorHTML.render("404.html", %{})

    conn
    |> Plug.Conn.put_resp_content_type("text/html")
    |> Plug.Conn.send_resp(404, page)
  end

  defp not_found(conn, _opts), do: conn
end
