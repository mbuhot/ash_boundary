defmodule TowerOps.FormatTest do
  use ExUnit.Case, async: true

  alias TowerOps.Format

  describe "how many pages a table runs to" do
    test "counts a part-full last page" do
      assert Format.pages(10, 10) == 1
      assert Format.pages(11, 10) == 2
      assert Format.pages(19, 10) == 2
      assert Format.pages(20, 10) == 2
      assert Format.pages(21, 10) == 3
      assert Format.pages(15, 15) == 1
      assert Format.pages(16, 15) == 2
      assert Format.pages(450, 15) == 30
    end

    test "an empty table is still one page" do
      assert Format.pages(0, 10) == 1
      assert Format.pages(0, 15) == 1
    end
  end
end
