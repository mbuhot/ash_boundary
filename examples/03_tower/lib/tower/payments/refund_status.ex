defmodule Tower.Payments.RefundStatus do
  @moduledoc "Where a refund request has got to."

  use Ash.Type.Enum, values: [:pending, :approved, :declined]
end
