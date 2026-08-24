defmodule TowerOps.Export do
  @moduledoc "Serves the order line export as a CSV download."

  @behaviour Plug

  alias Tower.Api
  alias Tower.Core
  alias Tower.Csv
  alias Tower.Money
  alias Tower.Reporting
  alias TowerOps.Access
  alias TowerOps.Input
  alias TowerOps.Pages

  @catalog [
    {:name, "Product"},
    {:sku, "SKU"},
    {:category, "Category"},
    {:price_cents, "Price"},
    {:selling_cents, "Selling at"},
    {:stock_count, "Stock"},
    {:state, "State"}
  ]

  @product_sales [
    {:name, "Product"},
    {:category, "Category"},
    {:units, "Units"},
    {:orders, "Orders containing"},
    {:revenue_cents, "Revenue"}
  ]

  @refund_rates [
    {:standing, "Standing"},
    {:customers, "Customers"},
    {:refunded_customers, "Of those, refunded"},
    {:refund_rate, "Refund rate"}
  ]

  @delivery_times [
    {:category, "Category"},
    {:deliveries, "Deliveries"},
    {:average_working_days, "Average working days to deliver"}
  ]

  @order_lines [
    {:reference, "Order"},
    {:ordered_at, "Placed"},
    {:customer_name, "Customer"},
    {:product_name, "Product"},
    {:product_category, "Category"},
    {:quantity, "Quantity"},
    {:unit_price_cents, "Unit price"},
    {:line_total_cents, "Line total"},
    {:carrier, "Carrier"},
    {:tracking_number, "Tracking"},
    {:delivered_at, "Delivered"}
  ]

  # How many rows a download asks the database for at a time.
  @batch 500

  @impl true
  def init(opts), do: opts

  @impl true
  def call(%{path_info: ["ops", section, "export.csv"]} = conn, _opts)
      when section in ["reports", "catalog"] do
    conn = conn |> Plug.Conn.fetch_session() |> Plug.Conn.fetch_query_params()

    case Plug.Conn.get_session(conn, :role) do
      nil -> refuse(conn)
      role -> send_rows(conn, role, String.to_existing_atom(section))
    end
  end

  def call(conn, _opts), do: conn

  defp send_rows(conn, role, section) do
    if Access.allows?(role, section) do
      actor = Core.Actor.new!(role: role, name: Plug.Conn.get_session(conn, :staff))

      case rows(actor, section, conn.query_params) do
        :no_such_report -> missing(conn)
        asked -> download(conn, section, asked)
      end
    else
      refuse(conn)
    end
  end

  defp download(conn, section, {columns, rows}) do
    conn
    |> Plug.Conn.put_resp_content_type("text/csv")
    |> Plug.Conn.put_resp_header(
      "content-disposition",
      ~s(attachment; filename="#{name(conn, section)}.csv")
    )
    |> Plug.Conn.send_chunked(200)
    |> written(Csv.lines(rows, columns, &field/2))
    |> Plug.Conn.halt()
  end

  defp written(conn, lines) do
    Enum.reduce_while(lines, conn, fn line, conn ->
      case Plug.Conn.chunk(conn, line) do
        {:ok, conn} -> {:cont, conn}
        {:error, :closed} -> {:halt, conn}
      end
    end)
  end

  @reports ["selling", "refunds", "delivery", "order-lines"]

  defp name(conn, :reports) do
    asked = conn.query_params["report"]

    if asked in @reports, do: asked, else: "report"
  end

  defp name(_conn, section), do: section

  defp missing(conn) do
    {:safe, page} = TowerOps.ErrorHTML.render("404.html", %{})

    conn
    |> Plug.Conn.put_resp_content_type("text/html")
    |> Plug.Conn.send_resp(404, page)
    |> Plug.Conn.halt()
  end

  defp refuse(conn) do
    {:safe, page} = TowerOps.ErrorHTML.render("403.html", %{})

    conn
    |> Plug.Conn.put_resp_content_type("text/html")
    |> Plug.Conn.send_resp(403, page)
    |> Plug.Conn.halt()
  end

  defp rows(actor, :reports, params), do: report(actor, params["report"], period(params))

  defp rows(actor, :catalog, params) do
    asked = %{
      search: Input.text(params["search"] || ""),
      showing: showing(params["showing"])
    }

    {@catalog, catalog_rows(actor, asked, sort(params))}
  end

  defp report(actor, "refunds", _since) do
    rows =
      %{}
      |> Reporting.refund_rates_by_standing!(actor: actor)
      |> Enum.map(&Map.put(Map.from_struct(&1), :standing, &1.vip?))

    {@refund_rates, rows}
  end

  defp report(actor, "delivery", since) do
    {@delivery_times, Reporting.delivery_times_by_category!(%{since_days: since}, actor: actor)}
  end

  defp report(actor, "selling", since) do
    {@product_sales, Reporting.product_sales!(%{since_days: since}, actor: actor)}
  end

  defp report(actor, "order-lines", since) do
    lines =
      Reporting.export_order_lines!(%{since_days: since},
        actor: actor,
        stream?: true,
        stream_options: [batch_size: @batch]
      )

    {@order_lines, lines}
  end

  defp report(_actor, _other, _since), do: :no_such_report

  defp period(params), do: Pages.ReportsPage.since_days(params["period"] || "0")

  @sortable ~w(name sku category price_cents stock_count)

  defp sort(params) do
    column = if params["sort"] in @sortable, do: params["sort"], else: "name"
    direction = if params["direction"] == "desc", do: :desc, else: :asc

    [{String.to_existing_atom(column), direction}, {:product_id, :asc}]
  end

  defp catalog_rows(actor, asked, order) do
    asked
    |> Api.list_catalog_entries!(
      actor: actor,
      query: [sort: order],
      stream?: true,
      stream_options: [batch_size: @batch]
    )
    |> Stream.map(fn entry ->
      %{
        name: entry.name,
        sku: entry.sku,
        category: entry.category,
        price_cents: entry.price_cents,
        selling_cents: entry.payable_cents,
        stock_count: entry.stock_count,
        state: if(entry.listed?, do: "Listed", else: "Delisted")
      }
    end)
  end

  defp showing(value) when value in ["listed", "delisted", "all"],
    do: String.to_existing_atom(value)

  defp showing(_other), do: :all

  defp field(:selling_cents, nil), do: "Not on sale"
  defp field(:customer_name, nil), do: "Withheld"
  defp field(:customer_email, nil), do: "Withheld"
  defp field(_key, nil), do: "-"
  defp field(_key, %DateTime{} = at), do: DateTime.to_iso8601(at)
  defp field(:refund_rate, rate), do: "#{round(rate * 100)}%"
  defp field(:category, name), do: Access.category(name)
  defp field(:product_category, name), do: Access.category(name)

  defp field(:average_working_days, days) when is_float(days) do
    :erlang.float_to_binary(days, decimals: 1)
  end

  defp field(:standing, true), do: "VIP"
  defp field(:standing, false), do: "Standard"

  defp field(key, cents) when is_integer(cents) do
    if String.ends_with?(to_string(key), "_cents"),
      do: Money.dollars(cents),
      else: to_string(cents)
  end

  defp field(_key, value), do: to_string(value)
end
