defmodule Tower.Shipping.Address do
  @moduledoc "Whether an address holds enough for a carrier to take the parcel."

  @doc "True when the address names a street and at least a suburb or a postcode."
  @spec postable?(String.t() | nil) :: boolean()
  def postable?(address) when is_binary(address) do
    parts =
      address
      |> String.split(",")
      |> Enum.map(&String.trim/1)
      |> Enum.reject(&(&1 == ""))

    length(parts) >= 2
  end

  def postable?(_none), do: false
end
