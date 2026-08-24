defmodule Tower.Api.OrderLine do
  @moduledoc """
  A line on an order, named as the catalog named it.

  Prices here are what was charged, not what the product lists for now. A later change
  to the catalog, the customer's standing or a promotion never moves them.
  """

  use Ash.Resource,
    domain: Tower.Api,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer],
    extensions: [AshJsonApi.Resource],
    primary_read_warning?: false

  alias Tower.Api.Reads.OrderLines

  json_api do
    type "order_line"
    includes([:order, product: [:reviews]])
  end

  postgres do
    table "api_order_lines"
    repo Tower.Repo
    migrate? false
  end

  attributes do
    attribute :id, :uuid,
      primary_key?: true,
      allow_nil?: false,
      public?: true,
      description: "The line's identity."

    attribute :order_id, :uuid, public?: true, description: "Which order it is part of."
    attribute :product_id, :uuid, public?: true, description: "Which product was bought."

    attribute :product_name, :string,
      public?: true,
      description: "What the product is called, and nil for one with no catalog entry."

    attribute :product_category, :string,
      public?: true,
      description: "The grouping the product belongs to."

    attribute :image, :string,
      public?: true,
      description: "Where the product's picture is served from."

    attribute :image_alt, :string,
      public?: true,
      description: "What a screen reader says in its place."

    attribute :quantity, :integer, public?: true, description: "How many were bought."

    attribute :list_price_cents, :integer,
      public?: true,
      description: "What one listed for at the time of the order."

    attribute :unit_price_cents, :integer,
      public?: true,
      description: "What one cost at the time of the order."

    attribute :line_total_cents, :integer,
      public?: true,
      description: "Quantity times the price it was bought at."
  end

  relationships do
    belongs_to :order, Tower.Api.Order do
      define_attribute? false
      writable? false
      source_attribute :order_id
      public? true
      description "The order it is part of."
    end

    belongs_to :product, Tower.Api.Product do
      define_attribute? false
      writable? false
      source_attribute :product_id
      public? true
      description "What was bought."
    end
  end

  actions do
    read :list do
      primary? true
      description "Lists order lines, oldest order first."

      argument :order_id, :uuid, description: "Narrows to one order."

      filter expr(is_nil(^arg(:order_id)) or order_id == ^arg(:order_id))

      modify_query {OrderLines, :modify, []}
      prepare build(sort: [order_id: :asc, id: :asc])
      pagination offset?: true, countable: true, required?: false
    end
  end

  policies do
    bypass actor_attribute_equals(:role, :admin) do
      description "An admin may do anything with an order line."
      authorize_if always()
    end

    policy action_type(:read) do
      description "Anyone may read the order lines."
      authorize_if always()
    end
  end
end
