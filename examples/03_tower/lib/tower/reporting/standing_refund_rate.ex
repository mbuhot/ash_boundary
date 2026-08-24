defmodule Tower.Reporting.StandingRefundRate do
  @moduledoc "One row per VIP flag: how many customers, and how many of them refunded."

  use Ash.Resource,
    domain: Tower.Reporting,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer],
    primary_read_warning?: false

  alias Tower.Reporting.Calculations.RefundRate
  alias Tower.Reporting.Reads.StandingRefundRates

  postgres do
    table "standing_refund_rates"
    repo Tower.Repo
    migrate? false
  end

  attributes do
    attribute :vip?, :boolean,
      primary_key?: true,
      allow_nil?: false,
      public?: true,
      description: "Which side of the VIP threshold this row counts."

    attribute :customers, :integer,
      allow_nil?: false,
      public?: true,
      description: "How many enrolled customers fall on this side."

    attribute :refunded_customers, :integer,
      allow_nil?: false,
      public?: true,
      description: "How many of them have asked for a refund."
  end

  calculations do
    calculate :refund_rate, :float, RefundRate do
      public? true
      description "Refunded customers over total customers, or nil for an empty side."
    end
  end

  actions do
    read :list do
      primary? true
      description "Lists refund rates by standing, VIPs first."
      modify_query {StandingRefundRates, :modify, []}
      prepare build(sort: [vip?: :desc])
      prepare build(load: [:refund_rate])
    end
  end

  policies do
    bypass actor_attribute_equals(:role, :admin) do
      description "An admin may read the refund rates by standing."
      authorize_if always()
    end

    policy action_type(:read) do
      description "An analyst may read how often each standing asks for money back."
      authorize_if actor_attribute_equals(:role, :analyst)
    end
  end
end
