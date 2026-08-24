defmodule TowerShop.FormatTest do
  @moduledoc """
  Covers the words the storefront puts around its figures.
  """

  use ExUnit.Case, async: true

  alias TowerShop.Format

  describe "a review byline" do
    test "a full name is published as a given name and an initial" do
      assert Format.byline("Ada Lovelace") == "Ada L."
    end

    test "a middle name changes nothing" do
      assert Format.byline("Ada King Lovelace") == "Ada K."
    end

    test "one name stands on its own" do
      assert Format.byline("Ada") == "Ada"
    end

    test "nobody named is still credited" do
      assert Format.byline(nil) == "A customer"
    end
  end
end
