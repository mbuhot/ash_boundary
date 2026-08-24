defmodule TowerOps.Input do
  @moduledoc "Reading the numbers a form sends, none of which are trustworthy."

  alias Tower.Money
  alias Tower.Text

  @doc "What was typed, without the control characters a paste can carry."
  @spec text(term()) :: String.t()
  def text(typed) when is_binary(typed), do: Text.typed(typed)
  def text(_other), do: ""

  @doc "The cents an operator meant, or a sentence saying what the field takes."
  @spec money(term(), String.t()) :: {:ok, integer()} | {:error, String.t()}
  def money(dollars, field) do
    case Money.parse(dollars) do
      {:ok, cents} -> {:ok, cents}
      :error -> {:error, "#{field} has to be an amount, like 129.95."}
    end
  end

  @doc "A whole number, or a sentence saying what the field takes."
  @spec whole(term(), String.t()) :: {:ok, integer()} | {:error, String.t()}
  def whole(count, field) when is_binary(count) do
    case Integer.parse(String.trim(count)) do
      {whole, ""} -> {:ok, whole}
      _other -> {:error, "#{field} has to be a whole number."}
    end
  end

  def whole(_other, field), do: {:error, "#{field} has to be a whole number."}
end
