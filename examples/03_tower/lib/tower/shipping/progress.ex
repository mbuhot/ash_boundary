defmodule Tower.Shipping.Progress do
  @moduledoc "How far along a shipment is."

  use Ash.Type.Enum, values: [:pending, :shipped, :delivered]
end
