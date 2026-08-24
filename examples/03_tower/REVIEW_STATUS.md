# Review status

Adversarial review of `examples/03_tower`, two reviewers per round: one on the storefront
theme, one on the operations console. Updated as work lands.

Verdicts so far, storefront / ops: 2 NO/NO, 3 NO/NO, 4 NO/YES, 5 NO/NO, 6 NO/YES, 7 NO/NO,
8 NO/NO, 9 NO/NO, 10 NO/NO, 11 NO/NO, 12 NO/NO, 13 NO/NO, 14 NO/NO, 15 NO, 16 NO, 17 NO, 18 NO, 19 NO, 20 NO.

**The review is over.** Round 20 was the last, as Michael set.

What followed was not another round. Michael judged the open-ended loop non-terminating,
picked the items worth doing from what round 20 left open, and set a different shape: one
task at a time, each reviewed by an agent told to look at that change and nothing else,
feedback addressed, the same reviewer resumed to confirm, then the task closed. The tasks
and their state are below.

From round 14 the brief is narrower: confirm the previous round's findings, and report
something new only if it is a blocker.

## What is left

Nothing. All nine tasks Michael put in scope are done, each reviewed by an agent scoped to
that change alone, each finding addressed, each confirmed by the reviewer that raised it.

One item is recorded but not acted on, because it needs a decision rather than work:
`examples/03_tower/` is untracked, so no review in this series could verify from a diff that
a change touched only what it claimed. Every reviewer inferred scope from mtimes and said so.
Committing the example closes that permanently.

**36 was not a patch in the end.** Michael read the README and had it rewritten from scratch:
875 lines to 70. Out went the ASCII tier diagram, the module inventory, the test counts, the
tier essays, every table and the word "satellite". His reasons: a diagram nobody needs, a
"satellite" framing that invented a question about whether satellites may depend on each
other, module lists that duplicate the code, counts that go stale on the next commit, and a
wall of text nobody reads. The reviewer then found two claims that were simply false and two
breaches of the repository's own style rules, all now fixed.

**One thing every review in this series shares.** `examples/03_tower/` is untracked, so there
is no diff, and mtimes only record when the directory appeared. No reviewer has been able to
verify that a change touched only what it claimed. They inferred it. Committing the example
would close that hole.

## The tasks Michael put in scope, and where they stand

Out of scope by his decision: the 54 long moduledocs, the CSV `'-` sentinel, the toast's
keyboard reach, and Export following the committed search.

| # | Task | State |
| --- | --- | --- |
| 29 | Hand-written functions off the domain modules | Done. `Shipping.Rates`, `Catalog.Categories`, `Merchandising.Illustrations`, each exported. The reviewer caught that the move broke the commented boundary-violation demo, which would then have shown an undefined function rather than a boundary error |
| 30 | Two page-level rules into the domain | Done. `postable?` and `refunded?` are calculations. The reviewer found `postable?` was not a move at all: `Format.lines/1` folds three address parts into one, so the old rule refused a valid street, suburb and postcode. The new answer is right and is now the stated one |
| 31 | A refusal convention for the storefront | Done. `TowerShop.Refusal`, four API actions returning refusals instead of raising, and the basket reporting them. The reviewer found the sentence read "Product id that product is not in the basket." and that my test asserted only that it was non-empty |
| 32 | The triplicated page-count arithmetic | Done. `Format.pages/2`. The reviewer proved the two forms equivalent for every count to 5000 at both page sizes |
| 33 | Order references in the order lines report | Done. The reviewer found the change made this README's own enumeration of that resource wrong, and that nothing asserted the link went to the order it named |
| 34 | A refunded order reading as Delivered | Done. Two rounds of review. My first design had a partial refund outrank the parcel, which loses the only signal that something is still coming; my second fixed the heading and trail but left the delivery paragraph promising a parcel, and put "Refunded" into the carrier sentence. The reviewer also measured the new badge stretching to 753px because the row has three grid tracks |
| 35 | The four accessibility gaps | Done. The reviewer found the skip link landed the shopper behind the sticky header, 67% of the heading hidden on desktop and all of it on a phone, and that my test asserted only that `main` was visible, which a 2284px element always is. It also found the count I added was the second copy on the page |
| 36 | The README | Rewritten from scratch on Michael's instruction, 875 lines to 70. The reviewer found two false claims and two style breaches; all fixed and confirmed |
| 37 | Dead id-stripping in `TowerOps.Problem` | Done. The reviewer diffed all 124 field names across 37 resources: six labels improve, 118 unchanged, bare `:id` still reads ID. It also established the fix is latent, since no console path today raises an error on an `*_id` field |

