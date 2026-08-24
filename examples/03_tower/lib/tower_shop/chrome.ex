defmodule TowerShop.Chrome do
  @moduledoc """
  The parts of the storefront that surround every page.

  The footer's contents live here rather than in the layout, because the error pages are
  rendered by a plug rather than by Hologram and would otherwise carry their own copy.
  """

  alias Tower.Api
  alias Tower.Text
  alias TowerShop.Pages
  alias TowerShop.Basket
  alias TowerShop.Catalog
  alias TowerShop.Format

  @reassurance [
    "Free delivery on $100 or more",
    "30 days to change your mind",
    "Two year warranty",
    "1800 555 0134"
  ]

  @footer [
    {"Delivery",
     [
       {"Free delivery on $100 or more", Pages.DeliveryPage},
       {"Standard 3 to 5 working days, otherwise $9.00", nil},
       {"Express next working day, $18.00", nil}
     ]},
    {"Returns",
     [
       {"30 days to change your mind", Pages.ReturnsPage},
       {"Return postage is on us", nil},
       {"Two year warranty on everything we sell", nil}
     ]},
    {"Talk to us",
     [
       {"help@tower.example", {:mailto, "mailto:help@tower.example"}},
       {"1800 555 0134", nil},
       {"Monday to Friday, 9am to 5pm", nil}
     ]},
    {"Tower",
     [
       {"12 Warehouse Lane, Melbourne VIC 3000", nil},
       {"Privacy", Pages.PrivacyPage},
       {"Terms of sale", Pages.TermsPage}
     ]}
  ]

  @colophon "Tower Supply Co. ABN 00 000 000 000. Prices in Australian dollars and include GST."

  @doc "The promises shown under the header, the first of which is the one that fits a phone."
  @spec reassurance() :: [String.t()]
  def reassurance, do: @reassurance

  @doc "The footer, as headings and their lines, each optionally linked."
  @spec footer() :: [{String.t(), [{String.t(), String.t() | nil}]}]
  def footer, do: @footer

  @doc "The line under the footer."
  @spec colophon() :: String.t()
  def colophon, do: @colophon

  @doc "The page title and the basket count shown in the header."
  @spec state(Hologram.Server.t(), String.t()) :: map()
  def state(server, page_title) do
    actor = Hologram.Server.get_stash(server, :actor)

    %{
      page_title: page_title,
      basket_count: count(actor, Hologram.Server.get_stash(server, :code))
    }
    |> Map.merge(promotion(actor))
  end

  @doc "The promotion the storefront advertises, as a line and the category it narrows to."
  @spec promotion(Tower.Core.Actor.t()) :: map()
  def promotion(actor) do
    case Api.list_promotions!(%{}, actor: actor) do
      [] ->
        %{promotion_line: nil, promotion_category: nil}

      [promotion | _rest] ->
        %{promotion_line: line(promotion), promotion_category: promotion.category}
    end
  end

  defp line(%{category: nil} = promotion) do
    "#{promotion.percent_off}% off everything until #{Format.date(promotion.ends_at)}"
  end

  defp line(promotion) do
    "#{promotion.percent_off}% off #{Catalog.name(promotion.category)} until " <>
      Format.date(promotion.ends_at)
  end

  defp count(%{customer_id: nil}, _code), do: 0

  defp count(actor, code) do
    case Api.basket_summary!(actor.customer_id, %{code: Text.typed(code)}, actor: actor) do
      [] -> 0
      [summary] -> summary.item_count
    end
  end

  @doc false
  @spec basket(Hologram.Server.t()) :: map()
  def basket(server) do
    Basket.summary(
      Hologram.Server.get_stash(server, :actor),
      Hologram.Server.get_stash(server, :code)
    )
  end
end
