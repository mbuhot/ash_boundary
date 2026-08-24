defmodule Tower.Promotions.Promotion do
  @moduledoc "A discount the store is running, for a category or across everything."

  use Ash.Resource,
    domain: Tower.Promotions,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  alias Tower.Promotions.Validations.RunsForAtMost
  alias Tower.Text.Plain

  postgres do
    table "promotions"
    repo Tower.Repo
  end

  attributes do
    uuid_primary_key :id, description: "The identity of this promotion."

    attribute :code, :string,
      allow_nil?: false,
      public?: true,
      description: "What the promotion is called on a receipt."

    attribute :category, :string,
      public?: true,
      description: "The catalog category it applies to, or nil for storewide."

    attribute :percent_off, :integer,
      allow_nil?: false,
      public?: true,
      constraints: [min: 1, max: 100],
      description: "How much it takes off the list price."

    attribute :requires_code?, :boolean,
      allow_nil?: false,
      default: false,
      public?: true,
      description: "Whether the customer must supply the code for it to apply."

    attribute :starts_at, :utc_datetime_usec,
      allow_nil?: false,
      public?: true,
      description: "When it begins."

    attribute :ends_at, :utc_datetime_usec,
      allow_nil?: false,
      public?: true,
      description: "When it stops."
  end

  calculations do
    calculate :running?, :boolean, expr(starts_at <= now() and ends_at > now()) do
      description "Whether the promotion is live at this moment."
    end
  end

  actions do
    read :read do
      primary? true
      description "Lists promotions, running or not."
    end

    destroy :destroy do
      primary? true
      description "Withdraws a promotion."
    end

    create :create do
      primary? true
      description "Announces a promotion."
      accept [:code, :category, :percent_off, :requires_code?, :starts_at, :ends_at]
    end

    read :running do
      description "Lists every promotion running right now, whether or not it needs a code."
      filter expr(starts_at <= now() and ends_at > now())
      pagination offset?: true, countable: true, required?: false
    end

    read :active do
      description "Lists the promotions running right now that apply without a code, deepest first."
      filter expr(starts_at <= now() and ends_at > now() and requires_code? == false)
      prepare build(sort: [percent_off: :desc, code: :asc])
    end

    read :redeemable do
      description "Lists the promotions running right now, including one redeemed by code."

      argument :code, :string, description: "A code the customer has supplied."

      filter expr(
               starts_at <= now() and ends_at > now() and
                 (requires_code? == false or code == ^arg(:code))
             )
    end
  end

  validations do
    validate {Plain, fields: [:code, :category]}

    validate compare(:ends_at, greater_than: :starts_at) do
      message "has to be after the promotion starts"
    end

    validate {RunsForAtMost, days: 365}
  end

  policies do
    bypass actor_attribute_equals(:role, :admin) do
      description "An admin may do anything with a promotion."
      authorize_if always()
    end

    policy action_type(:read) do
      description "Anyone may read the promotions."
      authorize_if always()
    end

    policy action_type([:create, :destroy]) do
      description "A pricing manager may start and stop a promotion."
      authorize_if actor_attribute_equals(:role, :pricing_manager)
    end
  end
end
