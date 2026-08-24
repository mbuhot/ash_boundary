defmodule Tower.Text do
  @moduledoc "Rejecting markup in the text a person types, and dropping what a paste brings with it."

  use Boundary, top_level?: true, deps: [], exports: [Plain]

  @doc "The text without the control characters no field of ours means to hold."
  @spec typed(term()) :: term()
  def typed(text) when is_binary(text) do
    String.replace(text, ~r/[\x00-\x08\x0b\x0c\x0e-\x1f\x7f]/, "")
  end

  def typed(other), do: other
end
