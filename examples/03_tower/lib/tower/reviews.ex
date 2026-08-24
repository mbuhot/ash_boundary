defmodule Tower.Reviews do
  @moduledoc "What customers thought of the products they bought."

  use Ash.Domain, extensions: [AshBoundary]

  authorization do
    require_actor? true
    authorize :always
  end

  boundary do
    deps [Tower.Core, Tower.QueryUtils, Tower.Repo, Tower.Text]
  end

  resources do
    resource Tower.Reviews.ProductRating do
      define :list_product_ratings, action: :list
      define :product_rating, action: :list, get_by: [:product_id]
    end

    resource Tower.Reviews.Review do
      define :leave_review, action: :create
      define :product_reviews, action: :for_product, args: [:product_id]
      define :list_reviews, action: :read
      define :delete_review, action: :destroy
    end
  end
end
