defmodule Tower.Api.CatalogEntry do
  @moduledoc "A catalog entry with what it would sell at, listed or not."

  use Ash.Resource,
    domain: Tower.Api,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer],
    primary_read_warning?: false

  alias Tower.Api.Reads.CatalogEntries

  postgres do
    table "api_catalog_entries"
    repo Tower.Repo
    migrate? false
  end

  attributes do
    attribute :id, :uuid,
      primary_key?: true,
      allow_nil?: false,
      public?: true,
      description: "The catalog entry's identity."

    attribute :product_id, :uuid, public?: true, description: "The product anchor it describes."
    attribute :name, :string, public?: true, description: "What the product is called."
    attribute :sku, :string, public?: true, description: "The code the warehouse picks by."
    attribute :category, :string, public?: true, description: "Where it sits in the shop."
    attribute :brand, :string, public?: true, description: "Who makes it."

    attribute :price_cents, :integer, public?: true, description: "What it lists at."
    attribute :stock_count, :integer, public?: true, description: "How many are on the shelf."

    attribute :low_stock?, :boolean,
      public?: true,
      description: "Whether the shelf has fallen to where it needs restocking."

    attribute :listed?, :boolean, public?: true, description: "Whether it is on the storefront."

    attribute :delisted_at, :utc_datetime_usec,
      public?: true,
      description: "When it came off the storefront, and nil while it is on it."

    attribute :payable_cents, :integer,
      public?: true,
      description: "The best price anyone could be quoted, and nil once it is delisted."

    attribute :promotion_code, :string,
      public?: true,
      description: "The code behind that price, and nil when no promotion applies."

    attribute :needs_code?, :boolean,
      public?: true,
      description: "Whether that price needs the code typed."

    attribute :discounted?, :boolean,
      public?: true,
      description: "Whether a promotion moves the price."
  end

  actions do
    read :list do
      primary? true
      description "Lists catalog entries that say what was searched for, in the state asked for."

      argument :search, :string, description: "Words to match against what the entry says."

      argument :showing, :atom,
        default: :all,
        constraints: [one_of: [:listed, :delisted, :all]],
        description: "Whether to leave out what is off the storefront, or what is on it."

      filter expr(
               (is_nil(^arg(:search)) or fragment("btrim(?)", ^arg(:search)) == "" or
                  ilike(name, fragment("'%' || ? || '%'", ^arg(:search))) or
                  ilike(brand, fragment("'%' || ? || '%'", ^arg(:search))) or
                  ilike(sku, fragment("'%' || ? || '%'", ^arg(:search))) or
                  ilike(category, fragment("'%' || ? || '%'", ^arg(:search)))) and
                 (^arg(:showing) == :all or
                    (^arg(:showing) == :listed and listed?) or
                    (^arg(:showing) == :delisted and not listed?))
             )

      modify_query {CatalogEntries, :modify, []}
      prepare build(sort: [name: :asc, product_id: :asc])
      pagination offset?: true, keyset?: true, countable: true, required?: false
    end
  end

  policies do
    bypass actor_attribute_equals(:role, :admin) do
      description "An admin may read any catalog entry."
      authorize_if always()
    end

    policy action_type(:read) do
      description "A catalog manager, an analyst or a pricing manager may read the catalog."
      authorize_if actor_attribute_equals(:role, :catalog_manager)
      authorize_if actor_attribute_equals(:role, :analyst)
      authorize_if actor_attribute_equals(:role, :pricing_manager)
    end
  end
end
