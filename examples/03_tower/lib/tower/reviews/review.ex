defmodule Tower.Reviews.Review do
  @moduledoc "What one customer said about one product: a fact about the pair."

  use Ash.Resource,
    domain: Tower.Reviews,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  alias Tower.Reviews.Validations.HasOrdered
  alias Tower.Text.Plain

  postgres do
    table "reviews"
    repo Tower.Repo
  end

  attributes do
    uuid_primary_key :id, description: "The identity of this review."

    attribute :rating, :integer,
      allow_nil?: false,
      public?: true,
      constraints: [min: 1, max: 5],
      description: "One to five stars."

    attribute :comment, :string, public?: true, description: "What the customer wrote."

    attribute :reviewer_name, :string,
      public?: true,
      description: "The name the customer chose to publish, which need not be their own."

    attribute :customer_id, :uuid,
      allow_nil?: false,
      public?: true,
      description: "Which customer anchor wrote it."

    create_timestamp :reviewed_at,
      writable?: true,
      description: "When the customer wrote it."

    attribute :product_id, :uuid,
      allow_nil?: false,
      public?: true,
      description: "Which product anchor it is about."
  end

  relationships do
    belongs_to :customer, Tower.Core.Customer do
      allow_nil? false
      writable? false
      define_attribute? false
      description "The anchor for who wrote it."
    end

    belongs_to :product, Tower.Core.Product do
      allow_nil? false
      writable? false
      define_attribute? false
      description "The anchor for what it is about."
    end
  end

  actions do
    read :read do
      primary? true
      description "Lists reviews, which anyone may read."
    end

    destroy :destroy do
      primary? true
      description "Takes a review down."
    end

    create :create do
      primary? true
      description "Leaves a review of something the customer has bought."
      accept [:customer_id, :product_id, :rating, :comment, :reviewer_name, :reviewed_at]
      validate HasOrdered
    end

    read :for_product do
      description "Lists every review of one product."
      argument :product_id, :uuid, allow_nil?: false
      filter expr(product_id == ^arg(:product_id))
    end
  end

  validations do
    validate {Plain, fields: [:comment, :reviewer_name]}
  end

  policies do
    bypass actor_attribute_equals(:role, :admin) do
      description "An admin may do anything with a review."
      authorize_if always()
    end

    policy action_type(:read) do
      description "Anyone may read the reviews."
      authorize_if always()
    end

    policy action_type(:create) do
      description "A customer may leave a review in their own name."
      authorize_if expr(customer_id == ^actor(:customer_id))
    end

    policy action_type(:destroy) do
      description "Only an admin may remove a review."
      forbid_unless actor_attribute_equals(:role, :admin)
      authorize_if always()
    end
  end
end
