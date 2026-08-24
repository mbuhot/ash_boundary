defmodule Tower.Catalog.Categories do
  @moduledoc "The categories a product may be filed under."

  @categories ~w(accessories audio cables displays lighting peripherals)

  @doc "Every category, in the order a form should offer them."
  @spec all() :: [String.t()]
  def all, do: @categories
end
