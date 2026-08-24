defmodule TowerShop do
  @moduledoc """
  The customer-facing shop.

  Its own boundary, and deliberately a narrow one: it may reach `Tower.Api` and the
  actor struct, and nothing else. A shop page cannot read a report, change a price or
  approve a refund, because the modules that do those things are not reachable from
  here at all.
  """

  use Boundary,
    check: [aliases: true, apps: [:ash, :spark]],
    deps: [
      Ash.Error.Invalid,
      Tower.Address,
      Tower.Api,
      Tower.Core,
      Tower.Money,
      Tower.Text
    ],
    exports: [Endpoint]
end
