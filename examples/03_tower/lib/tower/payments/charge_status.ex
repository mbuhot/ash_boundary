defmodule Tower.Payments.ChargeStatus do
  @moduledoc "Whether the money moved."

  use Ash.Type.Enum, values: [:captured, :failed]
end
