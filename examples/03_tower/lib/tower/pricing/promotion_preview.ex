defmodule Tower.Pricing.PromotionPreview do
  @moduledoc "What a promotion would do to the catalog, before anyone starts it."

  use Ash.Resource,
    domain: Tower.Pricing,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer],
    primary_read_warning?: false

  alias Tower.Pricing.Reads.PromotionPreviews

  postgres do
    table "pricing_promotion_previews"
    repo Tower.Repo
    migrate? false
  end

  attributes do
    attribute :category, :string,
      primary_key?: true,
      allow_nil?: false,
      public?: true,
      description: "The category the promotion would apply to."

    attribute :affected, :integer, public?: true, description: "How many products it reaches."

    attribute :lowest_cents, :integer,
      public?: true,
      description: "What the cheapest of them would drop to."

    attribute :ends_at, :utc_datetime_usec,
      public?: true,
      description: "When a promotion started now for that many days would stop."
  end

  actions do
    read :list do
      primary? true
      description "Prices one category as a promotion of a given depth would leave it."

      argument :category, :string, allow_nil?: false
      argument :percent_off, :integer, allow_nil?: false, constraints: [min: 1, max: 100]
      argument :days, :integer, allow_nil?: false, constraints: [min: 1, max: 365]

      modify_query {PromotionPreviews, :modify, []}
    end
  end

  policies do
    policy action_type(:read) do
      description "Any staff member may ask what a promotion would do, and no customer may."
      forbid_if actor_attribute_equals(:role, :customer)
      authorize_if always()
    end
  end
end
