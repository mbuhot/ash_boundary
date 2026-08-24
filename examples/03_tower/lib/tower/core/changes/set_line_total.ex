defmodule Tower.Core.Changes.SetLineTotal do
  @moduledoc "Fixes an order line's total at the price and quantity it was bought for."

  use Ash.Resource.Change

  @doc "Forces `line_total_cents` from the quantity and unit price on the changeset."
  @impl true
  def change(changeset, _opts, _context) do
    quantity = Ash.Changeset.get_attribute(changeset, :quantity)
    unit_price_cents = Ash.Changeset.get_attribute(changeset, :unit_price_cents)

    Ash.Changeset.force_change_attribute(
      changeset,
      :line_total_cents,
      quantity * unit_price_cents
    )
  end
end
