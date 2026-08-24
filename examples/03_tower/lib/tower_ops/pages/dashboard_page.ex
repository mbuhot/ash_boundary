defmodule TowerOps.Pages.DashboardPage do
  @moduledoc "What this staff member has waiting for them."

  use TowerOps.Page

  alias Tower.Api
  alias TowerOps.Components.Icon
  alias Tower.Catalog
  alias Tower.Payments
  alias Tower.Promotions
  alias TowerOps.Format

  route "/ops"
  layout TowerOps.Layout

  @doc "Counts each queue this role may work."
  @impl Hologram.Page
  def init(_params, component, server) do
    actor = get_stash(server, :actor)
    sections = Access.sections_for(actor.role)
    workload = Enum.reduce(sections, %{}, &Map.merge(&2, waiting(&1, actor)))

    {put_state(
       component,
       Map.merge(Chrome.state(actor, "Operations"), %{
         role: actor.role,
         queues: Enum.map(sections, &queue(&1, workload)),
         attention: attention(sections, workload)
       })
     ), server}
  end

  @doc "Renders the queues."
  @impl Hologram.Page
  def template do
    ~HOLO"""
    <h1>Operations</h1>
    <p class="lede">Signed in as {Access.name(@role)}.</p>

    <div class="cards">
      {%for queue <- @queues}
        <Link to={Layout.page_for(queue.section)} class="card">
          <span class="mark"><Icon name={queue.section} /></span>
          <span class={"figure " <> queue.tone}>{queue.count}</span>
          <span class="label">{queue.label}</span>
          <span class="go">View →</span>
        </Link>
      {/for}
    </div>

    {%if @attention == []}
      <h2>Nothing needs your attention</h2>
      <p class="lede">Every queue you work is clear. Another role holds the rest.</p>
    {%else}
      <h2>
        Needs attention
        <span class="meta">
          {Format.count_label(length(@attention), "1 thing", "#{length(@attention)} things")}
        </span>
      </h2>
      <div class="scroller"><table>
        <thead><tr><th>What</th><th>Where</th></tr></thead>
        <tbody>
          {%for item <- @attention}
            <tr>
              <td>{item.what}</td>
              <td>
                <Link to={Layout.page_for(item.section)}>{Access.section(item.section)}</Link>
              </td>
            </tr>
          {/for}
        </tbody>
      </table></div>
    {/if}
    """
  end

  @counting [page: [limit: 1, count: true]]

  defp waiting(:shipments, actor) do
    %{shipments: counted(Api.list_unsent_orders(%{}, [actor: actor] ++ @counting))}
  end

  defp waiting(:refunds, actor) do
    %{refunds: counted(Payments.list_pending_refund_requests(%{}, [actor: actor] ++ @counting))}
  end

  defp waiting(:catalog, actor) do
    %{
      catalog: counted(Api.list_products(%{}, [actor: actor] ++ @counting)),
      catalog_low: counted(Catalog.list_low_stock_products(%{}, [actor: actor] ++ @counting))
    }
  end

  defp waiting(:promotions, actor) do
    %{promotions: counted(Promotions.list_running_promotions(%{}, [actor: actor] ++ @counting))}
  end

  defp waiting(:reports, actor) do
    %{reports: counted(Api.list_orders(%{}, [actor: actor] ++ @counting))}
  end

  defp counted({:ok, %Ash.Page.Offset{count: count}}), do: count
  defp counted(_refused), do: nil

  defp attention(sections, workload) do
    Enum.flat_map(sections, &needs(&1, workload))
  end

  defp needs(:shipments, %{shipments: nil}),
    do: [uncounted(:shipments, "Orders waiting to be sent")]

  defp needs(:shipments, %{shipments: 0}), do: []

  defp needs(:shipments, workload) do
    n = workload.shipments
    sent = Format.count_label(n, "paid order has", "paid orders have")

    [%{section: :shipments, what: "#{n} #{sent} not been sent"}]
  end

  defp needs(:refunds, %{refunds: nil}), do: [uncounted(:refunds, "Refund requests")]

  defp needs(:refunds, %{refunds: 0}), do: []

  defp needs(:refunds, workload) do
    n = workload.refunds
    waiting = Format.count_label(n, "refund request is", "refund requests are")

    [%{section: :refunds, what: "#{n} #{waiting} waiting on a decision"}]
  end

  defp needs(:catalog, %{catalog_low: nil}),
    do: [uncounted(:catalog, "Products nearly out of stock")]

  defp needs(:catalog, %{catalog_low: 0}), do: []

  defp needs(:catalog, workload) do
    n = workload.catalog_low
    products = Format.count_label(n, "product is", "products are")

    [%{section: :catalog, what: "#{n} #{products} nearly out of stock"}]
  end

  defp needs(_section, _workload), do: []

  defp uncounted(section, what) do
    %{section: section, what: "#{what} cannot be counted from this role"}
  end

  defp queue(:shipments, %{shipments: nil}),
    do: uncountable(:shipments, "orders waiting to be sent")

  defp queue(:shipments, workload) do
    waiting = workload.shipments

    %{
      section: :shipments,
      count: waiting,
      label: Format.count_label(waiting, "order waiting to be sent", "orders waiting to be sent"),
      tone: tone(waiting)
    }
  end

  defp queue(:refunds, %{refunds: nil}),
    do: uncountable(:refunds, "requests waiting to be settled")

  defp queue(:refunds, workload) do
    waiting = workload.refunds

    %{
      section: :refunds,
      count: waiting,
      label:
        Format.count_label(
          waiting,
          "request waiting to be settled",
          "requests waiting to be settled"
        ),
      tone: tone(waiting)
    }
  end

  defp queue(:catalog, %{catalog: nil}), do: uncountable(:catalog, "products listed")

  defp queue(:catalog, workload) do
    listed = workload.catalog

    %{
      section: :catalog,
      count: listed,
      label: Format.count_label(listed, "product listed", "products listed"),
      tone: "calm"
    }
  end

  defp queue(:promotions, %{promotions: nil}), do: uncountable(:promotions, "promotions running")

  defp queue(:promotions, workload) do
    running = workload.promotions

    %{
      section: :promotions,
      count: running,
      label: Format.count_label(running, "promotion running", "promotions running"),
      tone: "calm"
    }
  end

  defp queue(:reports, %{reports: nil}), do: uncountable(:reports, "orders to report on")

  defp queue(:reports, workload) do
    orders = workload.reports

    %{
      section: :reports,
      count: orders,
      label: Format.count_label(orders, "order to report on", "orders to report on"),
      tone: "calm"
    }
  end

  @busy_from 6

  defp uncountable(section, label) do
    %{section: section, count: "-", label: label <> ", not visible to this role", tone: "calm"}
  end

  defp tone(waiting) when waiting >= @busy_from, do: "busy"
  defp tone(_waiting), do: "calm"
end
