defmodule Tower.Api.Reads.OrderLines do
  @moduledoc """
  Supplies the rows for `Tower.Api.OrderLine`.

  `query/1` is public for callers that want the query rather than the rows.
  """

  import Ecto.Query
  import Tower.QueryUtils

  alias Tower.Api.OrderLine
  alias Tower.Catalog
  alias Tower.Merchandising
  alias Tower.Core
  alias Tower.Merchandising.Illustrations

  @doc """
  Swaps the placeholder source for the composed query.

  Everything else about the read - filter, sort, limit, offset - is left to Ash, which
  has already applied it to `data_layer_query`.
  """
  @spec modify(Ash.Query.t(), Ecto.Query.t()) :: {:ok, Ecto.Query.t()}
  def modify(ash_query, data_layer_query) do
    composed = ash_query |> scope() |> query()

    substitute(ash_query, data_layer_query, composed)
  end

  @doc """
  The same rows `Tower.Api.OrderLine` returns, as a query.

  `scope` is anything implementing `Ash.Scope.ToOpts`. The query is already narrowed to
  what that actor may see.
  """
  @spec query(Ash.Scope.t()) :: Ecto.Query.t()
  def query(scope) do
    opts = Ash.Scope.to_opts(scope)

    lines = ecto(Core.query_to_list_order_lines(%{}, opts), opts)
    details = ecto(Catalog.query_to_list_product_details(%{}, opts), opts)

    pictures =
      %{}
      |> Merchandising.query_to_list_product_images(opts)
      |> Ash.Query.load([:path])
      |> ecto(opts)

    from line in subquery(lines),
      left_join: picture in subquery(pictures),
      on: picture.product_id == line.product_id,
      left_join: detail in subquery(details),
      on: detail.product_id == line.product_id,
      select: %OrderLine{
        id: line.id,
        order_id: line.order_id,
        product_id: line.product_id,
        product_name: detail.name,
        product_category: detail.category,
        image: coalesce(picture.path, type(^Illustrations.placeholder(), :string)),
        image_alt: coalesce(picture.alt, "Product illustration"),
        quantity: line.quantity,
        list_price_cents: coalesce(line.list_price_cents, line.unit_price_cents),
        unit_price_cents: line.unit_price_cents,
        line_total_cents: line.line_total_cents
      }
  end
end
