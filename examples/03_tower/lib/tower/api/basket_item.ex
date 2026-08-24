defmodule Tower.Api.BasketItem do
  @moduledoc """
  A line in a customer's basket, priced as it would be charged today.

  Prices are a live quote, not a promise: they move with the catalog, the customer's
  standing and any running promotion until the basket is checked out.
  """

  use Ash.Resource,
    domain: Tower.Api,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer],
    extensions: [AshJsonApi.Resource],
    primary_read_warning?: false

  alias Tower.Api.Actions.PutBasketItem
  alias Tower.Api.Actions.RemoveBasketItem
  alias Tower.Api.Reads.BasketItems

  json_api do
    type "basket_item"
    includes([:customer, product: [:reviews]])
  end

  postgres do
    table "api_basket_items"
    repo Tower.Repo
    migrate? false
  end

  attributes do
    attribute :id, :uuid,
      primary_key?: true,
      allow_nil?: false,
      public?: true,
      description: "The basket line's identity."

    attribute :customer_id, :uuid, public?: true, description: "Whose basket it is in."
    attribute :product_id, :uuid, public?: true, description: "Which product was chosen."

    attribute :product_name, :string,
      public?: true,
      description: "What the product is called, and nil for one with no catalog entry."

    attribute :product_category, :string,
      public?: true,
      description: "The grouping the product belongs to."

    attribute :image, :string,
      public?: true,
      description: "Where the product's picture is served from."

    attribute :image_alt, :string,
      public?: true,
      description: "What a screen reader says in its place."

    attribute :quantity, :integer, public?: true, description: "How many are wanted."

    attribute :unit_price_cents, :integer,
      public?: true,
      description: "What one would cost this customer right now."

    attribute :list_price_cents, :integer,
      public?: true,
      description: "What one lists for before any discount."

    attribute :promotion_code, :string,
      public?: true,
      description: "The code behind the discount, and nil when no promotion applies."

    attribute :line_total_cents, :integer,
      public?: true,
      description: "Quantity times the quoted unit price."

    attribute :updated_at, :utc_datetime_usec,
      public?: true,
      description: "When the line last changed."
  end

  relationships do
    belongs_to :customer, Tower.Api.Customer do
      define_attribute? false
      writable? false
      source_attribute :customer_id
      public? true
      description "Whose basket it is in."
    end

    belongs_to :product, Tower.Api.Product do
      define_attribute? false
      writable? false
      source_attribute :product_id
      public? true
      description "What was chosen."
    end
  end

  calculations do
    calculate :coded?,
              :boolean,
              expr(not is_nil(promotion_code) and promotion_code == ^arg(:code)) do
      argument :code, :string, allow_nil?: true
      description "Whether the line's discount is the one the shopper typed."
    end
  end

  actions do
    read :list do
      primary? true
      description "Lists the actor's basket, most recently changed first."
      argument :customer_id, :uuid, allow_nil?: false
      argument :code, :string, description: "A promo code the customer supplied, if any."
      modify_query {BasketItems, :modify, []}
      prepare build(sort: [updated_at: :desc, id: :asc])
    end

    read :for_product do
      get? true
      description "Fetches one line of a customer's basket."
      argument :customer_id, :uuid, allow_nil?: false
      argument :product_id, :uuid, allow_nil?: false
      modify_query {BasketItems, :modify, []}
      filter expr(product_id == ^arg(:product_id))
    end

    action :put, :struct do
      constraints instance_of: __MODULE__
      description "Sets how many of a product the customer wants."

      argument :customer_id, :uuid, allow_nil?: false, description: "Whose basket."
      argument :product_id, :uuid, allow_nil?: false, description: "Which product."
      argument :quantity, :integer, allow_nil?: false, description: "How many."

      run PutBasketItem
    end

    action :remove, :struct do
      constraints instance_of: __MODULE__
      description "Takes a product out of the customer's basket."

      argument :customer_id, :uuid, allow_nil?: false, description: "Whose basket."
      argument :product_id, :uuid, allow_nil?: false, description: "Which product."

      run RemoveBasketItem
    end
  end

  policies do
    bypass actor_attribute_equals(:role, :admin) do
      description "An admin may do anything with a basket line."
      authorize_if always()
    end

    policy always() do
      description "A customer may read and change the lines of their own basket."
      authorize_if expr(^arg(:customer_id) == ^actor(:customer_id))
    end
  end
end
