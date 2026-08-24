defmodule Tower.Reviews.Validations.HasOrdered do
  @moduledoc "Rejects a review of a product the customer has never ordered."

  use Ash.Resource.Validation

  alias Tower.Core

  @doc "Passes when one of the actor's own order lines names the product."
  @impl true
  def validate(changeset, _opts, context) do
    product_id = Ash.Changeset.get_attribute(changeset, :product_id)

    if Enum.any?(
         Core.list_order_lines!(%{}, Ash.Context.to_opts(context)),
         &(&1.product_id == product_id)
       ) do
      :ok
    else
      {:error,
       Ash.Error.Changes.InvalidAttribute.exception(
         field: :product_id,
         message: "you can only review something you have bought"
       )}
    end
  end
end
