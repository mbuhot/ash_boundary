defmodule Tower.Api.ProductOrder do
  @moduledoc "The order a product listing comes back in."

  use Ash.Type.Enum, values: [:featured, :price_low, :price_high, :rated]
end
