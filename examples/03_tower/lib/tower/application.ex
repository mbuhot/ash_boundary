defmodule Tower.Application do
  @moduledoc "Starts the repo and an endpoint per front end."

  use Application

  @doc "Starts the supervision tree: the shared repo, then each front end's endpoint."
  @impl true
  def start(_type, _args) do
    Supervisor.start_link([Tower.Repo, TowerShop.Endpoint, TowerOps.Endpoint],
      strategy: :one_for_one,
      name: Tower.Supervisor
    )
  end
end
