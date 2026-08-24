defmodule Tower.Shipping.Shipment do
  @moduledoc "How a `Tower.Core.Order` anchor got to the customer."

  use Ash.Resource,
    domain: Tower.Shipping,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  alias Tower.Text.Plain

  postgres do
    table "shipments"
    repo Tower.Repo
  end

  attributes do
    uuid_primary_key :id, description: "The identity of this shipment."

    attribute :carrier, :string,
      allow_nil?: false,
      public?: true,
      description: "Who is carrying it."

    attribute :tracking_number, :string,
      allow_nil?: false,
      public?: true,
      description: "The carrier's reference for it."

    attribute :status, :atom,
      constraints: [one_of: [:pending, :shipped, :delivered]],
      default: :pending,
      public?: true,
      description: "How far along it is."

    attribute :delivered_at, :utc_datetime_usec,
      public?: true,
      description: "When it arrived, or nil if it has not."

    attribute :order_id, :uuid,
      allow_nil?: false,
      public?: true,
      description: "Which order anchor is being shipped."
  end

  relationships do
    belongs_to :order, Tower.Core.Order do
      allow_nil? false
      writable? false
      define_attribute? false
      description "The anchor being shipped."
    end
  end

  actions do
    read :read do
      primary? true
      description "Lists the shipments the actor may see."
    end

    destroy :destroy do
      primary? true
      description "Removes a shipment record."
    end

    create :create do
      primary? true
      description "Books a shipment for an order."
      accept [:order_id, :carrier, :tracking_number]
    end

    read :for_order do
      get? true
      description "Fetches the shipment booked for one order."
      argument :order_id, :uuid, allow_nil?: false
      filter expr(order_id == ^arg(:order_id))
    end

    read :by_progress do
      description "Lists shipments with the ones still out first, then the latest arrivals."
      prepare build(sort: [delivered_at: :desc_nils_first, id: :asc])
    end

    read :gone do
      description "Lists what has left the building, latest arrival first."
      filter expr(status in [:shipped, :delivered])
      prepare build(sort: [delivered_at: :desc_nils_first, id: :asc])
      pagination offset?: true, countable: true, required?: false
    end

    read :awaiting_pickup do
      description "Lists what has a label and is still here, oldest first."
      filter expr(status == :pending)
      prepare build(sort: [id: :asc])
    end

    read :delivered do
      description "Lists only shipments that have actually arrived."
      filter expr(status == :delivered and not is_nil(delivered_at))
    end

    update :mark_shipped do
      require_atomic? false
      description "Marks a shipment as handed to the carrier."
      accept []
      change set_attribute(:status, :shipped)
    end

    update :mark_delivered do
      description "Marks a shipment as arrived, defaulting the arrival time to now."
      accept [:delivered_at]
      require_atomic? false
      change set_attribute(:status, :delivered)

      change fn changeset, _context ->
        if Ash.Changeset.get_attribute(changeset, :delivered_at) do
          changeset
        else
          Ash.Changeset.force_change_attribute(changeset, :delivered_at, DateTime.utc_now())
        end
      end
    end
  end

  validations do
    validate {Plain, fields: [:carrier, :tracking_number]}
  end

  policies do
    bypass actor_attribute_equals(:role, :admin) do
      description "An admin may do anything with a shipment."
      authorize_if always()
    end

    policy action_type(:read) do
      description "An analyst, a shipping coordinator or a returns handler may read any shipment, and a customer the shipments on their own orders."
      authorize_if actor_attribute_equals(:role, :analyst)
      authorize_if actor_attribute_equals(:role, :shipping_coordinator)
      authorize_if actor_attribute_equals(:role, :returns_handler)
      authorize_if expr(order.customer_id == ^actor(:customer_id))
    end

    policy action_type([:create, :update]) do
      description "A shipping coordinator may book a shipment and mark how far it has got."
      authorize_if actor_attribute_equals(:role, :shipping_coordinator)
    end

    policy action_type(:destroy) do
      description "Only an admin may remove a shipment."
      forbid_unless actor_attribute_equals(:role, :admin)
      authorize_if always()
    end
  end
end
