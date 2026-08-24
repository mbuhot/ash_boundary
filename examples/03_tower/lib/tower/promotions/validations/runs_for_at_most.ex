defmodule Tower.Promotions.Validations.RunsForAtMost do
  @moduledoc "Rejects a promotion that would run longer than the store ever runs one."

  use Ash.Resource.Validation

  @impl true
  def init(opts), do: {:ok, opts}

  @doc "Passes when the end is no further than the given days from the start."
  @impl true
  def validate(changeset, opts, _context) do
    starts_at = Ash.Changeset.get_attribute(changeset, :starts_at)
    ends_at = Ash.Changeset.get_attribute(changeset, :ends_at)

    if runs_longer?(starts_at, ends_at, opts[:days]) do
      {:error,
       Ash.Error.Changes.InvalidAttribute.exception(
         field: :ends_at,
         message: "cannot be more than %{days} days after the promotion starts",
         vars: [days: opts[:days]]
       )}
    else
      :ok
    end
  end

  defp runs_longer?(%DateTime{} = starts_at, %DateTime{} = ends_at, days) do
    DateTime.diff(ends_at, starts_at, :day) > days
  end

  defp runs_longer?(_starts_at, _ends_at, _days), do: false
end