Two things were fixed outside a task, both recorded here rather than smuggled through:

- An `e2e/console.spec.js` test read the first column of every table on the order page and
  parsed the product name "Meridian Dock 8" as a date in 2001, so it failed whenever the
  opened order held that product. The locator now names the trail table. A test-only repair
  to the instrument used for verification.
- `TowerShop.Details` became `TowerShop.ContactForm`, at Michael's word.


## Why the rounds keep finding things

Of the seven blockers in round 13, three are a defect class fixed once and left in place
elsewhere: `String.to_integer` on wire input, fixed on one page of three; the notice grid
placement, fixed on the toast and not on the basket; the auto-dismiss reach, fixed on the
product page and not on the two grid pages. The other four are areas no reviewer had opened
before. From round 14 on, every fix starts with a repo-wide search for the class and lands
everywhere at once, and the reviewer is asked to confirm the previous round rather than
open new ground.

**Review stops at round 20.** Anything still open then is recorded here rather than worked
on, for Michael to triage.

## In flight

### Round 20 (VERDICT: NO), the last round

The NUL fix was confirmed across 88 measurements on both surfaces, and the reviewer found
four more, three of them mine from round 19.

| # | Finding | State |
| --- | --- | --- |
| B1 | Round 19 called `Tower.Text` from both front ends without naming it in either boundary's `deps`, so a cold `mix compile --warnings-as-errors` failed with six forbidden references. The example whose subject is `AshBoundary` was violating its own boundaries, and this file claimed the opposite | Fixed: `Tower.Text` named in both, and `Ash.Error.Invalid` named where the storefront matches it. Verified cold in `dev` and `test` |
| B2 | The quantity control counts as high as a shopper presses it, while the domain caps a basket line at 100. The 101st press returned 500 with nothing on screen, on three pages, with a mouse and no forging | Fixed: the storefront has a refusal channel now. `TowerShop.Refusal` turns an Ash error into a sentence, the confirmation carries a tone, and the three add paths report rather than raise. Test |
| B3 | The promo code was cleaned when read and stored raw, so a code carrying a NUL killed `/checkout` for that shopper | Fixed: it is cleaned as it is typed |
| B4 | `TowerOps.Input.text/1` called `to_string/1` on whatever it was given, so `?search[x]=1` on the export raised | Fixed: it takes a binary or gives back nothing |

Three of the four are the same lesson: a fix that lands in one place and not in the class it
belongs to. `PutBasketItem` and `LeaveReview` were raising inside the action implementation,
which is why converting the page call alone did not help.

### Round 19 (VERDICT: NO)

All five of round 18 confirmed fixed by measurement: the stale confirmation timer across all
twelve shop pages, the checkout refusal, all 110 policy descriptions read against their
checks, 66 export and screen comparisons, and the stock threshold at 5 and at 6 on four
surfaces.

| # | Finding | State |
| --- | --- | --- |
| B1 | A NUL character pasted into any search or promo code field reached a bang read and Postgres refused the byte, so the control died silently with a 500 behind it. Six call sites across both front ends. The export was worst: `send_chunked` had already sent 200 and the headers, so an operator got a successful-looking download of a truncated file | Fixed: `Tower.Text.typed/1` drops the control characters a paste carries, applied where wire text enters each front end. Tests on both surfaces, confirmed by reinstating |

