defmodule Tower.Reporting.Calculations.RefundRate do
  @moduledoc "Refunded customers over total customers, for one standing."

  use Ash.Resource.Calculation

  @doc "The columns this calculation needs loaded."
  @impl true
  def load(_query, _opts, _context), do: [:customers, :refunded_customers]

  @doc "Divides refunded customers by total customers, guarding an empty side."
  @impl true
  def calculate(records, _opts, _context) do
    Enum.map(records, fn
      %{customers: 0} -> nil
      %{customers: customers, refunded_customers: refunded} -> refunded / customers
    end)
  end
end
