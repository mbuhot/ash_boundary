defmodule Tower.Audit.Kind do
  @moduledoc "What sort of record an audit entry is about."

  use Ash.Type.Enum, values: [:product, :order, :promotion]
end
