defmodule Tower.Api.Calculations.Postable do
  @moduledoc "Asks `Tower.Shipping` whether each order's address can be posted."

  use Ash.Resource.Calculation

  alias Tower.Shipping.Address

  @doc "The address is what the answer is read from."
  @impl true
  def load(_query, _opts, _context), do: [:shipping_address]

  @doc "Answers for every order in the batch."
  @impl true
  def calculate(orders, _opts, _context) do
    Enum.map(orders, &Address.postable?(&1.shipping_address))
  end
end
