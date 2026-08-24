defmodule Tower.ReportingQueriesTest do
  @moduledoc """
  Covers the composition itself, rather than the numbers the reports produce.
  """

  use Tower.DataCase, async: true

  alias Tower.Reporting.Reads.CategoryDeliveryTimes
  alias Tower.Reporting.Reads.OrderLineExports
  alias Tower.Reporting.Reads.StandingRefundRates
  alias Tower.Repo

  @refund_rates "lib/tower/reporting/reads/standing_refund_rates.ex"
  @delivery_times "lib/tower/reporting/reads/category_delivery_times.ex"

  defp to_sql(query), do: Ecto.Adapters.SQL.to_sql(:all, Repo, query)

  defp as(actor), do: %{actor: actor, authorize?: true}

  setup do
    %{analyst: actor(:analyst), customer: actor(:customer, Ecto.UUID.generate())}
  end

  test "each report is a single SQL statement, not one query per domain", %{analyst: analyst} do
    for query <- [
          StandingRefundRates.query(as(analyst)),
          CategoryDeliveryTimes.query(as(analyst)),
          OrderLineExports.query(as(analyst))
        ] do
      {sql, _params} = to_sql(query)

      assert String.starts_with?(sql, "SELECT")
      # One statement: no separator, and every contributing read action arrives as a
      # subquery of this one rather than as its own round trip.
      refute String.contains?(sql, ";")
    end
  end

  test "the VIP threshold reaches the report from `Loyalty`, not from `Reporting`", %{
    analyst: analyst
  } do
    {sql, params} = to_sql(StandingRefundRates.query(as(analyst)))

    # The read module never names 100_000, and never sums a line total. Both arrive
    # because it composed `Loyalty.query_to_list_vip_standings/2`, whose action
    # filters on `vip?`, which is a calculation over a `sum` aggregate.
    assert 100_000 in params
    assert sql =~ "line_total_cents"
    assert sql =~ "customer_standings"

    refute File.read!(@refund_rates) =~ "100_000"
  end

  test "the delivered-only filter reaches the report from `Shipping`", %{analyst: analyst} do
    {sql, params} = to_sql(CategoryDeliveryTimes.query(as(analyst)))

    # `Shipping.Shipment`'s `read :delivered` supplies both halves of its own
    # definition of delivered, as a parameter and a null check.
    assert "delivered" in params
    assert sql =~ "\"delivered_at\"::timestamp IS NULL"

    # It composes `Shipping`'s action; it never names the status value or the
    # null check itself.
    refute File.read!(@delivery_times) =~ ":delivered"
  end

  describe "authorization" do
    test "an analyst's policies add no row filter, because analysts may read it all", %{
      analyst: analyst
    } do
      {_sql, params} = to_sql(StandingRefundRates.query(as(analyst)))

      refute Enum.any?(params, &is_binary/1)
    end

    test "a customer's policies compile into every contributing subquery", %{customer: customer} do
      {sql, params} = to_sql(StandingRefundRates.query(as(customer)))

      # The actor's own id is bound into the SQL, once per contributing read action
      # that declares a policy against it: standings, VIP standings, refunds and
      # orders. Nothing filters in Elixir afterwards.
      # Postgrex binds a uuid as its 16 raw bytes, not the printable string.
      bound = Ecto.UUID.dump!(customer.customer_id)
      assert bound in params
      assert Enum.count(params, &(&1 == bound)) >= 4

      # And it really is the policy doing it: the read module writes no `actor(...)`
      # expression of its own anywhere.
      assert sql =~ "customer_id"
      refute File.read!(@refund_rates) =~ "actor("
    end

    test "the delivery report narrows to a customer's own orders too", %{customer: customer} do
      {_sql, params} = to_sql(CategoryDeliveryTimes.query(as(customer)))

      assert Ecto.UUID.dump!(customer.customer_id) in params
    end

    test "a composition cannot opt out of authorization", %{customer: customer} do
      # Every domain here declares `authorize :always`, so composing a report out of
      # their read actions cannot skip the policies on the way through.
      assert_raise Ash.Error.Forbidden.DomainRequiresAuthorization, fn ->
        StandingRefundRates.query(%{actor: customer, authorize?: false})
      end
    end
  end
end
