# 03: Tower - many domains, one direction

A small e-commerce app: browse a catalog, price it for the customer in front of you, check
out, pay, ship, review, serve the lot over JSON:API, and report across the whole thing. It
runs as fifteen Ash domains over one PostgreSQL database, with a storefront and a staff
console on separate ports.

`Core` sits in the middle and owns the anchors: `Customer`, `Product`, `Order`, `OrderLine`,
identity and foreign keys and little else. Every other domain sits outside it and may
reference inwards. Nothing references outwards, and the compiler enforces that rather than
the reader.

## Reading it

Start at `lib/tower/core.ex` and work outwards:

- `Core` owns the anchors. It names no other domain anywhere in its DSL.
- The domains around it each attach one kind of fact: `Catalog` describes a product,
  `Payments` records money against an order, `Shipping` moves it, `Loyalty` decides standing.
- `Pricing` sits further out because it needs several of them at once to answer one question,
  and `Checkout` further still because it sequences them into one call.
- `Reporting` only reads, and answers the questions that need more than one domain at once.
- `Api` is the storefront's one way in, reads and writes both. The console reaches further,
  and its `deps` say how far. Some of `Api`'s actions are also served as JSON:API.
- `TowerShop` and `TowerOps` are the front ends. Neither may reference the other.
- A type an exported resource names travels with it: `Shipping.Progress` is public because
  `Shipment` is, so `Api` and `Reporting` may name it. `Core.Role` types a field on
  `Core.Actor` rather than a resource attribute, so it stays internal to `Core`.

`AshBoundary` puts the `boundary do ... end` block on the domain module, so a domain declares
its dependencies where its resources are. `mix.exs` sets
`boundary: [default: [check: [aliases: true]]]`, which checks a relationship exactly like a
call: a domain pointing a `belongs_to` at a `Core` anchor needs `deps [Tower.Core]` either way.

## Watching it fail

`lib/tower_shop/pages/checkout_page.ex` carries a boundary violation, commented out, with the
correct line under it:

```elixir
# Reaching into the shipping domain is not allowed
# defp methods(_server), do: Tower.Shipping.Rates.methods()
```

The checkout needs delivery methods, and the obvious way to get them is to ask `Shipping`.
Uncomment that line and compile: the storefront does not name `Shipping` in its `deps`, so the
compiler refuses it. The line below asks `Api` instead, which is the front end's one way in.

## Running it

Needs a PostgreSQL server. The defaults are `postgres`/`postgres` on `localhost:5432`,
overridable with `PGHOST`, `PGPORT`, `PGUSER` and `PGPASSWORD`.

```
mix deps.get && mix format --check-formatted && mix compile --warnings-as-errors && mix test
```

`mix test` runs `mix ash.setup` first, so that is the whole gate. To fill the database and
serve the storefront on `localhost:4000` and the console on `localhost:4001`:

```
mix seed && PHX_SERVER=1 mix holo
```

Hologram builds the client bundles with esbuild, installed through `npm` on the first build.
That happens only when Hologram is enabled, which `mix test` does not do, so the gate needs no
Node.js. `e2e/` holds a Playwright suite that drives both front ends against a running server.

To regenerate migrations after changing a resource:

```
mix ash.codegen <name_of_change>
```
