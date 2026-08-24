defmodule Tower.Text.Plain do
  @moduledoc "Rejects angle brackets in the fields it is given."

  use Ash.Resource.Validation

  @impl true
  def init(opts), do: {:ok, opts}

  @doc "Passes when none of the named fields holds a `<` or a `>`."
  @impl true
  def validate(changeset, opts, _context) do
    Enum.reduce_while(opts[:fields], :ok, fn field, :ok ->
      case Ash.Changeset.get_attribute(changeset, field) do
        text when is_binary(text) ->
          if String.contains?(text, ["<", ">"]), do: {:halt, refusal(field)}, else: {:cont, :ok}

        _other ->
          {:cont, :ok}
      end
    end)
  end

  defp refusal(field) do
    {:error,
     Ash.Error.Changes.InvalidAttribute.exception(
       field: field,
       message: "cannot hold < or >"
     )}
  end
end
