defmodule Tower.Reporting.ProductSale do
  @moduledoc "What one product has sold, and what it brought in."

  use Ash.Resource,
    domain: Tower.Reporting,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer],
    primary_read_warning?: false

  alias Tower.Reporting.Reads.ProductSales

  postgres do
    table "reporting_product_sales"
    repo Tower.Repo
    migrate? false
  end

  attributes do
    attribute :name, :string,
      primary_key?: true,
      allow_nil?: false,
      public?: true,
      description: "What the product is called."

    attribute :category, :string, public?: true, description: "The grouping it belongs to."
    attribute :units, :integer, public?: true, description: "How many have been bought."
    attribute :orders, :integer, public?: true, description: "How many orders included it."

    attribute :revenue_cents, :integer,
      public?: true,
      description: "What those lines came to, at the prices they were bought at."
  end

  actions do
    read :list do
      primary? true
      description "Lists every product with what it has sold, best selling first."
      argument :since_days, :integer, allow_nil?: true
      modify_query {ProductSales, :modify, []}
    end
  end

  policies do
    bypass actor_attribute_equals(:role, :admin) do
      description "An admin may read what each product has sold."
      authorize_if always()
    end

    policy action_type(:read) do
      description "An analyst may read what each product has sold."
      authorize_if actor_attribute_equals(:role, :analyst)
    end
  end
end
