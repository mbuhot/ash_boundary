defmodule Tower.Promotions do
  @moduledoc "Discounts the store is running, by category or across everything."

  use Ash.Domain, extensions: [AshBoundary]

  authorization do
    require_actor? true
    authorize :always
  end

  boundary do
    deps [Tower.Repo, Tower.Text]
  end

  resources do
    resource Tower.Promotions.Promotion do
      define :announce_promotion, action: :create
      define :list_promotions, action: :read
      define :get_promotion, action: :read, get_by: [:id]
      define :list_active_promotions, action: :active
      define :list_running_promotions, action: :running
      define :list_redeemable_promotions, action: :redeemable, args: [:code]
      define :withdraw_promotion, action: :destroy
    end
  end
end
