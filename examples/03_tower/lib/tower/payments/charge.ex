defmodule Tower.Payments.Charge do
  @moduledoc "Money taken for a `Tower.Core.Order` anchor."

  use Ash.Resource,
    domain: Tower.Payments,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  postgres do
    table "charges"
    repo Tower.Repo
  end

  attributes do
    uuid_primary_key :id, description: "The identity of this charge."

    attribute :amount_cents, :integer,
      allow_nil?: false,
      public?: true,
      description: "How much was taken."

    attribute :status, :atom,
      constraints: [one_of: [:captured, :failed]],
      default: :captured,
      public?: true,
      description: "Whether the money actually moved."

    attribute :order_id, :uuid,
      allow_nil?: false,
      public?: true,
      description: "Which order anchor was charged."
  end

  relationships do
    belongs_to :order, Tower.Core.Order do
      allow_nil? false
      writable? false
      define_attribute? false
      description "The anchor this charge was against."
    end
  end

  actions do
    read :read do
      primary? true
      description "Lists the charges the actor may see."
    end

    destroy :destroy do
      primary? true
      description "Removes a charge record."
    end

    create :create do
      primary? true
      description "Records money taken for an order."
      accept [:order_id, :amount_cents]
    end
  end

  policies do
    bypass actor_attribute_equals(:role, :admin) do
      description "An admin may do anything with a charge."
      authorize_if always()
    end

    policy action_type(:read) do
      description "An analyst, a returns handler or a shipping coordinator may read any charge, and a customer the charges on their own orders."
      authorize_if actor_attribute_equals(:role, :analyst)
      authorize_if actor_attribute_equals(:role, :returns_handler)
      authorize_if actor_attribute_equals(:role, :shipping_coordinator)
      authorize_if expr(order.customer_id == ^actor(:customer_id))
    end

    policy action_type(:create) do
      description "A customer may record money taken for their own order."
      authorize_if expr(order.customer_id == ^actor(:customer_id))
    end

    policy action_type(:destroy) do
      description "Only an admin may erase a charge."
      forbid_unless actor_attribute_equals(:role, :admin)
      authorize_if always()
    end
  end
end
