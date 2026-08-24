defmodule Tower.Merchandising.ProductImage do
  @moduledoc "The picture that stands for a `Tower.Core.Product` anchor."

  use Ash.Resource,
    domain: Tower.Merchandising,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  postgres do
    table "product_images"
    repo Tower.Repo
  end

  attributes do
    uuid_primary_key :id, description: "The identity of this picture."

    attribute :illustration, :string,
      allow_nil?: false,
      public?: true,
      description: "Which drawing stands for the product."

    attribute :alt, :string,
      allow_nil?: false,
      public?: true,
      description: "What a screen reader says in place of the picture."

    attribute :product_id, :uuid,
      allow_nil?: false,
      public?: true,
      description: "Which product anchor this pictures."
  end

  identities do
    identity :unique_product, [:product_id] do
      description "A product carries at most one picture."
    end
  end

  relationships do
    belongs_to :product, Tower.Core.Product do
      allow_nil? false
      writable? false
      define_attribute? false
      description "The anchor this pictures."
    end
  end

  calculations do
    calculate :path, :string, expr(fragment("'/img/' || ? || '.svg'", illustration)) do
      description "Where the drawing is served from."
    end
  end

  actions do
    read :read do
      primary? true
      description "Lists the pictures on file."
    end

    create :create do
      primary? true
      description "Gives a product its picture, replacing any it already had."
      accept [:product_id, :illustration, :alt]
      upsert? true
      upsert_identity :unique_product
      upsert_fields [:illustration, :alt]
    end

    destroy :destroy do
      primary? true
      description "Takes a product's picture away."
    end

    read :for_product do
      get? true
      description "Fetches one product's picture."
      argument :product_id, :uuid, allow_nil?: false
      filter expr(product_id == ^arg(:product_id))
    end
  end

  policies do
    bypass actor_attribute_equals(:role, :admin) do
      description "An admin may do anything with a product picture."
      authorize_if always()
    end

    policy action_type(:read) do
      description "Anyone may read the product pictures."
      authorize_if always()
    end

    policy action_type([:create, :destroy]) do
      description "A catalog manager may add and remove product pictures."
      authorize_if actor_attribute_equals(:role, :catalog_manager)
    end
  end
end
