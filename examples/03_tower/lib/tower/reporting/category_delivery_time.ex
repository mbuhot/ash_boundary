defmodule Tower.Reporting.CategoryDeliveryTime do
  @moduledoc "One row per catalog category: the mean seconds from order placed to delivered."

  use Ash.Resource,
    domain: Tower.Reporting,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer],
    primary_read_warning?: false

  alias Tower.Reporting.Reads.CategoryDeliveryTimes

  postgres do
    table "category_delivery_times"
    repo Tower.Repo
    migrate? false
  end

  attributes do
    attribute :category, :string,
      primary_key?: true,
      allow_nil?: false,
      public?: true,
      description: "The catalog category being reported on."

    attribute :deliveries, :integer,
      public?: true,
      description: "How many deliveries the average is over."

    attribute :average_working_days, :float,
      public?: true,
      description: "Mean working days from order placed to shipment delivered."
  end

  actions do
    read :list do
      primary? true
      description "Lists every catalog category, slowest to deliver first."
      argument :since_days, :integer, allow_nil?: true
      modify_query {CategoryDeliveryTimes, :modify, []}
      prepare build(sort: [average_working_days: :desc])
    end
  end

  policies do
    bypass actor_attribute_equals(:role, :admin) do
      description "An admin may read the delivery times."
      authorize_if always()
    end

    policy action_type(:read) do
      description "An analyst may read how long each category takes to deliver."
      authorize_if actor_attribute_equals(:role, :analyst)
    end
  end
end
