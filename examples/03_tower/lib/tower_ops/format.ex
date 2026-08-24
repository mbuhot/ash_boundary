defmodule TowerOps.Format do
  @moduledoc "Turning the figures the console shows into the words beside them."

  @doc "A date as the console writes it."
  @spec date(DateTime.t() | nil) :: String.t()
  def date(nil), do: "-"
  def date(at), do: Calendar.strftime(at, "%-d %b %Y")

  @doc "A date and time as the console writes it."
  @spec moment(DateTime.t() | nil) :: String.t()
  def moment(nil), do: "-"
  def moment(at), do: Calendar.strftime(at, "%-d %b %Y, %-I:%M:%S %p UTC")

  @doc "An address on the lines it would be posted to."
  @spec lines(String.t() | nil) :: [String.t()]
  def lines(nil), do: []

  def lines(address) do
    address
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
    |> posted()
  end

  defp posted(parts) when length(parts) >= 3 do
    {street, locality} = Enum.split(parts, length(parts) - 3)

    street ++ [Enum.join(locality, " ")]
  end

  defp posted(parts), do: parts

  @doc "How many pages a table of that many rows runs to, never fewer than one."
  @spec pages(integer(), pos_integer()) :: pos_integer()
  def pages(count, per_page) when per_page > 0, do: max(ceil(count / per_page), 1)

  @doc "The label for a count, singular or plural."
  @spec count_label(integer(), String.t(), String.t()) :: String.t()
  def count_label(1, singular, _plural), do: singular
  def count_label(_count, _singular, plural), do: plural
end
