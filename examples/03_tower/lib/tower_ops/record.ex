defmodule TowerOps.Record do
  @moduledoc "Keeping what a staff role did, and reading it back for a record page."

  alias Tower.Audit
  alias Tower.Core
  alias TowerOps.Format

  @doc "Notes that the actor did something to a record, and returns what it was given."
  @spec kept(term(), Core.Actor.t(), keyword()) :: term()
  def kept({:ok, _record} = result, actor, entry) do
    Audit.record_action!(
      %{
        subject_id: entry[:subject_id],
        kind: entry[:kind],
        subject: entry[:subject],
        action: entry[:action],
        detail: entry[:detail],
        by: actor.name,
        role: actor.role
      },
      actor: actor
    )

    result
  end

  def kept(:ok, actor, entry) do
    kept({:ok, nil}, actor, entry)
    :ok
  end

  def kept(other, _actor, _entry), do: other

  @recent 50

  @doc "The most recent of what has been done to every record of one sort, newest first."
  @spec of_kind(Core.Actor.t(), atom()) :: %{entries: [map()], total: integer()}
  def of_kind(actor, kind) do
    kind
    |> Audit.entries_of_kind!(%{}, actor: actor, page: [limit: @recent, count: true])
    |> trail()
  end

  @doc "The most recent of what has been done to one record, newest first."
  @spec history(Core.Actor.t(), Ecto.UUID.t()) :: %{entries: [map()], total: integer()}
  def history(actor, subject_id) do
    subject_id
    |> Audit.entries_about!(%{}, actor: actor, page: [limit: @recent, count: true])
    |> trail()
  end

  defp trail(page) do
    %{entries: Enum.map(page.results, &shown/1), total: page.count}
  end

  defp shown(entry) do
    %{
      id: entry.id,
      subject: entry.subject,
      action: entry.action,
      detail: entry.detail || "Nothing recorded",
      by: entry.by || "Not named",
      role: TowerOps.Access.name(entry.role),
      at: Format.moment(entry.at)
    }
  end
end
