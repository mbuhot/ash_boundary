defmodule Tower.Api.Actions.LeaveReview do
  @moduledoc "Implements `Tower.Api.Review.leave/2`."

  use Ash.Resource.Actions.Implementation

  alias Tower.Api
  alias Tower.Reviews

  @doc "Delegates to `Reviews`, then reads the review back through the projection."
  @impl true
  def run(input, _opts, context) do
    with {:ok, review} <-
           input.arguments
           |> Map.take([:customer_id, :product_id, :rating, :comment, :reviewer_name])
           |> Reviews.leave_review(scope: context) do
      Api.get_review(review.id, %{}, scope: context)
    end
  end
end
