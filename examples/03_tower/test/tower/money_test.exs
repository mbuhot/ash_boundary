defmodule Tower.MoneyTest do
  use ExUnit.Case, async: true

  alias Tower.Money

  describe "reading an amount" do
    test "takes the amounts a person writes" do
      assert Money.parse("129.95") == {:ok, 12_995}
      assert Money.parse("$1,299") == {:ok, 129_900}
      assert Money.parse(" 80 ") == {:ok, 8_000}
    end

    test "refuses what is not an amount, including the numbers that are not finite" do
      for written <- ["", "four hundred", "1.2.3", "0x10", "Infinity", "-Infinity", "NaN", "inf"] do
        assert Money.parse(written) == :error, written
      end

      assert Money.parse(nil) == :error
    end
  end
end
