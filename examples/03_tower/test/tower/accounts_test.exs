defmodule Tower.AccountsTest do
  use Tower.DataCase, async: true

  alias Tower.Accounts
  alias Tower.Core

  setup do
    admin = actor(:admin)
    record = Core.create_customer!(%{}, actor: admin)
    buyer = actor(:customer, record.id)

    Accounts.register_profile!(
      %{
        customer_id: record.id,
        name: "Ada Lovelace",
        email: "ada@example.com",
        phone: "0400 555 132",
        shipping_address: "1 Analytical Way"
      },
      actor: buyer
    )

    %{admin: admin, buyer: buyer}
  end

  test "a shipping coordinator reads the details a parcel is sent to" do
    assert [profile] = Accounts.list_delivery_details!(actor: actor(:shipping_coordinator))

    assert profile.name == "Ada Lovelace"
    assert profile.shipping_address == "1 Analytical Way"
    assert profile.phone == "0400 555 132"
  end

  test "a returns handler reads them too" do
    assert [_profile] = Accounts.list_delivery_details!(actor: actor(:returns_handler))
  end

  test "a role with no parcel to send reads nothing" do
    assert [] == Accounts.list_delivery_details!(actor: actor(:analyst))
  end

  test "a customer still reads only their own", %{admin: admin, buyer: buyer} do
    other = Core.create_customer!(%{}, actor: admin)

    Accounts.register_profile!(
      %{customer_id: other.id, name: "Someone Else", email: "else@example.com"},
      actor: actor(:customer, other.id)
    )

    assert [%{name: "Ada Lovelace"}] = Accounts.list_delivery_details!(actor: buyer)
  end
end
