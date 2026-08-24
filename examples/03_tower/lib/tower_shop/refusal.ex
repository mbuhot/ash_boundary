defmodule TowerShop.Refusal do
  @moduledoc "What to tell a shopper when an action refuses."

  @doc "One sentence naming why the action would not run."
  @spec sentence(term(), String.t()) :: String.t()
  def sentence(%Ash.Error.Invalid{errors: errors}, fallback) do
    errors
    |> Enum.map(&said/1)
    |> Enum.reject(&(&1 == ""))
    |> Enum.uniq()
    |> Enum.join(" ")
    |> case do
      "" -> fallback
      said -> said
    end
  end

  def sentence(_other, fallback), do: fallback

  defp said(%{field: field, message: message} = error)
       when not is_nil(field) and is_binary(message) do
    "#{label(field)} #{filled(message, error)}."
  end

  defp said(_error), do: ""

  defp filled(message, error) do
    error
    |> Map.get(:vars, [])
    |> Enum.reduce(message, fn {name, value}, said ->
      String.replace(said, "%{#{name}}", to_string(value))
    end)
  end

  defp label(field) do
    field
    |> to_string()
    |> String.replace("_", " ")
    |> String.replace_suffix(" id", "")
    |> String.capitalize()
  end
end
