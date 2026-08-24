defmodule Tower.Api.Actions.RemoveBasketItem do
  @moduledoc "Implements `Tower.Api.BasketItem.remove/2`."

  use Ash.Resource.Actions.Implementation

  alias Tower.Api.Actions.PutBasketItem
  alias Tower.Baskets

  @doc "Reads the line back before deleting it, so the caller sees what went."
  @impl true
  def run(input, _opts, context) do
    %{customer_id: customer_id, product_id: product_id} = input.arguments

    case PutBasketItem.line(customer_id, product_id, context) do
      nil ->
        {:error,
         Ash.Error.Changes.InvalidArgument.exception(
           field: :product_id,
           message: "is not in your basket"
         )}

      removed ->
        with {:ok, lines} <-
               Baskets.basket_lines_for_product(customer_id, product_id, %{}, scope: context),
             :ok <- removed_each(lines, context) do
          {:ok, removed}
        end
    end
  end

  defp removed_each(lines, context) do
    Enum.reduce_while(lines, :ok, fn line, :ok ->
      case Baskets.remove_item(line, %{}, scope: context) do
        :ok -> {:cont, :ok}
        {:ok, _removed} -> {:cont, :ok}
        {:error, problem} -> {:halt, {:error, problem}}
      end
    end)
  end
end
