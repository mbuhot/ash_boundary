defmodule Tower.Loyalty do
  @moduledoc """
  Where a customer stands in the loyalty scheme.

  Standing is derived from order history whenever it is asked for, so it is never
  stale and there is nothing to recalculate after a purchase.
  """

  use Ash.Domain, extensions: [AshBoundary]

  authorization do
    require_actor? true
    authorize :always
  end

  boundary do
    deps [Tower.Core, Tower.Repo]
  end

  resources do
    resource Tower.Loyalty.CustomerStanding do
      define :enroll_customer, action: :create
      define :customer_standing, action: :read, get_by: [:customer_id]
      define :list_standings, action: :read
      define :list_vip_standings, action: :vip
      define :remove_standing, action: :destroy
    end
  end
end
