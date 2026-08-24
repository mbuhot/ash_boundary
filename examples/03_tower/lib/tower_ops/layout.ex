defmodule TowerOps.Layout do
  @moduledoc "The console shell, showing only the sections this role may open."

  use Hologram.Component

  alias Hologram.UI.Link
  alias TowerOps.Pages

  prop :page_title, :string, default: "Tower operations"
  prop :sections, :list, default: []
  prop :staff, :string, default: nil
  prop :role_name, :string, default: nil
  prop :notice, :string, default: nil
  prop :problem, :string, default: nil

  @doc "Wraps a console page in the staff chrome."
  @impl Hologram.Component
  def template do
    ~HOLO"""
    <html lang="en">
      <head>
        <meta charset="utf-8" />
        <meta name="viewport" content="width=device-width, initial-scale=1" />
        <title>{@page_title}</title>
        <link rel="stylesheet" href="/ops.css" />
        <Hologram.UI.Runtime />
      </head>
      <body class="ops">
        <header>
          <div class="bar">
          <Link to={Pages.DashboardPage}>Operations</Link>
          <nav>
            {%for section <- @sections}
              <Link to={page_for(section)}>{TowerOps.Access.section(section)}</Link>
            {/for}
          </nav>
          {%if @staff}
            <p class="whoami">
              <span class="who">{@staff}</span>
              <span class="role">{@role_name}</span>
              <a href="/ops/sign-out">Sign out</a>
            </p>
          {/if}
          </div>
        </header>
        <main>
          {%if @problem}<p class="banner problem" role="alert">{@problem}</p>{/if}
          {%if @notice}<p class="banner notice" role="status">{@notice}</p>{/if}
          <slot />
        </main>
      </body>
    </html>
    """
  end

  @doc "The page a console section is served by."
  @spec page_for(atom()) :: module()
  def page_for(:catalog), do: Pages.CatalogPage
  def page_for(:promotions), do: Pages.PromotionsPage
  def page_for(:shipments), do: Pages.ShipmentsPage
  def page_for(:refunds), do: Pages.RefundsPage
  def page_for(:reports), do: Pages.ReportsPage
end
