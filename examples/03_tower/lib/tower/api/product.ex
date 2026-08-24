defmodule Tower.Api.Product do
  @moduledoc """
  A product, with the catalog entry and review scores the satellites hold about it.
  """

  use Ash.Resource,
    domain: Tower.Api,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer],
    extensions: [AshJsonApi.Resource],
    primary_read_warning?: false

  alias Tower.Api.Actions.PublishProduct
  alias Tower.Api.Reads.Products

  json_api do
    type "product"
    includes([:reviews])
  end

  postgres do
    table "api_products"
    repo Tower.Repo
    migrate? false
  end

  attributes do
    attribute :id, :uuid,
      primary_key?: true,
      allow_nil?: false,
      public?: true,
      description: "The product anchor's identity."

    attribute :listed_at, :utc_datetime_usec,
      public?: true,
      description: "When the anchor was created."

    attribute :name, :string,
      public?: true,
      description: "What the product is called, and nil for one with no catalog entry."

    attribute :summary, :string,
      public?: true,
      description: "One line saying what it is for."

    attribute :description, :string,
      public?: true,
      description: "Everything the catalog says about it, in full."

    attribute :brand, :string, public?: true, description: "Who makes it."

    attribute :sku, :string,
      public?: true,
      description: "The code the warehouse and the supplier both use."

    attribute :specifications, :map,
      public?: true,
      description: "The figures a buyer compares on."

    attribute :in_the_box, {:array, :string},
      public?: true,
      description: "What ships with it."

    attribute :low_stock?, :boolean,
      public?: true,
      description: "Whether the shelf needs restocking."

    attribute :out_of_stock?, :boolean,
      public?: true,
      description: "Whether there are none left to sell."

    attribute :stock_count, :integer,
      public?: true,
      description: "How many are on the shelf."

    attribute :warranty_months, :integer,
      public?: true,
      description: "How long it is covered for."

    attribute :category, :string,
      public?: true,
      description: "The grouping reports aggregate by."

    attribute :price_cents, :integer,
      public?: true,
      description: "What it lists for now, before any discount."

    attribute :image, :string,
      public?: true,
      description: "Where the product's picture is served from."

    attribute :image_alt, :string,
      public?: true,
      description: "What a screen reader says in its place."

    attribute :payable_cents, :integer,
      public?: true,
      description: "What this actor would pay for it today."

    attribute :saving_cents, :integer,
      public?: true,
      description: "What the quote takes off the list price."

    attribute :promotion_code, :string,
      public?: true,
      description: "The code behind the discount, and nil when no promotion applies."

    attribute :discounted?, :boolean,
      public?: true,
      description: "Whether a promotion or the customer's standing moves the price."

    attribute :review_count, :integer,
      public?: true,
      description: "How many reviews it has."

    attribute :average_rating, :float,
      public?: true,
      description: "What its reviews average, and nil until someone reviews it."
  end

  @orderings %{
    featured: [discounted?: :desc, listed_at: :desc, id: :asc],
    price_low: [payable_cents: :asc, id: :asc],
    price_high: [payable_cents: :desc, id: :asc],
    rated: [average_rating: :desc_nulls_last, id: :asc]
  }

  @doc "Every order a shopper can put the catalog in."
  @spec orderings() :: [atom()]
  def orderings, do: Map.keys(@orderings)

  relationships do
    has_many :reviews, Tower.Api.Review do
      writable? false
      destination_attribute :product_id
      public? true
      description "What customers said about it."
    end
  end

  actions do
    read :alongside do
      description "Lists what to show beside a product, its own category first."

      argument :product_id, :uuid, allow_nil?: false, description: "What is being looked at."

      argument :customer_id, :uuid, description: "Who is being quoted, if anyone."
      argument :count, :integer, default: 3, description: "How many to return."

      filter expr(id != ^arg(:product_id))
      modify_query {Products, :modify_alongside, []}
      prepare build(limit: 3)
    end

    read :list do
      primary? true
      description "Lists products, newest first."
      argument :customer_id, :uuid, description: "Who is being quoted, if anyone."
      argument :search, :string, description: "Words to match against name, brand or category."
      argument :category, :string, description: "Narrows to one category."

      argument :order, :atom,
        default: :featured,
        constraints: [one_of: [:featured, :price_low, :price_high, :rated]],
        description: "Which order to put them in. Featured leads with what is discounted."

      filter expr(is_nil(^arg(:category)) or category == ^arg(:category))
      modify_query {Products, :modify, []}

      prepare fn query, _context ->
        Ash.Query.sort(query, Map.fetch!(@orderings, Ash.Query.get_argument(query, :order)))
      end

      pagination offset?: true, countable: true, required?: false
    end

    action :publish, :struct do
      constraints instance_of: Tower.Catalog.ProductDetails
      description "Lists a new product, its details and its illustration together or not at all."

      argument :name, :string, allow_nil?: false, description: "What it is called."
      argument :brand, :string, allow_nil?: false, description: "Who makes it."
      argument :sku, :string, allow_nil?: false, description: "The code the warehouse picks by."
      argument :category, :string, allow_nil?: false, description: "Where it sits in the shop."
      argument :summary, :string, allow_nil?: false, description: "The one line a card shows."
      argument :description, :string, allow_nil?: false, description: "The full copy."
      argument :price_cents, :integer, allow_nil?: false, description: "What it lists at."

      argument :stock_count, :integer,
        allow_nil?: false,
        description: "How many are on the shelf."

      argument :warranty_months, :integer,
        allow_nil?: false,
        description: "How long it is covered for."

      argument :specifications, :map, default: %{}, description: "The table on the product page."
      argument :in_the_box, {:array, :string}, default: [], description: "What ships with it."
      argument :illustration, :string, allow_nil?: false, description: "Which drawing to show."

      run PublishProduct
    end
  end

  policies do
    bypass actor_attribute_equals(:role, :admin) do
      description "An admin may do anything with a product."
      authorize_if always()
    end

    policy action_type(:read) do
      description "Anyone may read the products."
      authorize_if always()
    end

    policy action(:publish) do
      description "A catalog manager may list a new product."
      authorize_if actor_attribute_equals(:role, :catalog_manager)
    end
  end
end
