defmodule Tower.Api.Review do
  @moduledoc """
  A review of a product, under the name its author gave.

  `reviewer_name` is nil when the author never gave one, and for an actor not entitled
  to personal data.
  """

  use Ash.Resource,
    domain: Tower.Api,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer],
    extensions: [AshJsonApi.Resource],
    primary_read_warning?: false

  alias Tower.Api.Actions.LeaveReview
  alias Tower.Api.Reads.Reviews

  json_api do
    type "review"
    includes([:customer, :product])
  end

  postgres do
    table "api_reviews"
    repo Tower.Repo
    migrate? false
  end

  attributes do
    attribute :id, :uuid,
      primary_key?: true,
      allow_nil?: false,
      public?: true,
      description: "The review's identity."

    attribute :product_id, :uuid, public?: true, description: "What was reviewed."
    attribute :customer_id, :uuid, public?: true, description: "Who reviewed it."

    attribute :reviewer_name, :string,
      public?: true,
      description: "The name the author chose to publish."

    attribute :reviewed_at, :utc_datetime_usec,
      public?: true,
      description: "When it was written."

    attribute :rating, :integer, public?: true, description: "One to five."
    attribute :comment, :string, public?: true, description: "What they wrote."
  end

  relationships do
    belongs_to :customer, Tower.Api.Customer do
      define_attribute? false
      writable? false
      source_attribute :customer_id
      public? true
      description "Who wrote it."
    end

    belongs_to :product, Tower.Api.Product do
      define_attribute? false
      writable? false
      source_attribute :product_id
      public? true
      description "What it is about."
    end
  end

  actions do
    read :list do
      primary? true
      description "Lists reviews, highest rated first."

      argument :product_id, :uuid, description: "Narrows to one product."
      argument :customer_id, :uuid, description: "Narrows to one reviewer."

      filter expr(
               (is_nil(^arg(:product_id)) or product_id == ^arg(:product_id)) and
                 (is_nil(^arg(:customer_id)) or customer_id == ^arg(:customer_id))
             )

      modify_query {Reviews, :modify, []}
      prepare build(sort: [reviewed_at: :desc, id: :asc])
      pagination offset?: true, countable: true, required?: false
    end

    action :leave, :struct do
      constraints instance_of: __MODULE__
      description "Records a customer's review of a product they have bought."

      argument :customer_id, :uuid, allow_nil?: false, description: "Who is reviewing."
      argument :product_id, :uuid, allow_nil?: false, description: "What they are reviewing."
      argument :rating, :integer, allow_nil?: false, description: "One to five."
      argument :comment, :string, description: "What they want to say about it."

      argument :reviewer_name, :string, description: "The name to publish alongside it."

      run LeaveReview
    end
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

    policy action(:leave) do
      description "A customer may leave a review in their own name."
      authorize_if expr(^arg(:customer_id) == ^actor(:customer_id))
    end
  end
end
