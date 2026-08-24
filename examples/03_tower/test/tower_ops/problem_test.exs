defmodule TowerOps.ProblemTest do
  use ExUnit.Case, async: true

  alias TowerOps.Problem

  defp invalid(field, message, vars \\ []) do
    %Ash.Error.Invalid{
      errors: [
        Ash.Error.Changes.InvalidAttribute.exception(field: field, message: message, vars: vars)
      ]
    }
  end

  describe "naming the field a refusal is about" do
    test "names the thing, not the column it is keyed by" do
      assert Problem.sentence(invalid(:product_id, "is not in the basket")) ==
               "Product is not in the basket."

      assert Problem.sentence(invalid(:customer_id, "is needed")) == "Customer is needed."
    end

    test "keeps the acronyms an operator reads" do
      assert Problem.sentence(invalid(:sku, "has already been taken")) ==
               "SKU has already been taken."

      assert Problem.sentence(invalid(:id, "is invalid")) == "ID is invalid."
      assert Problem.sentence(invalid(:url, "is invalid")) == "URL is invalid."
    end

    test "writes a money field in money" do
      assert Problem.sentence(
               invalid(:price_cents, "must be less than or equal to %{max}", max: 100_000_000)
             ) == "Price must be less than or equal to $1000000.00."

      assert Problem.sentence(invalid(:gst_cents, "is needed")) == "GST is needed."
    end
  end
end
