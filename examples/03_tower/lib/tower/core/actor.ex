defmodule Tower.Core.Actor do
  @moduledoc "Who a request runs as."

  use Ash.TypedStruct

  @roles [
    :admin,
    :customer,
    :catalog_manager,
    :pricing_manager,
    :shipping_coordinator,
    :returns_handler,
    :analyst
  ]

  typed_struct do
    field :role, :atom, allow_nil?: false, constraints: [one_of: @roles]
    field :customer_id, :uuid
    field :name, :string
  end

  @doc "Every role an actor may hold."
  @spec roles() :: [atom()]
  def roles, do: @roles
end
