defmodule AshBoundary.Test.Blog.PostStatus do
  @moduledoc false
  use Ash.Type.Enum, values: [:draft, :published]
end

defmodule AshBoundary.Test.Blog.DraftStatus do
  @moduledoc false
  use Ash.Type.Enum, values: [:started, :abandoned]
end

defmodule AshBoundary.Test.Blog.Markdown do
  @moduledoc false

  @spec to_html(String.t()) :: String.t()
  def to_html(text), do: "<p>" <> text <> "</p>"
end

defmodule AshBoundary.Test.Blog.Post do
  @moduledoc false
  use Ash.Resource, domain: AshBoundary.Test.Blog

  attributes do
    uuid_primary_key(:id)
    attribute(:status, AshBoundary.Test.Blog.PostStatus)
  end

  actions do
    defaults([:read])
  end
end

defmodule AshBoundary.Test.Blog.Comment do
  @moduledoc false
  use Ash.Resource, domain: AshBoundary.Test.Blog

  code_interface do
    define(:read_comments, action: :read)
  end

  attributes do
    uuid_primary_key(:id)
  end

  actions do
    defaults([:read])
  end
end

defmodule AshBoundary.Test.Blog.Draft do
  @moduledoc false
  use Ash.Resource, domain: AshBoundary.Test.Blog

  attributes do
    uuid_primary_key(:id)
    attribute(:status, AshBoundary.Test.Blog.DraftStatus)
  end

  actions do
    defaults([:read])
  end
end

defmodule AshBoundary.Test.Blog.Tag do
  @moduledoc false
  use Ash.Resource, domain: AshBoundary.Test.Blog

  code_interface do
    define(:list_tags, action: :read)
  end

  attributes do
    uuid_primary_key(:id)
  end

  actions do
    defaults([:read])
  end
end

defmodule AshBoundary.Test.Blog do
  @moduledoc """
  Fixture domain: `Post` has a domain-level `define` and is therefore exported.

  `Comment` declares a code interface on the resource module itself and none on the
  domain, so it stays internal — the distinction design rule 1 turns on.

  `Draft` has no code interface at all, neither on the domain nor the resource — an
  even more basic case of "no domain-level define" than `Comment`, and stays internal
  the same way.

  `Tag` has both: a domain-level `define` (making it exported) and its own
  resource-level `code_interface` (making it independently callable as
  `Blog.Tag.list_tags/0`) — proving the two are not mutually exclusive.

  `PostStatus` is an `Ash.Type.Enum` naming `Post`'s attribute type, and is exported
  because `Post` is. `DraftStatus` is the same kind of module on the internal `Draft`,
  and stays internal with it.

  `Markdown` is a plain module no resource names, listed in `exports` so outside code
  may call it.
  """

  use Ash.Domain, extensions: [AshBoundary], validate_config_inclusion?: false

  boundary do
    exports([AshBoundary.Test.Blog.Markdown])
  end

  resources do
    resource AshBoundary.Test.Blog.Post do
      define(:get_post, action: :read)
    end

    resource(AshBoundary.Test.Blog.Comment)
    resource(AshBoundary.Test.Blog.Draft)

    resource AshBoundary.Test.Blog.Tag do
      define(:get_tag, action: :read)
    end
  end
end
