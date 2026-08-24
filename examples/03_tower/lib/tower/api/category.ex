defmodule Tower.Api.Category do
  @moduledoc "A category the catalog has something in."

  use Ash.Resource,
    domain: Tower.Api,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer],
    extensions: [AshJsonApi.Resource],
    primary_read_warning?: false

  alias Tower.Api.Reads.Categories

  json_api do
    type "category"
  end

  postgres do
    table "api_categories"
    repo Tower.Repo
    migrate? false
  end

  attributes do
    attribute :name, :string,
      primary_key?: true,
      allow_nil?: false,
      public?: true,
      description: "What the category is called."
  end

  actions do
    read :list do
      primary? true
      description "Lists every category with something in it, in name order."
      modify_query {Categories, :modify, []}
    end
  end

  policies do
    policy action_type(:read) do
      description "Anyone may read the catalog categories."
      authorize_if always()
    end
  end
end
