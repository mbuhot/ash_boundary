defmodule Tower.Repo do
  @moduledoc "The database every domain shares."

  use Boundary, top_level?: true, deps: [], exports: []

  use AshPostgres.Repo, otp_app: :tower

  @doc "The Postgres extensions the generated migrations install."
  @impl true
  def installed_extensions, do: ["ash-functions"]

  @doc "The oldest Postgres this schema is known to work on."
  @impl true
  def min_pg_version, do: %Version{major: 14, minor: 0, patch: 0}
end
