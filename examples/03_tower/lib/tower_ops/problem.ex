defmodule TowerOps.Problem do
  @moduledoc "What to tell a staff member when an action refuses."

  alias Tower.Money

  @doc "Whether a refusal is about the amount a form asked for."
  @spec about_amount?(term()) :: boolean()
  def about_amount?(%Ash.Error.Invalid{errors: errors}) do
    Enum.any?(errors, &(Map.get(&1, :field) in [:amount, :amount_cents]))
  end

  def about_amount?(_other), do: false

  @doc "One sentence naming why the action would not run."
  @spec sentence(term()) :: String.t()
  def sentence(%Ash.Error.Forbidden{}), do: "Your role may not do that."

  def sentence(%Ash.Error.Invalid{errors: errors}) do
    errors
    |> Enum.map(&said/1)
    |> Enum.reject(&(&1 == ""))
    |> Enum.uniq()
    |> Enum.join(" ")
    |> fallback()
  end

  def sentence(_other), do: "That could not be saved. Check the fields and try again."

  defp said(%{field: field, message: message} = error)
       when not is_nil(field) and is_binary(message) do
    "#{label(field)} #{filled(message, error, field)}."
  end

  defp said(%{field: field}) when not is_nil(field), do: "#{label(field)} is needed."

  defp said(%{message: message} = error) when is_binary(message),
    do: "#{filled(message, error, nil)}."

  defp said(_error), do: ""

  defp filled(message, error, field) do
    error
    |> Map.get(:vars, [])
    |> Enum.reduce(message, fn {name, value}, said ->
      String.replace(said, "%{#{name}}", said_value(value, field))
    end)
  end

  defp said_value(cents, field) when is_integer(cents), do: money?(field, cents)
  defp said_value(value, _field), do: to_string(value)

  defp money?(field, cents) do
    if field && String.ends_with?(to_string(field), "_cents"),
      do: Money.dollars(cents),
      else: to_string(cents)
  end

  @acronyms ~w(sku gst id url)

  defp label(field) do
    field
    |> to_string()
    |> String.replace_suffix("_cents", "")
    |> String.replace_suffix("_id", "")
    |> String.split("_")
    |> Enum.map(&word/1)
    |> Enum.join(" ")
    |> upcase_first()
  end

  defp word(part) when part in @acronyms, do: String.upcase(part)
  defp word(part), do: part

  defp upcase_first(<<first::utf8, rest::binary>>), do: String.upcase(<<first::utf8>>) <> rest

  defp fallback(""), do: "That could not be saved. Check the fields and try again."
  defp fallback(sentence), do: sentence
end
