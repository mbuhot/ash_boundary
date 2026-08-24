defmodule Tower.Reviews.ProductRating do
  @moduledoc "How one product has been rated, across every review of it."

  use Ash.Resource,
    domain: Tower.Reviews,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer],
    primary_read_warning?: false

  alias Tower.Reviews.Reads.ProductRatings

  postgres do
    table "reviews_product_ratings"
    repo Tower.Repo
    migrate? false
  end

  attributes do
    attribute :product_id, :uuid,
      primary_key?: true,
      allow_nil?: false,
      public?: true,
      description: "Which product anchor the reviews are about."

    attribute :review_count, :integer, public?: true, description: "How many there are."

    attribute :average_rating, :float,
      public?: true,
      description: "What they average, and nil until there is one."
  end

  actions do
    read :list do
      primary? true
      description "Lists every product that has been reviewed, with how it rates."
      modify_query {ProductRatings, :modify, []}
    end
  end

  policies do
    policy action_type(:read) do
      description "What customers thought is published, so anyone may read it."
      authorize_if always()
    end
  end
end
