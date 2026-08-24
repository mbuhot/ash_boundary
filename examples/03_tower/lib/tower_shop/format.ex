defmodule TowerShop.Format do
  @moduledoc "Turning the values the API serves into the strings a shopper reads."

  @doc "The filled part of a star row."
  @spec stars(number() | nil) :: String.t()
  def stars(nil), do: ""
  def stars(rating), do: String.duplicate("★", filled(rating))

  @doc "Whether the row carries a half star between the filled part and the rest."
  @spec half?(number() | nil) :: boolean()
  def half?(nil), do: false
  def half?(rating), do: rating - filled(rating) >= 0.25

  @doc "The rest of that row, drawn lighter so the score reads at a glance."
  @spec unfilled(number() | nil) :: String.t()
  def unfilled(nil), do: ""

  def unfilled(rating) do
    String.duplicate("☆", 5 - filled(rating) - if(half?(rating), do: 1, else: 0))
  end

  defp filled(rating) do
    whole = floor(rating)

    if rating - whole >= 0.75, do: whole + 1, else: whole
  end

  @doc "A rating as one decimal place."
  @spec rating(number() | nil) :: String.t()
  def rating(nil), do: ""
  def rating(rating), do: :erlang.float_to_binary(rating / 1, decimals: 1)

  @doc "A count with its noun, singular or plural."
  @spec count(integer(), String.t()) :: String.t()
  def count(1, noun), do: "1 #{noun}"
  def count(n, noun), do: "#{n} #{noun}s"

  @doc "A reviewer credited as the store publishes reviews, a given name and an initial."
  @spec byline(String.t() | nil) :: String.t()
  def byline(nil), do: "A customer"

  def byline(name) do
    case String.split(name, " ", trim: true) do
      [first, last | _rest] -> "#{first} #{String.first(last)}."
      _one -> name
    end
  end

  @doc "A date as a shopper would write it."
  @spec date(Calendar.datetime() | Date.t() | nil) :: String.t()
  def date(nil), do: ""
  def date(at), do: Calendar.strftime(at, "%-d %B %Y")

  @doc "How much of a product is on the shelf, and the class that colours it."
  @spec stock(map()) :: {String.t(), String.t()}
  def stock(%{out_of_stock?: true}), do: {"out", "Out of stock"}
  def stock(%{low_stock?: true} = product), do: {"low", "Only #{product.stock_count} left"}
  def stock(_product), do: {"in", "In stock"}
end
