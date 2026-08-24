defmodule TowerShop.ErrorHTML do
  @moduledoc "What a shopper sees when a request cannot be served."

  alias Hologram.Router.Helpers

  @doc "Renders the storefront's own page for a status, rather than a bare string."
  @spec render(String.t(), map()) :: {:safe, binary()}
  def render(template, _assigns) do
    {:safe,
     """
     <!doctype html>
     <html lang="en">
       <head>
         <meta charset="utf-8" />
         <meta name="viewport" content="width=device-width, initial-scale=1" />
         <title>#{heading(template)} · Tower</title>
         <link rel="stylesheet" href="/shop.css" />
       </head>
       <body class="shop">
         <header>
           <div class="bar">
             <a class="wordmark" href="/">Tower</a>
             <nav>
               <a href="/">Shop</a>
               <a href="/basket">Basket</a>
               <a href="/orders">Orders</a>
               <a href="/account">Account</a>
             </nav>
           </div>
         </header>
         <p class="reassurance">#{Enum.map_join(TowerShop.Chrome.reassurance(), "", &"<span>#{&1}</span>")}</p>
         #{promotion(template)}
         <main>
           <h1>#{heading(template)}</h1>
           <div class="empty">
             <p>#{body(template)}</p>
             <p><a class="button primary" href="/">See all products</a></p>
           </div>
           #{departments(template)}
         </main>
         #{footer()}
       </body>
     </html>
     """}
  end

  defp promotion("404" <> _rest) do
    case TowerShop.Chrome.promotion(TowerShop.Shopper.visitor()) do
      %{promotion_line: nil} ->
        ""

      %{promotion_line: line, promotion_category: nil} ->
        banner("/", line)

      %{promotion_line: line, promotion_category: category} ->
        banner("/category/#{category}", line)
    end
  rescue
    _unreachable -> ""
  end

  defp promotion(_template), do: ""

  defp banner(href, line), do: ~s(<p class="promo"><a href="#{href}">#{line}</a></p>)

  defp departments("404" <> _rest) do
    chips =
      Enum.map_join(TowerShop.Catalog.named(), fn {slug, label} ->
        ~s(<a class="chip" href="/category/#{slug}">#{label}</a>)
      end)

    ~s(<h2>Or start from a department</h2><div class="chips">#{chips}</div>)
  end

  defp departments(_template), do: ""

  defp footer do
    columns =
      Enum.map_join(TowerShop.Chrome.footer(), fn {heading, lines} ->
        items =
          Enum.map_join(lines, fn
            {text, nil} -> "<li>#{text}</li>"
            {text, {:mailto, address}} -> ~s(<li><a href="#{address}">#{text}</a></li>)
            {text, page} -> ~s(<li><a href="#{Helpers.page_path(page)}">#{text}</a></li>)
          end)

        ~s(<div><h2>#{heading}</h2><ul class="links">#{items}</ul></div>)
      end)

    """
    <footer>
      <div class="columns">#{columns}</div>
      <p class="colophon">#{TowerShop.Chrome.colophon()}</p>
    </footer>
    """
  end

  defp heading("404" <> _rest), do: "We could not find that page"
  defp heading(_template), do: "Something went wrong at our end"

  defp body("404" <> _rest) do
    "The page you asked for is not here. It may have moved, or the link may be out of date."
  end

  defp body(_template) do
    "We have been told about it. Try again in a moment, or get in touch and we will sort it out."
  end
end
