defmodule Tower.Reporting.SalesTotal do
  @moduledoc "What every product sold together over a period."

  use Ash.Resource,
    domain: Tower.Reporting,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer],
    primary_read_warning?: false

  alias Tower.Reporting.Reads.SalesTotals

  postgres do
    table "reporting_sales_totals"
    repo Tower.Repo
    migrate? false
  end

  attributes do
    attribute :since_days, :integer,
      primary_key?: true,
      allow_nil?: false,
      public?: true,
      description: "How many days the row covers, zero meaning since the store opened."

    attribute :products, :integer, public?: true, description: "How many products sold at all."
    attribute :units, :integer, public?: true, description: "How many items were bought."
    attribute :orders, :integer, public?: true, description: "How many orders they were on."

    attribute :revenue_cents, :integer,
      public?: true,
      description: "What those orders' lines came to."
  end

  actions do
    read :list do
      primary? true
      description "Totals every sale, optionally only the last so many days."
      argument :since_days, :integer, allow_nil?: true
      modify_query {SalesTotals, :modify, []}
    end
  end

  policies do
    bypass actor_attribute_equals(:role, :admin) do
      description "An admin may read the sales totals."
      authorize_if always()
    end

    policy action_type(:read) do
      description "An analyst may read the sales totals."
      authorize_if actor_attribute_equals(:role, :analyst)
    end
  end
end