The reviewer's own framing is worth keeping: this is the fourth round in which a bang call on
a path a person can reach has produced a blocker. The fix above closes the input that caused
it, not the shape. Whether every remaining `!` on a reachable path should become a refusal is
recorded here for Michael rather than swept in the last round.

### Round 18 (VERDICT: NO)

Three of the five are regressions from the refactor Michael asked for, which is the cost of
changing this much at once.

| # | Finding | State |
| --- | --- | --- |
| B1 | Making the confirmation's checkout link patch rather than reload meant its pending timer arrived on a page with no clause for it, and Hologram covered that page in a runtime error overlay. The same for the header's Basket and Orders links | Fixed: every shop page answers the confirmation's actions, from `use TowerShop.Page`, and the clear tolerates a page that never held one. Test, confirmed by reinstating |
| B2 | Paying with a `<` in a checkout field returned 500 with nothing on screen: the checkout still used the bang form of save. Round 15's fix had landed on the account page only | Fixed: the checkout says why. Test, confirmed by reinstating |
| B3 | A policy description claimed only a role that may start a promotion may preview one, while the checks let every staff role through. A second overstated who may see the deepest discount | Fixed: both descriptions now say what the checks do |
| B4 | The catalog export link used `URI.encode`, so a search holding `&` injected query parameters into the export and the file disagreed with the screen | Fixed: `URI.encode_www_form` |
| B5 | The new stitched read hard-coded a low stock threshold of 5 while the catalog uses 6, so the dashboard, the list, the product page and the storefront disagreed about the same product | Fixed: the read loads the catalog's own calculation, so there is one threshold |

### Round 17 (VERDICT: NO)

| # | Finding | State |
| --- | --- | --- |
| B1 | Basket quantity was bounded in the page and nowhere else. One rewritten command wrote a quantity whose line total overflows bigint in the basket sum, and every storefront page 500'd for that shopper, including the only page that could remove the line. Escalated: a quantity just under the limit checks out, and the order line then overflows the reports for staff | Fixed at the domain: `Baskets.Item.quantity` is 1 to 100 |
| B2 | A refund of $0.00 was accepted, wrote a refund row, and closed the customer's request. The only floor was `min="0.01"` on the input | Fixed at the domain: `Payments.Refund.amount_cents` has a floor of 1 |
| NB | Restock and new product numbers had no ceiling at either layer | Fixed: `stock_count`, `warranty_months` and the received quantity carry ranges |
| NB | A refusal read "Price must be greater than or equal to 1" for a field written in dollars | Fixed: `Problem` renders a cents field's bounds as money |

### Round 16 (VERDICT: NO)

| # | Finding | State |
| --- | --- | --- |
| B1 | The price field had no ceiling, where the promotion percentage had just been given one. A price above about 3.7e17 overflows bigint inside the pricing join, so one accepted submission made `/ops/catalog` return 500 for every staff member, and the console could not undo what it had accepted because the catalog page is the route back to the product | Fixed at both layers: `price_cents` carries `constraints: [min: 1, max: 100_000_000]` on the resource, and `Input.money/4` takes a ceiling. Test, confirmed by reinstating both |
| B2 | The CSV export's `period` took any integer from the URL into a bang read, so three values returned 500 with `text/html` where a download was asked for | Fixed: the export asks the reports page for the range it offers, so the two cannot drift. Test, confirmed by reinstating |
| Found while fixing | A refusal read "Price must be less than or equal to %{max}", leaking the message template | Fixed: `Problem` fills an error's vars, and renders a cents var as money |
| Item 1 | The escaping containment | Not reviewed: taken out of scope mid-round |

### Round 15 (VERDICT: NO, one reviewer over both surfaces)

