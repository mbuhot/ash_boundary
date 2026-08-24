defmodule Tower.Payments.Refund do
  @moduledoc "Money given back for a `Tower.Core.Order` anchor."

  use Ash.Resource,
    domain: Tower.Payments,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  alias Tower.Payments.Actions.RefundInFull
  alias Tower.Payments.Changes.LimitToOrderTotal

  postgres do
    table "refunds"
    repo Tower.Repo
  end

  attributes do
    uuid_primary_key :id, description: "The identity of this refund."

    attribute :amount_cents, :integer,
      allow_nil?: false,
      public?: true,
      constraints: [min: 1],
      description: "How much was given back."

    attribute :reason, :string, public?: true, description: "Why it was given back."

    attribute :order_id, :uuid,
      allow_nil?: false,
      public?: true,
      description: "Which order anchor was refunded."
  end

  relationships do
    belongs_to :order, Tower.Core.Order do
      allow_nil? false
      writable? false
      define_attribute? false
      description "The anchor this refund was against."
    end
  end

  actions do
    read :read do
      primary? true
      description "Lists the refunds the actor may see."
    end

    destroy :destroy do
      primary? true
      description "Removes a refund record."
    end

    create :create do
      primary? true
      description "Refunds an order, for no more than the order came to."
      accept [:order_id, :amount_cents, :reason]
      change LimitToOrderTotal
    end

    action :refund_in_full, :struct do
      constraints instance_of: __MODULE__
      description "Gives back everything charged against an order and not yet refunded."

      argument :order_id, :uuid, allow_nil?: false, description: "Which order to refund."
      argument :reason, :string, description: "Why it is being given back."

      run RefundInFull
    end
  end

  policies do
    bypass actor_attribute_equals(:role, :admin) do
      description "An admin may do anything with a refund."
      authorize_if always()
    end

    policy action_type(:read) do
      description "An analyst or a returns handler may read any refund, and a customer the refunds on their own orders."
      authorize_if actor_attribute_equals(:role, :analyst)
      authorize_if actor_attribute_equals(:role, :returns_handler)
      authorize_if expr(order.customer_id == ^actor(:customer_id))
    end

    policy action([:create, :refund_in_full]) do
      description "A returns handler may give money back."
      authorize_if actor_attribute_equals(:role, :returns_handler)
    end

    policy action_type(:destroy) do
      description "Only an admin may erase a refund."
      forbid_unless actor_attribute_equals(:role, :admin)
      authorize_if always()
    end
  end
end
