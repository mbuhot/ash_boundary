defmodule Tower.Api do
  @moduledoc """
  Each `Core` anchor as callers actually want it: identity plus every fact the
  satellites hold about it.

  An anchor carries almost nothing on its own, which is what keeps the tiers below
  independent, but no caller wants a customer with no name. These resources put the
  two back together for reading only. A column is nil when the domain that owns it has
  nothing to say, or nothing this actor may see.
  """

  use Ash.Domain, extensions: [AshBoundary, AshJsonApi.Domain]

  authorization do
    require_actor? true
    authorize :always
  end

  boundary do
    deps [
      Tower.Accounts,
      Tower.Audit,
      Tower.Baskets,
      Tower.Catalog,
      Tower.Checkout,
      Tower.Core,
      Tower.Loyalty,
      Tower.Merchandising,
      Tower.Payments,
      Tower.Pricing,
      Tower.Promotions,
      Tower.QueryUtils,
      Tower.Repo,
      Tower.Reviews,
      Tower.Shipping
    ]

    exports [Tower.Api.Router]
  end

  json_api do
    routes do
      base_route "/customers", Tower.Api.Customer do
        index :list
        get(:list)
        route(:post, "/profile", :save_profile)
      end

      base_route "/products", Tower.Api.Product do
        index :list
        get(:list)
      end

      base_route "/orders", Tower.Api.Order do
        index :list
        get(:list)
        route(:post, "/checkout", :checkout)
      end

      base_route "/order-lines", Tower.Api.OrderLine do
        index :list
      end

      base_route "/categories", Tower.Api.Category do
        index :list
      end

      base_route "/promotions", Tower.Api.Promotion do
        index :list
      end

      base_route "/reviews", Tower.Api.Review do
        index :list
        route(:post, "/", :leave)
      end

      base_route "/basket", Tower.Api.BasketItem do
        index :list
        route(:post, "/items", :put)
        route(:delete, "/items", :remove)
      end
    end
  end

  resources do
    resource Tower.Api.Customer do
      define :list_customers, action: :list
      define :get_customer, action: :list, get_by: [:id]
      define :register_customer, action: :register
      define :save_profile, action: :save_profile, args: [:customer_id]
    end

    resource Tower.Api.Product do
      define :list_products, action: :list
      define :get_product, action: :list, get_by: [:id]
      define :products_alongside, action: :alongside, args: [:product_id]
      define :publish_product, action: :publish
    end

    resource Tower.Api.CatalogEntry do
      define :list_catalog_entries, action: :list
    end

    resource Tower.Api.Order do
      define :list_orders, action: :list
      define :get_order, action: :list, get_by: [:id]
      define :list_unsent_orders, action: :unsent
      define :list_charged_orders, action: :charged
      define :list_orders_awaiting_refund, action: :awaiting_refund
      define :list_orders_in_shipment_state, action: :in_shipment_state, args: [:states]
      define :checkout, action: :checkout, args: [:customer_id]
      define :request_refund, action: :request_refund, args: [:order_id, :reason]
    end

    resource Tower.Api.OrderLine do
      define :list_order_lines, action: :list
      define :order_lines, action: :list, args: [:order_id]
    end

    resource Tower.Api.Category do
      define :list_categories, action: :list
    end

    resource Tower.Api.Promotion do
      define :list_promotions, action: :list
    end

    resource Tower.Api.Review do
      define :list_reviews, action: :list
      define :reviews_of, action: :list, args: [:product_id]
      define :get_review, action: :list, get_by: [:id]
      define :leave_review, action: :leave, args: [:customer_id, :product_id, :rating]
    end

    resource Tower.Api.BasketSummary do
      define :basket_summary, action: :for_customer, args: [:customer_id]
      define :delivery_options, action: :delivery_options, args: [:customer_id]
    end

    resource Tower.Api.BasketItem do
      define :basket, action: :list, args: [:customer_id]
      define :basket_item, action: :for_product, args: [:customer_id, :product_id]
      define :put_basket_item, action: :put, args: [:customer_id, :product_id, :quantity]
      define :remove_basket_item, action: :remove, args: [:customer_id, :product_id]
    end
  end
end
