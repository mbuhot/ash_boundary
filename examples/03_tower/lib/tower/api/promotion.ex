defmodule Tower.Api.Promotion do
  @moduledoc "A discount the store is running now and applies without a code."

  use Ash.Resource,
    domain: Tower.Api,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer],
    extensions: [AshJsonApi.Resource],
    primary_read_warning?: false

  alias Tower.Api.Reads.Promotions

  json_api do
    type "promotion"
  end

  postgres do
    table "api_promotions"
    repo Tower.Repo
    migrate? false
  end

  attributes do
    attribute :code, :string,
      primary_key?: true,
      allow_nil?: false,
      public?: true,
      description: "What the campaign is called."

    attribute :category, :string,
      public?: true,
      description: "The category it applies to, or nil for everything."

    attribute :percent_off, :integer,
      public?: true,
      description: "How much it takes off."

    attribute :ends_at, :utc_datetime_usec,
      public?: true,
      description: "When it stops."
  end

  actions do
    read :list do
      primary? true
      description "Lists what is on sale now, deepest discount first."
      modify_query {Promotions, :modify, []}
    end
  end

  policies do
    policy action_type(:read) do
      description "Anyone may read what is on sale."
      authorize_if always()
    end
  end
end
