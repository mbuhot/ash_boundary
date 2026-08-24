defmodule Tower.ExportQueryTest do
  @moduledoc """
  Covers the export answering an ordinary query, rather than ignoring one.
  """

  use Tower.DataCase, async: true

  alias Tower.Catalog
  alias Tower.Core
  alias Tower.Reporting

  setup do
    admin = actor(:admin)
    catalog_manager = actor(:catalog_manager)

    for {name, category, price} <- [
          {"Keyboard", "peripherals", 100},
          {"Monitor", "displays", 200},
          {"Cable", "cables", 300}
        ] do
      product = Core.create_product!(%{}, actor: catalog_manager)

      Catalog.publish_product_details!(
        %{
          product_id: product.id,
          name: name,
          description: name,
          category: category,
          price_cents: price
        },
        actor: catalog_manager
      )

      record = Core.create_customer!(%{}, actor: admin)
      buyer = actor(:customer, record.id)
      order = Core.create_order!(record.id, %{}, actor: buyer)
      Core.add_order_line!(order.id, product.id, 1, price, %{}, actor: buyer)
    end

    %{admin: admin}
  end

  defp totals(rows), do: Enum.map(rows, & &1.line_total_cents)

  test "with nothing asked for, the rows come back oldest order first", %{admin: admin} do
    assert totals(Reporting.export_order_lines!(%{}, actor: admin)) == [100, 200, 300]
  end

  test "a filter narrows the rows", %{admin: admin} do
    rows =
      Reporting.export_order_lines!(%{},
        actor: admin,
        query: [filter: [product_category: "cables"]]
      )

    assert [%{product_category: "cables", line_total_cents: 300}] = rows
  end

  test "a sort orders the rows", %{admin: admin} do
    rows =
      Reporting.export_order_lines!(%{}, actor: admin, query: [sort: [line_total_cents: :desc]])

    assert totals(rows) == [300, 200, 100]
  end

  test "a limit takes only what was asked for", %{admin: admin} do
    rows = Reporting.export_order_lines!(%{}, actor: admin, query: [limit: 2])

    assert totals(rows) == [100, 200]
  end

  test "a page takes a window of a sorted export", %{admin: admin} do
    page =
      Reporting.export_order_lines!(%{},
        actor: admin,
        query: [sort: [line_total_cents: :desc]],
        page: [limit: 2, offset: 1]
      )

    assert totals(page.results) == [200, 100]
  end

  test "filtering and paging compose", %{admin: admin} do
    page =
      Reporting.export_order_lines!(%{},
        actor: admin,
        query: [filter: [product_category: "cables"]],
        page: [limit: 10, offset: 0]
      )

    assert totals(page.results) == [300]
  end
end