| # | Finding | State |
| --- | --- | --- |
| B1 | The path plug closed the URL vector, but containment was incomplete: every string that reaches page state is written into the same inline script. A saved profile name, and a name typed at the console sign-in, both executed. Measured twice each | Fixed at the domain: `Tower.Text.Plain` refuses `<` and `>` on every action that takes typed text, so the string never reaches state. The escaping defect is still Hologram's |
| B2 | `percent_off` had a floor and no ceiling, so a large value overflowed in SQL inside the preview and returned 500 with nothing on screen. Reproduced 7 times. The same gap accepted 1000000000000% and an end date in the year 273790700698852790 | Fixed: the preview argument carries the 1 to 100 range the promotion itself does, and `Input.whole/4` takes a ceiling. Tests extended |
| B3 | Malformed ids and the non-finite numbers were confirmed fixed by measurement: 100 requests over five routes in every session state, and 70 values through the parsers | Confirmed |
| Found while verifying | Saving a name the new validation refuses failed silently: the API action used bang calls, so the refusal raised instead of returning, and the shopper saw nothing | Fixed: the action returns the error, the page says so in words, test |

A CSP was considered and not added. It only contains this defect with a nonce that Hologram
also stamps on its own inline script, which 0.11.0 does not emit: `script-src 'self'` blocks
Hologram's script, and `'unsafe-inline'` permits the injected one.

`examples/hologram_escaping_repro` is the minimal reproduction for the upstream report: two
pages, no database, no authentication, both vectors verified executing in Chromium.

**Closed from round 16 on.** Michael has taken the escaping defect out of scope: it is
upstream and this is a demonstration with no real users or data. Reviewers are told not to
probe it.

Checked against Hologram main afterwards: the defect is **fixed upstream** by commit
`4561c91f7` (21 Aug 2026), which puts `<` in the encoder's escapable set on both escaping
paths. Neither vector executes at `2ecfed151`. The fix is **not in any tagged release**:
`git tag --contains 4561c91f7` is empty, main still declares `@version "0.11.0"`, and the
`v0.11.0` tag does not contain it. So hex 0.11.0, which this example depends on, is still
affected, and the containment stays until a release carries the fix.

### Round 14 (VERDICT: NO on both)

| # | Finding | State |
| --- | --- | --- |
| S-B1 | The malformed-id fix landed on the product page and not the order page. `/orders/<uncastable>` still returned 500 for any session holding a `customer_id`, because `lines/2` used a bang read on the raw parameter | Fixed: lines are read from the loaded order. Both routes and four malformed forms are covered by one test, confirmed by reinstating |
| S-B2 | Reflected XSS: a route parameter holding `</script>` breaks out of the inline script Hologram writes the page mount data into, and runs. Reproduced against the running shop; the payload read a signed-in shopper's name and email out of `/account` | Fixed here, not upstream: `Tower.Address` refuses any path segment outside `[A-Za-z0-9._~-]` on both endpoints. Verified 404 with nothing reflected on shop and console, test, confirmed by reinstating. The escaping defect itself is in Hologram 0.11.0 `Hologram.UI.Runtime`, so the example contains it rather than repairs it |
| O-B1 | `TowerOps.Input.money/2` still raised on `Infinity`, `-Infinity` and `NaN`: `Decimal.parse/1` accepts them and returns a coefficient of `:inf`, which `Decimal.round/1` has no clause for. 18 HTTP 500s measured across two pages | Fixed: the parse only accepts an integer coefficient. `test/tower/money_test.exs` covers it, confirmed by reinstating |
| O-B2 | Publishing in one transaction | Confirmed fixed by measurement: 0 orphans across five publishes, two of them refused |
| O-B3 | `lang`, `charset`, `viewport` | Confirmed fixed: layout viewport equals device width under emulation, not the 980px fallback |
| S-NB | The toast's own controls are effectively unreachable by keyboard: 56 Tab presses against a 4s window. Nothing is lost when it goes, since the header now carries Checkout | Open: putting focusable controls in a self-dismissing element is the thing to remove |
| O-NB | The console accepts a category or illustration the form never offered, from a forged request by a signed-in catalog manager | Open |

### Storefront, round 13 (VERDICT: NO)

