defmodule Tower.Api.Customer do
  @moduledoc """
  A customer, with the profile and standing the satellites hold about them.
  """

  use Ash.Resource,
    domain: Tower.Api,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer],
    extensions: [AshJsonApi.Resource],
    primary_read_warning?: false

  alias Tower.Api.Actions.RegisterCustomer
  alias Tower.Api.Actions.SaveProfile
  alias Tower.Api.Reads.Customers

  json_api do
    type "customer"
  end

  postgres do
    table "api_customers"
    repo Tower.Repo
    migrate? false
  end

  attributes do
    attribute :id, :uuid,
      primary_key?: true,
      allow_nil?: false,
      public?: true,
      description: "The customer anchor's identity."

    attribute :registered_at, :utc_datetime_usec,
      public?: true,
      description: "When the anchor was created."

    attribute :name, :string,
      public?: true,
      description:
        "What the customer is called, and nil for an actor not entitled to personal data."

    attribute :email, :string,
      public?: true,
      description: "Where they are contacted, and nil for an actor not entitled to personal data."

    attribute :phone, :string,
      public?: true,
      description: "What the courier calls."

    attribute :shipping_address, :string,
      public?: true,
      description: "Where their orders go, and nil for an actor not entitled to personal data."

    attribute :billing_address, :string,
      public?: true,
      description:
        "Where their card is registered, and nil for an actor not entitled to personal data."

    attribute :vip?, :boolean,
      public?: true,
      description:
        "Whether they have reached the loyalty threshold, and nil for a customer not enrolled."

    attribute :lifetime_spend_cents, :integer,
      public?: true,
      description: "Everything this customer has ever spent."

    attribute :order_count, :integer,
      public?: true,
      description: "How many orders they have placed."
  end

  actions do
    read :list do
      primary? true
      description "Lists customers, newest first."
      modify_query {Customers, :modify, []}
      prepare build(sort: [registered_at: :desc, id: :asc])
      pagination offset?: true, countable: true, required?: false
    end

    action :register, :uuid do
      description "Creates the anchor a visitor shops against, before they have any details."

      run RegisterCustomer
    end

    action :save_profile, :struct do
      constraints instance_of: __MODULE__
      description "Registers or replaces the customer's own contact and address details."

      argument :customer_id, :uuid, allow_nil?: false, description: "Whose profile."
      argument :name, :string, allow_nil?: false, description: "Their name."
      argument :email, :string, allow_nil?: false, description: "Their email."
      argument :phone, :string, description: "What the courier calls."
      argument :shipping_address, :string, description: "Where orders go."
      argument :billing_address, :string, description: "Where the card is registered."

      run SaveProfile
    end
  end

  policies do
    bypass actor_attribute_equals(:role, :admin) do
      description "An admin may do anything with a customer."
      authorize_if always()
    end

    policy action_type(:read) do
      description "An analyst or a customer may read the customers."
      authorize_if actor_attribute_equals(:role, :analyst)
      authorize_if actor_attribute_equals(:role, :customer)
    end

    policy action(:register) do
      description "A visitor with no account yet may register as a customer."
      authorize_if expr(is_nil(^actor(:customer_id)))
    end

    policy action(:save_profile) do
      description "A customer may save their own contact and address details."
      authorize_if expr(^arg(:customer_id) == ^actor(:customer_id))
    end
  end
end
