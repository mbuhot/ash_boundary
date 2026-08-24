defmodule TowerShop.Page do
  @moduledoc "What every shop page is."

  @doc "Makes the module a Hologram page that runs as a shopper."
  defmacro __using__(_opts) do
    quote do
      use Hologram.Page

      middleware TowerShop.Shopper

      alias Hologram.UI.Link
      alias Tower.Money
      alias TowerShop.Layout

      @before_compile TowerShop.Page
    end
  end

  @doc "Gives every page the confirmation's actions, whether or not it shows one."
  defmacro __before_compile__(_env) do
    quote do
      def action(:refused_add, params, component) do
        component
        |> put_state(
          notice: params.problem,
          notice_tone: "error",
          notice_id: component.state.notice_id + 1,
          notice_held: false
        )
        |> put_action(
          name: :clear_notice,
          params: %{id: component.state.notice_id + 1},
          delay: unquote(6_000)
        )
      end

      def action(:added, params, component) do
        component
        |> put_state(
          notice: "#{params.product} added to your basket.",
          notice_tone: "notice",
          notice_id: component.state.notice_id + 1,
          notice_held: false,
          basket_count: params.basket_count
        )
        |> put_action(
          name: :clear_notice,
          params: %{id: component.state.notice_id + 1},
          delay: unquote(4_000)
        )
      end

      def action(:dismiss_notice, _params, component) do
        put_state(component, notice: nil, notice_held: false)
      end

      def action(:hold_notice, _params, component), do: put_state(component, :notice_held, true)

      def action(:release_notice, _params, component) do
        component
        |> put_state(:notice_held, false)
        |> put_action(
          name: :clear_notice,
          params: %{id: component.state.notice_id},
          delay: unquote(4_000)
        )
      end

      def action(:clear_notice, params, component) do
        if params.id == Map.get(component.state, :notice_id) and
             not Map.get(component.state, :notice_held, false) do
          put_state(component, :notice, nil)
        else
          component
        end
      end
    end
  end

  @doc "What a page holding a confirmation starts with."
  @spec confirmation_state() :: map()
  def confirmation_state do
    %{
      notice: nil,
      notice_id: System.unique_integer([:positive, :monotonic]),
      notice_held: false,
      notice_tone: "notice"
    }
  end
end
