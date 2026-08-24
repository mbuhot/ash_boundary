defmodule TowerShop.ContactForm do
  @moduledoc """
  The contact and address fields the storefront asks a customer for.

  `Tower.Accounts` stores an address as one string. The storefront asks for it in the
  parts a courier needs, and this module is the one place the two shapes meet.
  """

  alias Tower.Api
  alias Tower.Core

  @fields [
    :name,
    :email,
    :phone,
    :address_line1,
    :address_line2,
    :city,
    :state,
    :postcode,
    :billing_address
  ]

  @doc "Every detail field, empty."
  @spec blank() :: map()
  def blank do
    @fields |> Map.new(&{&1, ""}) |> Map.put(:billing_same, true)
  end

  @doc "What this customer has already given, with anything missing left empty."
  @spec for_customer(Core.Actor.t()) :: map()
  def for_customer(actor) do
    case Api.get_customer(actor.customer_id, %{}, actor: actor) do
      {:ok, customer} when not is_nil(customer) -> from_profile(customer)
      _none -> blank()
    end
  end

  @doc "The details belonging to whoever the server is running as."
  @spec for_server(Hologram.Server.t()) :: map()
  def for_server(server) do
    case Hologram.Server.get_stash(server, :actor) do
      %{customer_id: nil} -> blank()
      actor -> for_customer(actor)
    end
  end

  @doc "The submitted form as `Tower.Accounts` wants it."
  @spec to_profile(map()) :: map()
  def to_profile(fields) do
    shipping = address(fields)

    %{
      "name" => fields["name"],
      "email" => fields["email"],
      "phone" => fields["phone"],
      "shipping_address" => shipping,
      "billing_address" => billing(fields, shipping)
    }
  end

  @doc "A stored address split back into the parts the form asks for."
  @spec from_profile(map()) :: map()
  def from_profile(customer) do
    parts = String.split(customer.shipping_address || "", ", ")

    blank()
    |> Map.merge(%{
      name: customer.name || "",
      email: customer.email || "",
      phone: customer.phone || "",
      billing_address: customer.billing_address || ""
    })
    |> Map.merge(unpack(parts))
  end

  defp unpack([line1, city, state, postcode]) do
    %{address_line1: line1, city: city, state: state, postcode: postcode}
  end

  defp unpack([line1, line2, city, state, postcode]) do
    %{address_line1: line1, address_line2: line2, city: city, state: state, postcode: postcode}
  end

  defp unpack([line1 | _rest]), do: %{address_line1: line1}
  defp unpack(_parts), do: %{}

  defp address(fields) do
    [
      fields["address_line1"],
      fields["address_line2"],
      fields["city"],
      fields["state"],
      fields["postcode"]
    ]
    |> Enum.reject(&(is_nil(&1) or &1 == ""))
    |> Enum.join(", ")
  end

  defp billing(%{"billing_same" => true}, shipping), do: shipping
  defp billing(%{"billing_address" => ""}, shipping), do: shipping
  defp billing(%{"billing_address" => billing}, _shipping), do: billing
  defp billing(_fields, shipping), do: shipping
end
