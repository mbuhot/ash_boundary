defmodule Tower.Money do
  @moduledoc """
  Formatting for the integer cents every domain stores money in.

  Its own boundary, alongside `Tower.QueryUtils`: any layer that renders money may
  depend on it, and it depends on nothing.
  """

  use Boundary, top_level?: true, deps: [], exports: []

  @doc "Reads dollars as a person writes them into the cents everything stores."
  @spec cents(String.t()) :: integer()
  def cents(dollars) do
    dollars
    |> String.trim()
    |> String.replace(~r/[$,\s]/, "")
    |> Decimal.new()
    |> Decimal.mult(100)
    |> Decimal.round()
    |> Decimal.to_integer()
  end

  @doc "The same reading, for input that may not be an amount at all."
  @spec parse(term()) :: {:ok, integer()} | :error
  def parse(dollars) when is_binary(dollars) do
    case dollars |> String.trim() |> String.replace(~r/[$,\s]/, "") |> Decimal.parse() do
      {%Decimal{coef: coef} = decimal, ""} when is_integer(coef) ->
        {:ok, decimal |> Decimal.mult(100) |> Decimal.round() |> Decimal.to_integer()}

      _other ->
        :error
    end
  end

  def parse(_other), do: :error

  @doc "Renders cents as a bare decimal, for a form field that already says dollars."
  @spec plain(integer()) :: String.t()
  def plain(cents) do
    "#{div(cents, 100)}.#{String.pad_leading(Integer.to_string(rem(cents, 100)), 2, "0")}"
  end

  @doc "Renders cents as dollars."
  @spec dollars(integer() | nil) :: String.t()
  def dollars(nil), do: "-"

  def dollars(cents) when cents < 0, do: "-" <> dollars(-cents)

  def dollars(cents) do
    "$#{div(cents, 100)}.#{String.pad_leading(Integer.to_string(rem(cents, 100)), 2, "0")}"
  end
end
