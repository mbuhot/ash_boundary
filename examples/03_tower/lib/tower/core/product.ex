defmodule Tower.Core.Product do
  @moduledoc "The anchor identifying one product."

  use Ash.Resource,
    domain: Tower.Core,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  postgres do
    table "products"
    repo Tower.Repo
  end

  attributes do
    uuid_primary_key :id, description: "The identity the catalog and reviews point at."
    create_timestamp :inserted_at, description: "When this product was first known."
  end

  relationships do
    has_many :order_lines, Tower.Core.OrderLine do
      description "Every order line that has named this product."
    end
  end

  actions do
    read :read do
      primary? true
      description "Lists product anchors."
    end

    create :create do
      primary? true
      description "Registers a product anchor, which carries no name or price."
    end

    destroy :destroy do
      primary? true
      description "Removes a product anchor."
    end
  end

  policies do
    bypass actor_attribute_equals(:role, :admin) do
      description "An admin may do anything with a product."
      authorize_if always()
    end

    policy action_type(:read) do
      description "Anyone may read the products."
      authorize_if always()
    end

    policy action_type([:create, :destroy]) do
      description "A catalog manager may add and remove products."
      authorize_if actor_attribute_equals(:role, :catalog_manager)
    end
  end
end
