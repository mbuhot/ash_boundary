defmodule Tower.DataCase do
  @moduledoc """
  Case template for tests that touch the database.

  Each test sees an empty database and nothing another test wrote, so cases using this
  template are safe to run `async: true`.
  """

  use ExUnit.CaseTemplate

  alias Tower.Core

  using do
    quote do
      import Tower.DataCase
    end
  end

  setup tags do
    pid = Ecto.Adapters.SQL.Sandbox.start_owner!(Tower.Repo, shared: not tags[:async])
    on_exit(fn -> Ecto.Adapters.SQL.Sandbox.stop_owner(pid) end)
    :ok
  end

  @doc """
  An actor holding `role`, optionally acting as a particular customer.
  """
  @spec actor(atom(), Ecto.UUID.t() | nil) :: Core.Actor.t()
  def actor(role, customer_id \\ nil) do
    Core.Actor.new!(role: role, customer_id: customer_id)
  end
end
