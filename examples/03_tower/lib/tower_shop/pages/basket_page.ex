defmodule TowerShop.Pages.BasketPage do
  @moduledoc """
  What the visitor has chosen, priced as it stands now.

  Prices are a live quote rather than a promise: they move with the catalog, the
  customer's standing and any promotion until the basket is checked out.
  """

  use TowerShop.Page

  alias Tower.Api
  alias Tower.Text
  alias TowerShop.Basket
  alias TowerShop.Chrome
  alias TowerShop.Format
  alias TowerShop.Pages
  alias TowerShop.Refusal

  route "/basket"
  layout TowerShop.Layout

  @doc "Loads the basket, which is empty for a visitor with no anchor."
  @impl Hologram.Page
  def init(_params, component, server) do
    {put_state(
       component,
       Chrome.state(server, "Basket")
       |> Map.merge(basket(server))
       |> Map.merge(%{code_error: nil, problem: nil})
     ), server}
  end

  @doc "Renders the basket, its summary and the promo code field."
  @impl Hologram.Page
  def template do
    ~HOLO"""
    <h1>Your basket</h1>
    {%if @problem}<p class="error" role="alert">{@problem}</p>{/if}
    {%if @lines == []}
      <div class="empty">
        <p>Your basket is empty.</p>
        <Link to={Pages.ProductListPage} class="button primary">See all products</Link>
      </div>
    {%else}
      <div class="with-summary">
      <div>
      <ul class="lines">
        {%for line <- @lines}
          <li class="line">
            <img src={line.image} alt={line.image_alt} />
            <div>
              <Link to={Pages.ProductPage, id: line.product_id}>{line.product_name}</Link>
              <div class="unit">
                {%if line.discounted?}<span class="was">{Money.dollars(line.list_price_cents)}</span>{/if}
                {Money.dollars(line.unit_price_cents)} each
                {%if line.coded?}
                  <span class="tag">{line.promotion_code}</span>
                {/if}
              </div>
              <button
                class="quiet"
                $click={command: :remove, params: %{product_id: line.product_id}}
              >Remove</button>
            </div>
            <div class="quantity">
              <button
                aria-label={"Fewer " <> line.product_name}
                $click={command: :set_quantity, params: %{product_id: line.product_id, quantity: line.quantity - 1}}
              >−</button>
              <output>{line.quantity}</output>
              <button
                aria-label={"More " <> line.product_name}
                $click={command: :set_quantity, params: %{product_id: line.product_id, quantity: line.quantity + 1}}
              >+</button>
            </div>
            <span class="price total">{Money.dollars(line.line_total_cents)}</span>
          </li>
        {/for}
      </ul>

      <h2>Promo code</h2>
      {%if @code_error}<p class="error">{@code_error}</p>{/if}
      {%if @applied_code}
        <p class="notice">
          {@applied_code} applied, saving {Money.dollars(@saving_cents)}.
          <button class="quiet" $click={command: :clear_code}>Remove</button>
        </p>
      {%else}
        <form class="inline-form" $submit={command: :apply_code}>
          <label>
            Promo code
            <input name="code" value={@typed_code} $change={:typed, field: :typed_code} />
          </label>
          <span class="hint">Enter one if you have it.</span>
          <button type="submit" class="secondary">Apply</button>
        </form>
      {/if}
      </div>
      <div class="summary">
        <dl>
          <dt>Subtotal</dt>
          <dd>{Money.dollars(@payable_cents)}</dd>
          <dt>Delivery</dt>
          <dd>{%if @delivery_cents == 0}Free{%else}{Money.dollars(@delivery_cents)}{/if}</dd>
          <dt class="total">Total</dt>
          <dd class="total">{Money.dollars(@total_cents)}</dd>
        </dl>
        {%if @saving_cents > 0}
          <p class="saved">
            You saved {Money.dollars(@saving_cents)} against the list price.
          </p>
        {/if}
        {%if @to_free_delivery > 0}
          <p class="nearly">
            Spend {Money.dollars(@to_free_delivery)} more for free delivery.
          </p>
        {/if}
        <p><Link to={Pages.CheckoutPage} class="button primary primary-lg">Check out</Link></p>
        <p class="meta">{Format.count(@item_count, "item")} · GST included</p>
      </div>
      </div>

    {/if}
    """
  end

  @not_changed "We could not change that line."
  @not_removed "We could not take that out of your basket."

  @doc "Changing a line's quantity, removing one, and applying a promo code."
  @impl Hologram.Page
  def command(name, params, server)

  def command(:set_quantity, params, server) do
    actor = get_stash(server, :actor)

    case Api.put_basket_item(actor.customer_id, params.product_id, params.quantity, %{},
           actor: actor
         ) do
      {:ok, _line} -> reload(server)
      {:error, problem} -> refused(server, problem, @not_changed)
    end
  end

  def command(:remove, params, server) do
    actor = get_stash(server, :actor)

    case Api.remove_basket_item(actor.customer_id, params.product_id, %{}, actor: actor) do
      {:ok, _removed} -> reload(server)
      {:error, problem} -> refused(server, problem, @not_removed)
    end
  end

  def command(:clear_code, _params, server) do
    server |> delete_session(:promo_code) |> put_stash(:code, nil) |> reload()
  end

  def command(:apply_code, params, server) do
    code = params.event["code"] |> to_string() |> Text.typed() |> String.trim()
    actor = get_stash(server, :actor)

    cond do
      code == "" ->
        server |> delete_session(:promo_code) |> put_stash(:code, nil) |> reload()

      discounts_something?(actor, code) ->
        server |> put_session(:promo_code, code) |> put_stash(:code, code) |> reload()

      true ->
        put_action(server, :rejected,
          message: "That code does not apply to anything in your basket."
        )
    end
  end

  defp refused(server, problem, fallback) do
    put_action(server, :refused, message: Refusal.sentence(problem, fallback))
  end

  @doc "Redrawing the basket, reporting a code that did nothing, and keeping the field in step."
  @impl Hologram.Page
  def action(name, params, component)

  def action(:reload, params, component) do
    put_state(component, Map.merge(params, %{code_error: nil, problem: nil}))
  end

  def action(:refused, params, component) do
    put_state(component, :problem, params.message)
  end

  def action(:rejected, params, component) do
    put_state(component, :code_error, params.message)
  end

  def action(:typed, params, component) do
    put_state(component, params.field, params.event.value)
  end

  defp reload(server) do
    put_action(server, :reload, Map.merge(basket(server), Chrome.state(server, "Basket")))
  end

  defp discounts_something?(actor, code) do
    Basket.summary(actor, code).payable_cents < Basket.summary(actor, nil).payable_cents
  end

  defp basket(server) do
    actor = get_stash(server, :actor)
    code = get_stash(server, :code)
    summary = Basket.summary(actor, code)

    %{
      lines: Basket.lines(actor, code),
      item_count: summary.item_count,
      list_total_cents: summary.list_total_cents,
      payable_cents: summary.payable_cents,
      saving_cents: summary.saving_cents,
      delivery_cents: summary.delivery_cents,
      to_free_delivery: summary.to_free_delivery_cents,
      applied_code: code,
      typed_code: "",
      total_cents: summary.total_cents,
      code: code || ""
    }
  end
end
