defmodule Tower.Accounts.OrderDelivery do
  @moduledoc "Where an order was sent, as the customer gave it at the time."

  use Ash.Resource,
    domain: Tower.Accounts,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  postgres do
    table "order_deliveries"
    repo Tower.Repo
  end

  attributes do
    uuid_primary_key :id, description: "The identity of this record."

    attribute :order_id, :uuid,
      allow_nil?: false,
      public?: true,
      description: "Which order it belongs to."

    attribute :customer_id, :uuid,
      allow_nil?: false,
      public?: true,
      description: "Who placed that order."

    attribute :name, :string, public?: true, description: "Who the parcel is addressed to."

    attribute :shipping_address, :string, public?: true, description: "Where it goes."

    attribute :phone, :string,
      public?: true,
      description: "What the courier calls if there is a problem."

    create_timestamp :captured_at, description: "When these details were taken."
  end

  identities do
    identity :unique_order, [:order_id]
  end

  relationships do
    belongs_to :order, Tower.Core.Order do
      allow_nil? false
      writable? false
      define_attribute? false
      description "The order these details were taken for."
    end
  end

  actions do
    read :read do
      primary? true
      description "Lists the delivery details this actor may see."
    end

    read :for_delivery do
      description "Lists the details a parcel is addressed with."
    end

    create :capture do
      primary? true
      description "Records where an order is to be sent, as its customer gave it."
      accept [:order_id, :customer_id, :name, :shipping_address, :phone]
      upsert? true
      upsert_identity :unique_order
    end
  end

  policies do
    bypass actor_attribute_equals(:role, :admin) do
      description "An admin may do anything with delivery details."
      authorize_if always()
    end

    bypass action(:for_delivery) do
      description "A shipping coordinator or a returns handler may read the details any parcel is addressed with."
      authorize_if actor_attribute_equals(:role, :shipping_coordinator)
      authorize_if actor_attribute_equals(:role, :returns_handler)
    end

    policy action_type(:read) do
      description "A customer may read the delivery details of their own orders."
      authorize_if expr(customer_id == ^actor(:customer_id))
    end

    policy action_type(:create) do
      description "A customer records their own, and the roles that dispatch record any."
      authorize_if expr(customer_id == ^actor(:customer_id))
      authorize_if actor_attribute_equals(:role, :shipping_coordinator)
    end
  end
end
