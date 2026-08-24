defmodule Tower.Merchandising.Illustrations do
  @moduledoc "The drawings a product can be shown with, and where they are served from."

  @illustrations [
    {"accessories", "Stand or riser"},
    {"audio", "Microphone"},
    {"cables", "Cable"},
    {"displays", "Monitor"},
    {"dock", "Dock"},
    {"foldmonitor", "Portable monitor"},
    {"lightbar", "Monitor light"},
    {"lighting", "Desk lamp"},
    {"mouse", "Mouse or trackball"},
    {"peripherals", "Keyboard"},
    {"shortcable", "Short cable"},
    {"speakers", "Speakers"}
  ]

  @doc "Every illustration a product can be given, as a name and what it draws."
  @spec all() :: [{String.t(), String.t()}]
  def all, do: @illustrations

  @doc "The picture shown when a product has been given none."
  @spec placeholder() :: String.t()
  def placeholder, do: "/img/placeholder.svg"

  @doc "Where an illustration is served from."
  @spec path(String.t()) :: String.t()
  def path(illustration), do: "/img/#{illustration}.svg"
end
