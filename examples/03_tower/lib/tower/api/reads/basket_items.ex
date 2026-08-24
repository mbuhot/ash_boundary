defmodule Tower.Api.Reads.BasketItems do
  @moduledoc """
  Supplies the rows for `Tower.Api.BasketItem`.

  `query/2` is public for callers that want the query rather than the rows.
  """

  import Ecto.Query
  import Tower.QueryUtils

  alias Tower.Api.BasketItem
  alias Tower.Baskets
  alias Tower.Catalog
  alias Tower.Merchandising
  alias Tower.Pricing
  alias Tower.Merchandising.Illustrations

  @doc """
  Swaps the placeholder source for the composed query.

  Everything else about the read - filter, sort, limit, offset - is left to Ash, which
  has already applied it to `data_layer_query`.
  """
  @spec modify(Ash.Query.t(), Ecto.Query.t()) :: {:ok, Ecto.Query.t()}
  def modify(ash_query, data_layer_query) do
    customer_id = Ash.Query.get_argument(ash_query, :customer_id)
    code = Ash.Query.get_argument(ash_query, :code)
    composed = ash_query |> scope() |> query(customer_id, code)

    substitute(ash_query, data_layer_query, composed)
  end

  @doc """
  The same rows `Tower.Api.BasketItem` returns, as a query.

  `scope` is anything implementing `Ash.Scope.ToOpts`. The query is already narrowed to
  what that actor may see.
  """
  @spec query(Ash.Scope.t(), Ecto.UUID.t(), String.t() | nil) :: Ecto.Query.t()
  def query(scope, customer_id, code \\ nil) do
    opts = Ash.Scope.to_opts(scope)

    items = ecto(Baskets.query_to_basket_for(customer_id, %{}, opts), opts)
    details = ecto(Catalog.query_to_list_product_details(%{}, opts), opts)

    pictures =
      %{}
      |> Merchandising.query_to_list_product_images(opts)
      |> Ash.Query.load([:path])
      |> ecto(opts)

    quotes = ecto(Pricing.query_to_quote_for_customer(customer_id, %{code: code}, opts), opts)

    from item in subquery(items),
      left_join: picture in subquery(pictures),
      on: picture.product_id == item.product_id,
      left_join: detail in subquery(details),
      on: detail.product_id == item.product_id,
      left_join: quoted in subquery(quotes),
      on: quoted.product_id == item.product_id,
      select: %BasketItem{
        id: item.id,
        customer_id: item.customer_id,
        product_id: item.product_id,
        product_name: detail.name,
        product_category: detail.category,
        image: coalesce(picture.path, type(^Illustrations.placeholder(), :string)),
        image_alt: coalesce(picture.alt, "Product illustration"),
        quantity: item.quantity,
        list_price_cents: quoted.list_price_cents,
        promotion_code: quoted.promotion_code,
        unit_price_cents: quoted.payable_cents,
        line_total_cents: item.quantity * quoted.payable_cents,
        updated_at: item.updated_at
      }
  end
end
