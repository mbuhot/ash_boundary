defmodule TowerOps.Access do
  @moduledoc """
  Which console sections each staff role may see.

  This decides what is rendered and linked, not what is permitted. The domains hold
  the policies, so a role that reaches a page it is not listed for is still refused by
  the action behind it.
  """

  @sections [
    catalog: [:admin, :catalog_manager],
    promotions: [:admin, :pricing_manager],
    shipments: [:admin, :shipping_coordinator],
    refunds: [:admin, :returns_handler],
    reports: [:admin, :analyst]
  ]

  @names %{
    admin: "Administrator",
    customer: "Customer",
    analyst: "Analyst",
    catalog_manager: "Catalog manager",
    pricing_manager: "Pricing manager",
    returns_handler: "Returns handler",
    shipping_coordinator: "Shipping coordinator"
  }

  @doc "What a role is called on screen."
  @spec name(atom()) :: String.t()
  def name(role), do: Map.get(@names, role, to_string(role))

  @doc "What a catalog category is called on screen."
  @spec category(String.t() | nil) :: String.t()
  def category(nil), do: "-"
  def category(name), do: String.capitalize(name)

  @doc "What a console section is called on screen."
  @spec section(atom()) :: String.t()
  def section(name), do: name |> to_string() |> String.capitalize()

  @doc "Every staff role the console signs people in as."
  @spec roles() :: [atom()]
  def roles, do: @sections |> Keyword.values() |> List.flatten() |> Enum.uniq() |> Enum.sort()

  @doc "Every console section, in navigation order."
  @spec sections() :: [atom()]
  def sections, do: Keyword.keys(@sections)

  @doc "Whether a role may see a section."
  @spec allows?(atom(), atom()) :: boolean()
  def allows?(role, section), do: role in Keyword.get(@sections, section, [])

  @doc "The sections a role may see."
  @spec sections_for(atom()) :: [atom()]
  def sections_for(role), do: Enum.filter(sections(), &allows?(role, &1))
end
