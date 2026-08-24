defmodule Tower.Accounts.Profile do
  @moduledoc "The personal data attached to a `Tower.Core.Customer` anchor."

  use Ash.Resource,
    domain: Tower.Accounts,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  alias Tower.Text.Plain

  postgres do
    table "profiles"
    repo Tower.Repo
  end

  attributes do
    uuid_primary_key :id, description: "The identity of this profile."

    attribute :name, :string,
      allow_nil?: false,
      public?: true,
      description: "The customer's name."

    attribute :email, :string,
      allow_nil?: false,
      public?: true,
      description: "Where the customer is contacted."

    attribute :phone, :string,
      public?: true,
      description: "What the courier calls if there is a problem."

    attribute :shipping_address, :string,
      public?: true,
      description: "Where the customer's orders go."

    attribute :billing_address, :string,
      public?: true,
      description: "Where the customer's card is registered, if it differs."

    attribute :customer_id, :uuid,
      allow_nil?: false,
      public?: true,
      description: "Which customer anchor this profile describes."
  end

  identities do
    identity :unique_customer, [:customer_id] do
      description "A customer has at most one profile."
    end
  end

  relationships do
    belongs_to :customer, Tower.Core.Customer do
      allow_nil? false
      writable? false
      define_attribute? false
      description "The anchor this profile describes."
    end
  end

  actions do
    read :read do
      primary? true
      description "Lists the profiles the actor may see, which is only ever their own."
    end

    destroy :destroy do
      primary? true
      description "Erases a profile."
    end

    create :create do
      primary? true
      description "Registers a profile against a customer anchor."
      accept [:customer_id, :name, :email, :phone, :shipping_address, :billing_address]
    end

    create :save do
      description "Registers or replaces a customer's profile, so a form can be resubmitted."
      accept [:customer_id, :name, :email, :phone, :shipping_address, :billing_address]
      upsert? true
      upsert_identity :unique_customer
      upsert_fields [:name, :email, :phone, :shipping_address, :billing_address]
    end

    update :update do
      require_atomic? false
      primary? true
      description "Amends a profile."
      accept [:name, :email, :phone, :shipping_address, :billing_address]
    end

    read :for_delivery do
      description "Lists the name, address and phone a parcel is sent to."
    end

    read :for_customer do
      get? true
      description "Fetches one customer's profile."
      argument :customer_id, :uuid, allow_nil?: false
      filter expr(customer_id == ^arg(:customer_id))
    end
  end

  validations do
    validate {Plain, fields: [:name, :email, :phone, :shipping_address, :billing_address]}
  end

  policies do
    bypass actor_attribute_equals(:role, :admin) do
      description "An admin may do anything with a profile."
      authorize_if always()
    end

    bypass action(:for_delivery) do
      description "A shipping coordinator or a returns handler may read the name, address and phone any parcel is sent to."
      authorize_if actor_attribute_equals(:role, :shipping_coordinator)
      authorize_if actor_attribute_equals(:role, :returns_handler)
    end

    policy action_type(:read) do
      description "A customer may read their own profile."
      authorize_if expr(customer_id == ^actor(:customer_id))
    end

    policy action_type(:create) do
      description "A customer may register their own profile."
      authorize_if expr(customer_id == ^actor(:customer_id))
    end

    policy action_type(:destroy) do
      description "Only an admin may erase a profile."
      forbid_unless actor_attribute_equals(:role, :admin)
      authorize_if always()
    end
  end
end
