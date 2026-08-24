defmodule TowerShop.StylesheetTest do
  @moduledoc """
  Covers `:visited`, which no browser will answer for: `getComputedStyle` reports a
  visited link as though it were unvisited, so nothing driving a page can see it.
  """

  use ExUnit.Case, async: true

  @stylesheets ["priv/static/shop.css", "priv/static/ops.css"]

  test "no selector styles :visited" do
    for stylesheet <- @stylesheets do
      refute File.read!(stylesheet) =~ ":visited", "#{stylesheet} styles :visited."
    end
  end
end
