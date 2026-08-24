defmodule Tower.Api.BasketSummary do
  @moduledoc """
  What a customer's basket comes to, priced as it would be charged today.

  The figures sum the same lines `Tower.Api.BasketItem` returns, in the same statement,
  so a total can never disagree with the lines it is a total of.
  """

  use Ash.Resource,
    domain: Tower.Api,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer],
    extensions: [AshJsonApi.Resource],
    primary_read_warning?: false

  alias Tower.Api.Actions.DeliveryOptions
  alias Tower.Api.Reads.BasketSummaries

  json_api do
    type "basket_summary"
    includes([:customer])
  end

  postgres do
    table "api_basket_summaries"
    repo Tower.Repo
    migrate? false
  end

  attributes do
    attribute :customer_id, :uuid,
      primary_key?: true,
      allow_nil?: false,
      public?: true,
      description: "Whose basket this is."

    attribute :line_count, :integer, public?: true, description: "How many distinct products."
    attribute :item_count, :integer, public?: true, description: "How many items in total."

    attribute :list_total_cents, :integer,
      public?: true,
      description: "What the basket would come to before any discount."

    attribute :payable_cents, :integer,
      public?: true,
      description: "What the basket comes to for this customer now."

    attribute :saving_cents, :integer,
      public?: true,
      description: "The difference the customer's standing and any promotion make."

    attribute :delivery_cents, :integer,
      public?: true,
      description: "What it costs to send this basket."

    attribute :to_free_delivery_cents, :integer,
      public?: true,
      description: "How much more would earn free delivery."

    attribute :total_cents, :integer,
      public?: true,
      description: "What the customer pays, delivery included."
  end

  relationships do
    belongs_to :customer, Tower.Api.Customer do
      define_attribute? false
      writable? false
      source_attribute :customer_id
      public? true
      description "Whose basket it totals."
    end
  end

  actions do
    read :for_customer do
      primary? true
      description "Totals one customer's basket."

      argument :customer_id, :uuid, allow_nil?: false, description: "Whose basket to total."
      argument :code, :string, description: "A promo code the customer supplied, if any."

      argument :delivery, :string,
        description: "Which delivery method the customer chose, if any."

      modify_query {BasketSummaries, :modify, []}
    end

    action :delivery_options, {:array, :map} do
      description "Every way this basket could be sent, with what each would cost."

      argument :customer_id, :uuid, allow_nil?: false, description: "Whose basket."
      argument :code, :string, description: "A promo code the customer supplied, if any."

      run DeliveryOptions
    end
  end

  policies do
    bypass actor_attribute_equals(:role, :admin) do
      description "An admin may total any basket."
      authorize_if always()
    end

    policy always() do
      description "A customer may total their own basket and price its delivery."
      authorize_if expr(^arg(:customer_id) == ^actor(:customer_id))
    end
  end
end
