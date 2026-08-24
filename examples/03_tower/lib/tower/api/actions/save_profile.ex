defmodule Tower.Api.Actions.SaveProfile do
  @moduledoc "Implements `Tower.Api.Customer.save_profile/2`."

  use Ash.Resource.Actions.Implementation

  alias Tower.Accounts
  alias Tower.Api
  alias Tower.Loyalty

  @doc "Delegates to `Accounts`, enrols them in the scheme, then reads the customer back whole."
  @impl true
  def run(input, _opts, context) do
    details =
      Map.take(input.arguments, [
        :customer_id,
        :name,
        :email,
        :phone,
        :shipping_address,
        :billing_address
      ])

    with {:ok, _profile} <- Accounts.save_profile(details, scope: context),
         {:ok, _standing} <-
           Loyalty.enroll_customer(%{customer_id: input.arguments.customer_id}, scope: context) do
      {:ok, Api.get_customer!(input.arguments.customer_id, %{}, scope: context)}
    end
  end
end
