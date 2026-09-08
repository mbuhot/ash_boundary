defmodule Tower.Catalog.Showing do
  @moduledoc "Which part of the catalog a listing read covers."

  use Ash.Type.Enum, values: [:listed, :delisted, :all]
end
