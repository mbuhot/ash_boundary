defmodule Tower.Core.OrderLine do
  @moduledoc "The anchor tying one order to one product, at the price it sold for."

  use Ash.Resource,
    domain: Tower.Core,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  alias Tower.Core.Changes.SetLineTotal

  postgres do
    table "order_lines"
    repo Tower.Repo
  end

  attributes do
    uuid_primary_key :id, description: "The identity of this line."

    attribute :quantity, :integer,
      allow_nil?: false,
      public?: true,
      description: "How many were bought."

    attribute :unit_price_cents, :integer,
      allow_nil?: false,
      public?: true,
      description: "What one cost at the time of the order, not what it costs now."

    attribute :list_price_cents, :integer,
      public?: true,
      description: "What one listed for at the time, and nil when it was not discounted."

    attribute :line_total_cents, :integer,
      allow_nil?: false,
      public?: true,
      writable?: false,
      description: "Quantity times unit price, fixed when the line is created."

    attribute :order_id, :uuid,
      allow_nil?: false,
      public?: true,
      description: "Which order anchor this line is part of."

    attribute :product_id, :uuid,
      allow_nil?: false,
      public?: true,
      description: "Which product anchor was bought."
  end

  relationships do
    belongs_to :order, Tower.Core.Order do
      allow_nil? false
      define_attribute? false
      description "The order this line belongs to."
    end

    belongs_to :product, Tower.Core.Product do
      allow_nil? false
      define_attribute? false
      description "The product this line was for."
    end
  end

  calculations do
    calculate :list_line_cents,
              :integer,
              expr(quantity * if(is_nil(list_price_cents), unit_price_cents, list_price_cents)) do
      description "What this line listed for before any discount."
    end
  end

  actions do
    read :read do
      primary? true
      description "Lists the order lines the actor may see."
    end

    destroy :destroy do
      primary? true
      description "Removes an order line."
    end

    create :create do
      primary? true
      description "Adds a line to an order, fixing its total at today's price."
      accept [:order_id, :product_id, :quantity, :unit_price_cents, :list_price_cents]
      change SetLineTotal
    end
  end

  policies do
    bypass actor_attribute_equals(:role, :admin) do
      description "An admin may do anything with an order line."
      authorize_if always()
    end

    policy action_type(:read) do
      description "An analyst, a shipping coordinator or a returns handler may read any order line, and a customer the lines of their own orders."
      authorize_if actor_attribute_equals(:role, :analyst)
      authorize_if actor_attribute_equals(:role, :shipping_coordinator)
      authorize_if actor_attribute_equals(:role, :returns_handler)
      authorize_if expr(order.customer_id == ^actor(:customer_id))
    end

    policy action_type(:create) do
      description "A customer may add a line to their own order."
      authorize_if expr(order.customer_id == ^actor(:customer_id))
    end

    policy action_type(:destroy) do
      description "Only an admin may erase an order line."
      forbid_unless actor_attribute_equals(:role, :admin)
      authorize_if always()
    end
  end
end
