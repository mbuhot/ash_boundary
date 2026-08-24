defmodule Tower.Audit.Entry do
  @moduledoc "One thing a staff role did to one record."

  use Ash.Resource,
    domain: Tower.Audit,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer],
    primary_read_warning?: false

  postgres do
    table "audit_entries"
    repo Tower.Repo
  end

  attributes do
    uuid_v7_primary_key :id,
      description: "The identity of this entry, ordered by when it was written."

    attribute :subject_id, :uuid,
      allow_nil?: false,
      public?: true,
      description: "Which record it happened to."

    attribute :kind, :atom,
      allow_nil?: false,
      public?: true,
      constraints: [one_of: [:product, :order, :promotion]],
      description: "What sort of record it happened to."

    attribute :subject, :string,
      allow_nil?: false,
      public?: true,
      description: "What that record is called, as it read at the time."

    attribute :action, :string,
      allow_nil?: false,
      public?: true,
      description: "What was done, in the words a staff member would use."

    attribute :detail, :string,
      public?: true,
      description: "What changed, where a before and after is worth keeping."

    attribute :by, :string,
      public?: true,
      description: "Who did it, as they signed in."

    attribute :role, :atom,
      allow_nil?: false,
      public?: true,
      description: "Which staff role did it."

    attribute :at, :utc_datetime_usec,
      allow_nil?: false,
      public?: true,
      default: &DateTime.utc_now/0,
      description: "When it happened."
  end

  actions do
    read :read do
      primary? true
      description "Lists entries, most recent first."
      prepare build(sort: [at: :desc, id: :desc])
    end

    read :about do
      description "Lists what happened to one record, most recent first."
      argument :subject_id, :uuid, allow_nil?: false
      filter expr(subject_id == ^arg(:subject_id))
      prepare build(sort: [at: :desc, id: :desc])
      pagination offset?: true, countable: true, required?: false
    end

    read :of_kind do
      description "Lists what happened to every record of one sort, most recent first."
      argument :kind, :atom, allow_nil?: false
      filter expr(kind == ^arg(:kind))
      prepare build(sort: [at: :desc, id: :desc])
      pagination offset?: true, countable: true, required?: false
    end

    create :create do
      primary? true
      description "Records that a role did something."
      accept [:subject_id, :kind, :subject, :action, :detail, :by, :role]
    end

    create :backfill do
      description "Records something that happened before the console kept entries."
      accept [:subject_id, :kind, :subject, :action, :detail, :by, :role, :at]
    end
  end

  policies do
    bypass actor_attribute_equals(:role, :admin) do
      description "An admin may do anything with the audit trail."
      authorize_if always()
    end

    policy action_type(:read) do
      description "Any staff role may read what was done."
      forbid_if actor_attribute_equals(:role, :customer)
      authorize_if always()
    end

    policy action(:backfill) do
      description "Only an admin may date an entry."
      authorize_if actor_attribute_equals(:role, :admin)
    end

    policy action_type(:create) do
      description "Staff write entries, and a customer only ever about an order."
      forbid_if expr(^actor(:role) == :customer and kind != :order)
      authorize_if always()
    end
  end
end
