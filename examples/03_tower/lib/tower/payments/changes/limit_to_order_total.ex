defmodule Tower.Payments.Changes.LimitToOrderTotal do
  @moduledoc "Rejects a refund worth more than the order it is against."

  use Ash.Resource.Change

  alias Tower.Core
  alias Tower.Money

  @doc "Rejects the changeset when the refund is worth more than the order."
  @impl true
  def change(changeset, _opts, context) do
    Ash.Changeset.before_action(changeset, fn changeset ->
      order_id = Ash.Changeset.get_attribute(changeset, :order_id)
      amount_cents = Ash.Changeset.get_attribute(changeset, :amount_cents)
      total_cents = Core.order_with_total!(order_id, %{}, scope: context).total_cents

      if amount_cents > total_cents do
        Ash.Changeset.add_error(changeset,
          field: :amount_cents,
          message: "cannot be more than the order came to, #{Money.dollars(total_cents)}"
        )
      else
        changeset
      end
    end)
  end
end
