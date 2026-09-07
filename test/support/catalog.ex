defmodule AshBoundary.Test.Shared.Weight do
  @moduledoc false
  use Ash.Type.Enum, values: [:light, :heavy]
end

defmodule AshBoundary.Test.Catalog.Currency do
  @moduledoc false
  use Ash.Type.Enum, values: [:aud, :usd]
end

defmodule AshBoundary.Test.Catalog.Size do
  @moduledoc false
  use Ash.Type.Enum, values: [:small, :large]
end

defmodule AshBoundary.Test.Catalog.Rating do
  @moduledoc false
  use Ash.Type.Enum, values: [:good, :bad]
end

defmodule AshBoundary.Test.Catalog.Channel do
  @moduledoc false
  use Ash.Type.Enum, values: [:retail, :wholesale]
end

defmodule AshBoundary.Test.Catalog.Grade do
  @moduledoc false
  use Ash.Type.Enum, values: [:a, :b]
end

defmodule AshBoundary.Test.Catalog.Product do
  @moduledoc false
  use Ash.Resource, domain: AshBoundary.Test.Catalog

  attributes do
    uuid_primary_key(:id)
    attribute(:currency, AshBoundary.Test.Catalog.Currency)
    attribute(:sizes, {:array, AshBoundary.Test.Catalog.Size})
    attribute(:weight, AshBoundary.Test.Shared.Weight)
  end

  calculations do
    calculate(:rating, AshBoundary.Test.Catalog.Rating, expr(:good))
  end

  actions do
    defaults([:read])

    read :by_channel do
      argument(:channel, AshBoundary.Test.Catalog.Channel)
    end
  end
end

defmodule AshBoundary.Test.Catalog.Batch do
  @moduledoc false
  use Ash.Resource, domain: AshBoundary.Test.Catalog

  attributes do
    uuid_primary_key(:id)
    attribute(:grade, AshBoundary.Test.Catalog.Grade)
  end

  actions do
    defaults([:read])
  end
end

defmodule AshBoundary.Test.Catalog do
  @moduledoc "Fixture domain whose exported resource names types in its attributes, calculations and action arguments."

  use Ash.Domain, extensions: [AshBoundary], validate_config_inclusion?: false

  resources do
    resource AshBoundary.Test.Catalog.Product do
      define(:list_products, action: :read)
    end

    resource(AshBoundary.Test.Catalog.Batch)
  end
end
