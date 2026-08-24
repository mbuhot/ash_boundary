defmodule TowerOps.Components.Icon do
  @moduledoc "The mark that stands for a console section."

  use Hologram.Component

  prop :name, :atom

  @doc "Draws the section's icon, inheriting the colour around it."
  @impl Hologram.Component
  def template do
    ~HOLO"""
    <svg
      class="icon"
      viewBox="0 0 24 24"
      width="22"
      height="22"
      fill="none"
      stroke="currentColor"
      stroke-width="1.6"
      stroke-linecap="round"
      stroke-linejoin="round"
      aria-hidden="true"
    >
      {%if @name == :catalog}
        <path d="M3 7.5 12 3l9 4.5v9L12 21l-9-4.5z" />
        <path d="M3 7.5 12 12l9-4.5" />
        <path d="M12 12v9" />
      {/if}
      {%if @name == :promotions}
        <path d="M3.5 12.5 12 4h8v8l-8.5 8.5z" />
        <circle cx="16" cy="8" r="1.4" />
        <path d="m9 15 5-5" />
      {/if}
      {%if @name == :shipments}
        <path d="M3 7h11v8H3z" />
        <path d="M14 10h4l3 3v2h-7z" />
        <circle cx="7" cy="17" r="1.8" />
        <circle cx="17" cy="17" r="1.8" />
      {/if}
      {%if @name == :refunds}
        <path d="M4 9h11a5 5 0 0 1 0 10H9" />
        <path d="m8 5-4 4 4 4" />
      {/if}
      {%if @name == :reports}
        <path d="M4 20V4" />
        <path d="M4 20h16" />
        <path d="M8 20v-6" />
        <path d="M13 20V9" />
        <path d="M18 20v-9" />
      {/if}
    </svg>
    """
  end
end
