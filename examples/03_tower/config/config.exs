import Config

config :tower,
  ecto_repos: [Tower.Repo],
  ash_domains: [
    Tower.Core,
    Tower.Catalog,
    Tower.Merchandising,
    Tower.Audit,
    Tower.Accounts,
    Tower.Payments,
    Tower.Shipping,
    Tower.Reviews,
    Tower.Loyalty,
    Tower.Baskets,
    Tower.Promotions,
    Tower.Pricing,
    Tower.Checkout,
    Tower.Api,
    Tower.Reporting
  ]

secret_key_base = String.duplicate("tower", 13)

config :tower, TowerShop.Endpoint,
  adapter: Bandit.PhoenixAdapter,
  render_errors: [formats: [html: TowerShop.ErrorHTML], layout: false],
  url: [host: "localhost"],
  http: [ip: {0, 0, 0, 0}, port: String.to_integer(System.get_env("SHOP_PORT", "4000"))],
  secret_key_base: secret_key_base,
  server: System.get_env("PHX_SERVER") == "1"

ops_ip =
  case :inet.parse_address(String.to_charlist(System.get_env("OPS_BIND", "127.0.0.1"))) do
    {:ok, address} -> address
  end

config :tower, TowerOps.Endpoint,
  adapter: Bandit.PhoenixAdapter,
  render_errors: [formats: [html: TowerOps.ErrorHTML], layout: false],
  url: [host: "localhost"],
  http: [ip: ops_ip, port: String.to_integer(System.get_env("OPS_PORT", "4001"))],
  secret_key_base: secret_key_base,
  server: System.get_env("PHX_SERVER") == "1"

config :tower, Tower.Repo,
  username: System.get_env("PGUSER", "postgres"),
  password: System.get_env("PGPASSWORD", "postgres"),
  hostname: System.get_env("PGHOST", "localhost"),
  port: String.to_integer(System.get_env("PGPORT", "5432")),
  database: System.get_env("TOWER_DB", "tower_#{config_env()}"),
  pool_size: 10

if config_env() == :test do
  config :logger, level: :warning

  if System.get_env("PHX_SERVER") != "1" do
    config :tower, Tower.Repo, pool: Ecto.Adapters.SQL.Sandbox
  end
end
