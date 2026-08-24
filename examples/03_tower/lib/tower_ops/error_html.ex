defmodule TowerOps.ErrorHTML do
  @moduledoc "What a staff member sees when a request cannot be served."

  @doc "Renders the console's own page for a status, naming what to do next."
  @spec render(String.t(), map()) :: {:safe, binary()}
  def render(template, _assigns) do
    {:safe,
     """
     <!doctype html>
     <html lang="en">
       <head>
         <meta charset="utf-8" />
         <meta name="viewport" content="width=device-width, initial-scale=1" />
         <title>#{heading(template)} · Tower operations</title>
         <link rel="stylesheet" href="/ops.css" />
       </head>
       <body class="ops">
         <header>
           <div class="bar">
             <a href="/ops">Operations</a>

           </div>
         </header>
         <main>
           <h1>#{heading(template)}</h1>
           <p>#{body(template)}</p>
           <p><a href="/ops">Back to the dashboard</a></p>
         </main>
       </body>
     </html>
     """}
  end

  defp heading("403" <> _rest), do: "Not allowed"
  defp heading("404" <> _rest), do: "No such page"
  defp heading(_template), do: "Something went wrong"

  defp body("403" <> _rest) do
    "Your role does not cover this section. Ask an administrator if you need it."
  end

  defp body("404" <> _rest), do: "There is nothing at that address."
  defp body(_template), do: "We have been told about it. Try again in a moment."
end
