defmodule Tower.Core.Order do
  @moduledoc "The anchor identifying one order."

  use Ash.Resource,
    domain: Tower.Core,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  @gst_divisor 11

  postgres do
    table "orders"
    repo Tower.Repo
  end

  attributes do
    uuid_primary_key :id, description: "The identity payments and shipping point at."

    attribute :delivery_cents, :integer,
      allow_nil?: false,
      default: 0,
      public?: true,
      description: "What was charged to send it, fixed when the order is placed."

    attribute :number, :integer,
      generated?: true,
      allow_nil?: false,
      public?: true,
      writable?: false,
      description: "The order's counter, which the reference customers quote is built from."

    create_timestamp :inserted_at, writable?: true, description: "When the order was placed."

    attribute :customer_id, :uuid,
      allow_nil?: false,
      public?: true,
      description: "Which customer anchor placed it."
  end

  relationships do
    belongs_to :customer, Tower.Core.Customer do
      allow_nil? false
      define_attribute? false
      description "The customer who placed this order."
    end

    has_many :order_lines, Tower.Core.OrderLine do
      description "The lines making up this order."
    end
  end

  aggregates do
    sum :total_cents, :order_lines, :line_total_cents do
      default 0
      description "What the order came to, summed by the database."
    end

    count :line_count, :order_lines do
      description "How many lines the order has."
    end

    sum :item_count, :order_lines, :quantity do
      default 0
      description "How many items are on it in total."
    end

    sum :list_total_cents, :order_lines, :list_line_cents do
      default 0
      description "What its lines listed for before any discount."
    end
  end

  calculations do
    calculate :reference, :string, expr(fragment("'TWR-' || lpad(?::text, 5, '0')", number)) do
      description "What the order is called on a page, a receipt or the phone."
    end

    calculate :gst_cents,
              :integer,
              expr(
                fragment(
                  "round(? / ?::numeric)::bigint",
                  total_cents + delivery_cents,
                  @gst_divisor
                )
              ) do
      description "The GST already inside what the order came to."
    end
  end

  actions do
    read :read do
      primary? true
      description "Lists the orders the actor may see."
    end

    create :create do
      primary? true
      accept [:customer_id, :delivery_cents]
      description "Places an order for a customer."
    end

    update :backdate do
      description "Moves when an order was placed, so demonstration data reads sensibly."
      accept [:inserted_at]
    end

    destroy :destroy do
      primary? true
      description "Removes an order."
    end

    read :with_total do
      get? true
      description "Fetches one order with its total loaded."
      argument :order_id, :uuid, allow_nil?: false
      filter expr(id == ^arg(:order_id))
      prepare build(load: [:total_cents])
    end
  end

  policies do
    bypass actor_attribute_equals(:role, :admin) do
      description "An admin may do anything with an order."
      authorize_if always()
    end

    policy action_type(:read) do
      description "An analyst, a shipping coordinator or a returns handler may read any order, and a customer their own."
      authorize_if actor_attribute_equals(:role, :analyst)
      authorize_if actor_attribute_equals(:role, :shipping_coordinator)
      authorize_if actor_attribute_equals(:role, :returns_handler)
      authorize_if expr(customer_id == ^actor(:customer_id))
    end

    policy action_type(:create) do
      description "A customer may place an order of their own."
      authorize_if expr(customer_id == ^actor(:customer_id))
    end

    policy action(:backdate) do
      description "Only an admin may backdate an order."
      forbid_unless actor_attribute_equals(:role, :admin)
      authorize_if always()
    end

    policy action_type(:destroy) do
      description "Only an admin may erase an order."
      forbid_unless actor_attribute_equals(:role, :admin)
      authorize_if always()
    end
  end
end
