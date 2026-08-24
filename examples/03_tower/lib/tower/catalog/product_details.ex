defmodule Tower.Catalog.ProductDetails do
  @moduledoc "What the catalog says about a `Tower.Core.Product` anchor."

  use Ash.Resource,
    domain: Tower.Catalog,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  alias Tower.Text.Plain

  @low_stock_at 6

  postgres do
    table "product_details"
    repo Tower.Repo
  end

  attributes do
    uuid_primary_key :id, description: "The identity of this catalog entry."

    attribute :name, :string,
      allow_nil?: false,
      public?: true,
      description: "What the product is called."

    attribute :summary, :string,
      public?: true,
      description: "One line saying what the product is for."

    attribute :description, :string, public?: true, description: "Prose about the product."

    attribute :brand, :string, public?: true, description: "Who makes it."
    attribute :sku, :string, public?: true, description: "The code on the box."

    attribute :specifications, :map,
      public?: true,
      default: %{},
      description: "Named figures a buyer compares products on."

    attribute :in_the_box, {:array, :string},
      public?: true,
      default: [],
      description: "What ships with it."

    attribute :stock_count, :integer,
      public?: true,
      default: 0,
      constraints: [min: 0, max: 1_000_000],
      description: "How many are on the shelf."

    attribute :warranty_months, :integer,
      public?: true,
      default: 24,
      constraints: [min: 0, max: 600],
      description: "How long it is covered for."

    attribute :category, :string,
      allow_nil?: false,
      public?: true,
      description: "The grouping reports aggregate by."

    attribute :price_cents, :integer,
      allow_nil?: false,
      public?: true,
      constraints: [min: 1, max: 100_000_000],
      description: "What the product currently lists for, not what any order paid."

    attribute :delisted_at, :utc_datetime_usec,
      public?: true,
      description: "When the product was taken off the storefront, or nil while it sells."

    attribute :product_id, :uuid,
      allow_nil?: false,
      public?: true,
      description: "Which product anchor these details describe."
  end

  calculations do
    calculate :low_stock?, :boolean, expr(stock_count < @low_stock_at) do
      description "Whether the shelf is down to the level that needs restocking."
    end

    calculate :listed?, :boolean, expr(is_nil(delisted_at)) do
      description "Whether the product is still on the storefront."
    end

    calculate :out_of_stock?, :boolean, expr(stock_count <= 0) do
      description "Whether there are none left to sell."
    end
  end

  relationships do
    belongs_to :product, Tower.Core.Product do
      allow_nil? false
      writable? false
      define_attribute? false
      description "The anchor these details describe."
    end
  end

  identities do
    identity :unique_sku, [:sku]
  end

  actions do
    read :read do
      primary? true
      description "Lists catalog entries."
    end

    read :matching do
      description "Lists the entries that say what was searched for, or all of them."

      argument :search, :string, description: "Words to match against what the entry says."

      filter expr(
               is_nil(delisted_at) and
                 (is_nil(^arg(:search)) or fragment("btrim(?)", ^arg(:search)) == "" or
                    ilike(name, fragment("'%' || ? || '%'", ^arg(:search))) or
                    ilike(brand, fragment("'%' || ? || '%'", ^arg(:search))) or
                    ilike(category, fragment("'%' || ? || '%'", ^arg(:search))) or
                    ilike(summary, fragment("'%' || ? || '%'", ^arg(:search))))
             )
    end

    read :low_stock do
      description "Lists the entries down to the level that needs restocking."
      filter expr(is_nil(delisted_at) and stock_count < @low_stock_at)
      pagination offset?: true, countable: true, required?: false
    end

    read :all_matching do
      description "Lists the entries that say what was searched for, in the state asked for."

      argument :search, :string, description: "Words to match against what the entry says."

      argument :showing, :atom,
        default: :all,
        constraints: [one_of: [:listed, :delisted, :all]],
        description: "Whether to leave out what is off the storefront, or what is on it."

      pagination offset?: true, countable: true, required?: false

      filter expr(
               (is_nil(^arg(:search)) or fragment("btrim(?)", ^arg(:search)) == "" or
                  ilike(name, fragment("'%' || ? || '%'", ^arg(:search))) or
                  ilike(brand, fragment("'%' || ? || '%'", ^arg(:search))) or
                  ilike(sku, fragment("'%' || ? || '%'", ^arg(:search))) or
                  ilike(category, fragment("'%' || ? || '%'", ^arg(:search)))) and
                 (^arg(:showing) == :all or
                    (^arg(:showing) == :listed and is_nil(delisted_at)) or
                    (^arg(:showing) == :delisted and not is_nil(delisted_at)))
             )
    end

    read :listed do
      description "Lists only what is still on the storefront."
      filter expr(is_nil(delisted_at))
    end

    update :delist do
      require_atomic? false
      description "Takes the product off the storefront, keeping what it was."
      change set_attribute(:delisted_at, &DateTime.utc_now/0)
    end

    update :relist do
      require_atomic? false
      description "Puts a delisted product back on the storefront."
      change set_attribute(:delisted_at, nil)
    end

    update :receive_stock do
      require_atomic? false
      description "Adds arriving stock to what is already on the shelf."

      argument :quantity, :integer,
        allow_nil?: false,
        constraints: [min: 1, max: 100_000],
        description: "How many arrived."

      change atomic_update(:stock_count, expr(stock_count + ^arg(:quantity)))
    end

    update :reprice do
      require_atomic? false
      description "Sets what the product lists at."
      accept [:price_cents]
    end

    destroy :destroy do
      primary? true
      description "Withdraws a catalog entry."
    end

    create :create do
      primary? true
      description "Publishes catalog details for a product anchor."

      accept [
        :product_id,
        :name,
        :summary,
        :description,
        :brand,
        :sku,
        :category,
        :price_cents,
        :specifications,
        :in_the_box,
        :stock_count,
        :warranty_months
      ]
    end

    read :for_product do
      get? true
      description "Fetches the catalog entry for one product."
      argument :product_id, :uuid, allow_nil?: false
      filter expr(product_id == ^arg(:product_id))
    end
  end

  validations do
    validate {Plain, fields: [:name, :summary, :description, :brand, :sku, :category]}
  end

  policies do
    bypass actor_attribute_equals(:role, :admin) do
      description "An admin may do anything with a catalog entry."
      authorize_if always()
    end

    policy action_type(:read) do
      description "Anyone may read the catalog."
      authorize_if always()
    end

    policy action_type([:create, :update, :destroy]) do
      description "A catalog manager or a pricing manager may write the catalog."
      authorize_if actor_attribute_equals(:role, :catalog_manager)
      authorize_if actor_attribute_equals(:role, :pricing_manager)
    end
  end
end