| # | Finding | State |
| --- | --- | --- |
| B1 | `/products/<not-a-uuid>` returned 500: `reviews/2` called a read that raises on a malformed id, so the "we do not sell this" branch was never reached | Fixed: reviews are read from the product, not from the parameter |
| B2 | The basket's applied-code notice repeats round 12's B3: a `<button>` with no grid placement renders 18px wide with a 62px label | Fixed as a rule, not an instance: every child of a notice, error, pending or info block takes the text column. Measured 481px wide, no overflow. Test |
| B3 | Auto-dismiss versus keyboard reach, fixed on the product page only. On the two grid pages the toast sits before the grid, so reaching it costs 13 forward tabs and it is gone by press 7 at a 600ms cadence | Fixed by removing the dependency: the header carries a Checkout link whenever the basket holds anything, so nothing that goes away is the only way on. Test. A keyboard-detecting hold was tried first and dropped: a `$key_down` binding in the grid component never reached the page action |
| B4 | "Forget my details" destroys the profile, basket and history on one click, with no confirmation, while the console confirms far less destructive things | Fixed: it asks first, and the existing test now goes through the confirmation |
| NB | Promo code label says one thing and its `aria-label` another; "Saved." never clears | Fixed: the visible label is the accessible name, and typing again clears the confirmation |
| NB | Checkout refusal has no live region; search results are silent to screen readers; unfilled stars are 2.4:1; no skip link; the order list reports shipment state so a refunded order still reads "Delivered" | Open |
| NB | The toast is copy-pasted across three pages, markup and five action clauses each, which is why B3 was fixed on one of them | Fixed: `TowerShop.Components.Confirmation` holds the markup, and the four action clauses come from `TowerShop.Page` |

### Ops console, round 13 (VERDICT: NO)

| # | Finding | State |
| --- | --- | --- |
| B1 | `String.to_integer` and `Money.cents` on wire input still raised in four places across two pages, returning 500 with nothing on screen. A number input accepts `1e5` as valid, so this arrives from an ordinary form | Fixed: `TowerOps.Input` parses every number the console takes, all call sites converted, test |
| B2 | Publishing a product was three domain writes with no transaction, so a duplicate SKU left an orphan `products` row every time | Fixed: `Api.publish_product` does all three in one transaction and the console calls that, test |
| B3 | The console layout omitted `lang`, `charset` and `viewport`, so every page laid out at the 980px fallback and scaled to 40% on a phone | Fixed |
| NB | Order lines shows raw UUIDs where the rest of the console shows a reference | Open |
| NB | Business logic in the web layer: percentage arithmetic in two places, refund state derived from two money columns, the Pricing/Catalog join written three times, ceiling-division pagination triplicated | Open |
| NB | Domain modules carry hand-written functions: `Shipping.cost/2` and the `cost_of/2` macro, `rates/0`, `methods/0`, `standard_window/0`, `Catalog.categories/0`, `Merchandising.illustrations/0` | Open |
| NB | Multi-paragraph moduledocs and banned register in roughly fifteen modules, both surfaces | Open |
| NB | "a wrong figure stays wrong until someone corrects it in the database" is implementation detail in operator copy | Open |

### Storefront, round 12 (VERDICT: NO)

| # | Finding | State |
| --- | --- | --- |
| B1 | The dismiss timer's generation token restarted at 0 on every page, so a pending timer from the previous page killed the new page's toast after 2.6s | Fixed: the token starts at `System.unique_integer`, test |
| B2 | Holding focus pinned the toast for good, because release never re-armed the timer | Fixed: releasing schedules a fresh clear, test |
| B3 | The dismiss button had no grid placement, so it auto-flowed into a 17.6px column and overflowed at 42x46 | Fixed: the toast declares a third column, test |
| B4 | I claimed "each is now covered by a test" when those tests were in a scratch file, not the repo suite | Fixed: three tests in `e2e/storefront.spec.js`, each confirmed by reinstating its defect |
| NB-A | The toast sat inside `aside.buybox`, four Shift+Tabs backwards from the add button | Fixed: it renders at page root |
| NB-B | `role="status"` announced the controls along with the message | Fixed: the role sits on a text-only `<span>` |

