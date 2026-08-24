defmodule Tower.Core.Customer do
  @moduledoc "The anchor identifying one customer."

  use Ash.Resource,
    domain: Tower.Core,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  postgres do
    table "customers"
    repo Tower.Repo
  end

  attributes do
    uuid_primary_key :id, description: "The identity every satellite domain points at."
    create_timestamp :inserted_at, description: "When this customer was first known."
  end

  relationships do
    has_many :orders, Tower.Core.Order do
      description "Every order this customer has placed."
    end
  end

  aggregates do
    count :order_count, :orders do
      description "How many orders this customer has placed, counted by the database."
    end
  end

  actions do
    read :read do
      primary? true
      description "Lists the customers the actor may see."
    end

    create :create do
      primary? true
      description "Registers a customer anchor, which carries no personal data."
    end

    destroy :destroy do
      primary? true
      description "Removes a customer anchor."
    end
  end

  policies do
    bypass actor_attribute_equals(:role, :admin) do
      description "An admin may do anything with a customer."
      authorize_if always()
    end

    policy action_type(:read) do
      description "An analyst may read any customer, and a customer their own record."
      authorize_if actor_attribute_equals(:role, :analyst)
      authorize_if expr(id == ^actor(:customer_id))
    end

    policy action_type(:create) do
      description "A shopper with no account yet may create their own customer record."
      forbid_unless actor_attribute_equals(:role, :customer)
      authorize_if expr(is_nil(^actor(:customer_id)))
    end

    policy action_type(:destroy) do
      description "Only an admin may erase a customer."
      forbid_unless actor_attribute_equals(:role, :admin)
      authorize_if always()
    end
  end
end
