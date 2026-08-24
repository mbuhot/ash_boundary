defmodule TowerOps do
  @moduledoc """
  The staff-facing operations console.

  Its own boundary, with a wider reach than `TowerShop` because the work is wider:
  the catalog, promotions, refunds, shipments and the reports. It cannot reference
  `TowerShop`, and `TowerShop` cannot reference it, so a change to the shop can never
  quietly depend on an admin page and the reverse is equally impossible.
  """

  use Boundary,
    check: [aliases: true, apps: [:ash, :spark]],
    deps: [
      Tower.Address,
      Tower.Api,
      Tower.Audit,
      Tower.Catalog,
      Tower.Core,
      Tower.Csv,
      Tower.Merchandising,
      Tower.Money,
      Tower.Payments,
      Tower.Pricing,
      Tower.Promotions,
      Tower.Reporting,
      Tower.Shipping,
      Tower.Text,
      Ash.Error.Forbidden,
      Ash.Error.Invalid,
      Ash.Page.Offset
    ]
end
