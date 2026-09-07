defmodule AshBoundary.Info do
  @moduledoc false

  alias Ash.Resource.Info, as: ResourceInfo
  alias Spark.Dsl.Extension

  @typedoc "A `deps` entry, in one of the two forms the DSL accepts."
  @type dep :: module() | {module(), :compile | :runtime}

  @typedoc "A domain module, or the DSL state of one still being compiled."
  @type domain :: Spark.Dsl.t() | Ash.Domain.t()

  @doc """
  The `deps` declared in the `boundary` section, exactly as written.

  Returns `[]` for a domain with no `boundary` section.
  """
  @spec deps(domain()) :: [dep()]
  def deps(domain), do: Extension.get_opt(domain, [:boundary], :deps, [])

  @doc """
  The modules named by `deps/1`, with any `{module, type}` pairs unwrapped.
  """
  @spec dep_modules(domain()) :: [module()]
  def dep_modules(domain), do: Enum.map(deps(domain), &dep_module/1)

  @doc """
  The module named by a single `deps` entry.

  ## Examples

      iex> AshBoundary.Info.dep_module(MyApp.Accounts)
      MyApp.Accounts

      iex> AshBoundary.Info.dep_module({MyApp.Accounts, :compile})
      MyApp.Accounts
  """
  @spec dep_module(dep()) :: module()
  def dep_module({module, _type}) when is_atom(module), do: module
  def dep_module(module) when is_atom(module), do: module

  @doc """
  The `exports` declared in the `boundary` section, exactly as written.

  Returns `[]` for a domain with no `boundary` section.
  """
  @spec declared_exports(domain()) :: [module()]
  def declared_exports(domain), do: Extension.get_opt(domain, [:boundary], :exports, [])

  @doc """
  Every resource the domain references, exported and internal.
  """
  @spec resources(domain()) :: [module()]
  def resources(domain), do: Enum.map(resource_references(domain), & &1.resource)

  @doc """
  The `dirty_xrefs` declared in the `boundary` section, exactly as written.

  Returns `[]` for a domain with no `boundary` section.
  """
  @spec dirty_xrefs(domain()) :: [module()]
  def dirty_xrefs(domain), do: Extension.get_opt(domain, [:boundary], :dirty_xrefs, [])

  @doc """
  The `check` declared in the `boundary` section, exactly as written.

  Returns `nil` for a domain with no `check` option, so it is left out of the
  declaration passed to `boundary` rather than replacing `boundary`'s own
  default.
  """
  @spec check(domain()) :: keyword() | nil
  def check(domain), do: Extension.get_opt(domain, [:boundary], :check, nil)

  @doc """
  The `type` declared in the `boundary` section, exactly as written.

  Returns `nil` for a domain with no `type` option, so it is left out of the
  declaration passed to `boundary` rather than replacing `boundary`'s own
  default.
  """
  @spec type(domain()) :: :strict | :relaxed | nil
  def type(domain), do: Extension.get_opt(domain, [:boundary], :type, nil)

  @doc """
  The modules this domain exports: the domain module, each resource with at
  least one domain-level `define`, the types those resources name, and the
  modules named by `declared_exports/1`.

  The domain module leads the list. `boundary` exports a boundary's root module
  implicitly, so `AshBoundary.Declaration` drops it when it installs the
  declaration. See `AshBoundary.Declaration.relative_exports/2`.
  """
  @spec exports(domain()) :: [module()]
  def exports(domain) do
    defined =
      domain
      |> resource_references()
      |> Enum.filter(&(&1.definitions != []))
      |> Enum.map(& &1.resource)

    Enum.uniq(
      [module(domain) | defined] ++ type_exports(domain, defined) ++ declared_exports(domain)
    )
  end

  @doc """
  The domain module, from the module itself or from its DSL state.
  """
  @spec module(domain()) :: module()
  def module(domain) when is_atom(domain), do: domain
  def module(domain), do: Extension.get_persisted(domain, :module)

  defp resource_references(domain), do: Extension.get_entities(domain, [:resources])

  defp type_exports(domain, exported) do
    prefix = Module.split(module(domain))
    resources = MapSet.new(resources(domain))

    exported
    |> Enum.flat_map(&named_types/1)
    |> Enum.map(&type_module/1)
    |> Enum.filter(&nested?(&1, prefix))
    |> Enum.reject(&MapSet.member?(resources, &1))
  end

  defp named_types(resource) do
    attributes = Enum.map(ResourceInfo.attributes(resource), & &1.type)
    calculations = Enum.map(ResourceInfo.calculations(resource), & &1.type)

    action_types =
      Enum.flat_map(ResourceInfo.actions(resource), fn action ->
        [Map.get(action, :returns) | Enum.map(Map.get(action, :arguments, []), & &1.type)]
      end)

    attributes ++ calculations ++ action_types
  end

  defp type_module({:array, type}), do: type_module(type)
  defp type_module(type) when is_atom(type), do: type
  defp type_module(_type), do: nil

  defp nested?(nil, _prefix), do: false

  defp nested?(type, prefix) do
    match?("Elixir." <> _, Atom.to_string(type)) and List.starts_with?(Module.split(type), prefix)
  end
end
