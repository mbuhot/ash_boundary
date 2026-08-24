defmodule Tower.Api.Order do
  @moduledoc """
  An order, with the money and fulfilment the satellites hold against it.
  """

  use Ash.Resource,
    domain: Tower.Api,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer],
    extensions: [AshJsonApi.Resource],
    primary_read_warning?: false

  alias Tower.Api.Actions.Checkout
  alias Tower.Api.Actions.RequestRefund
  alias Tower.Api.Reads.Orders

  json_api do
    type "order"
    includes([:customer, lines: [:product]])
  end

  postgres do
    table "api_orders"
    repo Tower.Repo
    migrate? false
  end

  attributes do
    attribute :id, :uuid,
      primary_key?: true,
      allow_nil?: false,
      public?: true,
      description: "The order anchor's identity."

    attribute :reference, :string,
      public?: true,
      description: "What a customer quotes when they get in touch."

    attribute :placed_at, :utc_datetime_usec,
      public?: true,
      description: "When the order was placed."

    attribute :customer_id, :uuid, public?: true, description: "Who placed it."

    attribute :customer_name, :string,
      public?: true,
      description: "What that customer is called."

    attribute :shipping_address, :string,
      public?: true,
      description: "Where the parcel goes."

    attribute :customer_phone, :string,
      public?: true,
      description: "What the courier calls."

    attribute :line_count, :integer, public?: true, description: "How many lines it has."

    attribute :item_count, :integer,
      public?: true,
      description: "How many items in total."

    attribute :list_total_cents, :integer,
      public?: true,
      description: "What the lines listed for before any discount."

    attribute :payable_cents, :integer,
      public?: true,
      description: "What the lines come to at the prices they were bought at."

    attribute :saving_cents, :integer,
      public?: true,
      description: "What the customer's standing and any promotion took off."

    attribute :gst_cents, :integer,
      public?: true,
      description: "The GST component of what was paid."

    attribute :delivery_cents, :integer,
      public?: true,
      description: "What was charged to send it."

    attribute :total_cents, :integer,
      public?: true,
      description: "What the lines came to, at the prices they were bought for."

    attribute :charged_cents, :integer,
      public?: true,
      description: "Everything charged against it."

    attribute :refunded_cents, :integer,
      public?: true,
      description: "Everything refunded against it."

    attribute :outstanding_cents, :integer,
      public?: true,
      description: "What has been charged and not yet given back."

    attribute :arrives_from, :date,
      public?: true,
      description: "The soonest a standard delivery is promised."

    attribute :arrives_to, :date,
      public?: true,
      description: "The latest a standard delivery is promised."

    attribute :shipment_status, :atom,
      constraints: [one_of: [:pending, :shipped, :delivered]],
      public?: true,
      description: "How far along its latest shipment is."

    attribute :carrier, :string, public?: true, description: "Who is carrying it."

    attribute :tracking_number, :string,
      public?: true,
      description: "The carrier's reference for the parcel."

    attribute :delivered_at, :utc_datetime_usec,
      public?: true,
      description: "When it arrived."

    attribute :refund_status, :atom,
      constraints: [one_of: [:pending, :approved, :declined]],
      public?: true,
      description: "Where the latest refund request has got to, and nil when none was asked for."

    attribute :refund_reason, :string,
      public?: true,
      description: "Why the customer asked, and nil when they have not."

    attribute :refund_requested_at, :utc_datetime_usec,
      public?: true,
      description: "When they asked, and nil when they have not."

    attribute :refund_resolution, :string,
      public?: true,
      description: "What the returns handler said when they settled it."
  end

  relationships do
    belongs_to :customer, Tower.Api.Customer do
      define_attribute? false
      writable? false
      source_attribute :customer_id
      public? true
      description "Who placed it."
    end

    has_many :lines, Tower.Api.OrderLine do
      writable? false
      destination_attribute :order_id
      public? true
      description "What was bought on it."
    end
  end

  calculations do
    calculate :postable?, :boolean, Tower.Api.Calculations.Postable do
      public? true
      description "Whether a carrier would take the address this order is going to."
    end

    calculate :progress,
              :atom,
              expr(
                cond do
                  refunded_cents > 0 and refunded_cents >= charged_cents -> :refunded
                  shipment_status == :delivered -> :delivered
                  shipment_status == :shipped -> :shipped
                  true -> :packing
                end
              ) do
      public? true
      description "Where the order has got to, with a refund that ends it outranking the parcel."
    end

    calculate :partly_refunded?,
              :boolean,
              expr(refunded_cents > 0 and refunded_cents < charged_cents) do
      public? true
      description "Whether some of the money came back on an order that is still running."
    end

    calculate :refunded?, :boolean, expr(refunded_cents > 0) do
      public? true
      description "Whether any of the money taken for this order has been given back."
    end
  end

  actions do
    read :list do
      primary? true
      description "Lists orders, newest first."
      modify_query {Orders, :modify, []}
      prepare build(sort: [placed_at: :desc, id: :asc])
      pagination offset?: true, countable: true, required?: false
    end

    read :awaiting_refund do
      description "Lists orders with a refund request nobody has settled, oldest ask first."

      argument :search, :string, description: "Words to match against the order or the customer."

      filter expr(
               refund_status == :pending and
                 (is_nil(^arg(:search)) or fragment("btrim(?)", ^arg(:search)) == "" or
                    ilike(reference, fragment("'%' || ? || '%'", ^arg(:search))) or
                    ilike(customer_name, fragment("'%' || ? || '%'", ^arg(:search))))
             )

      modify_query {Orders, :modify, []}
      prepare build(sort: [refund_requested_at: :asc, id: :asc])
      pagination offset?: true, countable: true, required?: false
    end

    read :charged do
      description "Lists orders money was taken for that say what was searched for."

      argument :search, :string, description: "Words to match against the order or the customer."

      filter expr(
               charged_cents > 0 and
                 (is_nil(^arg(:search)) or fragment("btrim(?)", ^arg(:search)) == "" or
                    ilike(reference, fragment("'%' || ? || '%'", ^arg(:search))) or
                    ilike(customer_name, fragment("'%' || ? || '%'", ^arg(:search))))
             )

      modify_query {Orders, :modify, []}
      prepare build(sort: [placed_at: :desc, id: :asc])
      pagination offset?: true, countable: true, required?: false
    end

    read :in_shipment_state do
      description "Lists orders whose shipment has reached one of the given states."

      argument :states, {:array, :atom}, allow_nil?: false, description: "Which states count."

      argument :search, :string,
        description: "Words to match against the order, customer, carrier or tracking."

      filter expr(
               shipment_status in ^arg(:states) and
                 (is_nil(^arg(:search)) or fragment("btrim(?)", ^arg(:search)) == "" or
                    ilike(reference, fragment("'%' || ? || '%'", ^arg(:search))) or
                    ilike(customer_name, fragment("'%' || ? || '%'", ^arg(:search))) or
                    ilike(carrier, fragment("'%' || ? || '%'", ^arg(:search))) or
                    ilike(tracking_number, fragment("'%' || ? || '%'", ^arg(:search))))
             )

      modify_query {Orders, :modify, []}
      prepare build(sort: [delivered_at: :desc_nils_first, placed_at: :desc, id: :asc])
      pagination offset?: true, countable: true, required?: false
    end

    read :unsent do
      description "Lists paid orders that nobody has sent yet, oldest first."

      argument :search, :string, description: "Words to match against the order or the customer."

      filter expr(
               outstanding_cents > 0 and is_nil(shipment_status) and
                 (is_nil(^arg(:search)) or fragment("btrim(?)", ^arg(:search)) == "" or
                    ilike(reference, fragment("'%' || ? || '%'", ^arg(:search))) or
                    ilike(customer_name, fragment("'%' || ? || '%'", ^arg(:search))))
             )

      modify_query {Orders, :modify, []}
      prepare build(sort: [placed_at: :asc, id: :asc])
      pagination offset?: true, countable: true, required?: false
    end

    action :checkout, :struct do
      constraints instance_of: __MODULE__
      description "Turns the customer's basket into a paid order and empties it."

      argument :customer_id, :uuid, allow_nil?: false, description: "Whose basket."
      argument :code, :string, description: "A promo code the customer supplied, if any."
      argument :delivery, :string, description: "Which delivery method the customer chose."

      run Checkout
    end

    action :request_refund, :struct do
      constraints instance_of: __MODULE__
      description "Asks for the money back on an order."

      argument :order_id, :uuid, allow_nil?: false, description: "Which order."
      argument :reason, :string, allow_nil?: false, description: "Why they want it back."

      run RequestRefund
    end
  end

  policies do
    bypass actor_attribute_equals(:role, :admin) do
      description "An admin may do anything with an order."
      authorize_if always()
    end

    policy action_type(:read) do
      description "An analyst, a shipping coordinator, a returns handler or a customer may read the orders."
      authorize_if actor_attribute_equals(:role, :analyst)
      authorize_if actor_attribute_equals(:role, :shipping_coordinator)
      authorize_if actor_attribute_equals(:role, :returns_handler)
      authorize_if actor_attribute_equals(:role, :customer)
    end

    policy action(:request_refund) do
      description "A customer may ask for the money back, and Payments allows only their own."
      authorize_if actor_attribute_equals(:role, :customer)
    end

    policy action(:checkout) do
      description "A customer may check out their own basket."
      authorize_if expr(^arg(:customer_id) == ^actor(:customer_id))
    end
  end
end
