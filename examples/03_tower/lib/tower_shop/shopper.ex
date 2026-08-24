defmodule TowerShop.Shopper do
  @moduledoc """
  Puts the visitor's actor within reach of every shop page.

  A visitor who has not yet bought anything has no customer anchor, so the actor carries
  a nil `customer_id`. `register/1` creates the anchor the first time one is needed,
  which is what lets someone browse and fill a basket without an account.

  A session naming an anchor that no longer exists is treated as a new visitor rather
  than carried forward, so a customer whose record has gone is served rather than
  refused.
  """

  use Hologram.Middleware

  alias Tower.Api
  alias Tower.Core

  @doc "Stashes an actor built from the session, and any promo code applied."
  @impl Hologram.Middleware
  def call(server, _opts) do
    server
    |> anchor()
    |> put_stash(:code, get_session(server, :promo_code))
  end

  @doc """
  Returns the server with an anchored actor, creating the anchor if there is none.

  The new id is written to the session, so the next request arrives already anchored.
  """
  @spec register(Hologram.Server.t()) :: {Hologram.Server.t(), Core.Actor.t()}
  def register(server) do
    case get_stash(server, :actor) do
      %{customer_id: nil} = anonymous ->
        case Api.register_customer(%{}, actor: anonymous) do
          {:ok, customer_id} ->
            anchored = actor(customer_id)

            {server
             |> put_session(:customer_id, anchored.customer_id)
             |> put_stash(:actor, anchored), anchored}

          {:error, _problem} ->
            {server, anonymous}
        end

      anchored ->
        {server, anchored}
    end
  end

  @doc "The actor a visitor with no session at all runs as."
  @spec visitor() :: Core.Actor.t()
  def visitor, do: actor(nil)

  @doc "The actor a plain HTTP request runs as, taken from the session."
  @spec actor_for(Plug.Conn.t()) :: Core.Actor.t()
  def actor_for(conn), do: actor(Plug.Conn.get_session(conn, :customer_id))

  defp anchor(server) do
    case get_session(server, :customer_id) do
      nil -> put_stash(server, :actor, actor(nil))
      id -> admit(server, id)
    end
  end

  defp admit(server, id) do
    if known?(id) do
      put_stash(server, :actor, actor(id))
    else
      server |> delete_session(:customer_id) |> put_stash(:actor, actor(nil))
    end
  end

  defp known?(id) do
    case Api.get_customer(id, %{}, actor: actor(id)) do
      {:ok, nil} -> false
      {:ok, _customer} -> true
      _error -> false
    end
  end

  defp actor(customer_id), do: Core.Actor.new!(role: :customer, customer_id: customer_id)
end
