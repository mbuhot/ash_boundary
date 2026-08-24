defmodule Tower.Reporting do
  @moduledoc """
  Answers that need data from more than one domain.

  Every answer here is read-only and derived; nothing in this domain is stored. Each
  is scoped to the actor asking, so two actors can get different answers.
  """

  use Ash.Domain, extensions: [AshBoundary]

  authorization do
    require_actor? true
    authorize :always
  end

  boundary do
    deps [
      Tower.Accounts,
      Tower.Catalog,
      Tower.Core,
      Tower.Loyalty,
      Tower.Payments,
      Tower.QueryUtils,
      Tower.Repo,
      Tower.Reviews,
      Tower.Shipping
    ]
  end

  resources do
    resource Tower.Reporting.StandingRefundRate do
      define :refund_rates_by_standing, action: :list
    end

    resource Tower.Reporting.CategoryDeliveryTime do
      define :delivery_times_by_category, action: :list
    end

    resource Tower.Reporting.ProductSale do
      define :product_sales, action: :list
    end

    resource Tower.Reporting.SalesTotal do
      define :sales_total, action: :list
    end

    resource Tower.Reporting.OrderLineExport do
      define :export_order_lines, action: :list
    end
  end
end
