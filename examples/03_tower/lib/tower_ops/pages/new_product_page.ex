defmodule TowerOps.Pages.NewProductPage do
  @moduledoc "The form that puts a product on the storefront."

  use TowerOps.Page, section: :catalog

  alias Tower.Api
  alias TowerOps.Input
  alias TowerOps.Pages
  alias TowerOps.Problem
  alias TowerOps.Record
  alias Tower.Catalog.Categories
  alias Tower.Merchandising.Illustrations

  route "/ops/catalog/new"
  layout TowerOps.Layout

  @doc "Offers an empty form."
  @impl Hologram.Page
  def init(_params, component, server) do
    actor = get_stash(server, :actor)

    {put_state(
       component,
       Map.merge(Chrome.state(actor, "List a product"), %{
         categories: Categories.all(),
         illustrations: Illustrations.all(),
         problem: nil
       })
     ), server}
  end

  @doc "Renders the form."
  @impl Hologram.Page
  def template do
    ~HOLO"""
    <p class="breadcrumb"><Link to={Pages.CatalogPage}>Catalog</Link> / List a product</p>
    <h1>List a product</h1>
    <p class="lede">
      Everything here is shown on the storefront. Every field is needed unless it says
      otherwise.
    </p>

    <form class="stacked" $submit={command: :publish}>
      <div class="field">
        <label>
        Name
        <input name="name" required />
        </label>
        <span class="hint">As a shopper would search for it.</span>
      </div>
      <label>Brand<input name="brand" required /></label>
      <div class="field">
        <label>
        SKU
        <input name="sku" required />
        </label>
        <span class="hint">The code on the box.</span>
      </div>
      <label>
        Category
        <select name="category" required>
          <option value="">Choose</option>
          {%for category <- @categories}
            <option value={category}>{Access.category(category)}</option>
          {/for}
        </select>
      </label>
      <div class="field">
        <label>
        Illustration
        <select name="illustration" required>
          <option value="">Choose</option>
          {%for {illustration, draws} <- @illustrations}
            <option value={illustration}>{draws}</option>
          {/for}
        </select>
        </label>
        <span class="hint">The drawing shown wherever the product appears.</span>
      </div>
      <div class="field">
        <label>
        One-line summary
        <input name="summary" required />
        </label>
        <span class="hint">Sits under the name on the product page.</span>
      </div>
      <label>
        Description
        <textarea name="description" rows="4" required></textarea>
      </label>
      <div class="field">
        <label>
        Specifications <span class="optional">Optional</span>
        <textarea name="specifications" rows="5"></textarea>
        </label>
        <span class="hint">One per line, as <code>Name: value</code>.</span>
      </div>
      <div class="field">
        <label>
        In the box <span class="optional">Optional</span>
        <textarea name="in_the_box" rows="3"></textarea>
        </label>
        <span class="hint">One item per line.</span>
      </div>
      <div class="field">
        <label>
        Price
        <input name="price" type="number" min="0.01" step="0.01" required />
        </label>
        <span class="hint">In dollars, including GST.</span>
      </div>
      <label>
        Stock on hand
        <input name="stock_count" type="number" min="0" value="0" required />
      </label>
      <label>
        Warranty in months
        <input name="warranty_months" type="number" min="0" value="24" required />
      </label>
      <div class="actions">
        <button type="submit" class="commit">Add product</button>
        <Link to={Pages.CatalogPage} class="button">Cancel</Link>
      </div>
    </form>
    """
  end

  @doc "Publishes the product, then opens what was just listed."
  @impl Hologram.Page
  def command(:publish, params, server) do
    actor = get_stash(server, :actor)

    case publish(params.event, actor) do
      {:error, sentence} when is_binary(sentence) ->
        put_action(server, :refused, problem: sentence)

      {:ok, details} ->
        Record.kept({:ok, details}, actor,
          subject_id: details.product_id,
          kind: :product,
          subject: details.name,
          action: "Listed",
          detail: "At #{Money.dollars(details.price_cents)} with #{details.stock_count} in stock"
        )

        put_action(server, :listed, id: details.id)

      {:error, problem} ->
        put_action(server, :refused, problem: Problem.sentence(problem))
    end
  end

  @doc "Opening the new entry, or saying why there is not one."
  @impl Hologram.Page
  def action(name, params, component)

  def action(:listed, params, component),
    do: put_page(component, Pages.ProductPage, id: params.id)

  def action(:refused, params, component), do: put_state(component, :problem, params.problem)

  defp publish(fields, actor) do
    with {:ok, price_cents} <- Input.money(fields["price"], "Price"),
         {:ok, stock_count} <- Input.whole(fields["stock_count"], "Stock on hand"),
         {:ok, warranty_months} <- Input.whole(fields["warranty_months"], "Warranty in months") do
      fields
      |> Map.take(["name", "brand", "sku", "category", "summary", "description"])
      |> Map.new(fn {field, value} -> {String.to_existing_atom(field), value} end)
      |> Map.merge(%{
        price_cents: price_cents,
        stock_count: stock_count,
        warranty_months: warranty_months,
        specifications: specifications(fields["specifications"]),
        in_the_box: lines(fields["in_the_box"]),
        illustration: fields["illustration"]
      })
      |> Api.publish_product(actor: actor)
    end
  end

  defp specifications(text) do
    text
    |> lines()
    |> Enum.flat_map(fn line ->
      case String.split(line, ":", parts: 2) do
        [name, value] -> [{String.trim(name), String.trim(value)}]
        _other -> []
      end
    end)
    |> Map.new()
  end

  defp lines(nil), do: []

  defp lines(text) do
    text
    |> String.split("\n")
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
  end
end
