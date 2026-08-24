defmodule TowerShop.Pages.CheckoutPage do
  @moduledoc """
  The last look before paying: what is being bought, where it is going, and how.

  One submit does the lot. Nothing is charged until it succeeds, and nothing can be
  charged without a delivery address.
  """

  use TowerShop.Page

  alias Tower.Api
  alias TowerShop.Basket
  alias TowerShop.Chrome
  alias TowerShop.ContactForm
  alias TowerShop.Format
  alias TowerShop.Pages

  route "/checkout"
  layout TowerShop.Layout

  @doc "Loads the basket and whatever details the customer has already given."
  @impl Hologram.Page
  def init(_params, component, server) do
    {put_state(
       component,
       Chrome.state(server, "Checkout")
       |> Map.merge(order(server, "standard"))
       |> Map.merge(ContactForm.for_server(server))
       |> Map.merge(%{delivery: "standard", methods: methods(server), error: nil})
     ), server}
  end

  @doc "Renders the summary, the delivery details and the payment fields."
  @impl Hologram.Page
  def template do
    ~HOLO"""
    <h1>Checkout</h1>
    <div role="alert">
      {%if @error}<p class="error">{@error}</p>{/if}
    </div>

    {%if @lines == []}
      <div class="empty">
        <p>Your basket is empty, so there is nothing to pay for.</p>
        <Link to={Pages.ProductListPage} class="button primary">See all products</Link>
      </div>
    {%else}
      <p class="meta"><Link to={Pages.BasketPage}>Change what is in your basket</Link></p>
      <ul class="lines">
        {%for line <- @lines}
          <li class="line simple">
            <img src={line.image} alt={line.image_alt} />
            <div>
              <div>{line.product_name}</div>
              <span class="meta">{Format.count(line.quantity, "item")} · {Money.dollars(line.unit_price_cents)} each</span>
            </div>
            <span class="price">{Money.dollars(line.line_total_cents)}</span>
          </li>
        {/for}
      </ul>

      <form class="checkout" $submit={command: :pay}>
        <div class="fields">
        <fieldset>
          <legend>Delivery</legend>
          {%for method <- @methods}
            <label class="choice">
              <input
                type="radio"
                name="delivery"
                value={method.id}
                checked={@delivery == method.id}
                $change={command: :choose_delivery, params: %{delivery: method.id}}
              />
              <span>
                <strong>{method.name}</strong>
                <span class="hint">{method.detail}</span>
              </span>
              <span class="price">
                {%if method.cents == 0}Free{%else}{Money.dollars(method.cents)}{/if}
              </span>
            </label>
          {/for}
        </fieldset>

        <fieldset>
          <legend>Delivery address</legend>
          <p class="hint">We ship within Australia.</p>
          <label>
            Full name
            <input name="name" value={@name} autocomplete="name" required
              $change={:typed, field: :name} />
          </label>
          <label>
            Email
            <span class="hint">For your receipt and delivery updates.</span>
            <input name="email" type="email" value={@email} autocomplete="email" required
              $change={:typed, field: :email} />
          </label>
          <label>
            Phone
            <span class="hint">Optional. The courier may need it.</span>
            <input name="phone" type="tel" value={@phone} autocomplete="tel"
              $change={:typed, field: :phone} />
          </label>
          <label>
            Address
            <input name="address_line1" value={@address_line1} autocomplete="address-line1"
              required $change={:typed, field: :address_line1} />
          </label>
          <label>
            Apartment, suite, etc
            <span class="hint">Optional</span>
            <input name="address_line2" value={@address_line2} autocomplete="address-line2"
              $change={:typed, field: :address_line2} />
          </label>
          <div class="row">
            <label>
              Suburb or city
              <input name="city" value={@city} autocomplete="address-level2" required
                $change={:typed, field: :city} />
            </label>
            <label>
              State
              <select name="state" autocomplete="address-level1" required
                $change={:typed, field: :state}>
                <option value="">Choose</option>
                {%for state <- ~w(ACT NSW NT QLD SA TAS VIC WA)}
                  <option value={state} selected={@state == state}>{state}</option>
                {/for}
              </select>
            </label>
            <label>
              Postcode
              <input name="postcode" value={@postcode} autocomplete="postal-code"
                inputmode="numeric" maxlength="4" required
                $change={:typed, field: :postcode} />
            </label>
          </div>
          <label class="check">
            <input
              type="checkbox"
              name="billing_same"
              checked={@billing_same}
              $change={:toggled_billing}
            />
            Billing address is the same as delivery
          </label>
          {%if @billing_same == false}
            <label>
              Billing address
              <input name="billing_address" value={@billing_address}
                $change={:typed, field: :billing_address} />
            </label>
          {/if}
        </fieldset>

        <fieldset>
          <legend>Payment (demonstration)</legend>
          <p class="info">
            This is a demonstration. Nothing is charged and no card details leave this page.
            Use 4242 4242 4242 4242 rather than a real card.
          </p>
          <label>
            Name on card
            <input name="card_name" autocomplete="off" required />
          </label>
          <label>
            Card number
            <input name="card_number" inputmode="numeric" autocomplete="off"
              maxlength="19" placeholder="4242 4242 4242 4242" required />
          </label>
          <div class="pair">
            <label>
              Expiry
              <input name="card_expiry" autocomplete="off" inputmode="numeric"
                maxlength="5" placeholder="MM/YY" required />
            </label>
            <label>
              Security code
              <input name="card_cvc" inputmode="numeric" autocomplete="off"
                maxlength="4" placeholder="123" required />
            </label>
          </div>

        </fieldset>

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
          <p>
            <button type="submit" class="primary primary-lg">
              Pay {Money.dollars(@total_cents)}
            </button>
          </p>
          {%if @saving_cents > 0}
            <p class="saved">
              You saved {Money.dollars(@saving_cents)} against the list price.
            </p>
          {/if}
          <p class="meta">GST included. You can cancel or return within 30 days.</p>
        </div>
      </form>
    {/if}
    """
  end

  @doc "Choosing how it is sent, and paying for the lot."
  @impl Hologram.Page
  def command(name, params, server)

  def command(:choose_delivery, params, server) do
    put_action(
      server,
      :delivery_chosen,
      Map.put(order(server, params.delivery), :delivery, params.delivery)
    )
  end

  def command(:pay, params, server) do
    {server, actor} = TowerShop.Shopper.register(server)
    fields = params.event

    cond do
      Basket.summary(actor, get_stash(server, :code)).line_count == 0 ->
        put_action(server, :refused, message: "Your basket is empty.")

      blank?(fields["address_line1"]) or blank?(fields["city"]) or blank?(fields["postcode"]) ->
        put_action(server, :refused, message: "We need a full delivery address before paying.")

      true ->
        save_and_pay(server, actor, fields)
    end
  end

  @doc "Redrawing after a delivery choice, leaving for the order, and reporting a refusal."
  @impl Hologram.Page
  def action(name, params, component)

  def action(:delivery_chosen, params, component) do
    put_state(component, params)
  end

  def action(:paid, params, component) do
    put_page(component, Pages.OrderPage, id: params.order_id)
  end

  def action(:refused, params, component) do
    put_state(component, :error, params.message)
  end

  def action(:typed, params, component) do
    put_state(component, params.field, params.event.value)
  end

  def action(:toggled_billing, params, component) do
    put_state(component, :billing_same, params.event.value)
  end

  defp save_and_pay(server, actor, fields) do
    case Api.save_profile(actor.customer_id, ContactForm.to_profile(fields), actor: actor) do
      {:ok, _customer} -> pay(server, actor, fields)
      {:error, _problem} -> put_action(server, :refused, message: refused_details())
    end
  end

  defp refused_details,
    do: "We could not save those details. Names and addresses cannot hold < or >."

  defp pay(server, actor, fields) do
    case Api.checkout(
           actor.customer_id,
           %{code: get_stash(server, :code), delivery: fields["delivery"]},
           actor: actor
         ) do
      {:ok, order} ->
        server |> delete_session(:promo_code) |> put_action(:paid, order_id: order.id)

      {:error, _error} ->
        put_action(server, :refused, message: "We could not take payment. Nothing was charged.")
    end
  end

  # Reaching into the shipping domain is not allowed
  # defp methods(_server), do: Tower.Shipping.Rates.methods()
  defp methods(server) do
    case get_stash(server, :actor) do
      %{customer_id: nil} ->
        []

      actor ->
        case Api.delivery_options(actor.customer_id, %{code: get_stash(server, :code)},
               actor: actor
             ) do
          {:ok, methods} -> methods
          {:error, _problem} -> []
        end
    end
  end

  defp blank?(value), do: is_nil(value) or String.trim(value) == ""

  defp order(server, delivery) do
    actor = get_stash(server, :actor)
    code = get_stash(server, :code)
    summary = Basket.summary(actor, code, delivery)

    %{
      lines: Basket.lines(actor, code),
      list_total_cents: summary.list_total_cents,
      payable_cents: summary.payable_cents,
      saving_cents: summary.saving_cents,
      delivery_cents: summary.delivery_cents,
      total_cents: summary.total_cents,
      code: code
    }
  end
end
