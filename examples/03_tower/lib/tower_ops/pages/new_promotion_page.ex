defmodule TowerOps.Pages.NewPromotionPage do
  @moduledoc "The form that puts a discount on the storefront."

  use TowerOps.Page, section: :promotions

  alias Tower.Pricing
  alias Tower.Promotions
  alias TowerOps.Format
  alias TowerOps.Input
  alias TowerOps.Pages
  alias TowerOps.Problem
  alias TowerOps.Record
  alias Tower.Catalog.Categories

  route "/ops/promotions/new"
  layout TowerOps.Layout

  @blank %{code: "", category: "", percent_off: "", days: "30", requires_code?: false}

  @doc "Offers an empty form."
  @impl Hologram.Page
  def init(_params, component, server) do
    actor = get_stash(server, :actor)

    {put_state(
       component,
       Map.merge(Chrome.state(actor, "Create a promotion"), %{
         categories: Categories.all(),
         typed: @blank,
         proposed: nil,
         problem: nil
       })
     ), server}
  end

  @doc "Renders the form."
  @impl Hologram.Page
  def template do
    ~HOLO"""
    <p class="breadcrumb">
      <Link to={Pages.PromotionsPage}>Promotions</Link> / Create a promotion
    </p>
    <h1>Create a promotion</h1>
    <p class="lede">
      A promotion starts as soon as it is created. One that needs its code is invisible until
      a shopper types it; one that does not is applied to every basket and advertised on the
      storefront.
    </p>

    {%if @proposed}
      <div class="review">
        <p>
          Create {@proposed.code}? It takes {@proposed.percent_off}% off every
          {Pages.PromotionsPage.covering(@proposed.category)} product
          {%if @proposed.requires_code?}
            for shoppers who type the code
          {%else}
            in every basket, and the storefront advertises it
          {/if}
          until {@proposed.ends}. {@proposed.affected} are affected, and the cheapest of them
          drops to {Money.dollars(@proposed.lowest_cents)}.
        </p>
        <div class="actions">
          <button class="commit" $click={command: :announce, params: @proposed}>
            Yes, start it now
          </button>
          <button $click={action: :cancel}>Back to the form</button>
        </div>
      </div>
    {%else}
    <form class="stacked" $submit={command: :propose}>
      <div class="field">
        <label>
        Code
        <input name="code" placeholder="AUTUMN10" value={@typed.code} required />
        </label>
        <span class="hint">Letters and digits, as a shopper would type it.</span>
      </div>
      <div class="field">
        <label>
        Category
        <select name="category" required>
          <option value="">Choose</option>
          {%for category <- @categories}
            <option value={category} selected={@typed.category == category}>
              {Access.category(category)}
            </option>
          {/for}
        </select>
        </label>
        <span class="hint">The only products it applies to.</span>
      </div>
      <div class="field">
        <label>
        Percent off
        <input name="percent_off" type="number" min="1" max="100" value={@typed.percent_off} required />
        </label>
        <span class="hint">Between 1 and 100.</span>
      </div>
      <div class="field">
        <label>
        Days
        <input name="days" type="number" min="1" value={@typed.days} required />
        </label>
        <span class="hint">In days, from now.</span>
      </div>
      <label class="check">
        <input type="checkbox" name="requires_code" checked={@typed.requires_code?} />
        Only applies when the shopper types the code
      </label>
      <div class="actions">
        <button type="submit" class="commit">Review promotion</button>
        <Link to={Pages.PromotionsPage} class="button">Cancel</Link>
      </div>
    </form>
    {/if}
    """
  end

  @doc "Working out what the promotion would do, and then doing it."
  @impl Hologram.Page
  def command(name, params, server)

  def command(:propose, params, server) do
    actor = get_stash(server, :actor)

    with {:ok, percent_off} <- Input.whole(params.event["percent_off"], "Percent off"),
         {:ok, days} <- Input.whole(params.event["days"], "Days"),
         {:ok, priced} <- affected(actor, category(params), percent_off, days) do
      put_action(
        server,
        :proposed,
        Map.merge(priced, %{
          code: params.event["code"],
          category: category(params),
          percent_off: percent_off,
          requires_code?: params.event["requires_code"] == true,
          days: days
        })
      )
    else
      {:error, sentence} when is_binary(sentence) ->
        put_action(server, :refused, problem: sentence)

      {:error, problem} ->
        put_action(server, :refused, problem: Problem.sentence(problem))
    end
  end

  def command(:announce, params, server) do
    actor = get_stash(server, :actor)

    %{
      code: params.code,
      category: params.category,
      percent_off: params.percent_off,
      requires_code?: params.requires_code?,
      starts_at: DateTime.utc_now(),
      ends_at: params.ends_at
    }
    |> Promotions.announce_promotion(actor: actor)
    |> announced(actor, params)
    |> case do
      {:ok, _promotion} -> put_action(server, :announced)
      {:error, problem} -> put_action(server, :refused, problem: Problem.sentence(problem))
    end
  end

  defp category(params), do: params.event["category"]

  defp announced({:ok, promotion} = result, actor, params) do
    Record.kept(result, actor,
      subject_id: promotion.id,
      kind: :promotion,
      subject: params.code,
      action: "Created",
      detail: "#{params.percent_off}% off #{Pages.PromotionsPage.covering(params.category)}"
    )
  end

  defp announced(other, _actor, _params), do: other

  @doc "Going back to the list, or saying why there is nothing to go back to."
  @impl Hologram.Page
  def action(name, params, component)

  def action(:announced, _params, component), do: put_page(component, Pages.PromotionsPage)

  def action(:proposed, params, component) do
    proposed = Map.delete(params, :event)

    put_state(component, proposed: proposed, typed: Map.take(proposed, Map.keys(@blank)))
  end

  def action(:cancel, _params, component), do: put_state(component, :proposed, nil)

  def action(:refused, params, component) do
    put_state(component, problem: params.problem, proposed: nil)
  end

  defp affected(actor, category, percent_off, days) do
    case Pricing.preview_promotion(category, percent_off, days, %{}, actor: actor) do
      {:ok, [preview]} ->
        {:ok,
         %{
           affected:
             Format.count_label(preview.affected, "1 product", "#{preview.affected} products"),
           lowest_cents: preview.lowest_cents,
           ends_at: preview.ends_at,
           ends: Format.date(preview.ends_at)
         }}

      {:ok, []} ->
        {:ok, %{affected: "No products", lowest_cents: 0, ends_at: nil, ends: "-"}}

      {:error, problem} ->
        {:error, problem}
    end
  end
end
