defmodule Tower do
  @moduledoc """
  The application's root boundary.

  Every domain, the repo and each front end declare their own boundary, so this one
  covers only the `Tower.*` modules none of them claim. It names both front ends because
  the supervision tree starts their endpoints; the front ends do not name each other.
  """

  use Boundary,
    check: [apps: [:ash]],
    deps: [
      TowerOps,
      TowerShop,
      Tower.Accounts,
      Tower.Api,
      Tower.Baskets,
      Tower.Catalog,
      Tower.Checkout,
      Tower.Core,
      Tower.Loyalty,
      Tower.Payments,
      Tower.Pricing,
      Tower.Promotions,
      Tower.QueryUtils,
      Tower.Reporting,
      Tower.Repo,
      Tower.Reviews,
      Tower.Shipping
    ]
end