### Ops console, round 12 (VERDICT: NO)

| # | Finding | State |
| --- | --- | --- |
| B1 | `uuid_v7_primary_key` shipped with no migration, so every audit read raised and three console pages 500'd | Fixed: the migration was generated and applied. Michael ruled out a backfill for existing v4 rows: the app has never been deployed, so the database is dropped and recreated instead |
| B2 | I reported N9 to the reviewer as investigated-not-patched while this file said it was fixed, and N9/N10 were listed as fixed and open in the same document | Fixed here |
| B2b | N1 was recorded as "Fixed: 404, test" with no test asserting the 404 | Fixed: a test asks for three unknown reports, including a traversal and a CRLF attempt, and asserts 404 with no `Content-Disposition` |
| N1 | Catalog export and screen disagree on rows when the sort column ties | Fixed: `product_id` is the tie-break in both |
| N2 | The order page read an absent shipment join as "Paid and waiting to be sent" | Fixed: a role that does not work shipments is told no dispatch is recorded and that it is not theirs to see |
| N3 | A refused count rendered as `0` and drove "Nothing needs your attention" | Fixed: a refusal renders as a refusal on the card and in the queue |
| N4 | Receive stock was neither confirmed nor reversible | Fixed: it confirms, naming the resulting figure on the shelf |
| N5 | `String.to_integer` and `Money.cents` on wire input raised a blank error page | Fixed: `Money.parse/1` and a whole-number parse, both routed through `Problem` |
| N6 | Every Withdraw button had the same accessible name | Fixed: the button names its promotion |
| N7 | Opening the delist confirmation dropped focus to `<body>` | Fixed: the trigger survives, as it does on the promotions page |
| N8 | The promotion trail loaded every entry ever written | Fixed: the audit reads paginate, and pages take the 50 most recent |
| N9 | The trail count sat outside the empty guard, so an empty trail read "0 entries" above "Nothing yet" | Fixed, and counts added to Needs attention and What was bought |
| N10 | `report=order-lines` was reachable only by hand-crafted URL and unbounded | Fixed: an Order lines tab shows the 25 most recent, the read takes a period, and the export carries it |
| N11 | CSV rendered absence three ways | Fixed: absence is `-`, and redaction reads "Withheld" |
| N12 | A null `detail` left blank cells in every trail table | Fixed |
| N13 | `label/1` special-cased `:sku` alone | Fixed: acronyms are a list, and a trailing `id` is dropped |
| N14 | Loyalty enrolment happens only in the seeds, so a real signup can never appear in Refunds by standing | Fixed: saving a profile enrols the customer, once, and a customer may enrol themselves |
| N15 | Settle queue unpaginated; "Fully refunded" when nothing was charged; catalog export follows committed search; withdrawal trail wrote a raw category | Fixed but for one: the queue pages and says what it is showing, "Not charged" is its own state, the trail words the category as the table does. Open: Export CSV follows the committed search, not what is typed |

### Found while writing the tests round 12 asked for

| # | Finding | State |
| --- | --- | --- |
| P1 | The reports period control never reached the figures. Hologram sends `%{value: "7"}` for a `$change`, the page read `event["period"]`, and the test asserted `toBeLessThanOrEqual`, which holds when nothing changes. The ExUnit fixture fabricated an event shape the browser never sends | Fixed: the page reads the value it is sent, an unknown period means the whole history, `chosen/1` in the test support sends what a control sends, and both tests were confirmed by reinstating the defect |

### Storefront, round 11 (VERDICT: NO) — all fixed and verified

