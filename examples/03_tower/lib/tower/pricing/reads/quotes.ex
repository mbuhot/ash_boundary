defmodule Tower.Pricing.Reads.Quotes do
  @moduledoc """
  Supplies the rows for `Tower.Pricing.Quote`.

  `query/2` is public for callers that want the query rather than the rows.
  """

  import Ecto.Query
  import Tower.QueryUtils

  alias Tower.Catalog
  alias Tower.Loyalty
  alias Tower.Pricing.Quote
  alias Tower.Promotions

  @vip_discount_percent 10
  @max_discount_percent 50

  defmacrop loyalty_percent(vip) do
    quote do
      fragment("(case when ? then ? else 0 end)", unquote(vip), ^@vip_discount_percent)
    end
  end

  defmacrop capped(percent) do
    quote do
      fragment("least(?, ?)", unquote(percent), ^@max_discount_percent)
    end
  end

  defmacrop discount(price_cents, percent) do
    quote do
      fragment("((? * ?) / 100)", unquote(price_cents), unquote(percent))
    end
  end

  @doc """
  Swaps the placeholder source for the composed query.

  Everything else about the read - filter, sort, limit, offset, pagination - is left to
  Ash, which has already applied it to `data_layer_query`.
  """
  @spec modify(Ash.Query.t(), Ecto.Query.t()) :: {:ok, Ecto.Query.t()}
  def modify(ash_query, data_layer_query) do
    customer_id = Ash.Query.get_argument(ash_query, :customer_id)
    code = Ash.Query.get_argument(ash_query, :code)
    composed = ash_query |> scope() |> query(customer_id, code)

    substitute(ash_query, data_layer_query, composed)
  end

  @doc "Swaps the placeholder source for the best price anyone could be quoted."
  @spec modify_best(Ash.Query.t(), Ecto.Query.t()) :: {:ok, Ecto.Query.t()}
  def modify_best(ash_query, data_layer_query) do
    composed = ash_query |> scope() |> best_query()

    substitute(ash_query, data_layer_query, composed)
  end

  @doc """
  The lowest a product could be bought for today, as a query.

  Every promotion running now counts, whether or not it needs a code, so a merchandiser
  can see what the deepest discount on offer actually comes to.
  """
  @spec best_query(Ash.Scope.t()) :: Ecto.Query.t()
  def best_query(scope) do
    opts = Ash.Scope.to_opts(scope)
    product_details = ecto(Catalog.query_to_list_product_details(%{}, opts), opts)

    from details in subquery(product_details),
      left_join: promotion in subquery(best_running_promotion_per_category(opts)),
      on: is_nil(promotion.category) or promotion.category == details.category,
      distinct: details.product_id,
      order_by: [asc: details.product_id, desc: promotion.percent_off],
      select: %Quote{
        product_id: details.product_id,
        customer_id: type(^nil, :binary_id),
        list_price_cents: details.price_cents,
        loyalty_discount_cents: 0,
        promotion_discount_cents:
          discount(details.price_cents, coalesce(promotion.percent_off, 0)),
        promotion_code: promotion.code,
        requires_code?: coalesce(promotion.requires_code?, false),
        payable_cents:
          details.price_cents -
            discount(details.price_cents, capped(coalesce(promotion.percent_off, 0)))
      }
  end

  defp best_running_promotion_per_category(opts) do
    promotions = ecto(Promotions.query_to_list_running_promotions(%{}, opts), opts)

    from promotion in subquery(promotions),
      distinct: promotion.category,
      order_by: [asc: promotion.category, desc: promotion.percent_off],
      select: %{
        category: promotion.category,
        code: promotion.code,
        percent_off: promotion.percent_off,
        requires_code?: promotion.requires_code?
      }
  end

  @doc """
  The same rows `read/4` returns, as a query rather than results.

  `scope` is anything implementing `Ash.Scope.ToOpts`, including the context a manual
  read is given. The query is already narrowed to what that actor may see.
  """
  @spec query(Ash.Scope.t(), Ecto.UUID.t(), String.t() | nil) :: Ecto.Query.t()
  def query(scope, customer_id, code \\ nil) do
    opts = Ash.Scope.to_opts(scope)

    product_details = ecto(Catalog.query_to_list_product_details(%{}, opts), opts)

    standings =
      Loyalty.query_to_list_standings(%{}, opts)
      |> Ash.Query.load([:vip?])
      |> ecto(opts)

    from details in subquery(product_details),
      left_join: standing in subquery(standings),
      on: standing.customer_id == type(^customer_id, :binary_id),
      left_join: promotion in subquery(best_promotion_per_category(opts, code)),
      on: is_nil(promotion.category) or promotion.category == details.category,
      distinct: details.product_id,
      order_by: [asc: details.product_id, desc: promotion.percent_off],
      select: %Quote{
        product_id: details.product_id,
        customer_id: type(^customer_id, :binary_id),
        list_price_cents: details.price_cents,
        loyalty_discount_cents: discount(details.price_cents, loyalty_percent(standing.vip?)),
        promotion_discount_cents:
          discount(details.price_cents, coalesce(promotion.percent_off, 0)),
        promotion_code: promotion.code,
        requires_code?: coalesce(promotion.requires_code?, false),
        payable_cents:
          details.price_cents -
            discount(
              details.price_cents,
              capped(loyalty_percent(standing.vip?) + coalesce(promotion.percent_off, 0))
            )
      }
  end

  defp best_promotion_per_category(opts, code) do
    promotions = ecto(Promotions.query_to_list_redeemable_promotions(code, %{}, opts), opts)

    from promotion in subquery(promotions),
      distinct: promotion.category,
      order_by: [asc: promotion.category, desc: promotion.percent_off],
      select: %{
        category: promotion.category,
        code: promotion.code,
        percent_off: promotion.percent_off,
        requires_code?: promotion.requires_code?
      }
  end
end
