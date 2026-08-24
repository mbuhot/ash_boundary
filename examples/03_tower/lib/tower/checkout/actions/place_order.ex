defmodule Tower.Checkout.Actions.PlaceOrder do
  @moduledoc "Implements `Tower.Checkout.Basket.place_order/3`."

  use Ash.Resource.Actions.Implementation

  alias Tower.Accounts
  alias Tower.Audit
  alias Tower.Core
  alias Tower.Money
  alias Tower.Payments
  alias Tower.Pricing
  alias Tower.Shipping.Rates

  @doc "Prices the basket, records the order at those prices, and charges for it."
  @impl true
  def run(input, _opts, context) do
    customer_id = input.arguments.customer_id
    items = input.arguments.items

    quotes =
      customer_id
      |> Pricing.quote_for_customer!(%{code: input.arguments[:code]}, scope: context)
      |> Map.new(&{&1.product_id, &1})

    lines_cents = Enum.reduce(items, 0, &(&2 + &1.quantity * quoted(quotes, &1).payable_cents))
    delivery_cents = Rates.cost(input.arguments[:delivery], lines_cents)

    order = Core.create_order!(customer_id, %{delivery_cents: delivery_cents}, scope: context)

    captured(customer_id, order.id, context)

    payable_cents =
      Enum.reduce(items, 0, fn item, total ->
        quote_for_item = Map.fetch!(quotes, item.product_id)

        Core.add_order_line!(
          order.id,
          item.product_id,
          item.quantity,
          quote_for_item.payable_cents,
          %{list_price_cents: quote_for_item.list_price_cents},
          scope: context
        )

        total + item.quantity * quote_for_item.payable_cents
      end)

    charged_cents = payable_cents + delivery_cents

    Payments.charge_order!(
      %{order_id: order.id, amount_cents: charged_cents},
      scope: context
    )

    placed = Core.get_order!(order.id, %{}, scope: context, query: [load: :reference])

    noted(context, placed, "Placed", lines(length(items)))
    noted(context, placed, "Charged", Money.dollars(charged_cents))

    {:ok, placed}
  end

  defp quoted(quotes, item), do: Map.fetch!(quotes, item.product_id)

  defp lines(1), do: "1 line"
  defp lines(count), do: "#{count} lines"

  # Where the parcel goes is a fact about the order, not a pointer at a profile.
  defp captured(customer_id, order_id, context) do
    case Accounts.profile(customer_id, %{}, scope: context) do
      {:ok, profile} when not is_nil(profile) ->
        Accounts.capture_order_delivery!(
          %{
            order_id: order_id,
            customer_id: customer_id,
            name: profile.name,
            shipping_address: profile.shipping_address,
            phone: profile.phone
          },
          scope: context
        )

      _none ->
        :ok
    end
  end

  defp who(context) do
    case Accounts.profile(context.actor.customer_id, %{}, scope: context) do
      {:ok, %{name: name}} when is_binary(name) -> name
      _none -> "A customer"
    end
  end

  defp noted(context, order, action, detail) do
    Audit.record_action!(
      %{
        subject_id: order.id,
        kind: :order,
        subject: order.reference,
        action: action,
        detail: detail,
        by: who(context),
        role: :customer
      },
      scope: context
    )
  end
end