| # | Finding | State |
| --- | --- | --- |
| B1 | Dismiss timer had no generation token: an earlier add's timer killed a later toast after 1.3s | Fixed, test |
| B2 | Auto-dismiss set `hidden` on the element holding focus, dropping focus to `body` | Fixed, test |
| B3 | WCAG 2.2.1: the CTA needed 13 Shift+Tab presses inside a 4s window | Fixed, test |
| B4 | `23.5rem` is 376px, so the nav wrapped on an iPhone SE; header jumped 67→108px across one pixel | Fixed, test |
| NB-A | `padding-bottom` reserved buy-bar room on every page at ≤60rem | Fixed |
| NB-B | 640×360 landscape: 142px of 360 is chrome | Fixed: `@media (max-height: 26rem)` |
| NB-C | Product page named no product in its confirmation | Fixed |

B1–B3 share one fix: the notice carries an id, the timer quotes it, and the clear is a
no-op when the id is stale or the toast holds focus. The toast gained a dismiss button that
bypasses the hold. `<Link>` drops `$focus`, so the CTA is a plain anchor built from
`page_path/1`, which also keeps the checkout page in the bundle.

### Ops console, round 11 (VERDICT: NO)

| # | Finding | State |
| --- | --- | --- |
| B1 | Listing a product through the console recorded nothing | Fixed |
| B2 | A returns handler could not read shipments, so a delivered order read "Paid and waiting to be sent" | Fixed: policy plus the page no longer treats an absent join as a fact |
| N1 | `?report=<anything>` served every order line with 200 | Fixed: 404. The test round 12 asked for is being written |
| N2 | That export named columns the resource does not have, so two were always empty | Fixed |
| N3 | Catalog export ignored the sort on screen | Fixed |
| N4 | CSV emitted an empty cell for a nil category | Fixed |
| N5 | Catalog accepts a duplicate SKU silently | Fixed: `identity :unique_sku`, test |
| N6 | `aria-pressed` omitted on unselected tabs, so they did not read as a set | Fixed |
| N7 | README claimed a search promotions does not have | Fixed |
| N8 | Audit tables carried no counts | Fixed |
| N9 | Same-second trail entries ordered by a random UUID | Fixed: `uuid_v7_primary_key`, with the migration and backfill round 12 found missing |
| N10 | Refund-rate denominator counts anonymous basket anchors | Fixed: inner join on standings |
| N11 | No confirm on Save price | Open: the trail records before and after, and repricing is reversible |
| N12 | Seeded address is one line, which `postable?` rejects | Fixed |
| NB-E | Reports tabs | Resolved: keep buttons, add `role="group"` and `role="region"` |
| NB-F | No focus rule in `ops.css` | Fixed |

## Open, for Michael to triage

The review stopped at round 20. Nothing below has been worked on.

| # | Finding | Why it is here |
| --- | --- | --- |
| O1 | The README has drifted from the code: 9 checkable claims are wrong, including "thirteen Ash domains" against 15, "seven satellite domains" against its own diagram's 8, "three top-level boundaries" against 6, "seven pages" against 12, "129 tests" against 153, `TowerShop.Details` which no longer exists, and `Api.Sale` which was renamed. The tower diagram omits `Audit` and `Merchandising` | The README is the deliverable of this example. Round 20 called the diagram the most misleading thing in it, ahead of any runtime defect |
| O2 | 54 modules carry moduledocs of two or more paragraphs, against CLAUDE.md's one flat sentence. 1,849 words in total | Mechanical, wide, and a convention Michael set |
| O3 | The storefront has no refusal-handling convention: roughly 8 of 43 front-end `!` calls could still turn a refusal into a 500, and the shop has 3 `{:error` clauses across 12 pages against the console's 25. Round 20 measured the reachable ones and B2 closed the worst | The remaining sites need forging or a hand-edited URL. Whether to convert them all is a judgement about how much the example should teach |
| O4 | `TowerOps.Pages.OrderPage` decides `postable?` from the number of address lines, and reads "refunded" from `charged_cents > 0`. Two small rules living in a page | Small, but the example teaches layering |
| O5 | `Tower.Csv` prefixes a leading `-`, so the absence sentinel `-` exports as `'-` while the screen shows `-` | Defensible either way; it quietly undoes an earlier fix |
| O6 | The known-open list from earlier rounds: the toast's controls are hard to reach by keyboard, order lines shows raw UUIDs, ceiling-division pagination is triplicated, hand-written functions on three domain modules, checkout refusal has no live region, search results are silent to screen readers, unfilled stars at 2.4:1, no skip link, the order list reports shipment state for a refunded order, Export CSV follows the committed search | Round 20's aggregate judgement: real but individually small, and none worth holding a release for |

