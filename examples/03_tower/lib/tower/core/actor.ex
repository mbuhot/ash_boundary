defmodule Tower.Core.Actor do
  @moduledoc "Who a request runs as."

  use Ash.TypedStruct

  typed_struct do
    field :role, Tower.Core.Role, allow_nil?: false
    field :customer_id, :uuid
    field :name, :string
  end
end
