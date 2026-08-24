defmodule Tower.Api.Router do
  @moduledoc """
  The JSON:API endpoint for `Tower.Api`.

  Mount this in whatever web server the application runs. The actor is read from
  `conn.private[:ash][:actor]`, so whatever authenticates a request is responsible for
  putting it there before this plug runs.
  """

  use AshJsonApi.Router,
    domains: [Tower.Api],
    open_api: "/open_api"
end
