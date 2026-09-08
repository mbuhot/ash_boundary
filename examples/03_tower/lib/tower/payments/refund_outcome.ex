defmodule Tower.Payments.RefundOutcome do
  @moduledoc "What a returns handler settles a refund request as."

  use Ash.Type.Enum, values: [:approved, :declined]
end
