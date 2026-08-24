defmodule Tower.Pricing.Quote do
  @moduledoc """
  What one customer would pay for one product, right now.

  A quote is derived, never stored, so it reflects today's list price, the customer's
  current standing and whatever promotions are running this minute. Discounts are
  percentages off the list price, added together and capped, and every figure is
  rounded down to the cent.
  """

  use Ash.Resource,
    domain: Tower.Pricing,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer],
    primary_read_warning?: false

  alias Tower.Pricing.Reads.Quotes

  postgres do
    table "pricing_quotes"
    repo Tower.Repo
    migrate? false
  end

  attributes do
    attribute :product_id, :uuid,
      primary_key?: true,
      allow_nil?: false,
      public?: true,
      description: "The product being priced."

    attribute :customer_id, :uuid,
      primary_key?: true,
      allow_nil?: false,
      public?: true,
      description: "The customer it is priced for."

    attribute :list_price_cents, :integer,
      public?: true,
      description: "What the catalog asks before any discount."

    attribute :loyalty_discount_cents, :integer,
      public?: true,
      description: "Taken off for the customer's standing."

    attribute :promotion_discount_cents, :integer,
      public?: true,
      description: "Taken off for a running promotion."

    attribute :promotion_code, :string,
      public?: true,
      description: "Which promotion applied, if any."

    attribute :requires_code?, :boolean,
      public?: true,
      description: "Whether the price shown depends on a code being supplied."

    attribute :payable_cents, :integer,
      public?: true,
      description: "What the customer actually pays."
  end

  calculations do
    calculate :discounted?, :boolean, expr(payable_cents < list_price_cents) do
      description "Whether this quote comes in under the list price."
    end
  end

  actions do
    read :list_prices do
      description "Prices every catalog product for a visitor with no account yet."
      modify_query {Quotes, :modify, []}
      prepare build(sort: [product_id: :asc])
    end

    read :best_prices do
      description "Prices every product at the deepest discount running today."
      modify_query {Quotes, :modify_best, []}
      prepare build(sort: [product_id: :asc])
    end

    read :best_price_for do
      get? true
      description "Prices one product at the deepest discount running today."
      argument :product_id, :uuid, allow_nil?: false
      modify_query {Quotes, :modify_best, []}
      filter expr(product_id == ^arg(:product_id))
    end

    read :for_customer do
      primary? true
      description "Prices every catalog product for one customer."

      argument :customer_id, :uuid,
        description: "Who is being quoted, or nil for a visitor with no account yet."

      argument :code, :string, description: "A promo code the customer has supplied, if any."
      modify_query {Quotes, :modify, []}
      prepare build(sort: [product_id: :asc])
    end
  end

  policies do
    bypass actor_attribute_equals(:role, :admin) do
      description "An admin may see any price."
      authorize_if always()
    end

    policy action(:list_prices) do
      description "A price with no customer carries only what everyone gets."
      authorize_if always()
    end

    policy action(:best_prices) do
      description "An analyst, a catalog manager or a pricing manager may see the deepest discount."
      authorize_if actor_attribute_equals(:role, :analyst)
      authorize_if actor_attribute_equals(:role, :catalog_manager)
      authorize_if actor_attribute_equals(:role, :pricing_manager)
    end

    policy action(:for_customer) do
      description "An analyst or a pricing manager may price for any customer, and a customer for themselves."
      authorize_if actor_attribute_equals(:role, :analyst)
      authorize_if actor_attribute_equals(:role, :pricing_manager)

      authorize_if expr(^arg(:customer_id) == ^actor(:customer_id))
    end
  end
end
