defmodule Tower.Pricing do
  @moduledoc """
  What a customer actually pays, as opposed to what the catalog asks.

  Pricing is the first layer that may consult more than one satellite, so it is the
  layer that can answer "what does this cost *for this customer*" - a question neither
  `Catalog` nor `Loyalty` can answer alone.
  """

  use Ash.Domain, extensions: [AshBoundary]

  authorization do
    require_actor? true
    authorize :always
  end

  boundary do
    deps [
      Tower.Catalog,
      Tower.Core,
      Tower.Loyalty,
      Tower.Promotions,
      Tower.QueryUtils,
      Tower.Repo
    ]
  end

  resources do
    resource Tower.Pricing.Quote do
      define :quote_for_customer, action: :for_customer, args: [:customer_id]
      define :list_prices, action: :list_prices
      define :list_best_prices, action: :best_prices
      define :best_price_for, action: :best_price_for, args: [:product_id]
    end

    resource Tower.Pricing.PromotionPreview do
      define :preview_promotion, action: :list, args: [:category, :percent_off, :days]
    end
  end
end
