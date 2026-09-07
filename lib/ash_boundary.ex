defmodule AshBoundary do
  @moduledoc """
  Spark DSL extension declaring a [`boundary`](https://hex.pm/packages/boundary) for an `Ash.Domain`.
  """

  @deps_type {:or, [:module, {:tuple, [:module, {:one_of, [:compile, :runtime]}]}]}

  @boundary %Spark.Dsl.Section{
    name: :boundary,
    describe: "Configures the `boundary` declared for this domain.",
    examples: [
      """
      boundary do
        deps [MyApp.Accounts, {MyApp.Codegen, :compile}]
        exports [MyApp.Blog.PostStatus]
      end
      """
    ],
    schema: [
      deps: [
        type: {:list, @deps_type},
        default: [],
        doc:
          "The other boundaries this domain can reference, as a bare module or " <>
            "`{module, :compile}` to permit compile-time references only."
      ],
      exports: [
        type: {:list, :module},
        default: [],
        doc: "Public modules under this domain's namespace that are not resources."
      ],
      dirty_xrefs: [
        type: {:list, :module},
        default: [],
        doc: "Passed through to `boundary`'s `dirty_xrefs` option, unchanged."
      ],
      check: [
        type: {:or, [nil, :keyword_list]},
        default: nil,
        doc: "Passed through to `boundary`'s `check` option, unchanged."
      ],
      type: [
        type: {:or, [nil, {:one_of, [:strict, :relaxed]}]},
        default: nil,
        doc: "Passed through to `boundary`'s `type` option, unchanged."
      ]
    ]
  }

  use Spark.Dsl.Extension,
    sections: [@boundary],
    transformers: [
      AshBoundary.Transformers.ValidateDomain,
      AshBoundary.Transformers.DeclareBoundary
    ]
end
