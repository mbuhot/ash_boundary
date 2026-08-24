defmodule Tower.Shipping.AddressTest do
  use ExUnit.Case, async: true

  alias Tower.Shipping.Address

  describe "whether a carrier would take the parcel" do
    test "takes an address that names a street and a suburb or a postcode" do
      assert Address.postable?("12 Ellery Street, Fitzroy")
      assert Address.postable?("12 Ellery Street, 3065")
      assert Address.postable?("12 Ellery Street, Fitzroy, 3065")
      assert Address.postable?("Unit 4, 12 Ellery Street, Fitzroy, VIC, 3065")
      assert Address.postable?("12 Ellery Street, Fitzroy,")
    end

    test "refuses one that names a street and nothing else" do
      refute Address.postable?("12 Ellery Street")
      refute Address.postable?("12 Ellery Street,")
      refute Address.postable?(",")
      refute Address.postable?(" , , ")
      refute Address.postable?("")
      refute Address.postable?(nil)
    end
  end
end
