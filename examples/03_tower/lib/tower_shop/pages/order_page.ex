defmodule TowerShop.Pages.OrderPage do
  @moduledoc """
  One order in full: what was bought, what was charged, and where it has got to.

  Prices here are what was charged at the time, not what the catalog lists now.
  """

  use TowerShop.Page

  alias Tower.Api
  alias TowerShop.Chrome
  alias TowerShop.Format
  alias TowerShop.Pages

  route "/orders/:id"
  param :id, :string
  layout TowerShop.Layout

  @doc "Loads the order and its lines, both narrowed to this customer by the API."
  @impl Hologram.Page
  def init(params, component, server) do
    actor = get_stash(server, :actor)
    order = order(actor, params.id)

    {put_state(
       component,
       Map.merge(Chrome.state(server, title(order)), %{
         order: order,
         lines: lines(actor, order),
         reviewed: reviewed(actor),
         reviewer_name: suggested_name(actor),
         address: address(actor),
         error: nil
       })
     ), server}
  end

  @doc "Renders the order, or says it cannot be found."
  @impl Hologram.Page
  def template do
    ~HOLO"""
    {%if @order}
      {%if @order.confirmed?}
        <p class="notice">Thank you. Your order is confirmed and a receipt is on its way.</p>
      {/if}
      <h1>{@order.heading}</h1>
      <p class="meta">
        {@order.reference} · Placed {Format.date(@order.placed_at)}
      </p>
      {%if @error}<p class="error">{@error}</p>{/if}

      <ol class="trail">
        <li class={@order.placed_class} aria-current={@order.placed_now}>Placed</li>
        <li class={@order.packing_class} aria-current={@order.packing_now}>Packing</li>
        <li class={@order.sent_class} aria-current={@order.sent_now}>On its way</li>
        <li class={@order.delivered_class} aria-current={@order.delivered_now}>Delivered</li>
      </ol>

      <h2>What you bought</h2>
      <ul class="lines">
        {%for line <- @lines}
          <li class="line simple">
            <img src={line.image} alt={line.image_alt} />
            <div>
              <Link to={Pages.ProductPage, id: line.product_id}>{line.product_name}</Link>
              <span class="meta">{Format.count(line.quantity, "item")} · {Money.dollars(line.unit_price_cents)} each</span>
            </div>
            <span class="price">{Money.dollars(line.line_total_cents)}</span>
          </li>
        {/for}
      </ul>

      <div class="summary">
        <dl>
          <dt>Subtotal</dt>
          <dd>{Money.dollars(@order.payable_cents)}</dd>
          <dt>Delivery</dt>
          <dd>{%if @order.delivery_cents == 0}Free{%else}{Money.dollars(@order.delivery_cents)}{/if}</dd>
          {%if @order.refunded_cents > 0}
            <dt class="discount">Refunded</dt>
            <dd class="discount">−{Money.dollars(@order.refunded_cents)}</dd>
          {/if}
          <dt class="total">Paid</dt>
          <dd class="total">{Money.dollars(@order.charged_cents)}</dd>
        </dl>
        {%if @order.saving_cents > 0}
          <p class="saved">
            You saved {Money.dollars(@order.saving_cents)} against the list price.
          </p>
        {/if}
        <p class="meta">Includes GST of {Money.dollars(@order.gst_cents)}.</p>
      </div>

      <h2>Delivery</h2>
      {%if @address}<p>{@address}</p>{/if}
      {%if @order.refunded?}
        <p>This order has been refunded, so nothing is on its way.</p>
      {%else}
        {%if @order.shipment_status}
          <p>
            {@order.parcel_label} with {@order.carrier}. Tracking {@order.tracking_number}.
          </p>
        {%else}
          <p>
            We are packing it now. It should arrive {@order.arrival}. You will get an email
            with a tracking number when it leaves us.
          </p>
        {/if}
      {/if}
      <p class="meta">
        Something not right? <a href="mailto:help@tower.example">help@tower.example</a>
        or 1800 555 0134, quoting {@order.reference}.
      </p>

      {%if @order.delivered?}
        <h2>What did you think?</h2>
        <ul class="lines">
          {%for line <- @lines}
            <li class="line simple">
              <img src={line.image} alt={line.image_alt} />
              <div>
                <div>{line.product_name}</div>
                {%if @reviewed[line.product_id]}
                  <span class="rating">
                    <span class="stars">{Format.stars(@reviewed[line.product_id])}{%if Format.half?(@reviewed[line.product_id])}<span class="half">☆</span>{/if}<span class="unfilled">{Format.unfilled(@reviewed[line.product_id])}</span></span>
                    You rated this {@reviewed[line.product_id]} out of 5
                  </span>
                {%else}
                  <form $submit={command: :review, params: %{product_id: line.product_id}}>
                    <label>
                      Rating out of 5
                      <select name="rating" required>
                        <option value="5">5 · Excellent</option>
                        <option value="4">4 · Good</option>
                        <option value="3">3 · Fine</option>
                        <option value="2">2 · Poor</option>
                        <option value="1">1 · Bad</option>
                      </select>
                    </label>
                    <label>
                      Your review
                      <textarea name="comment" rows="3"></textarea>
                    </label>
                    <label>
                      Name to show
                      <span class="hint">
                        Shown with your review. We suggest a first name and initial.
                      </span>
                      <input name="reviewer_name" value={@reviewer_name} required />
                    </label>
                    <button type="submit" class="secondary">Leave a review</button>
                  </form>
                {/if}
              </div>
            </li>
          {/for}
        </ul>

        <h2>Something wrong?</h2>
        {%if @order.refund_status}
          <p class={@order.refund_class}>Your refund request is {@order.refund_status}.</p>
          {%if @order.refund_resolution}<p>{@order.refund_resolution}</p>{/if}
        {%else}
          <form $submit={command: :request_refund, params: %{order_id: @order.id}}>
            <label>
              Tell us what happened
              <textarea name="reason" rows="3" required></textarea>
            </label>
            <button type="submit" class="secondary">Request a refund</button>
          </form>
        {/if}
      {/if}
    {%else}
      <h1>We cannot find that order</h1>
      <p>We have no order here for you.</p>
      <p><Link to={Pages.OrderListPage} class="button primary">Your orders</Link></p>
    {/if}
    """
  end

  @doc "Asking for a refund, and reviewing something on the order."
  @impl Hologram.Page
  def command(name, params, server)

  def command(:review, params, server) do
    actor = get_stash(server, :actor)

    with {rating, ""} <- Integer.parse(to_string(params.event["rating"])),
         {:ok, _review} <-
           Api.leave_review(
             actor.customer_id,
             params.product_id,
             rating,
             %{comment: params.event["comment"], reviewer_name: params.event["reviewer_name"]},
             actor: actor
           ) do
      put_action(server, :reviewed, reviewed: reviewed(actor))
    else
      _refused -> put_action(server, :refused, message: "We could not save that review.")
    end
  end

  def command(:request_refund, params, server) do
    actor = get_stash(server, :actor)

    case Api.request_refund(params.order_id, params.event["reason"], %{}, actor: actor) do
      {:ok, order} ->
        put_action(server, :requested, order: summary(order))

      {:error, _error} ->
        put_action(server, :refused, message: "We could not raise that request.")
    end
  end

  @doc "Showing the raised request, the new review, and reporting a refusal."
  @impl Hologram.Page
  def action(name, params, component)

  def action(:requested, params, component), do: put_state(component, :order, params.order)
  def action(:reviewed, params, component), do: put_state(component, :reviewed, params.reviewed)
  def action(:refused, params, component), do: put_state(component, :error, params.message)

  defp title(nil), do: "Order not found"
  defp title(order), do: order.reference

  defp order(%{customer_id: nil}, _id), do: nil

  defp order(actor, id) do
    case Api.get_order(id, %{}, actor: actor, query: [load: [:progress, :partly_refunded?]]) do
      {:ok, nil} -> nil
      {:ok, order} -> summary(order)
      _other -> nil
    end
  end

  defp summary(order) do
    order
    |> Map.take([
      :id,
      :reference,
      :placed_at,
      :arrives_from,
      :arrives_to,
      :list_total_cents,
      :payable_cents,
      :saving_cents,
      :gst_cents,
      :delivery_cents,
      :total_cents,
      :charged_cents,
      :refunded_cents,
      :shipment_status,
      :carrier,
      :tracking_number,
      :refund_status,
      :refund_resolution,
      :progress,
      :partly_refunded?
    ])
    |> then(fn taken ->
      Map.merge(taken, trail(taken.progress))
      |> Map.merge(%{
        delivered?: taken.shipment_status == :delivered,
        parcel_label: parcel_label(taken.shipment_status),
        confirmed?: is_nil(taken.shipment_status) and taken.progress != :refunded,
        refunded?: taken.progress == :refunded,
        arrival: arrival(taken),
        refund_class: refund_class(taken.refund_status)
      })
    end)
  end

  defp trail(:refunded) do
    %{
      placed_class: "done",
      packing_class: "",
      sent_class: "",
      delivered_class: "",
      placed_now: false,
      packing_now: false,
      sent_now: false,
      delivered_now: false,
      status_label: "Refunded",
      heading: "Your order"
    }
  end

  defp trail(:delivered) do
    %{
      placed_class: "done",
      packing_class: "done",
      sent_class: "done",
      delivered_class: "done",
      placed_now: false,
      packing_now: false,
      sent_now: false,
      delivered_now: "step",
      status_label: "Delivered",
      heading: "Your order"
    }
  end

  defp trail(:shipped) do
    %{
      placed_class: "done",
      packing_class: "done",
      sent_class: "done",
      delivered_class: "",
      placed_now: false,
      packing_now: false,
      sent_now: "step",
      delivered_now: false,
      status_label: "On its way",
      heading: "Your order"
    }
  end

  defp trail(_pending) do
    %{
      placed_class: "done",
      packing_class: "done",
      sent_class: "",
      delivered_class: "",
      placed_now: false,
      packing_now: "step",
      sent_now: false,
      delivered_now: false,
      status_label: "Packing",
      heading: "Order confirmed"
    }
  end

  defp parcel_label(:delivered), do: "Delivered"
  defp parcel_label(:shipped), do: "On its way"
  defp parcel_label(_packing), do: "Packing"

  defp arrival(%{arrives_from: nil}), do: "shortly"

  defp arrival(order) do
    "between #{Format.date(order.arrives_from)} and #{Format.date(order.arrives_to)}"
  end

  defp refund_class(:approved), do: "notice"
  defp refund_class(:declined), do: "error"
  defp refund_class(_pending), do: "pending"

  defp address(%{customer_id: nil}), do: nil

  defp address(actor) do
    case Api.get_customer(actor.customer_id, %{}, actor: actor) do
      {:ok, %{shipping_address: address}} -> address
      _none -> nil
    end
  end

  defp suggested_name(%{customer_id: nil}), do: ""

  defp suggested_name(actor) do
    case Api.get_customer(actor.customer_id, %{}, actor: actor) do
      {:ok, %{name: name}} when is_binary(name) -> Format.byline(name)
      _none -> ""
    end
  end

  defp reviewed(%{customer_id: nil}), do: %{}

  defp reviewed(actor) do
    %{customer_id: actor.customer_id}
    |> Api.list_reviews!(actor: actor)
    |> Map.new(&{&1.product_id, &1.rating})
  end

  defp lines(%{customer_id: nil}, _id), do: []

  defp lines(_actor, nil), do: []

  defp lines(actor, order) do
    order.id
    |> Api.order_lines!(%{}, actor: actor)
    |> Enum.map(fn line ->
      line
      |> Map.take([
        :product_id,
        :product_name,
        :product_category,
        :quantity,
        :unit_price_cents,
        :line_total_cents,
        :image,
        :image_alt
      ])
    end)
  end
end
