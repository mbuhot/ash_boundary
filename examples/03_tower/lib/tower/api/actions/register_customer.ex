defmodule Tower.Api.Actions.RegisterCustomer do
  @moduledoc "Implements `Tower.Api.Customer.register/2`."

  use Ash.Resource.Actions.Implementation

  alias Tower.Core

  @doc "Delegates to `Core`, which holds the anchor a visitor shops against."
  @impl true
  def run(_input, _opts, context) do
    with {:ok, customer} <- Core.create_customer(%{}, scope: context) do
      {:ok, customer.id}
    end
  end
end
