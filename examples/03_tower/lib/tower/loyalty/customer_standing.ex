defmodule Tower.Loyalty.CustomerStanding do
  @moduledoc "Where one customer stands in the loyalty scheme."

  use Ash.Resource,
    domain: Tower.Loyalty,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  postgres do
    table "customer_standings"
    repo Tower.Repo
  end

  @vip_threshold_cents 100_000

  identities do
    identity :one_per_customer, [:customer_id]
  end

  attributes do
    uuid_primary_key :id, description: "The identity of this enrolment."

    attribute :customer_id, :uuid,
      allow_nil?: false,
      public?: true,
      description: "Which customer anchor is enrolled."
  end

  relationships do
    belongs_to :customer, Tower.Core.Customer do
      allow_nil? false
      writable? false
      define_attribute? false
      description "The anchor whose spending decides this standing."
    end
  end

  aggregates do
    sum :lifetime_spend_cents, [:customer, :orders, :order_lines], :line_total_cents do
      default 0
      description "Everything this customer has ever spent, summed by the database."
    end
  end

  calculations do
    calculate :vip?, :boolean, expr(lifetime_spend_cents >= @vip_threshold_cents) do
      description "Whether lifetime spend has crossed the VIP threshold."
    end
  end

  actions do
    read :read do
      primary? true
      description "Lists the standings the actor may see."
    end

    destroy :destroy do
      primary? true
      description "Removes a customer from the scheme."
    end

    create :create do
      primary? true
      description "Enrols a customer in the scheme, once."
      accept [:customer_id]
      upsert? true
      upsert_identity :one_per_customer
    end

    read :vip do
      description "Lists only the standings that count as VIP, per the threshold above."
      filter expr(vip? == true)
    end
  end

  policies do
    bypass actor_attribute_equals(:role, :admin) do
      description "An admin may do anything with a standing."
      authorize_if always()
    end

    policy action_type(:read) do
      description "An analyst may read any standing, and a customer their own."
      authorize_if actor_attribute_equals(:role, :analyst)
      authorize_if expr(customer_id == ^actor(:customer_id))
    end

    policy action_type(:create) do
      description "An admin may enrol anyone in the scheme, and a customer themselves."
      authorize_if actor_attribute_equals(:role, :admin)
      authorize_if expr(customer_id == ^actor(:customer_id))
    end

    policy action_type(:destroy) do
      description "Only an admin may take a customer out of the scheme."
      forbid_unless actor_attribute_equals(:role, :admin)
      authorize_if always()
    end
  end
end
