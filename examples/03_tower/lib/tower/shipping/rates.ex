defmodule Tower.Shipping.Rates do
  @moduledoc "What the store charges to send an order, and the ways it sends one."

  @standard_soonest 3
  @standard_latest 5
  @free_over_cents 10_000
  @standard_cents 900
  @express_cents 1800

  @doc "The figures the storefront quotes: what is free, and what each method costs."
  @spec all() :: %{atom() => integer()}
  def all do
    %{
      free_over_cents: @free_over_cents,
      standard_cents: @standard_cents,
      express_cents: @express_cents
    }
  end

  @doc "What sending a basket of `payable_cents` costs by `method`."
  @spec cost(String.t(), integer()) :: integer()
  def cost("express", _payable_cents), do: @express_cents
  def cost(_standard, payable_cents) when payable_cents >= @free_over_cents, do: 0
  def cost(_standard, _payable_cents), do: @standard_cents

  @doc "The same charge as `cost/2`, for a basket priced in one statement with its lines."
  defmacro cost_of(payable, express?) do
    quote do
      fragment(
        "(case when ? then ? when ? >= ? then 0 else ? end)::bigint",
        ^unquote(express?),
        ^unquote(@express_cents),
        unquote(payable),
        ^unquote(@free_over_cents),
        ^unquote(@standard_cents)
      )
    end
  end

  @doc "The working days a standard delivery is promised in, soonest and latest."
  @spec window() :: {pos_integer(), pos_integer()}
  def window, do: {@standard_soonest, @standard_latest}

  @doc "Every way an order can be sent, in the order a customer should see them."
  @spec methods() :: [%{atom() => String.t()}]
  def methods do
    [
      %{
        id: "standard",
        name: "Standard delivery",
        detail: "#{@standard_soonest} to #{@standard_latest} working days"
      },
      %{id: "express", name: "Express delivery", detail: "Next working day if ordered before 2pm"}
    ]
  end
end