## Requested directly

| Item | State |
| --- | --- |
| Derive the CTE name from the resource rather than a literal | Done |
| Rename `Api.Sale` to `Api.Promotion` | Done |
| Move promotion ordering into the domain | Done |
| Sweep "read everything, keep one" queries | Done: six replaced with scoped reads |
| Sweep meaningless field descriptions | Done: 305 reviewed, `From <domain>` prefixes gone |
| API relationships | Done: order, order line, product, review, basket item, basket summary |
| Toast: self-dismiss, checkout link | Done |
| "All products" heading | Done |
| A skill for verifying rendered output | `.claude/skills/measure-rendered-output` |

## Closed

### Ops console, round 10 (VERDICT: NO)

| # | Finding | State |
| --- | --- | --- |
| B1 | One order's trail stopped at "Placed" | Fixed: one `lifecycle` helper the seeds share |
| B2 | Delivery address was a live pointer at a mutable profile, so a delivered order's destination rewrote itself | Fixed: `Accounts.OrderDelivery` captures it at placement |
| NB-A | Address error claimed there was no address when there was one without a postcode | Fixed |
| NB-B | Give-back confirmation named an amount the operator could then change | Fixed |
| NB-C | README described pagination the console no longer had | Fixed |
| NB-D | Counts inconsistent across sections | Fixed: every table heading carries its own |
| NB-10 | "What is selling" description did not match what it lists | Fixed |
| NB-11 | CSV emitted an empty cell where the screen shows `-` | Fixed |
| NB-E | Reports tabs: round 8 said drop `role="tablist"`, round 10 said restore it | Referred back to the reviewer |
| NB-F | `ops.css` has no focus rule | Open |

### Storefront, round 10 (VERDICT: NO)

| # | Finding | State |
| --- | --- | --- |
| B1 | Deep-linked product add threw `UndefinedFunctionError`: the `Link` sat inside `{%if}`, so the module never entered the bundle | Fixed, with a cold-load test |
| B2 | Toast covered 42px of the fixed buy bar | Fixed, with a test |
| B3 | `header` kept its own padding after `.bar` arrived: wordmark off the page grid, header height cliff at 640px | Fixed |

### Earlier rounds

Storefront: `:visited` outranking `.primary`; two products shipping the identical
illustration; a 128px basket name column; `non-scaling-stroke` washing out every
thumbnail, then a media-query cliff that missed the 169px tier; a star underline rule that
was inert because a flex item cannot escape an ancestor's decoration; five opacity values
where two were claimed; sticky offsets that predated the sticky header.

Ops: a "Delisted" filter showing listed products; a dispatch screen with no address
because the profile read was scoped to the customer; an audit trail keyed to an id no page
read, then dated from the clock while the seeds backdated the order; a refunded order
still offering to be shipped; a CSV writing the literal `false`; shipment vocabulary that
contradicted itself in three places.

## Verification

153 ExUnit, 73 Playwright. `mix format --check-formatted` clean, and
`mix compile --force --warnings-as-errors` clean in both `dev` and `test`.

That last claim was false from round 19 until round 20 caught it. It had been written from
an incremental compile, which does not re-check what it does not rebuild. A cold compile is
the only one that means anything here, and it is the one CI runs.

Three fixes were confirmed by reinstating the defect and watching the test fail: the audit
trail dating, the delisted CSV export, and the trail ordering under UUIDv7. The second
attempt at that CSV test passed with the bug reinstated, because no delisted product
existed at that point in the run and the loop body never executed.
