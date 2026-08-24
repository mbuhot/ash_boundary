defmodule Tower.Checkout do
  @moduledoc """
  The steps a customer goes through to buy what they have chosen.

  This layer sequences other domains and holds no data of its own. It is the only
  place that knows an order must be priced before it is recorded and charged after.
  """

  use Ash.Domain, extensions: [AshBoundary]

  authorization do
    require_actor? true
    authorize :always
  end

  boundary do
    deps [
      Tower.Accounts,
      Tower.Audit,
      Tower.Baskets,
      Tower.Core,
      Tower.Money,
      Tower.Payments,
      Tower.Pricing,
      Tower.Repo,
      Tower.Shipping
    ]
  end

  resources do
    resource Tower.Checkout.Basket do
      define :place_order, action: :place_order, args: [:customer_id, :items]
      define :checkout, action: :checkout, args: [:customer_id]
    end
  end
end
