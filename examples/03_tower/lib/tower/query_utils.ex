defmodule Tower.QueryUtils do
  @moduledoc """
  Helpers for turning a domain's read actions into queries you can join together.

  Its own boundary, alongside `Tower.Repo`: any layer that composes queries may depend
  on it, and it depends on nothing.
  """

  use Boundary, top_level?: true, deps: [], exports: []

  import Ecto.Query, only: [with_cte: 3]

  @doc """
  The scope a `modify_query` hook runs under, taken from the query it is given.
  """
  @spec scope(Ash.Query.t()) :: map()
  def scope(ash_query) do
    private = ash_query.context[:private] || %{}

    %{actor: private[:actor], authorize?: private[:authorize?]}
  end

  @doc """
  A read action's query, as an `Ecto.Query`.

  Takes one of the `query_to_*` functions a domain generates beside its `define`s, and
  the options from `Ash.Scope.to_opts/1`. The result is already narrowed to what that
  actor may see.
  """
  @spec ecto(Ash.Query.t(), keyword()) :: Ecto.Query.t()
  def ecto(ash_query, opts \\ []), do: Ash.data_layer_query!(ash_query, opts).query

  @doc """
  The composed query in place of the resource's placeholder table.

  The name comes from the resource's own `postgres do table ... end`, so a `modify_query`
  hook never repeats it.
  """
  @spec substitute(Ash.Query.t(), Ecto.Query.t(), Ecto.Query.t()) :: {:ok, Ecto.Query.t()}
  def substitute(ash_query, data_layer_query, composed) do
    {:ok, replacing(ash_query, data_layer_query, composed)}
  end

  @doc "The same substitution, for a hook that goes on to build on the result."
  @spec replacing(Ash.Query.t(), Ecto.Query.t(), Ecto.Query.t()) :: Ecto.Query.t()
  def replacing(ash_query, data_layer_query, composed) do
    table = AshPostgres.DataLayer.Info.table(ash_query.resource)

    with_cte(data_layer_query, ^table, as: ^composed)
  end

  @doc """
  Seconds between two timestamps.
  """
  defmacro epoch_seconds_between(later, earlier) do
    quote do
      fragment("extract(epoch from (? - ?))", unquote(later), unquote(earlier))
    end
  end

  @doc """
  The date so many working days after a timestamp.
  """
  defmacro working_days_after(at, days) do
    quote do
      fragment(
        """
        (select g.day::date
         from generate_series(?::date + 1, ?::date + 30, interval '1 day') as g(day)
         where extract(isodow from g.day) < 6
         offset ? - 1 limit 1)
        """,
        unquote(at),
        unquote(at),
        ^unquote(days)
      )
    end
  end

  @doc """
  Working days between two timestamps, counting the later one and not the earlier.
  """
  defmacro working_days_between(later, earlier) do
    quote do
      fragment(
        """
        (select count(*)
         from generate_series(?::date + 1, ?::date, interval '1 day') as g(day)
         where extract(isodow from g.day) < 6)
        """,
        unquote(earlier),
        unquote(later)
      )
    end
  end

  @doc """
  Whether a `left_join` found a row, given one of its non-nullable columns.
  """
  defmacro matched?(join_column) do
    quote do
      not is_nil(unquote(join_column))
    end
  end
end
