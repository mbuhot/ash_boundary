defmodule Tower.Api.Reads.Customers do
  @moduledoc """
  Supplies the rows for `Tower.Api.Customer`.

  `query/1` is public for callers that want the query rather than the rows.
  """

  import Ecto.Query
  import Tower.QueryUtils

  alias Tower.Accounts
  alias Tower.Api.Customer
  alias Tower.Core
  alias Tower.Loyalty

  @doc """
  Swaps the placeholder source for the composed query.

  Everything else about the read - filter, sort, limit, offset, pagination - is left to
  Ash, which has already applied it to `data_layer_query`.
  """
  @spec modify(Ash.Query.t(), Ecto.Query.t()) :: {:ok, Ecto.Query.t()}
  def modify(ash_query, data_layer_query) do
    composed = ash_query |> scope() |> query()

    substitute(ash_query, data_layer_query, composed)
  end

  @doc """
  The same rows `Tower.Api.Customer` returns, as a query.

  `scope` is anything implementing `Ash.Scope.ToOpts`. The query is already narrowed to
  what that actor may see.
  """
  @spec query(Ash.Scope.t()) :: Ecto.Query.t()
  def query(scope) do
    opts = Ash.Scope.to_opts(scope)

    customers =
      %{}
      |> Core.query_to_list_customers(opts)
      |> Ash.Query.load([:order_count])
      |> ecto(opts)

    profiles = ecto(Accounts.query_to_list_profiles(%{}, opts), opts)

    standings =
      Loyalty.query_to_list_standings(%{}, opts)
      |> Ash.Query.load([:vip?, :lifetime_spend_cents])
      |> ecto(opts)

    from customer in subquery(customers),
      left_join: profile in subquery(profiles),
      on: profile.customer_id == customer.id,
      left_join: standing in subquery(standings),
      on: standing.customer_id == customer.id,
      select: %Customer{
        id: customer.id,
        registered_at: customer.inserted_at,
        name: profile.name,
        email: profile.email,
        phone: profile.phone,
        shipping_address: profile.shipping_address,
        billing_address: profile.billing_address,
        vip?: standing.vip?,
        lifetime_spend_cents: standing.lifetime_spend_cents,
        order_count: customer.order_count
      }
  end
end
