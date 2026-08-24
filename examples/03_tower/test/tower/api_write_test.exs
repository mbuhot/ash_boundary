defmodule Tower.ApiWriteTest do
  @moduledoc """
  Covers the JSON:API a front end would drive: save details, build a basket, check out.
  """

  use Tower.DataCase, async: true

  import Plug.Conn
  import Plug.Test

  alias Tower.Catalog
  alias Tower.Core

  setup do
    admin = actor(:admin)
    catalog_manager = actor(:catalog_manager)

    keyboard = product(catalog_manager, "Mechanical keyboard", "peripherals", 10_000)
    monitor = product(catalog_manager, "Monitor", "displays", 40_000)

    record = Core.create_customer!(%{}, actor: admin)

    %{
      admin: admin,
      buyer: actor(:customer, record.id),
      keyboard: keyboard,
      monitor: monitor
    }
  end

  defp product(catalog_manager, name, category, price_cents) do
    product = Core.create_product!(%{}, actor: catalog_manager)

    Catalog.publish_product_details!(
      %{
        product_id: product.id,
        name: name,
        description: name,
        category: category,
        price_cents: price_cents
      },
      actor: catalog_manager
    )

    product
  end

  defp request(method, path, actor, body \\ nil) do
    conn =
      method
      |> conn(path, body && Jason.encode!(body))
      |> put_req_header("accept", "application/vnd.api+json")
      |> put_private(:ash, %{actor: actor})

    conn =
      if body, do: put_req_header(conn, "content-type", "application/vnd.api+json"), else: conn

    Tower.Api.Router.call(conn, Tower.Api.Router.init([]))
  end

  defp data(conn), do: Jason.decode!(conn.resp_body)["data"]

  # A generic action returns its value directly, rather than as a JSON:API resource.
  defp result(conn), do: Jason.decode!(conn.resp_body)

  defp put_item(buyer, product, quantity) do
    request(:post, "/basket/items", buyer, %{
      "data" => %{
        "customer_id" => buyer.customer_id,
        "product_id" => product.id,
        "quantity" => quantity
      }
    })
  end

  describe "saving customer details" do
    test "a customer registers their contact and address details", %{buyer: buyer} do
      conn =
        request(:post, "/customers/profile", buyer, %{
          "data" => %{
            "customer_id" => buyer.customer_id,
            "name" => "Ada",
            "email" => "ada@example.com",
            "shipping_address" => "1 Test St",
            "billing_address" => "2 Card Ln"
          }
        })

      assert conn.status in [200, 201]
      assert result(conn)["name"] == "Ada"
      assert result(conn)["shipping_address"] == "1 Test St"
    end

    test "submitting the form twice replaces rather than duplicates", %{buyer: buyer} do
      save = fn name ->
        request(:post, "/customers/profile", buyer, %{
          "data" => %{
            "customer_id" => buyer.customer_id,
            "name" => name,
            "email" => "ada@example.com"
          }
        })
      end

      save.("Ada")
      conn = save.("Ada Lovelace")

      assert result(conn)["name"] == "Ada Lovelace"
      assert [_one] = data(request(:get, "/customers", buyer))
    end

    test "a customer cannot save someone else's details", %{buyer: buyer, admin: admin} do
      other = Core.create_customer!(%{}, actor: admin)

      conn =
        request(:post, "/customers/profile", buyer, %{
          "data" => %{
            "customer_id" => other.id,
            "name" => "Not mine",
            "email" => "no@example.com"
          }
        })

      assert conn.status == 403
    end
  end

  describe "building a basket" do
    test "an item is added and priced", %{buyer: buyer, keyboard: keyboard} do
      conn = put_item(buyer, keyboard, 2)

      assert conn.status in [200, 201]
      assert result(conn)["product_name"] == "Mechanical keyboard"
      assert result(conn)["quantity"] == 2
      assert result(conn)["unit_price_cents"] == 10_000
      assert result(conn)["line_total_cents"] == 20_000
    end

    test "putting the same product again sets the quantity rather than adding a line", %{
      buyer: buyer,
      keyboard: keyboard
    } do
      put_item(buyer, keyboard, 2)
      put_item(buyer, keyboard, 5)

      assert [line] =
               data(request(:get, "/basket?customer_id=#{buyer.customer_id}", buyer))

      assert line["attributes"]["quantity"] == 5
    end

    test "the basket lists every line with its live price", %{
      buyer: buyer,
      keyboard: keyboard,
      monitor: monitor
    } do
      put_item(buyer, keyboard, 1)
      put_item(buyer, monitor, 3)

      lines = data(request(:get, "/basket?customer_id=#{buyer.customer_id}", buyer))

      totals = lines |> Enum.map(& &1["attributes"]["line_total_cents"]) |> Enum.sort()
      assert totals == [10_000, 120_000]
    end

    test "an item is removed", %{buyer: buyer, keyboard: keyboard, monitor: monitor} do
      put_item(buyer, keyboard, 1)
      put_item(buyer, monitor, 1)

      conn =
        request(:delete, "/basket/items", buyer, %{
          "data" => %{
            "customer_id" => buyer.customer_id,
            "product_id" => keyboard.id
          }
        })

      assert conn.status in [200, 201]

      assert [line] =
               data(request(:get, "/basket?customer_id=#{buyer.customer_id}", buyer))

      assert line["attributes"]["product_id"] == monitor.id
    end

    test "a customer cannot read another's basket", %{buyer: buyer, admin: admin} do
      other = Core.create_customer!(%{}, actor: admin)
      conn = request(:get, "/basket?customer_id=#{other.id}", buyer)

      assert conn.status == 403
    end
  end

  describe "checking out" do
    test "the basket becomes a paid order and is emptied", %{
      buyer: buyer,
      keyboard: keyboard,
      monitor: monitor
    } do
      put_item(buyer, keyboard, 2)
      put_item(buyer, monitor, 1)

      conn =
        request(:post, "/orders/checkout", buyer, %{
          "data" => %{"customer_id" => buyer.customer_id}
        })

      assert conn.status in [200, 201]

      # 2 x 10_000 plus 1 x 40_000, charged in full.
      assert result(conn)["line_count"] == 2
      assert result(conn)["total_cents"] == 60_000
      assert result(conn)["charged_cents"] == 60_000

      assert [] = data(request(:get, "/basket?customer_id=#{buyer.customer_id}", buyer))
    end

    test "checking out an empty basket fails rather than making an empty order", %{buyer: buyer} do
      conn =
        request(:post, "/orders/checkout", buyer, %{
          "data" => %{"customer_id" => buyer.customer_id}
        })

      refute conn.status in [200, 201]
      assert [] = data(request(:get, "/orders", buyer))
    end
  end
end
