defmodule TowerShop.ShopTest do
  @moduledoc """
  Covers the shop a visitor uses without ever signing up.
  """

  use Tower.PageCase, async: true

  alias Tower.Catalog
  alias Tower.Core
  alias Tower.Promotions
  alias TowerShop.Pages.AccountPage
  alias TowerShop.Pages.BasketPage
  alias TowerShop.Pages.CheckoutPage
  alias TowerShop.Pages.OrderListPage
  alias TowerShop.Pages.OrderPage
  alias TowerShop.Pages.ProductPage
  alias TowerShop.Pages.ProductListPage

  setup do
    catalog_manager = actor(:catalog_manager)

    %{
      keyboard: product(catalog_manager, "Mechanical keyboard", "peripherals", 10_000),
      monitor: product(catalog_manager, "Monitor", "displays", 40_000),
      cable: product(catalog_manager, "Short cable", "cables", 2400)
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

  defp shopping_for(product) do
    {_name, _params, server} =
      submit(ProductListPage, :add_to_basket, %{product_id: product.id})

    request(customer_id: session(server, :customer_id))
  end

  describe "browsing" do
    test "a visitor with no session sees the catalog" do
      assert {:ok, state, _server} = open(ProductListPage)

      assert Enum.map(state.products, & &1.name) |> Enum.sort() ==
               ["Mechanical keyboard", "Monitor", "Short cable"]
    end

    test "prices are shown in dollars" do
      assert Tower.Money.dollars(10_000) == "$100.00"
      assert Tower.Money.dollars(10_005) == "$100.05"
    end
  end

  describe "building a basket without signing up" do
    test "the first thing added creates the anchor and remembers it", %{keyboard: keyboard} do
      assert {:added, _params, server} =
               submit(ProductListPage, :add_to_basket, %{product_id: keyboard.id})

      assert session(server, :customer_id)
    end

    test "the basket lists what was added, priced now", %{keyboard: keyboard} do
      assert {:ok, state, _server} = open(BasketPage, %{}, shopping_for(keyboard))

      assert [line] = state.lines
      assert line.product_name == "Mechanical keyboard"
      assert line.quantity == 1
      assert state.total_cents == 10_000
    end

    test "a session naming a customer who has gone is served as a new visitor", %{
      keyboard: keyboard
    } do
      record = Core.create_customer!(%{}, actor: actor(:customer))
      Core.delete_customer!(record, %{}, actor: actor(:admin))

      stale = request(customer_id: record.id)

      assert {:ok, state, _server} = open(BasketPage, %{}, stale)
      assert state.lines == []

      assert {:added, _params, server} =
               submit(ProductListPage, :add_to_basket, %{product_id: keyboard.id}, stale)

      assert session(server, :customer_id) != record.id
      assert session(server, :customer_id)
    end

    test "a visitor who has added nothing has an empty basket" do
      assert {:ok, state, _server} = open(BasketPage)

      assert state.lines == []
      assert state.total_cents == 0
    end

    test "a line is removed", %{keyboard: keyboard, monitor: monitor} do
      shopper = shopping_for(keyboard)

      {_name, _params, shopper_server} =
        submit(ProductListPage, :add_to_basket, %{product_id: monitor.id}, shopper)

      assert {:reload, params, _server} =
               submit(BasketPage, :remove, %{product_id: keyboard.id}, shopper_server)

      assert [line] = params.lines
      assert line.product_name == "Monitor"
    end

    test "a quantity the basket will not hold is refused in words", %{keyboard: keyboard} do
      shopper = shopping_for(keyboard)

      assert {:refused, params, _server} =
               submit(
                 BasketPage,
                 :set_quantity,
                 %{product_id: keyboard.id, quantity: 101},
                 shopper
               )

      assert params.message == "Quantity must be less than or equal to 100."

      # The line is untouched, and the basket still reads.
      assert {:ok, state, _server} = open(BasketPage, %{}, shopper)
      assert [line] = state.lines
      assert line.quantity == 1
    end

    test "removing something that is not in the basket is refused in words", %{
      keyboard: keyboard,
      monitor: monitor
    } do
      shopper = shopping_for(keyboard)

      assert {:refused, params, _server} =
               submit(BasketPage, :remove, %{product_id: monitor.id}, shopper)

      assert params.message == "Product is not in your basket."

      assert {:ok, state, _server} = open(BasketPage, %{}, shopper)
      assert [_line] = state.lines
    end
  end

  defp announce(code, category, percent_off, requires_code?: requires_code?) do
    now = DateTime.utc_now()

    Promotions.announce_promotion!(
      %{
        code: code,
        category: category,
        percent_off: percent_off,
        requires_code?: requires_code?,
        starts_at: now,
        ends_at: DateTime.add(now, 7, :day)
      },
      actor: actor(:pricing_manager)
    )
  end

  describe "how a discount is labelled" do
    test "a line with no promotion carries no code at all", %{monitor: monitor} do
      assert {:ok, state, _server} = open(BasketPage, %{}, shopping_for(monitor))

      assert [line] = state.lines
      assert line.promotion_code == nil
      refute line.coded?
    end

    test "an automatic promotion is not labelled as a code the shopper typed", context do
      %{keyboard: keyboard} = context
      announce("DESKWEEK", "peripherals", 10, requires_code?: false)

      assert {:ok, state, _server} = open(BasketPage, %{}, shopping_for(keyboard))

      assert [line] = state.lines
      assert line.promotion_code == "DESKWEEK"
      refute line.coded?
    end

    test "a code the shopper typed is labelled with it", context do
      %{keyboard: keyboard} = context
      announce("LOUDER", "peripherals", 25, requires_code?: true)
      shopper = shopping_for(keyboard)

      assert {:reload, params, server} =
               submit(BasketPage, :apply_code, form(code: "LOUDER"), shopper)

      assert [line] = params.lines
      assert line.coded?
      assert session(server, :promo_code) == "LOUDER"
    end
  end

  describe "checking out" do
    defp checkout_form(overrides \\ %{}) do
      form(
        Map.merge(
          %{
            name: "Ada Lovelace",
            email: "ada@example.com",
            address_line1: "1 Analytical Way",
            city: "Melbourne",
            state: "VIC",
            postcode: "3000"
          },
          Map.new(overrides)
        )
      )
    end

    defp pay(shopper, overrides \\ %{}) do
      submit(CheckoutPage, :pay, checkout_form(overrides), shopper)
    end

    test "the basket becomes an order and the basket empties", %{
      keyboard: keyboard,
      monitor: monitor
    } do
      shopper = shopping_for(keyboard)
      submit(ProductListPage, :add_to_basket, %{product_id: monitor.id}, shopper)

      assert {:paid, params, _server} = pay(shopper)

      assert {:ok, order, _server} = open(OrderPage, %{id: params.order_id}, shopper)
      assert order.order.total_cents == 50_000
      assert [_keyboard, _monitor] = order.lines

      assert Enum.map(order.lines, & &1.product_name) |> Enum.sort() ==
               ["Mechanical keyboard", "Monitor"]

      assert {:ok, basket, _server} = open(BasketPage, %{}, shopper)
      assert basket.lines == []
    end

    test "pressing pay twice does not make a second order", %{keyboard: keyboard} do
      shopper = shopping_for(keyboard)

      assert {:paid, _params, _server} = pay(shopper)

      assert {:refused, params, _server} = pay(shopper)
      assert params.message == "Your basket is empty."

      assert {:ok, state, _server} = open(OrderListPage, %{}, shopper)
      assert [_one] = state.orders
    end

    test "a refusal never shows the shopper an Ash error", %{keyboard: keyboard} do
      shopper = shopping_for(keyboard)
      pay(shopper)

      assert {:refused, params, _server} = pay(shopper)

      refute params.message =~ "Bread Crumbs"
      refute params.message =~ "Ash."
    end

    test "paying without a full delivery address is refused", %{keyboard: keyboard} do
      shopper = shopping_for(keyboard)

      assert {:refused, params, _server} =
               pay(shopper, %{address_line1: "", city: "", postcode: ""})

      assert params.message =~ "delivery address"
    end

    test "an empty basket is refused rather than made into an empty order" do
      shopper = request(customer_id: Core.create_customer!(%{}, actor: actor(:customer)).id)

      assert {:refused, params, _server} = pay(shopper)
      assert params.message == "Your basket is empty."

      assert {:ok, state, _server} = open(OrderListPage, %{}, shopper)
      assert state.orders == []
    end

    test "what the checkout quotes is what the order is charged", %{keyboard: keyboard} do
      shopper = shopping_for(keyboard)

      assert {:ok, quote, _server} = open(CheckoutPage, %{}, shopper)
      assert {:paid, params, _server} = pay(shopper)

      assert {:ok, order, _server} = open(OrderPage, %{id: params.order_id}, shopper)
      assert order.order.total_cents == quote.total_cents
      assert order.order.charged_cents == quote.total_cents
    end

    test "a basket under the free threshold is charged for delivery too", %{cable: cable} do
      shopper = shopping_for(cable)

      assert {:ok, quote, _server} = open(CheckoutPage, %{}, shopper)
      assert quote.delivery_cents == 900

      assert {:paid, params, _server} = pay(shopper)
      assert {:ok, order, _server} = open(OrderPage, %{id: params.order_id}, shopper)

      assert order.order.delivery_cents == 900
      assert order.order.charged_cents == quote.total_cents
    end

    test "the checkout lists what is about to be bought", %{keyboard: keyboard} do
      assert {:ok, state, _server} = open(CheckoutPage, %{}, shopping_for(keyboard))

      assert [%{product_name: "Mechanical keyboard"}] = state.lines
      assert state.total_cents == 10_000
    end

    test "an order nobody else may see is not found", %{keyboard: keyboard} do
      shopper = shopping_for(keyboard)
      {:paid, params, _server} = pay(shopper)

      other = request(customer_id: Core.create_customer!(%{}, actor: actor(:customer)).id)

      assert {:ok, state, _server} = open(OrderPage, %{id: params.order_id}, other)
      assert state.order == nil
    end
  end

  describe "signing up" do
    test "details attach to the anchor the visitor already shopped as", %{keyboard: keyboard} do
      shopper = shopping_for(keyboard)

      assert {:saved, _params, _server} =
               submit(
                 AccountPage,
                 :save,
                 form(
                   name: "Ada",
                   email: "ada@example.com",
                   phone: "0400 555 132",
                   address_line1: "1 Test St",
                   city: "Melbourne",
                   state: "VIC",
                   postcode: "3000"
                 ),
                 shopper
               )

      assert {:ok, state, _server} = open(AccountPage, %{}, shopper)
      assert state.name == "Ada"
      assert state.phone == "0400 555 132"
      assert state.address_line1 == "1 Test St"
      assert state.postcode == "3000"

      assert {:ok, basket, _server} = open(BasketPage, %{}, shopper)
      assert [%{product_name: "Mechanical keyboard"}] = basket.lines
    end

    test "a visitor who has not signed up sees a blank form" do
      assert {:ok, state, _server} = open(AccountPage)

      assert state.name == ""
      assert state.email == ""
    end

    test "forgetting the details lets go of the anchor and the basket", %{keyboard: keyboard} do
      shopper = shopping_for(keyboard)

      assert {:forgotten, _params, server} = submit(AccountPage, :forget, %{}, shopper)
      assert session(server, :customer_id) == nil

      assert {:ok, basket, _server} = open(BasketPage, %{}, request())
      assert basket.lines == []
    end
  end

  describe "a product on its own page" do
    test "carries its details and its reviews", %{keyboard: keyboard} do
      assert {:ok, state, _server} = open(ProductPage, %{id: keyboard.id})

      assert state.product.name == "Mechanical keyboard"
      assert state.product.price_cents == 10_000
      assert state.reviews == []
    end

    test "a product that does not exist is not found" do
      assert {:ok, state, _server} = open(ProductPage, %{id: Ecto.UUID.generate()})

      assert state.product == nil
    end

    test "adding from the product page fills the same basket", %{keyboard: keyboard} do
      assert {:added, params, server} =
               submit(ProductPage, :add_to_basket, %{product_id: keyboard.id, wanted: 1})

      assert params.product == "Mechanical keyboard"

      shopper = request(customer_id: session(server, :customer_id))
      assert {:ok, basket, _server} = open(BasketPage, %{}, shopper)
      assert [%{product_name: "Mechanical keyboard"}] = basket.lines
    end
  end

  describe "promo codes" do
    setup %{keyboard: keyboard} do
      now = DateTime.utc_now()

      Promotions.announce_promotion!(
        %{
          code: "KEYSOFF",
          category: "peripherals",
          percent_off: 20,
          requires_code?: true,
          starts_at: now,
          ends_at: DateTime.add(now, 7, :day)
        },
        actor: actor(:pricing_manager)
      )

      %{shopper: shopping_for(keyboard)}
    end

    test "a code-gated promotion is ignored until the code is given", %{shopper: shopper} do
      # $100 of keyboard reaches free delivery; the discount drops it under, so $9 applies.
      assert {:ok, before, _server} = open(BasketPage, %{}, shopper)
      assert before.list_total_cents == 10_000
      assert before.delivery_cents == 0
      assert before.total_cents == 10_000

      assert {:reload, params, server} =
               submit(BasketPage, :apply_code, form(code: "KEYSOFF"), shopper)

      assert params.saving_cents == 2000
      assert params.delivery_cents == 900
      assert params.total_cents == 8900
      assert session(server, :promo_code) == "KEYSOFF"
    end

    test "the line names the promotion that moved its price", %{shopper: shopper} do
      assert {:reload, params, _server} =
               submit(BasketPage, :apply_code, form(code: "KEYSOFF"), shopper)

      assert [%{promotion_code: "KEYSOFF", list_price_cents: 10_000}] = params.lines
    end

    test "a code that discounts nothing is refused and not kept", %{shopper: shopper} do
      assert {:rejected, params, server} =
               submit(BasketPage, :apply_code, form(code: "NOSUCHCODE"), shopper)

      assert params.message =~ "does not apply"
      assert session(server, :promo_code) == nil
    end

    test "the price the code quoted is the price that is charged", %{shopper: shopper} do
      submit(BasketPage, :apply_code, form(code: "KEYSOFF"), shopper)
      coded = request(customer_id: shopper.session["customer_id"], promo_code: "KEYSOFF")

      assert {:paid, params, _server} = submit(CheckoutPage, :pay, checkout_form(), coded)

      # $80 of keyboard after the code, plus $9 delivery because the discount drops it
      # under the free threshold. What was quoted is what was charged.
      assert {:ok, order, _server} = open(OrderPage, %{id: params.order_id}, coded)
      assert order.order.delivery_cents == 900
      assert order.order.total_cents == 8900
      assert order.order.charged_cents == 8900
    end
  end

  describe "after buying" do
    setup %{keyboard: keyboard} do
      shopper = shopping_for(keyboard)

      {:paid, params, _server} =
        submit(
          CheckoutPage,
          :pay,
          form(
            name: "Ada Lovelace",
            email: "ada@example.com",
            address_line1: "1 Analytical Way",
            city: "Melbourne",
            state: "VIC",
            postcode: "3000"
          ),
          shopper
        )

      shipping = actor(:shipping_coordinator)

      %{order_id: params.order_id, carrier: "Parcel co", tracking_number: "PC-9"}
      |> Tower.Shipping.ship_order!(actor: shipping)
      |> Tower.Shipping.mark_shipped!(%{}, actor: shipping)
      |> Tower.Shipping.mark_delivered!(%{}, actor: shipping)

      %{shopper: shopper, order_id: params.order_id}
    end

    test "a delivered order that was refunded no longer reads as delivered", %{
      shopper: shopper,
      order_id: order_id
    } do
      assert {:ok, delivered, _server} = open(OrderListPage, %{}, shopper)
      assert [%{status: "Delivered"}] = delivered.orders

      Tower.Payments.refund_order!(
        %{order_id: order_id, amount_cents: 10_000, reason: "Arrived damaged"},
        actor: actor(:returns_handler)
      )

      assert {:ok, refunded, _server} = open(OrderListPage, %{}, shopper)
      assert [%{status: "Refunded"}] = refunded.orders
    end

    test "an order refunded in part says so, and still says where the parcel is", %{
      shopper: shopper,
      order_id: order_id
    } do
      Tower.Payments.refund_order!(
        %{order_id: order_id, amount_cents: 2_500, reason: "One item damaged"},
        actor: actor(:returns_handler)
      )

      assert {:ok, state, _server} = open(OrderListPage, %{}, shopper)
      assert [%{status: "Delivered", partly_refunded?: true}] = state.orders
    end

    test "a refunded order says the same thing on the list and on its own page", %{
      shopper: shopper,
      order_id: order_id
    } do
      Tower.Payments.refund_order!(
        %{order_id: order_id, amount_cents: 10_000, reason: "Arrived damaged"},
        actor: actor(:returns_handler)
      )

      assert {:ok, listed, _server} = open(OrderListPage, %{}, shopper)
      assert [%{status: "Refunded"}] = listed.orders

      assert {:ok, one, _server} = open(OrderPage, %{id: order_id}, shopper)

      assert one.order.status_label == "Refunded"
      assert one.order.refunded?
      refute one.order.confirmed?

      assert one.order.parcel_label == "Delivered"
    end

    test "a refund is asked for and shows as pending", %{shopper: shopper, order_id: order_id} do
      assert {:requested, params, _server} =
               submit(
                 OrderPage,
                 :request_refund,
                 Map.merge(%{order_id: order_id}, form(reason: "It arrived bent")),
                 shopper
               )

      assert params.order.refund_status == :pending

      assert {:ok, state, _server} = open(OrderPage, %{id: order_id}, shopper)
      assert state.order.refund_status == :pending
    end

    test "a returns handler settles it and the customer sees the outcome", %{
      shopper: shopper,
      order_id: order_id
    } do
      submit(
        OrderPage,
        :request_refund,
        Map.merge(%{order_id: order_id}, form(reason: "It arrived bent")),
        shopper
      )

      returns = actor(:returns_handler)
      [pending] = Tower.Payments.list_pending_refund_requests!(%{}, actor: returns)

      Tower.Payments.settle_refund_request!(pending.id, :approved, %{resolution: "Sorry"},
        actor: returns
      )

      assert {:ok, state, _server} = open(OrderPage, %{id: order_id}, shopper)
      assert state.order.refund_status == :approved
      assert state.order.refund_resolution == "Sorry"
      assert state.order.refunded_cents == 10_000
    end

    test "a customer reviews what they bought", %{
      shopper: shopper,
      order_id: order_id,
      keyboard: keyboard
    } do
      assert {:reviewed, params, _server} =
               submit(
                 OrderPage,
                 :review,
                 Map.merge(%{product_id: keyboard.id}, form(rating: "5", comment: "Clacky")),
                 shopper
               )

      assert params.reviewed[keyboard.id] == 5

      assert {:ok, product, _server} = open(ProductPage, %{id: keyboard.id}, shopper)
      assert [%{rating: 5, comment: "Clacky"}] = product.reviews

      assert {:ok, state, _server} = open(OrderPage, %{id: order_id}, shopper)
      assert state.reviewed[keyboard.id] == 5
    end
  end
end
