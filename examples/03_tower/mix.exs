defmodule Tower.MixProject do
  use Mix.Project

  def project do
    [
      app: :tower,
      version: "0.1.0",
      elixir: "~> 1.20",
      start_permanent: Mix.env() == :prod,
      elixirc_paths: elixirc_paths(Mix.env()),
      compilers: [:boundary] ++ Mix.compilers() ++ [:hologram],
      deps: deps(),
      aliases: aliases(),
      boundary: [default: [check: [aliases: true]]]
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  def application do
    [
      extra_applications: [:logger],
      mod: {Tower.Application, []}
    ]
  end

  defp deps do
    [
      {:ash, "~> 3.31"},
      {:ash_postgres, "~> 2.0"},
      {:ash_json_api, "~> 1.0"},
      {:open_api_spex, "~> 3.0"},
      {:phoenix, "~> 1.7"},
      {:phoenix_html, "~> 4.0"},
      {:bandit, "~> 1.0"},
      {:csv, "~> 3.2"},
      {:hologram, "~> 0.11"},
      {:picosat_elixir, "~> 0.2"},
      {:ash_boundary, path: "../.."}
    ]
  end

  defp aliases do
    [
      test: ["ash.setup --quiet", "test"],
      seed: ["ash.setup --quiet", "run priv/repo/seeds.exs"]
    ]
  end
end
