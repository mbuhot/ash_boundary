defmodule Tower.Payments.OrderBalance do
  @moduledoc "What has been charged against an order, and how much of it is still held."

  use Ash.Resource,
    domain: Tower.Payments,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer],
    primary_read_warning?: false

  alias Tower.Payments.Reads.OrderBalances

  postgres do
    table "payments_order_balances"
    repo Tower.Repo
    migrate? false
  end

  attributes do
    attribute :order_id, :uuid,
      primary_key?: true,
      allow_nil?: false,
      public?: true,
      description: "Which order anchor the money is against."

    attribute :charged_cents, :integer, public?: true, description: "Everything charged."
    attribute :refunded_cents, :integer, public?: true, description: "Everything given back."

    attribute :outstanding_cents, :integer,
      public?: true,
      description: "What has been charged and not yet given back."
  end

  actions do
    read :list do
      primary? true
      description "Lists the balances the actor may see."

      argument :order_id, :uuid, description: "Narrows to one order."

      filter expr(is_nil(^arg(:order_id)) or order_id == ^arg(:order_id))

      modify_query {OrderBalances, :modify, []}
    end

    read :charged do
      description "Lists the balances of orders money was actually taken for."
      filter expr(charged_cents > 0)
      modify_query {OrderBalances, :modify, []}
    end
  end

  policies do
    bypass actor_attribute_equals(:role, :admin) do
      description "An admin may read any order balance."
      authorize_if always()
    end

    policy action_type(:read) do
      description "Anyone may read what an order has been charged and given back."
      authorize_if always()
    end
  end
end
