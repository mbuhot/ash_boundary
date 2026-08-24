defmodule TowerOps.OpsTest do
  @moduledoc """
  Covers the console: who may open which section, and what each one does.
  """

  use Tower.PageCase, async: true

  alias Tower.Catalog
  alias Tower.Core
  alias Tower.Payments
  alias Tower.Shipping
  alias TowerOps.Pages.CatalogPage
  alias TowerOps.Pages.DashboardPage
  alias TowerOps.Pages.NewProductPage
  alias TowerOps.Pages.NewPromotionPage
  alias TowerOps.Pages.OrderPage
  alias TowerOps.Pages.ProductPage
  alias TowerOps.Pages.PromotionsPage
  alias TowerOps.Pages.RefundsPage
  alias TowerOps.Pages.ReportsPage
  alias TowerOps.Pages.ShipmentsPage
  alias TowerOps.Pages.SignInPage

  setup do
    catalog_manager = actor(:catalog_manager)
    product = Core.create_product!(%{}, actor: catalog_manager)

    Catalog.publish_product_details!(
      %{
        product_id: product.id,
        name: "Mechanical keyboard",
        description: "Loud",
        category: "peripherals",
        price_cents: 10_000
      },
      actor: catalog_manager
    )

    customer = Core.create_customer!(%{}, actor: actor(:customer))
    buyer = actor(:customer, customer.id)
    order = Core.create_order!(customer.id, %{}, actor: buyer)
    Core.add_order_line!(order.id, product.id, 2, 10_000, %{}, actor: buyer)
    Payments.charge_order!(%{order_id: order.id, amount_cents: 20_000}, actor: buyer)

    Shipping.ship_order!(
      %{order_id: order.id, carrier: "Parcel co", tracking_number: "PC-1"},
      actor: actor(:shipping_coordinator)
    )

    %{order: order, product: product}
  end

  defp staff(role), do: request(role: role)

  # The form proposes, and the confirmation starts it.
  defp announce(page, fields, server) do
    {:proposed, proposed, _server} = submit(page, :propose, fields, server)

    submit(page, :announce, Map.delete(proposed, :event), server)
  end

  describe "getting in" do
    test "a request with no session is sent to sign in" do
      assert {:refused, 302, server} = open(DashboardPage)
      assert redirect(server) == "/ops/sign-in"
    end

    test "signing in records who and what for the rest of the session" do
      assert {:signed_in, _params, server} =
               submit(SignInPage, :sign_in, form(name: "Ken Ibori", role: "analyst"))

      assert session(server, :role) == :analyst
      assert session(server, :staff) == "Ken Ibori"
    end

    test "a name of spaces is refused, so no action is recorded against nobody" do
      assert {:refused, params, server} =
               submit(SignInPage, :sign_in, form(name: "   ", role: "analyst"))

      assert params.problem =~ "recorded against"
      assert session(server, :role) == nil
    end

    test "the sign-in page is reachable without a session" do
      assert {:ok, state, _server} = open(SignInPage)
      assert :analyst in state.roles
      refute :customer in state.roles
    end
  end

  describe "what each role may open" do
    test "a catalog manager may open the catalog" do
      assert {:ok, state, _server} = open(CatalogPage, %{}, staff(:catalog_manager))
      assert [%{name: "Mechanical keyboard"}] = state.entries
    end

    test "a catalog manager may not open reports" do
      assert {:refused, 403, _server} = open(ReportsPage, %{}, staff(:catalog_manager))
    end

    test "an analyst may not open the catalog" do
      assert {:refused, 403, _server} = open(CatalogPage, %{}, staff(:analyst))
    end

    test "a returns handler may not withdraw a promotion's page" do
      assert {:refused, 403, _server} = open(PromotionsPage, %{}, staff(:returns_handler))
    end

    test "the navigation offers only the sections the role may open" do
      assert {:ok, analyst, _server} = open(DashboardPage, %{}, staff(:analyst))
      assert analyst.sections == [:reports]

      assert {:ok, shipping, _server} = open(DashboardPage, %{}, staff(:shipping_coordinator))
      assert shipping.sections == [:shipments]

      assert {:ok, admin, _server} = open(DashboardPage, %{}, staff(:admin))
      assert admin.sections == [:catalog, :promotions, :shipments, :refunds, :reports]
    end
  end

  describe "running the shop" do
    test "a catalog manager lists a new product" do
      assert {:listed, params, _server} =
               submit(
                 NewProductPage,
                 :publish,
                 form(
                   name: "Monitor",
                   brand: "Clearfield",
                   sku: "CLF-24",
                   category: "displays",
                   illustration: "displays",
                   summary: "Bright",
                   description: "A monitor that is bright.",
                   specifications: "Size: 24 inch\nPanel: IPS",
                   in_the_box: "Monitor\nStand",
                   price: "400.00",
                   stock_count: "6",
                   warranty_months: "24"
                 ),
                 staff(:catalog_manager)
               )

      assert params.id

      listed =
        %{}
        |> Tower.Catalog.list_product_details!(
          actor:
            staff(:catalog_manager)
            |> then(& &1.session["role"])
            |> then(fn _ -> actor(:catalog_manager) end)
        )
        |> Enum.find(&(&1.name == "Monitor"))

      assert listed.brand == "Clearfield"
      assert listed.specifications == %{"Size" => "24 inch", "Panel" => "IPS"}
      assert listed.in_the_box == ["Monitor", "Stand"]
      assert listed.warranty_months == 24
    end

    test "a number no form control rejects is refused in words, not raised" do
      fields = fn overrides ->
        Map.merge(
          %{
            name: "Monitor",
            brand: "Clearfield",
            sku: "CLF-#{System.unique_integer([:positive])}",
            category: "displays",
            illustration: "displays",
            summary: "Bright",
            description: "A monitor that is bright.",
            specifications: "Size: 24 inch",
            in_the_box: "Monitor",
            price: "400.00",
            stock_count: "6",
            warranty_months: "24"
          },
          overrides
        )
      end

      # A number input accepts exponent notation, so 1e5 arrives from a form the browser
      # called valid. Anything at all arrives from a request that skipped the form.
      for {field, said} <- [
            {%{price: "four hundred"}, "Price has to be an amount"},
            {%{stock_count: "1e5"}, "Stock on hand has to be a whole number"},
            {%{warranty_months: "1e5"}, "Warranty in months has to be a whole number"}
          ] do
        assert {:refused, params, _server} =
                 submit(
                   NewProductPage,
                   :publish,
                   form(Enum.to_list(fields.(field))),
                   staff(:catalog_manager)
                 )

        assert params.problem =~ said
      end

      for {field, said} <- [
            {%{percent_off: "1e5"}, "Percent off has to be a whole number"},
            {%{percent_off: "9223372036854775808"},
             "Percent off must be less than or equal to 100"},
            {%{percent_off: "0"}, "Percent off must be greater than or equal to 1"},
            {%{days: "1e5"}, "Days has to be a whole number"},
            {%{days: "99999999999999999999"}, "Days must be less than or equal to 365"},
            {%{days: "0"}, "Days must be greater than or equal to 1"}
          ] do
        promotion =
          Map.merge(%{code: "MAYHEM", category: "displays", percent_off: "10", days: "30"}, field)

        assert {:refused, params, _server} =
                 submit(
                   NewPromotionPage,
                   :propose,
                   form(Enum.to_list(promotion)),
                   staff(:pricing_manager)
                 )

        assert params.problem =~ said
      end
    end

    test "a price the shop could not charge is refused, and nothing is repriced" do
      details =
        %{}
        |> Tower.Catalog.list_product_details!(actor: actor(:catalog_manager))
        |> List.first()

      for typed <- ["40000000000000000", "100000000.01", "1e30"] do
        assert {:refused, params, _server} =
                 submit(
                   ProductPage,
                   :reprice,
                   Map.put(form(price: typed), :id, details.id),
                   staff(:catalog_manager)
                 )

        assert params.problem =~ "Price"
      end

      assert {:ok, state, _server} =
               open(ProductPage, %{id: details.id}, staff(:catalog_manager))

      assert state.price_cents == details.price_cents

      # The catalog still reads, which is what an overflowing price took down.
      assert {:ok, catalog, _server} = open(CatalogPage, %{}, staff(:catalog_manager))
      assert catalog.entries != []
    end

    test "a product refused halfway leaves nothing behind" do
      admin = actor(:admin)

      assert {:listed, _first, _server} =
               submit(
                 NewProductPage,
                 :publish,
                 form(
                   name: "Riser",
                   brand: "Meridian",
                   sku: "MRD-RISE",
                   category: "displays",
                   illustration: "displays",
                   summary: "Lifts a screen",
                   description: "A riser that lifts a screen.",
                   specifications: "Height: 12 cm",
                   in_the_box: "Riser",
                   price: "80.00",
                   stock_count: "3",
                   warranty_months: "12"
                 ),
                 staff(:catalog_manager)
               )

      before = length(Tower.Core.list_products!(%{}, actor: admin))

      assert {:refused, params, _server} =
               submit(
                 NewProductPage,
                 :publish,
                 form(
                   name: "Monitor",
                   brand: "Clearfield",
                   sku: "MRD-RISE",
                   category: "displays",
                   illustration: "displays",
                   summary: "Bright",
                   description: "A monitor that is bright.",
                   specifications: "Size: 24 inch",
                   in_the_box: "Monitor",
                   price: "400.00",
                   stock_count: "6",
                   warranty_months: "24"
                 ),
                 staff(:catalog_manager)
               )

      assert params.problem =~ "SKU"
      assert length(Tower.Core.list_products!(%{}, actor: admin)) == before
    end

    test "the catalog shows what a promotion has the product selling at" do
      pricing = staff(:pricing_manager)

      announce(
        NewPromotionPage,
        form(code: "KEYSDOWN", category: "peripherals", percent_off: "10", days: "30"),
        pricing
      )

      assert {:ok, state, _server} = open(CatalogPage, %{}, staff(:catalog_manager))

      assert [entry] = state.entries
      assert entry.price_cents == 10_000
      assert entry.payable_cents == 9_000
      assert entry.promotion_code == "KEYSDOWN"
      assert entry.discounted?
    end

    test "a code-gated promotion shows what the code would unlock" do
      pricing = staff(:pricing_manager)

      announce(
        NewPromotionPage,
        form(
          code: "KEYSDOWN",
          category: "peripherals",
          percent_off: "20",
          requires_code: true,
          days: "30"
        ),
        pricing
      )

      assert {:ok, state, _server} = open(CatalogPage, %{}, staff(:catalog_manager))

      assert [entry] = state.entries
      assert entry.payable_cents == 8_000
      assert entry.promotion_code == "KEYSDOWN"
      assert entry.needs_code?
    end

    test "a product no promotion touches sells at its list price" do
      assert {:ok, state, _server} = open(CatalogPage, %{}, staff(:catalog_manager))

      assert [entry] = state.entries
      refute entry.discounted?
    end

    test "a record keeps what was done to it, and by which role", %{product: product} do
      details = Catalog.product_details!(product.id, %{}, actor: actor(:catalog_manager))

      submit(
        ProductPage,
        :reprice,
        Map.put(form(price: "77.00"), :id, details.id),
        staff(:catalog_manager)
      )

      assert {:ok, state, _server} =
               open(ProductPage, %{id: details.id}, staff(:catalog_manager))

      assert %{entries: [entry], total: 1} = state.history
      assert entry.action == "Repriced"
      assert entry.detail == "$100.00 to $77.00"
      assert entry.role == "Catalog manager"
    end

    test "a refused action says why, in words, rather than raising" do
      assert {:refused, params, _server} =
               submit(
                 NewProductPage,
                 :publish,
                 form(
                   name: "",
                   brand: "Clearfield",
                   sku: "CLF-99",
                   category: "displays",
                   illustration: "displays",
                   summary: "Bright",
                   description: "A monitor.",
                   price: "400.00",
                   stock_count: "6",
                   warranty_months: "24"
                 ),
                 staff(:catalog_manager)
               )

      assert params.problem =~ "Name"
      refute params.problem =~ "Ash."
    end

    test "a catalog manager reprices a product", %{product: product} do
      details = Catalog.product_details!(product.id, %{}, actor: actor(:catalog_manager))

      assert {:reloaded, params, _server} =
               submit(
                 ProductPage,
                 :reprice,
                 Map.put(form(price: "89.50"), :id, details.id),
                 staff(:catalog_manager)
               )

      assert params.price_cents == 8_950
      assert params.notice == "Price saved."
    end

    test "delisting asks before it does it", %{product: product} do
      details = Catalog.product_details!(product.id, %{}, actor: actor(:catalog_manager))

      assert {:ok, state, _server} =
               open(ProductPage, %{id: details.id}, staff(:catalog_manager))

      refute state.confirming?

      assert {:reloaded, params, _server} =
               submit(ProductPage, :delist, %{id: details.id}, staff(:catalog_manager))

      refute params.listed?
      assert params.notice == "Taken off the storefront."

      # It is off the storefront, not destroyed.
      assert {:ok, gone, _server} =
               open(ProductPage, %{id: details.id}, staff(:catalog_manager))

      assert gone.found?
      refute gone.listed?
      assert Tower.Api.list_products!(%{}, actor: actor(:customer)) == []

      assert {:reloaded, back, _server} =
               submit(ProductPage, :relist, %{id: details.id}, staff(:catalog_manager))

      assert back.listed?
      assert [_one] = Tower.Api.list_products!(%{}, actor: actor(:customer))
    end

    test "a product the catalog does not have reads as missing" do
      assert {:ok, state, _server} =
               open(ProductPage, %{id: Ecto.UUID.generate()}, staff(:catalog_manager))

      refute state.found?
    end

    test "a pricing manager announces and withdraws a promotion" do
      pricing = staff(:pricing_manager)

      assert {:announced, _params, _server} =
               announce(
                 NewPromotionPage,
                 form(code: "SPRING", category: "peripherals", percent_off: "10", days: "30"),
                 pricing
               )

      assert {:ok, listed, _server} = open(PromotionsPage, %{}, pricing)
      assert [%{code: "SPRING", id: id}] = listed.promotions
      refute listed.withdrawing

      assert {:reload, withdrawn, _server} =
               submit(PromotionsPage, :withdraw, %{id: id}, pricing)

      assert withdrawn.promotions == []
      assert withdrawn.notice == "SPRING withdrawn."
    end

    test "a shipping coordinator advances a shipment", %{order: order} do
      shipping = staff(:shipping_coordinator)

      assert {:ok, state, _server} = open(OrderPage, %{id: order.id}, shipping)
      assert state.shipment_status == :pending
      assert state.may_ship?
      refute state.may_refund?

      assert {:reloaded, shipped, _server} =
               submit(OrderPage, :ship, %{id: order.id}, shipping)

      assert shipped.shipment_status == :shipped

      assert {:reloaded, delivered, _server} =
               submit(OrderPage, :deliver, %{id: order.id}, shipping)

      assert delivered.shipment_status == :delivered
    end

    test "a returns handler refunds a charge", %{order: order} do
      returns = staff(:returns_handler)

      assert {:ok, state, _server} = open(OrderPage, %{id: order.id}, returns)
      assert state.charged_cents == 20_000
      assert state.outstanding_cents == 20_000
      refute state.confirming

      assert {:reloaded, params, _server} =
               submit(
                 OrderPage,
                 :refund,
                 Map.merge(%{id: order.id}, form(reason: "Arrived damaged", amount: "200.00")),
                 returns
               )

      assert params.refunded_cents == 20_000
      assert params.outstanding_cents == 0
      assert params.notice == "Refunded."
    end

    test "the dashboard counts a code-gated promotion as running too" do
      pricing = staff(:pricing_manager)

      announce(
        NewPromotionPage,
        form(
          code: "QUIETLY",
          category: "audio",
          percent_off: "15",
          requires_code: true,
          days: "30"
        ),
        pricing
      )

      assert {:ok, state, _server} = open(DashboardPage, %{}, pricing)

      assert Enum.find(state.queues, &(&1.section == :promotions)).count == 1
    end

    test "the reports open on what is selling and move between tabs" do
      assert {:ok, state, _server} = open(ReportsPage, %{}, staff(:analyst))

      assert state.tab == :selling
      assert Enum.map(state.tabs, &elem(&1, 0)) == [:selling, :refunds, :delivery, :lines]
    end

    test "an analyst reads the reports" do
      assert {:ok, state, _server} = open(ReportsPage, %{}, staff(:analyst))

      assert is_list(state.refund_rates)
      assert is_list(state.delivery_times)
      assert state.period == "0"
      assert state.total.revenue_cents == 20_000
    end

    test "an analyst narrows the reports to a period" do
      assert {:reported, params, _server} =
               submit(ReportsPage, :period, chosen("30"), staff(:analyst))

      assert params.period == "30"
      assert params.total.revenue_cents == 20_000

      assert {:reported, unknown, _server} =
               submit(ReportsPage, :period, chosen("nonsense"), staff(:analyst))

      assert unknown.period == "0"
    end
  end

  describe "sending an order" do
    setup %{product: product} do
      customer = Core.create_customer!(%{}, actor: actor(:customer))
      buyer = actor(:customer, customer.id)
      order = Core.create_order!(customer.id, %{}, actor: buyer)
      Core.add_order_line!(order.id, product.id, 1, 5000, %{}, actor: buyer)
      Payments.charge_order!(%{order_id: order.id, amount_cents: 5000}, actor: buyer)

      %{unshipped: order, shipping: staff(:shipping_coordinator)}
    end

    test "a paid order with no shipment is waiting to be sent", %{
      unshipped: unshipped,
      shipping: shipping
    } do
      assert {:ok, state, _server} = open(ShipmentsPage, %{}, shipping)

      assert Enum.map(state.unsent, & &1.id) == [unshipped.id]
    end

    test "a shipment is created for it and leaves the waiting list", %{
      unshipped: unshipped,
      shipping: shipping
    } do
      assert {:reloaded, params, _server} =
               submit(
                 OrderPage,
                 :send,
                 Map.merge(
                   %{id: unshipped.id},
                   form(carrier: "Parcel co", tracking_number: "PCO0000002")
                 ),
                 shipping
               )

      assert params.tracking_number == "PCO0000002"
      assert params.shipment_status == :pending
      assert params.notice == "Label made."

      # Off the packing queue, and onto the one waiting for the carrier.
      assert {:ok, listed, _server} = open(ShipmentsPage, %{}, shipping)
      assert listed.unsent == []
      assert Enum.any?(listed.labelled, &(&1.tracking_number == "PCO0000002"))
    end

    test "an order nobody has paid for is not waiting to be sent", %{shipping: shipping} do
      customer = Core.create_customer!(%{}, actor: actor(:customer))
      buyer = actor(:customer, customer.id)
      unpaid = Core.create_order!(customer.id, %{}, actor: buyer)

      assert {:ok, state, _server} = open(ShipmentsPage, %{}, shipping)

      refute unpaid.id in Enum.map(state.unsent, & &1.id)
    end
  end

  describe "settling a refund request" do
    setup %{order: order} do
      customer =
        actor(:customer, Core.list_customers!(%{}, actor: actor(:admin)) |> hd() |> Map.get(:id))

      Payments.request_refund!(
        %{order_id: order.id, reason: "It arrived bent"},
        actor: customer
      )

      %{returns: staff(:returns_handler)}
    end

    test "the queue lists what is waiting", %{returns: returns} do
      assert {:ok, state, _server} = open(RefundsPage, %{}, returns)

      assert [%{reason: "It arrived bent"}] = state.requests
    end

    test "approving it refunds the order and clears the queue", %{returns: returns} do
      {:ok, state, _server} = open(RefundsPage, %{}, returns)
      [request] = state.requests

      assert {:reloaded, params, _server} =
               submit(
                 OrderPage,
                 :settle,
                 Map.merge(
                   %{id: request.order_id, outcome: :approved},
                   form(resolution: "Sorry about that.", amount: "200.00")
                 ),
                 returns
               )

      assert params.request == nil
      assert params.refunded_cents == 20_000
      assert params.outstanding_cents == 0

      assert params.refunded?
    end

    test "an address of street, suburb and postcode may be posted", %{returns: returns} do
      customer = Core.create_customer!(%{}, actor: actor(:customer))
      buyer = actor(:customer, customer.id)

      Tower.Accounts.save_profile!(
        %{
          customer_id: customer.id,
          name: "Ada Lovelace",
          email: "ada@example.com",
          shipping_address: "12 Ellery Street, Fitzroy, 3065"
        },
        actor: buyer
      )

      order = Core.create_order!(customer.id, %{}, actor: buyer)

      Tower.Accounts.capture_order_delivery!(
        %{
          order_id: order.id,
          customer_id: customer.id,
          name: "Ada Lovelace",
          shipping_address: "12 Ellery Street, Fitzroy, 3065"
        },
        actor: actor(:admin)
      )

      assert {:ok, state, _server} = open(OrderPage, %{id: order.id}, returns)

      assert state.postable?
    end

    test "an order nobody paid for is not a refunded one", %{returns: returns} do
      admin = actor(:admin)
      customer = Core.create_customer!(%{}, actor: actor(:customer))
      buyer = actor(:customer, customer.id)
      order = Core.create_order!(customer.id, %{}, actor: buyer)

      assert {:ok, state, _server} = open(OrderPage, %{id: order.id}, returns)

      refute state.refunded?
      assert state.charged_cents == 0
      assert Core.list_orders!(%{}, actor: admin) != []
    end

    test "declining it clears the queue without refunding", %{returns: returns} do
      {:ok, state, _server} = open(RefundsPage, %{}, returns)
      [request] = state.requests

      assert {:reloaded, params, _server} =
               submit(
                 OrderPage,
                 :settle,
                 Map.merge(
                   %{id: request.order_id, outcome: :declined},
                   form(resolution: "It left here straight.")
                 ),
                 returns
               )

      assert params.request == nil
      assert params.refunded_cents == 0
    end

    test "a refund larger than the order says so and leaves the request waiting", %{
      returns: returns
    } do
      {:ok, state, _server} = open(RefundsPage, %{}, returns)
      [request] = state.requests

      assert {:refused, params, _server} =
               submit(
                 OrderPage,
                 :settle,
                 Map.merge(
                   %{id: request.order_id, outcome: :approved},
                   form(resolution: "Trying too much.", amount: "9999.00")
                 ),
                 returns
               )

      assert params.problem != ""
      refute params.problem =~ "Ash."

      assert {:ok, still, _server} = open(RefundsPage, %{}, returns)
      assert [_waiting] = still.requests
    end

    test "a settled request can be refunded for part of the order", %{returns: returns} do
      {:ok, state, _server} = open(RefundsPage, %{}, returns)
      [request] = state.requests

      assert {:reloaded, params, _server} =
               submit(
                 OrderPage,
                 :settle,
                 Map.merge(
                   %{id: request.order_id, outcome: :approved},
                   form(resolution: "The cable only.", amount: "48.00")
                 ),
                 returns
               )

      assert params.refunded_cents == 4_800
      assert params.outstanding_cents == 15_200
    end

    test "a role with no business settling one may not open the page" do
      assert {:refused, 403, _server} = open(RefundsPage, %{}, staff(:shipping_coordinator))
    end
  end

  describe "code-gated promotions" do
    test "a promotion may be announced as needing its code" do
      pricing = staff(:pricing_manager)

      assert {:announced, _params, _server} =
               announce(
                 NewPromotionPage,
                 form(
                   code: "QUIET",
                   category: "peripherals",
                   percent_off: "30",
                   days: "14",
                   requires_code: true
                 ),
                 pricing
               )

      assert {:ok, state, _server} = open(PromotionsPage, %{}, pricing)
      assert [%{code: "QUIET", requires_code?: true}] = state.promotions
    end

    test "a promotion announced without the box is automatic" do
      pricing = staff(:pricing_manager)

      assert {:announced, _params, _server} =
               announce(
                 NewPromotionPage,
                 form(code: "OPENSALE", category: "peripherals", percent_off: "5", days: "14"),
                 pricing
               )

      assert {:ok, state, _server} = open(PromotionsPage, %{}, pricing)
      assert [%{code: "OPENSALE", requires_code?: false}] = state.promotions
    end
  end

  describe "an address on a dispatch screen" do
    test "puts the suburb, state and postcode on one line under the street" do
      assert TowerOps.Format.lines("14 Wharf Road, Port Melbourne, VIC, 3207") ==
               ["14 Wharf Road", "Port Melbourne VIC 3207"]
    end

    test "keeps a second street line of its own" do
      assert TowerOps.Format.lines("Unit 2, 9 Kelvin Road, Fitzroy, VIC, 3065") ==
               ["Unit 2", "9 Kelvin Road", "Fitzroy VIC 3065"]
    end

    test "leaves an address too short to post as it was given" do
      assert TowerOps.Format.lines("1 Analytical Way") == ["1 Analytical Way"]
    end

    test "has nothing to show when there is no address" do
      assert TowerOps.Format.lines(nil) == []
    end
  end

  describe "the order a trail reads in" do
    test "entries written at the same instant still read newest first" do
      admin = actor(:admin)
      subject = Ecto.UUID.generate()
      at = DateTime.utc_now()

      for step <- 1..8 do
        Tower.Audit.backfill_action!(
          %{
            subject_id: subject,
            kind: :order,
            subject: "TWR-TIE",
            action: "Step #{step}",
            by: "Seed",
            role: :admin,
            at: at
          },
          actor: admin
        )
      end

      actions = subject |> Tower.Audit.entries_about!(%{}, actor: admin) |> Enum.map(& &1.action)

      assert actions == Enum.map(8..1//-1, &"Step #{&1}")
    end
  end

  describe "what the audit refuses" do
    test "a customer may not write an entry about a product" do
      buyer = actor(:customer, Core.create_customer!(%{}, actor: actor(:admin)).id)

      assert {:error, %Ash.Error.Forbidden{}} =
               Tower.Audit.record_action(
                 %{
                   subject_id: Ecto.UUID.generate(),
                   kind: :product,
                   subject: "Something",
                   action: "Repriced",
                   role: :customer
                 },
                 actor: buyer
               )
    end

    test "an order records that it was placed and charged, with no console involved" do
      admin = actor(:admin)
      catalog_manager = actor(:catalog_manager)
      product = Core.create_product!(%{}, actor: catalog_manager)

      Catalog.publish_product_details!(
        %{
          product_id: product.id,
          name: "Audited item",
          description: "Bought through the storefront.",
          category: "accessories",
          price_cents: 5_000
        },
        actor: catalog_manager
      )

      record = Core.create_customer!(%{}, actor: admin)
      buyer = actor(:customer, record.id)

      order =
        Tower.Checkout.place_order!(
          record.id,
          [%{product_id: product.id, quantity: 1}],
          %{},
          actor: buyer
        )

      actions =
        admin
        |> TowerOps.Record.history(order.id)
        |> Map.fetch!(:entries)
        |> Enum.map(& &1.action)

      assert "Placed" in actions
      assert "Charged" in actions
    end
  end
end
