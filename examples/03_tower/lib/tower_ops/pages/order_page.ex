defmodule TowerOps.Pages.OrderPage do
  @moduledoc "One order, and everything staff do to it."

  use TowerOps.Page

  alias TowerOps.Chrome

  alias Tower.Api
  alias Tower.Payments
  alias Tower.Shipping
  alias TowerOps.Format
  alias TowerOps.Input
  alias TowerOps.Pages
  alias TowerOps.Problem
  alias TowerOps.Record

  route "/ops/orders/:id"
  param :id, :string
  layout TowerOps.Layout

  @doc "Loads the order, its lines, its shipment and anything waiting on a decision."
  @impl Hologram.Page
  def init(params, component, server) do
    actor = get_stash(server, :actor)
    record = record(actor, params.id)

    {put_state(
       component,
       Map.merge(Map.merge(record, Chrome.state(actor, "Order")), %{
         id: params.id,
         may_ship?: Access.allows?(actor.role, :shipments),
         may_refund?: Access.allows?(actor.role, :refunds),
         parent: parent(actor, record),
         confirming: nil,
         problem: nil,
         notice: nil
       })
     ), server}
  end

  @doc "Renders the order."
  @impl Hologram.Page
  def template do
    ~HOLO"""
    <p class="breadcrumb">
      {%if @parent == :refunds}<Link to={Pages.RefundsPage}>Refunds</Link> / {/if}
      {%if @parent == :shipments}<Link to={Pages.ShipmentsPage}>Shipments</Link> / {/if}
      {@reference}
    </p>

    {%if @found?}
      <h1>{@reference}</h1>
      <p class="lede">{@customer} · placed {@placed}</p>

      <dl class="facts">
        <div><dt>Goods</dt><dd>{Money.dollars(@payable_cents)}</dd></div>
        <div><dt>Delivery</dt><dd>{Money.dollars(@delivery_cents)}</dd></div>
        <div><dt>Charged</dt><dd>{Money.dollars(@charged_cents)}</dd></div>
        <div><dt>Refunded</dt><dd>{Money.dollars(@refunded_cents)}</dd></div>
        <div><dt>Refundable</dt><dd>{Money.dollars(@outstanding_cents)}</dd></div>
        <div><dt>GST inside</dt><dd>{Money.dollars(@gst_cents)}</dd></div>
      </dl>

      <h2>
        What was bought
        <span class="meta">{Format.count_label(length(@lines), "1 line", "#{length(@lines)} lines")}</span>
      </h2>
      <div class="scroller"><table>
        <thead>
          <tr><th>Product</th><th class="price">Quantity</th><th class="price">Line</th></tr>
        </thead>
        <tbody>
          {%for line <- @lines}
            <tr>
              <td>{line.product_name}</td>
              <td class="price">{line.quantity}</td>
              <td class="price">{Money.dollars(line.line_total_cents)}</td>
            </tr>
          {/for}
        </tbody>
      </table></div>

      <h2>Delivery</h2>
      <dl class="facts">
        <div><dt>Send to</dt><dd>{@customer}</dd></div>
        <div>
          <dt>Address</dt>
          <dd>
            {%if @address_lines == []}
              {@shipping_address}
            {%else}
              {%for line <- @address_lines}<span class="line">{line}</span>{/for}
            {/if}
          </dd>
        </div>
        <div><dt>Phone</dt><dd>{@customer_phone}</dd></div>
      </dl>
      {%if @shipment_status}
        <dl class="facts">
          <div><dt>Carrier</dt><dd>{@carrier}</dd></div>
          <div><dt>Tracking</dt><dd>{@tracking_number}</dd></div>
          <div><dt>Status</dt><dd>{@status_label}</dd></div>
          <div><dt>Delivered</dt><dd>{@delivered}</dd></div>
        </dl>
        {%if @may_ship?}
          {%if @shipment_status == :pending}
            <button $click={command: :ship, params: %{id: @id}}>Mark on its way</button>
          {/if}
          {%if @shipment_status == :shipped}
            <button $click={command: :deliver, params: %{id: @id}}>Mark delivered</button>
          {/if}
        {/if}
      {%else}
        {%if @outstanding_cents > 0}
          {%if @may_ship?}
            {%if @postable?}
            <p class="lede">Paid and waiting to be sent.</p>
            <form class="stacked" $submit={command: :send, params: %{id: @id}}>
              <label>
                Carrier
                <select name="carrier" required>
                  <option value="">Choose</option>
                  {%for carrier <- @carriers}
                    <option value={carrier}>{carrier}</option>
                  {/for}
                </select>
              </label>
              <div class="field">
                <label>
                Tracking number
                <input
                  name="tracking_number"
                  placeholder="SBF1234567"
                  pattern={Pages.ShipmentsPage.tracking_pattern()}
                  title="Three capital letters then seven digits, as on the carrier's label."
                  required
                />
                </label>
                <span class="hint">Three capital letters then seven digits, as on the label.</span>
              </div>
              <button type="submit" class="commit">Book a label</button>
            </form>
            {%else}
              <p class="banner problem">
                This address has no suburb or postcode, so no carrier will take it. The
                customer can add them on their account page.
              </p>
            {/if}
          {%else}
            <p class="lede">
              Paid. No dispatch is recorded here, and this role does not work shipments.
            </p>
          {/if}
        {%else}
          {%if @refunded?}
            <p class="lede">
              This order has been refunded, so there is nothing to send.
            </p>
          {%else}
            <p class="lede">Nobody has paid for this order, so there is nothing to send.</p>
          {/if}
        {/if}
      {/if}

      <h2>Money back</h2>
      {%if @request}
        <p class="lede">
          {@customer} asked on {@request.asked}: {@request.reason}
        </p>
        {%if @may_refund?}
          {%if @confirming == :approve}
            <div class="confirm">
              <p>
                Refund {@customer}? The money leaves immediately and this cannot be undone
                here. The order's lines are listed above if only part of it is at fault.
              </p>
              <form $submit={command: :settle, params: %{id: @id, outcome: :approved}}>
                <div class="field">
                  <label>
                    Refund
                    <input
                      class="money"
                      name="amount"
                      type="number"
                      step="0.01"
                      min="0.01"
                      max={@outstanding}
                      value={@typed_amount}
                      aria-invalid={@amount_problem != nil}
                      aria-describedby="refund-amount-note"
                      required
                    />
                  </label>
                  {%if @amount_problem}
                    <span class="wrong" id="refund-amount-note" role="alert">{@amount_problem}</span>
                  {%else}
                    <span class="hint" id="refund-amount-note">
                      Up to {Money.dollars(@outstanding_cents)}. Lower it to refund part of the
                      order.
                    </span>
                  {/if}
                </div>
                <div class="field">
                  <label class="wide">
                    What to tell them
                    <textarea name="resolution" rows="2" required></textarea>
                  </label>
                </div>
                <div class="actions">
                  <button type="submit" class="destroy">Yes, refund it</button>
                  <button type="button" $click={action: :cancel}>Cancel</button>
                </div>
              </form>
            </div>
          {%else}
            {%if @confirming == :decline}
              <div class="confirm">
                <p>Decline this request? {@customer} is told, and no money moves.</p>
                <form $submit={command: :settle, params: %{id: @id, outcome: :declined}}>
                  <label class="wide">
                    Reason for declining
                    <textarea name="resolution" rows="2" required></textarea>
                  </label>
                  <div class="actions">
                    <button type="submit" class="destroy">Yes, decline it</button>
                    <button type="button" $click={action: :cancel}>Cancel</button>
                  </div>
                </form>
              </div>
            {%else}
              <div class="actions">
                <button
                  class="commit"
                  $click={action: :confirm, params: %{step: :approve}}
                >Refund {Money.dollars(@outstanding_cents)}</button>
                <button $click={action: :confirm, params: %{step: :decline}}>Decline</button>
              </div>
            {/if}
          {/if}
        {%else}
          <p class="meta">A returns handler settles this.</p>
        {/if}
      {%else}
        {%if @outstanding_cents > 0}
          {%if @may_refund?}
            {%if @confirming == :give_back}
              <div class="confirm">
                <p>
                  Give {@customer} back the amount below? Nobody asked for this, and the
                  money leaves immediately.
                </p>
                <form $submit={command: :refund, params: %{id: @id}}>
                  <div class="field">
                    <label>
                      Amount
                      <input
                        class="money"
                        name="amount"
                        type="number"
                        step="0.01"
                        min="0.01"
                        max={@outstanding}
                        value={@typed_amount}
                        aria-invalid={@amount_problem != nil}
                        aria-describedby="give-back-note"
                        required
                      />
                    </label>
                    {%if @amount_problem}
                      <span class="wrong" id="give-back-note" role="alert">{@amount_problem}</span>
                    {%else}
                      <span class="hint" id="give-back-note">
                        Up to {Money.dollars(@outstanding_cents)}.
                      </span>
                    {/if}
                  </div>
                  <label>
                    Reason
                    <select name="reason" required>
                      <option value="">Choose</option>
                      <option value="Arrived damaged">Arrived damaged</option>
                      <option value="Not as described">Not as described</option>
                      <option value="Sent in error">Sent in error</option>
                      <option value="Goodwill">Goodwill</option>
                    </select>
                  </label>
                  <div class="actions">
                    <button type="submit" class="destroy">Yes, refund it</button>
                    <button type="button" $click={action: :cancel}>Cancel</button>
                  </div>
                </form>
              </div>
            {%else}
              <p class="lede">Nobody has asked for money back on this order.</p>
              <button $click={action: :confirm, params: %{step: :give_back}}>Give money back</button>
            {/if}
          {%else}
            <p class="meta">A returns handler gives money back.</p>
          {/if}
        {%else}
          <p class="lede">Everything charged on this order has been given back.</p>
        {/if}
      {/if}
      <h2>
        What has been done to it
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
        <p class="empty">Nothing since it was placed.</p>
      {%else}
        <div class="scroller"><table>
          <thead>
            <tr><th>When</th><th>Who</th><th>What</th><th>Detail</th></tr>
          </thead>
          <tbody>
            {%for entry <- @history.entries}
              <tr>
                <td>{entry.at}</td>
                <td>{entry.by}<span class="role">{entry.role}</span></td>
                <td>{entry.action}</td>
                <td>{entry.detail}</td>
              </tr>
            {/for}
          </tbody>
        </table></div>
      {/if}
    {%else}
      <h1>No such order</h1>
      <p>Nothing here carries that reference.</p>
      <p><Link to={Pages.ShipmentsPage} class="button">Back to shipments</Link></p>
    {/if}
    """
  end

  @doc "Sending the order, advancing it, and moving money back."
  @impl Hologram.Page
  def command(name, params, server)

  def command(:send, params, server) do
    actor = get_stash(server, :actor)

    %{
      order_id: params.id,
      carrier: params.event["carrier"],
      tracking_number: params.event["tracking_number"]
    }
    |> Shipping.ship_order(actor: actor)
    |> Record.kept(actor,
      subject_id: params.id,
      kind: :order,
      subject: reference(actor, params.id),
      action: "Label made",
      detail: "#{params.event["carrier"]}, #{params.event["tracking_number"]}"
    )
    |> settled(server, actor, params.id, "Label made.")
  end

  def command(:ship, params, server) do
    actor = get_stash(server, :actor)

    with {:ok, shipment} <- shipment(actor, params.id),
         {:ok, _shipped} <-
           shipment
           |> Shipping.mark_shipped(%{}, actor: actor)
           |> Record.kept(actor,
             subject_id: params.id,
             kind: :order,
             subject: reference(actor, params.id),
             action: "On its way",
             detail: shipment.carrier
           ) do
      reload(server, actor, params.id, "Marked as on its way.")
    else
      problem -> refused(server, problem)
    end
  end

  def command(:deliver, params, server) do
    actor = get_stash(server, :actor)

    with {:ok, shipment} <- shipment(actor, params.id),
         {:ok, _delivered} <-
           shipment
           |> Shipping.mark_delivered(%{}, actor: actor)
           |> Record.kept(actor,
             subject_id: params.id,
             kind: :order,
             subject: reference(actor, params.id),
             action: "Delivered",
             detail: shipment.carrier
           ) do
      reload(server, actor, params.id, "Marked as delivered.")
    else
      problem -> refused(server, problem)
    end
  end

  def command(:settle, params, server) do
    actor = get_stash(server, :actor)

    with {:ok, cents} <- amount(params.event["amount"]),
         {:ok, request} <- pending(actor, params.id),
         {:ok, _settled} <-
           request.id
           |> Payments.settle_refund_request(
             params.outcome,
             %{
               resolution: params.event["resolution"],
               amount_cents: cents
             },
             actor: actor
           )
           |> Record.kept(actor,
             subject_id: params.id,
             kind: :order,
             subject: reference(actor, params.id),
             action: settled_as(params.outcome),
             detail: params.event["resolution"]
           ) do
      reload(server, actor, params.id, "#{settled_as(params.outcome)}.")
    else
      {:error, sentence} when is_binary(sentence) ->
        said(server, sentence, true, params.event["amount"])

      problem ->
        refused(server, problem, params.event["amount"])
    end
  end

  def command(:refund, params, server) do
    actor = get_stash(server, :actor)

    case amount(params.event["amount"]) do
      {:error, sentence} ->
        said(server, sentence, true, params.event["amount"])

      {:ok, given} ->
        %{order_id: params.id, amount_cents: given, reason: params.event["reason"]}
        |> Payments.refund_order(actor: actor)
        |> Record.kept(actor,
          subject_id: params.id,
          kind: :order,
          subject: reference(actor, params.id),
          action: "Refunded",
          detail: "#{Money.dollars(given)}, #{params.event["reason"]}"
        )
        |> settled(server, actor, params.id, "Refunded.", params.event["amount"])
    end
  end

  @doc "Redrawing after a change, asking before money moves, and reporting a refusal."
  @impl Hologram.Page
  def action(name, params, component)

  def action(:reloaded, params, component) do
    put_state(component, Map.merge(Map.delete(params, :event), %{confirming: nil, problem: nil}))
  end

  def action(:confirm, params, component) do
    put_state(component, confirming: params.step, problem: nil)
  end

  def action(:cancel, _params, component) do
    put_state(component, confirming: nil, problem: nil)
  end

  def action(:refused, params, component) do
    put_state(component,
      problem: nil,
      notice: nil,
      amount_problem: params.problem,
      typed_amount: typed(params, component)
    )
  end

  def action(:refused_outright, params, component) do
    put_state(component, problem: params.problem, notice: nil, amount_problem: nil)
  end

  defp typed(%{typed_amount: amount}, _component) when is_binary(amount) and amount != "",
    do: amount

  defp typed(_params, component), do: component.state.typed_amount

  defp settled(result, server, actor, id, notice, typed_amount \\ nil)

  defp settled({:ok, _record}, server, actor, id, notice, _typed) do
    reload(server, actor, id, notice)
  end

  defp settled(problem, server, _actor, _id, _notice, typed) do
    refused(server, problem, typed)
  end

  defp settled_as(:approved), do: "Refunded"
  defp settled_as(:declined), do: "Declined"

  defp parent(actor, record) do
    cond do
      record.request && Access.allows?(actor.role, :refunds) -> :refunds
      Access.allows?(actor.role, :shipments) -> :shipments
      Access.allows?(actor.role, :refunds) -> :refunds
      true -> nil
    end
  end

  defp reference(actor, id) do
    case Api.get_order(id, %{}, actor: actor) do
      {:ok, order} when not is_nil(order) -> order.reference
      _none -> "Order"
    end
  end

  defp reload(server, actor, id, notice) do
    put_action(server, :reloaded, Map.put(record(actor, id), :notice, notice))
  end

  defp refused(server, problem, typed_amount \\ nil)

  defp refused(server, {:error, problem}, typed_amount) do
    said(server, Problem.sentence(problem), Problem.about_amount?(problem), typed_amount)
  end

  defp refused(server, _other, typed_amount) do
    said(server, "That could not be done just now.", false, typed_amount)
  end

  defp said(server, problem, true, typed_amount) do
    put_action(server, :refused, problem: problem, typed_amount: typed_amount)
  end

  defp said(server, problem, false, _typed_amount) do
    put_action(server, :refused_outright, problem: problem)
  end

  defp shipment(actor, order_id) do
    case Shipping.shipment_for_order(order_id, %{}, actor: actor, not_found_error?: false) do
      {:ok, shipment} when not is_nil(shipment) -> {:ok, shipment}
      _none -> {:error, :no_shipment}
    end
  end

  defp pending(actor, order_id) do
    opts = [actor: actor, not_found_error?: false]

    case Payments.pending_refund_request_for_order(order_id, %{}, opts) do
      {:ok, request} when not is_nil(request) -> {:ok, request}
      _none -> {:error, :no_request}
    end
  end

  defp amount(nil), do: {:ok, nil}
  defp amount(""), do: {:ok, nil}
  defp amount(dollars), do: Input.money(dollars, "Refund")

  @blank %{
    found?: false,
    reference: "Order",
    customer: "-",
    shipping_address: "-",
    customer_phone: "-",
    postable?: false,
    refunded?: false,
    address_lines: [],
    gst_cents: 0,
    placed: "-",
    payable_cents: 0,
    delivery_cents: 0,
    charged_cents: 0,
    refunded_cents: 0,
    outstanding_cents: 0,
    outstanding: "0.00",
    typed_amount: "0.00",
    amount_problem: nil,
    shipment_status: nil,
    status_label: "-",
    carrier: "-",
    tracking_number: "-",
    delivered: "-",
    lines: [],
    request: nil,
    carriers: [],
    history: %{entries: [], total: 0}
  }

  defp record(actor, id) do
    case Api.get_order(id, %{}, actor: actor, query: [load: [:postable?, :refunded?]]) do
      {:ok, order} when not is_nil(order) ->
        Map.put(described(order, actor), :history, Record.history(actor, id))

      _none ->
        @blank
    end
  end

  defp described(order, actor) do
    order
    |> Map.take([
      :payable_cents,
      :delivery_cents,
      :charged_cents,
      :refunded_cents,
      :outstanding_cents,
      :shipment_status,
      :carrier,
      :tracking_number,
      :gst_cents
    ])
    |> Map.merge(%{
      found?: true,
      reference: order.reference,
      customer: order.customer_name || "Name not given",
      postable?: order.postable?,
      refunded?: order.refunded?,
      address_lines: Format.lines(order.shipping_address),
      shipping_address: order.shipping_address || "No address on file",
      customer_phone: order.customer_phone || "No phone on file",
      placed: Format.date(order.placed_at),
      delivered: Format.date(order.delivered_at),
      status_label: Pages.ShipmentsPage.label(order.shipment_status),
      outstanding: Money.plain(order.outstanding_cents),
      typed_amount: Money.plain(order.outstanding_cents),
      amount_problem: nil,
      carriers: Pages.ShipmentsPage.carriers(),
      lines: lines(actor, order.id),
      request: request(actor, order.id)
    })
  end

  defp lines(actor, order_id) do
    order_id
    |> Api.order_lines!(%{}, actor: actor)
    |> Enum.map(&Map.take(&1, [:id, :product_name, :quantity, :line_total_cents]))
  end

  defp request(actor, order_id) do
    case pending(actor, order_id) do
      {:ok, found} -> %{asked: Format.date(found.requested_at), reason: found.reason}
      _none -> nil
    end
  end
end
