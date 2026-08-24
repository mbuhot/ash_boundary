defmodule TowerShop.Pages.AccountPage do
  @moduledoc """
  Where a visitor puts a name and an address to the basket they already have.

  There is no password here. Signing up attaches details to the anchor the visitor has
  been shopping as, so nothing they chose beforehand is lost.
  """

  use TowerShop.Page

  alias Tower.Api
  alias TowerShop.Chrome
  alias TowerShop.ContactForm
  alias TowerShop.Format
  alias TowerShop.Pages

  route "/account"
  layout TowerShop.Layout

  @doc "Loads whatever details this customer has already given, and what they have spent."
  @impl Hologram.Page
  def init(_params, component, server) do
    {put_state(
       component,
       Chrome.state(server, "Your details")
       |> Map.merge(ContactForm.for_server(server))
       |> Map.merge(standing(server))
       |> Map.put(:saved?, false)
       |> Map.put(:error, nil)
       |> Map.put(:forgetting?, false)
     ), server}
  end

  @doc "Renders the details form."
  @impl Hologram.Page
  def template do
    ~HOLO"""
    <h1>Your details</h1>
    <p class="lede">
      Saving these means you do not have to type them again at the checkout. We keep them on
      this device only.
    </p>

    {%if @vip?}
      <p class="notice">
        You are a VIP, which takes a further percentage off everything you buy.
      </p>
    {%else}
      {%if @order_count > 0}
        <p class="meta">{Format.count(@order_count, "order")} with us so far.</p>
      {/if}
    {/if}

    {%if @error}<p class="error" role="alert">{@error}</p>{/if}
    {%if @saved?}<p class="notice" role="status">Saved.</p>{/if}

    <form $submit={command: :save}>
      <fieldset>
        <legend>You</legend>
      <label>
        Full name
        <input name="name" value={@name} autocomplete="name" required
          $change={:typed, field: :name} />
      </label>
      <label>
        Email
        <input name="email" type="email" value={@email} autocomplete="email" required
          $change={:typed, field: :email} />
      </label>
      <label>
        Phone
        <span class="hint">Optional. The courier may need it.</span>
        <input name="phone" type="tel" value={@phone} autocomplete="tel"
          $change={:typed, field: :phone} />
      </label>
      </fieldset>

      <fieldset>
        <legend>Delivery address</legend>
      <label>
        Address
        <input name="address_line1" value={@address_line1} autocomplete="address-line1"
          $change={:typed, field: :address_line1} />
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
          <input name="city" value={@city} autocomplete="address-level2"
            $change={:typed, field: :city} />
        </label>
        <label>
          State
          <select name="state" autocomplete="address-level1" $change={:typed, field: :state}>
            <option value="">Choose</option>
            {%for state <- ~w(ACT NSW NT QLD SA TAS VIC WA)}
              <option value={state} selected={@state == state}>{state}</option>
            {/for}
          </select>
        </label>
        <label>
          Postcode
          <input name="postcode" value={@postcode} autocomplete="postal-code"
            inputmode="numeric" maxlength="4" $change={:typed, field: :postcode} />
        </label>
      </div>
      </fieldset>
      <button type="submit" class="primary">Save details</button>
    </form>

    <p class="meta"><Link to={Pages.OrderListPage}>See your orders</Link></p>

    <div class="panel">
      <h2>Forget me on this device</h2>
      <p>
        This clears the link between this browser and your details. Your basket and your order
        history go with it, and the next visit starts fresh.
      </p>
      <button class="quiet" $click={action: :confirm_forget} disabled={@forgetting?}>
        Forget my details
      </button>
      {%if @forgetting?}
        <div class="confirm">
          <p>
            Forget everything on this device? Your details, your basket and your order history
            go, and we cannot bring them back.
          </p>
          <button class="quiet" $click={command: :forget}>Yes, forget me</button>
          <button class="secondary" $click={action: :keep}>Keep my details</button>
        </div>
      {/if}
    </div>
    """
  end

  @doc "Attaching the submitted details to the visitor's anchor, and letting go of it."
  @impl Hologram.Page
  def command(name, params, server)

  def command(:save, params, server) do
    {server, actor} = TowerShop.Shopper.register(server)

    case Api.save_profile(actor.customer_id, ContactForm.to_profile(params.event), actor: actor) do
      {:ok, _profile} ->
        put_action(server, :saved)

      {:error, _problem} ->
        put_action(server, :refused,
          message: "We could not save that. Names and addresses cannot hold < or >."
        )
    end
  end

  def command(:forget, _params, server) do
    server
    |> delete_session(:customer_id)
    |> delete_session(:promo_code)
    |> put_action(:forgotten)
  end

  @doc "Confirming the details were kept, starting over, and keeping the form in step."
  @impl Hologram.Page
  def action(name, params, component)

  def action(:saved, _params, component),
    do: put_state(component, saved?: true, error: nil)

  def action(:refused, params, component),
    do: put_state(component, error: params.message, saved?: false)

  def action(:confirm_forget, _params, component), do: put_state(component, :forgetting?, true)

  def action(:keep, _params, component), do: put_state(component, :forgetting?, false)

  def action(:forgotten, _params, component), do: put_page(component, Pages.ProductListPage)

  def action(:typed, params, component) do
    component
    |> put_state(params.field, params.event.value)
    |> put_state(saved?: false, error: nil)
  end

  defp standing(server) do
    blank = %{vip?: false, order_count: 0}

    case get_stash(server, :actor) do
      %{customer_id: nil} ->
        blank

      actor ->
        case Api.get_customer(actor.customer_id, %{}, actor: actor) do
          {:ok, customer} when not is_nil(customer) ->
            %{vip?: customer.vip? || false, order_count: customer.order_count || 0}

          _none ->
            blank
        end
    end
  end
end
