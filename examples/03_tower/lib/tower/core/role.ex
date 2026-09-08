defmodule Tower.Core.Role do
  @moduledoc "What an actor is allowed to be."

  use Ash.Type.Enum,
    values: [
      :admin,
      :customer,
      :catalog_manager,
      :pricing_manager,
      :shipping_coordinator,
      :returns_handler,
      :analyst
    ]
end
