defmodule TowerOps.Pages.ReportsPage do
  @moduledoc "The figures that need more than one domain to answer."

  use TowerOps.Page, section: :reports

  alias Tower.Reporting
  alias TowerOps.Format
  alias TowerOps.Pages

  route "/ops/reports"
  layout TowerOps.Layout

  @tabs [
    {:selling, "What is selling"},
    {:refunds, "Refunds by standing"},
    {:delivery, "Delivery time"},
    {:lines, "Order lines"}
  ]

  @shown 25

  @periods [
    {"0", "Since the store opened"},
    {"7", "Last 7 days"},
    {"30", "Last 30 days"},
    {"90", "Last 90 days"}
  ]

  @doc "Where the export of the report on screen is served from."
  @spec export_link(atom(), String.t()) :: String.t()
  def export_link(tab, period) do
    "/ops/reports/export.csv?report=#{report(tab)}&period=#{period}"
  end

  defp report(:lines), do: "order-lines"
  defp report(tab), do: tab

  @doc "The id of a tab, so its panel can name it."
  @spec tab_id(atom()) :: String.t()
  def tab_id(tab), do: "tab-#{tab}"

  @doc "Runs every report over the whole history."
  @impl Hologram.Page
  def init(_params, component, server) do
    actor = get_stash(server, :actor)
    rates = refund_rates(actor)

    {put_state(
       component,
       Map.merge(Map.merge(over(actor, "0"), Chrome.state(actor, "Reports")), %{
         tabs: @tabs,
         tab: :selling,
         periods: @periods,
         refund_rates: rates
       })
     ), server}
  end

  @doc "Renders the report the tabs have selected."
  @impl Hologram.Page
  def template do
    ~HOLO"""
    <div class="heading">
      <h1>Reports</h1>
      <a class="button" href={export_link(@tab, @period)}>Export CSV</a>
    </div>

    <div class="tabs" role="group" aria-label="Report">
      {%for {tab, label} <- @tabs}
        <button
          id={tab_id(tab)}
          class={"tab " <> current(@tab == tab)}
          aria-pressed={to_string(@tab == tab)}
          aria-controls="report"
          $click={action: :show, params: %{tab: tab}}
        >{label}</button>
      {/for}
    </div>

    <div id="report" role="region" tabindex="-1" aria-labelledby={tab_id(@tab)}>

    {%if @tab != :refunds}
      <div class="toolbar">
        <label class="check">
          Period
          <select name="period" $change={command: :period}>
            {%for {days, label} <- @periods}
              <option value={days} selected={@period == days}>{label}</option>
            {/for}
          </select>
        </label>
        <p class="meta">{period_note(@tab)}</p>
      </div>
    {/if}

    {%if @tab == :selling}

      {%if @sales == []}
        <p class="empty">There is nothing in the catalog to report on.</p>
      {%else}
        <div class="scroller"><table>
          <thead>
            <tr>
              <th>Product</th><th>Category</th><th class="price">Units</th>
              <th class="price">Orders containing</th><th class="price">Revenue</th>
            </tr>
          </thead>
          <tbody>
            {%for sale <- @sales}
              <tr>
                <td>{sale.name}</td>
                <td>{Access.category(sale.category)}</td>
                <td class="price">{sale.units}</td>
                <td class="price">{sale.orders}</td>
                <td class="price">{Money.dollars(sale.revenue_cents)}</td>
              </tr>
            {/for}
          </tbody>
          <tfoot>
            <tr>
              <td>{@total.products} {Format.count_label(@total.products, "product", "products")}</td>
              <td></td>
              <td class="price">{@total.units}</td>
              <td class="price"></td>
              <td class="price">{Money.dollars(@total.revenue_cents)}</td>
            </tr>
          </tfoot>
        </table></div>
        <p class="meta">
          Across {@total.orders} paid {Format.count_label(@total.orders, "order", "orders")}. An
          order holding several products appears in the row of each of them.
        </p>
      {/if}
    {/if}

    {%if @tab == :refunds}
      <p class="meta">Every customer enrolled in the loyalty scheme, whether or not they have ordered.</p>
      {%if @refund_rates == []}
        <p class="empty">Nobody has registered yet.</p>
      {%else}
        <div class="scroller"><table>
          <thead>
            <tr>
              <th>Standing</th><th class="price">Customers</th>
              <th class="price">Of those, refunded</th><th class="price">Refund rate</th>
            </tr>
          </thead>
          <tbody>
            {%for rate <- @refund_rates}
              <tr>
                <td>{%if rate.vip?}VIP{%else}Standard{/if}</td>
                <td class="price">{rate.customers}</td>
                <td class="price">{rate.refunded_customers}</td>
                <td class="price">{percent(rate.refund_rate)}</td>
              </tr>
            {/for}
          </tbody>
        </table></div>
      {/if}
    {/if}

    {%if @tab == :lines}
      {%if @lines.entries == []}
        <p class="empty">Nothing has been bought in this period.</p>
      {%else}
        <div class="scroller"><table>
          <thead>
            <tr>
              <th>Placed</th><th>Order</th><th>Product</th><th class="price">Quantity</th>
              <th class="price">Line</th>
            </tr>
          </thead>
          <tbody>
            {%for line <- @lines.entries}
              <tr>
                <td>{line.placed}</td>
                <td class="reference">
                  <Link to={Pages.OrderPage, id: line.order_id}>{line.reference}</Link>
                </td>
                <td>{line.product}</td>
                <td class="price">{line.quantity}</td>
                <td class="price">{Money.dollars(line.line_total_cents)}</td>
              </tr>
            {/for}
          </tbody>
        </table></div>
        <p class="meta">
          The {length(@lines.entries)} most recent of {@lines.total}
          {Format.count_label(@lines.total, "line", "lines")}. The export holds every line in
          the period, with the customer, category, carrier and delivery date beside it.
        </p>
      {/if}
    {/if}

    {%if @tab == :delivery}
      {%if @delivery_times == []}
        <p class="empty">Nothing has been delivered yet.</p>
      {%else}
        <div class="scroller"><table>
          <thead>
            <tr>
              <th>Category</th><th class="price">Deliveries</th>
              <th class="price">Average working days to deliver</th>
            </tr>
          </thead>
          <tbody>
            {%for time <- @delivery_times}
              <tr>
                <td>{Access.category(time.category)}</td>
                <td class="price">{time.deliveries}</td>
                <td class="price">{time.average_days}</td>
              </tr>
            {/for}
          </tbody>
        </table></div>
      {/if}
    {/if}
    </div>
    """
  end

  @doc "What the period on screen covers, in the words of the report under it."
  @spec period_note(atom()) :: String.t()
  def period_note(:selling), do: "Paid orders only. An order counts from the day it was placed."

  def period_note(:lines), do: "Every line of every order, newest first."

  def period_note(_delivery),
    do: "Delivered orders only. An order counts from the day it was placed."

  @doc "A rate as the percentage a reader expects."
  @spec percent(float() | nil) :: String.t()
  def percent(nil), do: "-"
  def percent(rate), do: "#{round(rate * 100)}%"

  @doc "The extra class the tab in view carries."
  @spec current(boolean()) :: String.t()
  def current(true), do: "on"
  def current(false), do: ""

  @doc "Running the reports again over another period."
  @impl Hologram.Page
  def command(:period, params, server) do
    actor = get_stash(server, :actor)

    put_action(server, :reported, over(actor, params.event.value))
  end

  @doc "Swapping in the figures for a period, and moving between reports."
  @impl Hologram.Page
  def action(name, params, component)

  def action(:reported, params, component) do
    put_state(component, Map.delete(params, :event))
  end

  def action(:show, params, component), do: put_state(component, :tab, params.tab)

  @bounded Enum.map(@periods, &elem(&1, 0)) -- ["0"]

  @doc "How many days back a period covers, and nil for the whole history."
  @spec since_days(String.t()) :: pos_integer() | nil
  def since_days(period) when period in @bounded, do: String.to_integer(period)
  def since_days(_whole_history), do: nil

  defp over(actor, period) do
    since = since_days(period)

    %{
      period: if(period in Enum.map(@periods, &elem(&1, 0)), do: period, else: "0"),
      sales: sales(actor, since),
      total: total(actor, since),
      delivery_times: delivery_times(actor, since),
      lines: lines(actor, since)
    }
  end

  defp days(nil), do: "-"

  defp days(working_days), do: :erlang.float_to_binary(working_days, decimals: 1)

  defp lines(actor, since) do
    page =
      Reporting.export_order_lines!(%{since_days: since},
        actor: actor,
        query: [sort: [ordered_at: :desc, order_line_id: :desc]],
        page: [limit: @shown, count: true]
      )

    %{entries: Enum.map(page.results, &line/1), total: page.count}
  end

  defp line(row) do
    %{
      placed: Format.date(row.ordered_at),
      order_id: row.order_id,
      reference: row.reference,
      product: row.product_name,
      quantity: row.quantity,
      line_total_cents: row.line_total_cents
    }
  end

  defp sales(actor, since) do
    %{since_days: since}
    |> Reporting.product_sales!(actor: actor)
    |> Enum.map(&Map.take(&1, [:name, :category, :units, :orders, :revenue_cents]))
  end

  defp total(actor, since) do
    %{since_days: since}
    |> Reporting.sales_total!(actor: actor)
    |> List.first()
    |> Map.take([:products, :units, :orders, :revenue_cents])
  end

  defp refund_rates(actor) do
    %{}
    |> Reporting.refund_rates_by_standing!(actor: actor)
    |> Enum.map(&Map.take(&1, [:vip?, :customers, :refunded_customers, :refund_rate]))
  end

  defp delivery_times(actor, since) do
    %{since_days: since}
    |> Reporting.delivery_times_by_category!(actor: actor)
    |> Enum.map(fn row ->
      %{
        category: row.category,
        deliveries: row.deliveries,
        average_days: days(row.average_working_days)
      }
    end)
  end
end
