defmodule Tower.Csv do
  @moduledoc "Turning a stream of rows into the lines of a CSV download."

  use Boundary, top_level?: true, deps: [], exports: []

  @doc """
  The headings and then every row, one line at a time.

  A value a spreadsheet would run as a formula is prefixed, so a downloaded file cannot
  execute what a customer typed.
  """
  @spec lines(Enumerable.t(), [{atom(), String.t()}], (atom(), term() -> String.t())) ::
          Enumerable.t()
  def lines(rows, columns, render) do
    headings = Enum.map(columns, &elem(&1, 1))
    keys = Enum.map(columns, &elem(&1, 0))

    rows
    |> Stream.map(fn row -> Enum.map(keys, &defused(render.(&1, Map.get(row, &1)))) end)
    |> then(&Stream.concat([headings], &1))
    |> CSV.encode(delimiter: "\r\n")
  end

  defp defused(<<lead, _rest::binary>> = value) when lead in ~c"=+-@", do: "'" <> value
  defp defused(value), do: value
end
