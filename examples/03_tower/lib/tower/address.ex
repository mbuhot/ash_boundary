defmodule Tower.Address do
  @moduledoc "Refuses a request whose path holds characters no route of ours takes."

  use Boundary, top_level?: true, deps: [], exports: []

  @behaviour Plug

  @allowed ~r/^[A-Za-z0-9._~-]*$/

  @impl true
  def init(opts), do: opts

  @impl true
  def call(conn, opts) do
    if Enum.all?(conn.path_info, &Regex.match?(@allowed, &1)) do
      conn
    else
      {:safe, page} = opts[:error_html].render("404.html", %{})

      conn
      |> Plug.Conn.put_resp_content_type("text/html")
      |> Plug.Conn.send_resp(404, page)
      |> Plug.Conn.halt()
    end
  end
end
