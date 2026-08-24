defmodule Tower.Baskets.Item do
  @moduledoc "One product a customer has chosen but not yet bought."

  use Ash.Resource,
    domain: Tower.Baskets,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  postgres do
    table "basket_items"
    repo Tower.Repo
  end

  attributes do
    uuid_primary_key :id, description: "The identity of this basket line."

    attribute :customer_id, :uuid,
      allow_nil?: false,
      public?: true,
      description: "Whose basket it is in."

    attribute :product_id, :uuid,
      allow_nil?: false,
      public?: true,
      description: "Which product anchor was chosen."

    attribute :quantity, :integer,
      allow_nil?: false,
      public?: true,
      constraints: [min: 1, max: 100],
      description: "How many are wanted."

    update_timestamp :updated_at, description: "When the line last changed."
  end

  relationships do
    belongs_to :customer, Tower.Core.Customer do
      allow_nil? false
      writable? false
      define_attribute? false
      description "The anchor whose basket this is."
    end

    belongs_to :product, Tower.Core.Product do
      allow_nil? false
      writable? false
      define_attribute? false
      description "The anchor that was chosen."
    end
  end

  identities do
    identity :customer_product, [:customer_id, :product_id] do
      description "A basket holds one line per product."
    end
  end

  actions do
    read :read do
      primary? true
      description "Lists the basket lines the actor may see."
    end

    read :for_product do
      description "Lists one customer's lines for one product."
      argument :customer_id, :uuid, allow_nil?: false
      argument :product_id, :uuid, allow_nil?: false
      filter expr(customer_id == ^arg(:customer_id) and product_id == ^arg(:product_id))
    end

    read :for_customer do
      description "Lists one customer's basket."
      argument :customer_id, :uuid, allow_nil?: false
      filter expr(customer_id == ^arg(:customer_id))
    end

    create :put do
      primary? true
      description "Sets how many of a product a customer wants, replacing any earlier line."
      accept [:customer_id, :product_id, :quantity]
      upsert? true
      upsert_identity :customer_product
      upsert_fields [:quantity]
    end

    destroy :destroy do
      primary? true
      description "Takes a line out of the basket."
    end
  end

  policies do
    bypass actor_attribute_equals(:role, :admin) do
      description "An admin may do anything with a basket line."
      authorize_if always()
    end

    policy action_type(:read) do
      description "A customer may read their own basket."
      authorize_if expr(customer_id == ^actor(:customer_id))
    end

    policy action_type([:create, :update, :destroy]) do
      description "A customer may add to, change and clear their own basket."
      authorize_if expr(customer_id == ^actor(:customer_id))
    end
  end
end
