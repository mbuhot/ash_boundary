defmodule TowerShop.Basket do
  @moduledoc """
  The basket as the storefront's pages need it, priced with any code applied.

  Lines and totals come from `Tower.Api` in the same shape they are rendered. Nothing
  here adds money up.
  """

  alias Tower.Api
  alias Tower.Text
  alias Tower.Core

  @line_fields [
    :product_id,
    :product_name,
    :product_category,
    :quantity,
    :list_price_cents,
    :unit_price_cents,
    :line_total_cents,
    :image,
    :image_alt,
    :promotion_code
  ]

  @summary_fields [
    :line_count,
    :item_count,
    :list_total_cents,
    :payable_cents,
    :saving_cents,
    :delivery_cents,
    :to_free_delivery_cents,
    :total_cents
  ]

  @doc "Every line in a customer's basket, priced with `code` applied."
  @spec lines(Core.Actor.t(), String.t() | nil) :: [map()]
  def lines(%{customer_id: nil}, _code), do: []

  def lines(actor, code) do
    actor.customer_id
    |> Api.basket!(%{code: Text.typed(code)},
      actor: actor,
      query: [load: [coded?: %{code: Text.typed(code)}]]
    )
    |> Enum.map(&priced(Map.take(&1, [:coded? | @line_fields])))
  end

  @doc "What the basket comes to, and what the customer is saving."
  @spec summary(Core.Actor.t(), String.t() | nil, String.t() | nil) :: map()
  def summary(actor, code, delivery \\ nil)

  def summary(%{customer_id: nil}, _code, _delivery), do: empty()

  def summary(actor, code, delivery) do
    case Api.basket_summary!(actor.customer_id, %{code: Text.typed(code), delivery: delivery},
           actor: actor
         ) do
      [] -> empty()
      [summary] -> Map.take(summary, @summary_fields)
    end
  end

  @doc "How many of a product the customer already has in their basket."
  @spec quantity_of(Core.Actor.t(), Ecto.UUID.t()) :: integer()
  def quantity_of(%{customer_id: nil}, _product_id), do: 0

  def quantity_of(actor, product_id) do
    case Api.basket_item(actor.customer_id, product_id, %{}, actor: actor) do
      {:ok, %{quantity: quantity}} -> quantity
      _none -> 0
    end
  end

  @doc "What the catalog calls a product."
  @spec name_of(Core.Actor.t(), Ecto.UUID.t()) :: String.t()
  def name_of(actor, product_id) do
    case Api.get_product(product_id, %{}, actor: actor) do
      {:ok, %{name: name}} when is_binary(name) -> name
      _none -> "It"
    end
  end

  defp priced(line) do
    Map.put(line, :discounted?, line.list_price_cents != line.unit_price_cents)
  end

  defp empty, do: Map.new(@summary_fields, &{&1, 0})
end
