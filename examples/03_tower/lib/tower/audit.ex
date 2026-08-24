defmodule Tower.Audit do
  @moduledoc """
  What staff did, kept so a record can account for itself.

  An entry keeps who acted, the role they held, and the moment it happened.
  """

  use Ash.Domain, extensions: [AshBoundary]

  authorization do
    require_actor? true
    authorize :always
  end

  boundary do
    deps [Tower.Repo]
  end

  resources do
    resource Tower.Audit.Entry do
      define :record_action, action: :create
      define :backfill_action, action: :backfill
      define :list_entries, action: :read
      define :entries_about, action: :about, args: [:subject_id]
      define :entries_of_kind, action: :of_kind, args: [:kind]
    end
  end
end
