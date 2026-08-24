defmodule Tower.Payments.RefundRequest do
  @moduledoc """
  A customer asking for their money back on a `Tower.Core.Order` anchor.

  A request is a record of the asking, not of the money. Approving one creates the
  `Tower.Payments.Refund`; declining one leaves the order paid.
  """

  use Ash.Resource,
    domain: Tower.Payments,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  alias Tower.Payments.Actions.SettleRefundRequest
  alias Tower.Text.Plain

  postgres do
    table "refund_requests"
    repo Tower.Repo
  end

  attributes do
    uuid_primary_key :id, description: "The identity of this request."

    attribute :reason, :string,
      allow_nil?: false,
      public?: true,
      description: "Why the customer wants their money back."

    attribute :status, :atom,
      allow_nil?: false,
      default: :pending,
      public?: true,
      constraints: [one_of: [:pending, :approved, :declined]],
      description: "Where the request has got to."

    attribute :resolution, :string,
      public?: true,
      description: "What the returns handler said when they settled it."

    attribute :order_id, :uuid,
      allow_nil?: false,
      public?: true,
      description: "Which order anchor it is about."

    create_timestamp :requested_at, description: "When the customer asked."
    update_timestamp :updated_at, description: "When it last changed."
  end

  relationships do
    belongs_to :order, Tower.Core.Order do
      allow_nil? false
      writable? false
      define_attribute? false
      description "The anchor this request is against."
    end
  end

  actions do
    read :read do
      primary? true
      description "Lists the requests the actor may see."
    end

    read :pending_for_order do
      get? true
      description "Fetches the request waiting on one order, if there is one."
      argument :order_id, :uuid, allow_nil?: false
      filter expr(status == :pending and order_id == ^arg(:order_id))
    end

    read :pending do
      description "Lists the requests nobody has settled yet."
      filter expr(status == :pending)
      prepare build(sort: [requested_at: :asc, id: :asc])
      pagination offset?: true, countable: true, required?: false
    end

    create :create do
      primary? true
      description "Asks for a refund on an order."
      accept [:order_id, :reason]
    end

    update :approve do
      require_atomic? false
      description "Settles a request in the customer's favour."
      accept [:resolution]
      change set_attribute(:status, :approved)
    end

    update :decline do
      require_atomic? false
      description "Settles a request against the customer."
      accept [:resolution]
      change set_attribute(:status, :declined)
    end

    destroy :destroy do
      primary? true
      description "Removes a request record."
    end

    action :settle, :struct do
      constraints instance_of: __MODULE__
      description "Settles a request, refunding the order in full when approved."

      argument :request_id, :uuid, allow_nil?: false, description: "Which request to settle."

      argument :outcome, :atom,
        allow_nil?: false,
        constraints: [one_of: [:approved, :declined]],
        description: "Whether the customer gets their money back."

      argument :resolution, :string, description: "What to tell the customer."

      argument :amount_cents, :integer,
        description: "How much to give back, or nil for everything outstanding."

      run SettleRefundRequest
    end
  end

  validations do
    validate {Plain, fields: [:reason, :resolution]}
  end

  policies do
    bypass actor_attribute_equals(:role, :admin) do
      description "An admin may do anything with a refund request."
      authorize_if always()
    end

    policy action_type(:read) do
      description "A returns handler or an analyst may read any refund request, and a customer the requests on their own orders."
      authorize_if actor_attribute_equals(:role, :returns_handler)
      authorize_if actor_attribute_equals(:role, :analyst)
      authorize_if expr(order.customer_id == ^actor(:customer_id))
    end

    policy action_type(:create) do
      description "A customer may ask for the money back on their own order."
      authorize_if expr(order.customer_id == ^actor(:customer_id))
    end

    policy action([:approve, :decline, :settle]) do
      description "A returns handler may approve, decline and settle a request."
      authorize_if actor_attribute_equals(:role, :returns_handler)
    end

    policy action_type(:destroy) do
      description "Only an admin may erase a refund request."
      forbid_unless actor_attribute_equals(:role, :admin)
      authorize_if always()
    end
  end
end
