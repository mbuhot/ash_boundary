defmodule TowerOps.Page do
  @moduledoc "What every console page is."

  @doc """
  Makes the module a Hologram page that runs as a signed-in staff member.

  Pass `section:` to also require that the staff member's role may see that section.
  Omit it for a page any signed-in staff member may open.
  """
  defmacro __using__(opts) do
    quote do
      use Hologram.Page

      middleware TowerOps.Staff, unquote(opts)

      alias Hologram.UI.Link
      alias TowerOps.Access
      alias TowerOps.Chrome
      alias Tower.Money
      alias TowerOps.Layout
    end
  end
end
