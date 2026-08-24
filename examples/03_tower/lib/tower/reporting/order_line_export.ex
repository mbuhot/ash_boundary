defmodule Tower.Reporting.OrderLineExport do
  @moduledoc """
  One flat row per order line, carrying everything every domain knows about it.

  A column is nil when the domain that owns it has nothing to say about that line, or
  nothing this actor may see. An analyst's export therefore carries every figure but no
  personal data, and a customer's carries only their own rows.
  """

  use Ash.Resource,
    domain: Tower.Reporting,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer],
    primary_read_warning?: false

  alias Tower.Reporting.Reads.OrderLineExports

  postgres do
    table "order_line_exports"
    repo Tower.Repo
    migrate? false
  end

  attributes do
    attribute :order_line_id, :uuid,
      primary_key?: true,
      allow_nil?: false,
      public?: true,
      description: "The order line this row is about."

    attribute :order_id, :uuid, public?: true, description: "The order it belongs to."

    attribute :reference, :string,
      public?: true,
      description: "What that order is called on screen and in the shop's own paperwork."

    attribute :ordered_at, :utc_datetime_usec,
      public?: true,
      description: "When that order was placed."

    attribute :customer_id, :uuid, public?: true, description: "Who placed it."

    attribute :customer_name, :string,
      public?: true,
      description:
        "What the customer is called, and nil for an actor not entitled to personal data."

    attribute :customer_email, :string,
      public?: true,
      description:
        "Where the customer is contacted, and nil for an actor not entitled to personal data."

    attribute :vip?, :boolean,
      public?: true,
      description:
        "Whether they have reached the loyalty threshold, and nil for a customer not enrolled."

    attribute :lifetime_spend_cents, :integer,
      public?: true,
      description: "Everything this customer has ever spent."

    attribute :product_id, :uuid, public?: true, description: "What was bought."

    attribute :product_name, :string,
      public?: true,
      description: "What the product is called, and nil for one with no catalog entry."

    attribute :product_category, :string,
      public?: true,
      description: "The grouping reports aggregate by."

    attribute :catalog_price_cents, :integer,
      public?: true,
      description: "What it lists for now, not what this line paid."

    attribute :quantity, :integer, public?: true, description: "How many were bought."

    attribute :unit_price_cents, :integer,
      public?: true,
      description: "What one cost at the time of the order."

    attribute :line_total_cents, :integer,
      public?: true,
      description: "What this line came to."

    attribute :charged_cents, :integer,
      public?: true,
      description: "Everything charged against the whole order."

    attribute :refunded_cents, :integer,
      public?: true,
      description: "Everything refunded against the whole order."

    attribute :shipment_status, :atom,
      constraints: [one_of: [:pending, :shipped, :delivered]],
      public?: true,
      description: "How far along the order's latest shipment is."

    attribute :carrier, :string, public?: true, description: "Who carried it."

    attribute :tracking_number, :string,
      public?: true,
      description: "The carrier's reference."

    attribute :delivered_at, :utc_datetime_usec,
      public?: true,
      description: "When it arrived."

    attribute :delivery_seconds, :integer,
      public?: true,
      description: "Seconds from order placed to delivered, or nil if it has not arrived."

    attribute :review_rating, :integer,
      public?: true,
      description: "This customer's rating of this product."
  end

  actions do
    read :list do
      primary? true
      description "Lists every order line, oldest order first."
      argument :since_days, :integer, allow_nil?: true
      modify_query {OrderLineExports, :modify, []}
      prepare build(sort: [ordered_at: :asc, order_line_id: :asc])
      pagination offset?: true, keyset?: true, countable: true, required?: false
    end
  end

  policies do
    bypass actor_attribute_equals(:role, :admin) do
      description "An admin may export every order line."
      authorize_if always()
    end

    policy action_type(:read) do
      description "An analyst or a customer may run the order line export."
      authorize_if actor_attribute_equals(:role, :analyst)
      authorize_if actor_attribute_equals(:role, :customer)
    end
  end
end
