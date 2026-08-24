defmodule TowerOps.Pages.PromotionsPage do
  @moduledoc "The storewide discounts pricing applies on top of the catalog."

  use TowerOps.Page, section: :promotions

  alias Tower.Promotions
  alias TowerOps.Format
  alias TowerOps.Pages
  alias TowerOps.Problem
  alias TowerOps.Record

  route "/ops/promotions"
  layout TowerOps.Layout

  @doc "Loads every promotion, running or not."
  @impl Hologram.Page
  def init(_params, component, server) do
    actor = get_stash(server, :actor)

    {put_state(
       component,
       Map.merge(Chrome.state(actor, "Promotions"), %{
         promotions: promotions(actor),
         history: Record.of_kind(actor, :promotion),
         withdrawing: nil,
         problem: nil,
         notice: nil
       })
     ), server}
  end

  @doc "Renders the promotions."
  @impl Hologram.Page
  def template do
    ~HOLO"""
    <div class="heading">
      <h1>Promotions</h1>
      <Link to={Pages.NewPromotionPage} class="commit button">Create a promotion</Link>
    </div>

    <h2>
      Running and scheduled
      <span class="meta">{Format.count_label(length(@promotions), "1 promotion", "#{length(@promotions)} promotions")}</span>
    </h2>

    {%if @promotions == []}
      <p class="empty">Nothing is running, and nothing is scheduled.</p>
    {%else}
      <div class="scroller"><table>
        <thead>
          <tr>
            <th>Code</th><th>Category</th><th>Discount</th><th>Applies</th>
            <th>Started</th><th>Runs until</th><th>State</th><th>Withdraw</th>
          </tr>
        </thead>
        <tbody>
          {%for promotion <- @promotions}
            <tr>
              <td>{promotion.code}</td>
              <td>{covering(promotion.category)}</td>
              <td>{promotion.percent_off}% off</td>
              <td>{%if promotion.requires_code?}needs the code{%else}automatic{/if}</td>
              <td>{promotion.starts}</td>
              <td>{promotion.ends}</td>
              <td>{%if promotion.running?}Running{%else}Not running{/if}</td>
              <td>
                <button
                  aria-label={"Withdraw " <> promotion.code}
                  $click={action: :confirm, params: %{id: promotion.id}}
                >Withdraw</button>
              </td>
            </tr>
            {%if @withdrawing == promotion.id}
              <tr>
                <td class="spanning" colspan="8">
                  <div class="confirm wide">
                    <p>
                      Withdraw {promotion.code}? Prices go back up immediately, and the
                      promotion is gone. Bringing it back means creating it again.
                    </p>
                    <div class="actions">
                      <button
                        class="destroy"
                        aria-label={"Yes, withdraw " <> promotion.code}
                        $click={command: :withdraw, params: %{id: promotion.id}}
                      >Yes, withdraw</button>
                      <button $click={action: :cancel}>Cancel</button>
                    </div>
                  </div>
                </td>
              </tr>
            {/if}
          {/for}
        </tbody>
      </table></div>
    {/if}

    <h2>
      What has been done
      {%if @history.total > 0}
        <span class="meta">
          {Format.count_label(@history.total, "1 entry", "#{@history.total} entries")}
          {%if @history.total > length(@history.entries)}
            , showing the {length(@history.entries)} most recent
          {/if}
        </span>
      {/if}
    </h2>
    {%if @history.entries == []}
      <p class="empty">Nothing yet.</p>
    {%else}
      <div class="scroller"><table>
        <thead>
          <tr><th>When</th><th>Who</th><th>Promotion</th><th>What</th><th>Detail</th></tr>
        </thead>
        <tbody>
          {%for entry <- @history.entries}
            <tr>
              <td>{entry.at}</td>
              <td>{entry.by}<span class="role">{entry.role}</span></td>
              <td>{entry.subject}</td>
              <td>{entry.action}</td>
              <td>{entry.detail}</td>
            </tr>
          {/for}
        </tbody>
      </table></div>
    {/if}
    """
  end

  @doc "What a promotion applies to, as the table words it."
  @spec covering(String.t() | nil) :: String.t()
  def covering(nil), do: "everything"
  def covering(category), do: String.capitalize(category)

  @doc "Withdrawing a promotion that is on the table."
  @impl Hologram.Page
  def command(:withdraw, params, server) do
    actor = get_stash(server, :actor)

    with {:ok, promotion} <- Promotions.get_promotion(params.id, %{}, actor: actor),
         :ok <-
           promotion
           |> Promotions.withdraw_promotion(actor: actor)
           |> Record.kept(actor,
             subject_id: promotion.id,
             kind: :promotion,
             subject: promotion.code,
             action: "Withdrawn",
             detail: "#{promotion.percent_off}% off #{covering(promotion.category)}"
           ) do
      put_action(server, :reload,
        promotions: promotions(actor),
        notice: "#{promotion.code} withdrawn.",
        history: Record.of_kind(actor, :promotion)
      )
    else
      {:error, problem} -> put_action(server, :refused, problem: Problem.sentence(problem))
    end
  end

  @doc "Redrawing the table, asking before withdrawing, and reporting a refusal."
  @impl Hologram.Page
  def action(name, params, component)

  def action(:reload, params, component) do
    put_state(component,
      promotions: params.promotions,
      history: params.history,
      notice: params.notice,
      withdrawing: nil,
      problem: nil
    )
  end

  def action(:confirm, params, component), do: put_state(component, :withdrawing, params.id)

  def action(:cancel, _params, component), do: put_state(component, :withdrawing, nil)

  def action(:refused, params, component) do
    put_state(component, problem: params.problem)
  end

  defp promotions(actor) do
    %{}
    |> Promotions.list_promotions!(actor: actor, query: [load: [:running?]])
    |> Enum.map(fn promotion ->
      promotion
      |> Map.take([:id, :code, :category, :percent_off, :requires_code?, :running?])
      |> Map.merge(%{
        starts: Format.date(promotion.starts_at),
        ends: Format.date(promotion.ends_at)
      })
    end)
  end
end
