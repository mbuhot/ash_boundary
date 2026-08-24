defmodule TowerOps.Chrome do
  @moduledoc "The state every console page hands its layout."

  alias Tower.Core
  alias TowerOps.Access

  @doc "Who is signed in and which sections their role may open."
  @spec state(Core.Actor.t(), String.t()) :: map()
  def state(actor, page_title) do
    %{
      page_title: page_title,
      sections: Access.sections_for(actor.role),
      staff: actor.name || "Not named",
      role_name: Access.name(actor.role)
    }
  end
end
