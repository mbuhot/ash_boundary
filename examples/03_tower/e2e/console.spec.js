const { test, expect } = require("@playwright/test");
const {
  SHOP,
  OPS,
  SHOP_PAGES,
  OPS_PAGES,
  buy,
  contrast,
  money,
  mounted,
  openSection,
  orderReference,
  signIn,
  uniqueSuffix,
  uniqueTracking,
  visit,
} = require("./support");


// Fulfilment happens on the order record now, not inline in the shipments table.
async function openOrder(page, reference) {
  await page.getByRole("link", { name: reference }).first().click();
  await mounted(page, OPS_PAGES.order);
}

async function sendOrder(page, carrier, tracking) {
  await page.getByLabel("Carrier").selectOption(carrier);
  await page.getByLabel("Tracking number").fill(tracking);
  await page.getByRole("button", { name: "Book a label" }).click();
  await expect(page.getByRole("button", { name: "Mark on its way" })).toBeVisible();
}

test.describe("getting in", () => {
  test("a request with no session is sent to sign in", async ({ page }) => {
    await visit(page, `${OPS}/ops`, OPS_PAGES.signIn);

    await expect(page).toHaveURL(`${OPS}/ops/sign-in`);
    await expect(page.getByRole("heading", { name: "Sign in" })).toBeVisible();
  });

  test("the sign-in page offers staff roles and not the customer role", async ({ page }) => {
    await visit(page, `${OPS}/ops/sign-in`, OPS_PAGES.signIn);

    const roles = await page.getByLabel("Role").locator("option").allTextContents();
    expect(roles).toContain("Analyst");
    expect(roles).not.toContain("Customer");
  });

  test("a name of spaces is refused rather than recorded as nobody", async ({ page }) => {
    await visit(page, `${OPS}/ops/sign-in`, OPS_PAGES.signIn);
    await page.getByLabel("Your name").fill("   ");
    await page.getByLabel("Role").selectOption("analyst");
    await page.getByRole("button", { name: "Sign in" }).click();

    await expect(page.locator(".banner.problem")).toContainText("recorded against");
    await expect(page).toHaveURL(`${OPS}/ops/sign-in`);
  });
});

test.describe("what each role may open", () => {
  test("the navigation offers only the sections the role may open", async ({ page }) => {
    await signIn(page, "analyst");
    await expect(page.locator("nav")).toContainText("Reports");
    await expect(page.locator("nav")).not.toContainText("Catalog");

    await signIn(page, "admin");
    for (const section of ["Catalog", "Promotions", "Shipments", "Refunds", "Reports"]) {
      await expect(page.locator("nav")).toContainText(section);
    }
  });

  test("a role is refused a section it may not open", async ({ page }) => {
    await signIn(page, "analyst");

    expect((await page.request.get(`${OPS}/ops/catalog`)).status()).toBe(403);
    expect((await page.request.get(`${OPS}/ops/refunds`)).status()).toBe(403);
    expect((await page.request.get(`${OPS}/ops/reports`)).status()).toBe(200);
  });
});

test.describe("running the shop", () => {
  test("a catalog manager lists a product and the storefront sells it", async ({ page }) => {
    const name = `Cable tidy ${uniqueSuffix()}`;
    await signIn(page, "catalog_manager");
    await openSection(page, "catalog");
    await page.getByRole("link", { name: "List a product" }).click();
    await mounted(page, OPS_PAGES.newProduct);

    await page.getByLabel("Name", { exact: true }).fill(name);
    await page.getByLabel("Brand").fill("Meridian");
    await page.getByLabel("SKU").fill(`MRD-${uniqueSuffix()}`);
    await page.getByLabel("Category").selectOption("accessories");
    await page.getByLabel("Illustration").selectOption("cables");
    await page.getByLabel("One-line summary").fill("Six clips and some adhesive.");
    await page.getByLabel("Description").fill("Keeps the cables off the floor.");
    await page.getByLabel("Specifications").fill("Clips: 6\nAdhesive: 3M");
    await page.getByLabel("In the box").fill("Six clips\nAdhesive pads");
    await page.getByLabel("Price", { exact: true }).fill("18.00");
    await page.getByLabel("Stock on hand").fill("40");
    await page.getByLabel("Warranty in months").fill("24");
    await page.getByRole("button", { name: "Add product" }).click();
    await mounted(page, OPS_PAGES.product);

    // Listing lands on the record it just created.
    await expect(page.getByRole("heading", { name })).toBeVisible();
    await expect(page.locator("dl.facts")).toContainText("$18.00");

    await visit(page, SHOP, SHOP_PAGES.products);
    await expect(page.locator(".card", { hasText: name })).toContainText("$18.00");

    // A product nobody has bought yet says so rather than showing an empty star row.
    await expect(page.locator(".card", { hasText: name }).locator(".rating")).toHaveText(
      "Not reviewed yet",
    );

    // Everything ops entered renders on the storefront.
    await page.locator(".card-name", { hasText: name }).click();
    await mounted(page, SHOP_PAGES.product);
    await expect(page.locator("dl.specs")).toContainText("Clips");
    await expect(page.locator("ul.plain")).toContainText("Adhesive pads");
    await expect(page.locator(".buybox")).toContainText("Meridian");
    await expect(
      page.getByText("No reviews yet. Reviews open once your order arrives."),
    ).toBeVisible();
  });

  test("a pricing manager announces a code-gated promotion and withdraws it", async ({ page }) => {
    const code = `SPRING${uniqueSuffix()}`.replace(/-/g, "");
    await signIn(page, "pricing_manager");
    await openSection(page, "promotions");

    await page.getByRole("link", { name: "Create a promotion" }).click();
    await mounted(page, OPS_PAGES.newPromotion);

    await page.getByLabel("Code", { exact: true }).fill(code);
    await page.getByLabel("Category").selectOption("lighting");
    await page.getByLabel("Percent off").fill("15");
    await page.getByLabel("Days").fill("7");
    await page.getByLabel("Only applies when the shopper types the code").check();
    // Starting a sale is reviewed before it goes live.
    await page.getByRole("button", { name: "Review promotion" }).click();
    await expect(page.locator(".review")).toContainText("15% off every Lighting product");
    await expect(page.locator(".review")).toContainText("for shoppers who type the code");

    await page.getByRole("button", { name: "Yes, start it now" }).click();
    await mounted(page, OPS_PAGES.promotions);

    const listed = page.locator("table").first();
    const row = listed.locator("tr", { hasText: code });
    await expect(row).toContainText("15% off");
    await expect(row).toContainText("needs the code");
    await expect(row).toContainText("Running");

    // Withdrawing asks first, in a row of its own so the table does not reflow.
    const confirm = listed.locator(".confirm.wide");
    await row.getByRole("button", { name: "Withdraw" }).click();
    await expect(confirm).toContainText(`Withdraw ${code}?`);
    await expect(confirm).toContainText("creating it again");
    await confirm.getByRole("button", { name: "Cancel" }).click();
    await expect(confirm).toHaveCount(0);
    await expect(row).toContainText("15% off");

    await row.getByRole("button", { name: "Withdraw" }).click();
    await confirm.getByRole("button", { name: "Yes, withdraw" }).click();

    await expect(listed.locator("tr", { hasText: code })).toHaveCount(0);
    await expect(page.locator(".banner.notice")).toContainText(`${code} withdrawn`);

    // The promotion is gone from the table and kept in the trail.
    const trail = page.locator("table").last().locator("tr", { hasText: code });
    await expect(trail.filter({ hasText: "Created" })).toHaveCount(1);
    await expect(trail.filter({ hasText: "Withdrawn" })).toContainText("Marcus Doyle");
  });

  test("going back from the promotion review keeps what was typed", async ({ page }) => {
    const code = `AUTUMN${uniqueSuffix()}`.replace(/-/g, "");
    await signIn(page, "pricing_manager");
    await visit(page, `${OPS}/ops/promotions/new`, OPS_PAGES.newPromotion);

    await page.getByLabel("Code", { exact: true }).fill(code);
    await page.getByLabel("Category").selectOption("displays");
    await page.getByLabel("Percent off").fill("35");
    await page.getByLabel("Days").fill("14");
    await page.getByLabel("Only applies when the shopper types the code").check();
    await page.getByRole("button", { name: "Review promotion" }).click();
    await expect(page.getByRole("button", { name: "Yes, start it now" })).toBeVisible();

    await page.getByRole("button", { name: "Back to the form" }).click();

    await expect(page.getByLabel("Code", { exact: true })).toHaveValue(code);
    await expect(page.getByLabel("Category")).toHaveValue("displays");
    await expect(page.getByLabel("Percent off")).toHaveValue("35");
    await expect(page.getByLabel("Days")).toHaveValue("14");
    await expect(
      page.getByLabel("Only applies when the shopper types the code"),
    ).toBeChecked();
  });

  test("a shipping coordinator sends a paid order and walks it to delivered", async ({
    page,
    browser,
  }) => {
    const shopper = await browser.newPage();
    await buy(shopper, ["Clearfield Fold 15 portable monitor"]);
    const order = await orderReference(shopper);
    await shopper.close();

    const tracking = uniqueTracking();
    await signIn(page, "shipping_coordinator");
    await openSection(page, "shipments");
    await openOrder(page, order);

    await sendOrder(page, "Parcel co", tracking);
    await expect(page.locator("dl.facts").last()).toContainText(tracking);

    // The record keeps what was done to it.
    await expect(page.getByRole("cell", { name: "Label made" })).toBeVisible();

    await page.getByRole("button", { name: "Mark on its way" }).click();
    await expect(page.getByRole("button", { name: "Mark delivered" })).toBeVisible();

    await page.getByRole("button", { name: "Mark delivered" }).click();
    await expect(page.locator(".banner.notice")).toContainText("delivered");

    await openSection(page, "shipments");
    await expect(page.locator("tr", { hasText: tracking })).toContainText("Delivered");
  });

  test("a customer's refund request is raised once delivered, then approved", async ({
    page,
    browser,
  }) => {
    const reason = `It arrived bent ${uniqueSuffix()}`;
    const tracking = uniqueTracking();

    const shopper = await browser.newPage();
    await buy(shopper, ["Lumen Arc desk lamp"]);
    const order = await orderReference(shopper);

    // Fulfilment walks that order to delivered, which is what opens refunds and reviews.
    await signIn(page, "shipping_coordinator");
    await openSection(page, "shipments");
    await openOrder(page, order);
    await sendOrder(page, "Southbound freight", tracking);
    await page.getByRole("button", { name: "Mark on its way" }).click();
    await page.getByRole("button", { name: "Mark delivered" }).click();
    await expect(page.locator(".banner.notice")).toContainText("delivered");

    // Now the customer can ask for their money back.
    await shopper.reload();
    await mounted(shopper, SHOP_PAGES.order);
    await shopper.getByLabel("Tell us what happened").fill(reason);
    await shopper.getByRole("button", { name: "Request a refund" }).click();
    await expect(shopper.locator(".pending")).toContainText("pending");

    // The queue names the amount, and the order asks before the money moves.
    await signIn(page, "returns_handler");
    await openSection(page, "refunds");
    await expect(page.locator("tr", { hasText: reason })).toContainText("$110.00");
    await openOrder(page, order);

    await page.getByRole("button", { name: "Refund $110.00" }).click();
    await expect(page.locator(".confirm")).toContainText("cannot be undone");

    await page.getByLabel("What to tell them").fill("Sorry about that.");
    await page.getByRole("button", { name: "Yes, refund it" }).click();
    await expect(page.locator(".banner.notice")).toContainText("Refunded");

    await openSection(page, "refunds");
    await expect(page.locator("tr", { hasText: reason })).toHaveCount(0);

    await shopper.reload();
    await mounted(shopper, SHOP_PAGES.order);
    await expect(shopper.locator(".notice")).toContainText("approved");
    await expect(shopper.locator(".summary")).toContainText("$110.00");
    await shopper.close();
  });

  test("a catalog manager reprices a product and the storefront follows", async ({ page }) => {
    const name = `Riser ${uniqueSuffix()}`;
    await signIn(page, "catalog_manager");
    await openSection(page, "catalog");
    await page.getByRole("link", { name: "List a product" }).click();
    await mounted(page, OPS_PAGES.newProduct);

    await page.getByLabel("Name", { exact: true }).fill(name);
    await page.getByLabel("Brand").fill("Meridian");
    await page.getByLabel("SKU").fill(`MRD-${uniqueSuffix()}`);
    await page.getByLabel("Category").selectOption("accessories");
    await page.getByLabel("Illustration").selectOption("cables");
    await page.getByLabel("One-line summary").fill("A stand for a laptop.");
    await page.getByLabel("Description").fill("Lifts the screen to eye level.");
    await page.getByLabel("Price", { exact: true }).fill("95.00");
    await page.getByLabel("Stock on hand").fill("10");
    await page.getByLabel("Warranty in months").fill("24");
    await page.getByRole("button", { name: "Add product" }).click();
    await mounted(page, OPS_PAGES.product);
    await expect(page.locator("dl.facts")).toContainText("$95.00");

    await page.getByLabel("New price").fill("79.00");
    await page.getByRole("button", { name: "Save price" }).click();
    await expect(page.locator(".banner.notice")).toContainText("Price saved");
    await expect(page.locator("dl.facts")).toContainText("$79.00");

    await visit(page, SHOP, SHOP_PAGES.products);
    await expect(page.locator(".card", { hasText: name })).toContainText("$79.00");
  });

  test("an analyst reads the reports", async ({ page }) => {
    await signIn(page, "analyst");
    await openSection(page, "reports");

    // Each report is a tab, and the page opens on what is selling.
    await expect(page.getByRole("button", { name: "What is selling" })).toHaveAttribute(
      "aria-pressed",
      "true",
    );

    // The totals row is computed in SQL over the same rows the table lists.
    const sales = page.locator("table").first();
    const revenue = async () =>
      Number((await sales.locator("tfoot .price").last().innerText()).replace(/[^0-9.]/g, ""));

    const everything = await revenue();
    expect(everything).toBeGreaterThan(0);

    await page.getByLabel("Period").selectOption("7");
    await expect(page.getByLabel("Period")).toHaveValue("7");
    await expect.poll(revenue, "the period never reached the figures").toBeLessThan(everything);

    // Delivery time is period-sensitive too, so it says which period it is showing.
    await page.getByRole("button", { name: "Delivery time" }).click();
    await expect(page.getByRole("columnheader", { name: "Deliveries" })).toBeVisible();
    await expect(page.getByLabel("Period")).toHaveValue("7");
    await expect(page.locator(".toolbar .meta")).toContainText("Delivered orders only");

    // Refunds by standing is not, so it offers no period at all.
    await page.getByRole("button", { name: "Refunds by standing" }).click();
    await expect(page.getByLabel("Period")).toHaveCount(0);
    await expect(page.getByRole("columnheader", { name: "Refund rate" })).toBeVisible();
  });
  test("delisting takes a product off the storefront and the filter finds it", async ({ page }) => {
    const name = `Shelf ${uniqueSuffix()}`;
    await signIn(page, "catalog_manager");
    await openSection(page, "catalog");
    await page.getByRole("link", { name: "List a product" }).click();
    await mounted(page, OPS_PAGES.newProduct);

    await page.getByLabel("Name", { exact: true }).fill(name);
    await page.getByLabel("Brand").fill("Meridian");
    await page.getByLabel("SKU").fill(`MRD-${uniqueSuffix()}`);
    await page.getByLabel("Category").selectOption("accessories");
    await page.getByLabel("Illustration").selectOption("cables");
    await page.getByLabel("One-line summary").fill("A shelf.");
    await page.getByLabel("Description").fill("It holds things up.");
    await page.getByLabel("Price", { exact: true }).fill("40.00");
    await page.getByLabel("Stock on hand").fill("5");
    await page.getByLabel("Warranty in months").fill("12");
    await page.getByRole("button", { name: "Add product" }).click();
    await mounted(page, OPS_PAGES.product);

    // Delisting asks first, and says what it will and will not affect.
    await page.getByRole("button", { name: "Delist this product" }).click();
    await expect(page.getByText("Orders already placed for it are not affected")).toBeVisible();
    await page.getByRole("button", { name: "Yes, delist it" }).click();
    await expect(page.getByRole("button", { name: "List it again" })).toBeVisible();

    // A product nobody can buy is not priced as though they could.
    await expect(page.locator("dl.facts")).toContainText("Not on sale");

    await visit(page, SHOP, SHOP_PAGES.products);
    await expect(page.locator(".card", { hasText: name })).toHaveCount(0);

    // The filter shows what it says it shows.
    await visit(page, `${OPS}/ops/catalog`, OPS_PAGES.catalog);
    await page.getByLabel("Showing").selectOption("delisted");
    await expect(page.locator("tbody tr", { hasText: name })).toBeVisible();
    const rows = page.locator("tbody tr");
    await expect(rows).toHaveCount(await rows.filter({ hasText: "Delisted" }).count());

    // And the export of that view says the same, rather than a boolean.
    const csv = await page.request.get(`${OPS}/ops/catalog/export.csv?showing=delisted&search=`);
    const exported = (await csv.text()).trim().split("\r\n").slice(1);

    expect(exported.length).toBeGreaterThan(0);

    for (const row of exported) {
      expect(row).toContain(",Not on sale,");
      expect(row.endsWith(",Delisted")).toBe(true);
      expect(row).not.toContain(",false,");
    }
  });

  test("the catalog sorts, pages and exports", async ({ page }) => {
    await signIn(page, "catalog_manager");
    await openSection(page, "catalog");

    // A page holds ten, and the count is of everything the filter leaves.
    const rows = page.locator("tbody tr");
    await expect(rows).toHaveCount(10);

    const heading = page.locator("h2", { hasText: "Products" });
    const total = Number((await heading.locator(".meta").innerText()).match(/\d+/)[0]);
    const pages = Math.ceil(total / 10);
    expect(pages).toBeGreaterThan(1);
    await expect(page.locator(".pages .meta")).toHaveText(`Page 1 of ${pages}`);

    await page.locator(".pages").getByRole("button", { name: "Next" }).click();
    await expect(page.locator(".pages .meta")).toHaveText(`Page 2 of ${pages}`);
    await expect(rows).toHaveCount(pages === 2 ? total - 10 : 10);

    // Sorting is done by the database over everything, not by the page over ten rows.
    await page.getByRole("button", { name: "Price" }).click();
    await expect(page.locator("th", { hasText: "Price" })).toHaveAttribute(
      "aria-sort",
      "ascending",
    );
    await expect(page.locator(".pages .meta")).toHaveText("Page 1 of 2");
    const cheapest = await money(rows.first().locator("td").nth(3));

    await page.getByRole("button", { name: "Price" }).click();
    await expect(page.locator("th", { hasText: "Price" })).toHaveAttribute(
      "aria-sort",
      "descending",
    );
    const dearest = await money(rows.first().locator("td").nth(3));
    expect(dearest).toBeGreaterThan(cheapest);

    // The export is of what the index is showing, so its link carries the filter.
    const href = await page.getByRole("link", { name: "Export CSV" }).getAttribute("href");
    expect(href).toContain("showing=listed");

    // Fetched with the session the page holds, so the policy applies as it would to a click.
    const response = await page.request.get(`${OPS}${href}`);
    expect(response.status()).toBe(200);
    expect(response.headers()["content-type"]).toContain("text/csv");
    expect(response.headers()["content-disposition"]).toContain("catalog.csv");

    // The export carries every row, not the ten on screen.
    const csv = (await response.text()).trim().split("\r\n");
    expect(csv[0]).toBe("Product,SKU,Category,Price,Selling at,Stock,State");
    expect(csv).toHaveLength(total + 1);
  });

  test("the shipments and refunds indexes page and search in the database", async ({ page }) => {
    await signIn(page, "admin");
    await openSection(page, "shipments");

    // The count sits with the table it counts, not in the toolbar.
    const sentHeading = page.locator("h2", { hasText: "Sent" });
    const sentRows = page.locator("h2:has-text('Sent') + .scroller tbody tr");
    const total = Number((await sentHeading.locator(".meta").innerText()).match(/\d+/)[0]);
    expect(total).toBeGreaterThan(15);
    await expect(sentRows).toHaveCount(15);
    await expect(page.locator(".pages .meta")).toHaveText(`Page 1 of ${Math.ceil(total / 15)}`);

    await page.locator(".pages").getByRole("button", { name: "Next" }).click();
    await expect(page.locator(".pages .meta")).toContainText("Page 2");

    // Searching narrows the count, not just the page on screen.
    await page.getByLabel("Search").fill("Ada");
    await page.getByRole("button", { name: "Search" }).click();
    await expect
      .poll(async () => Number((await sentHeading.locator(".meta").innerText()).match(/\d+/)[0]))
      .toBeLessThan(total);

    await openSection(page, "refunds");
    const charges = page.locator("h2", { hasText: "Charges" });
    await expect(charges.locator(".meta")).toContainText("orders");

    const chargeRows = page.locator("h2:has-text('Charges') + .scroller tbody tr");
    const chargeTotal = Number((await charges.locator(".meta").innerText()).match(/\d+/)[0]);
    await expect(chargeRows).toHaveCount(Math.min(chargeTotal, 15));

    if (chargeTotal > 15) {
      await page.locator(".pages").getByRole("button", { name: "Next" }).click();
      await expect(page.locator(".pages .meta")).toContainText("Page 2");
    }

    // Searching reaches both tables, not only the one that pages.
    await page.getByLabel("Search").fill("Ada");
    await page.getByRole("button", { name: "Search" }).click();
    await expect
      .poll(async () => Number((await charges.locator(".meta").innerText()).match(/\d+/)[0]))
      .toBeLessThan(chargeTotal);
  });

  test("the reports export is of the report on screen", async ({ page }) => {
    await signIn(page, "analyst");
    await openSection(page, "reports");

    const link = page.getByRole("link", { name: "Export CSV" });
    await expect(link).toHaveAttribute("href", /report=selling/);

    const selling = await page.request.get(`${OPS}${await link.getAttribute("href")}`);
    expect(selling.status()).toBe(200);
    expect((await selling.text()).split("\r\n")[0]).toBe(
      "Product,Category,Units,Orders containing,Revenue",
    );

    // Each tab exports its own table, and the period travels with it.
    await page.getByRole("button", { name: "Delivery time" }).click();
    await expect(link).toHaveAttribute("href", /report=delivery/);

    const delivery = await page.request.get(`${OPS}${await link.getAttribute("href")}`);
    expect((await delivery.text()).split("\r\n")[0]).toBe(
      "Category,Deliveries,Average working days to deliver",
    );

    await page.getByRole("button", { name: "Refunds by standing" }).click();
    await expect(link).toHaveAttribute("href", /report=refunds/);

    const refunds = await page.request.get(`${OPS}${await link.getAttribute("href")}`);
    expect((await refunds.text()).split("\r\n")[0]).toBe(
      "Standing,Customers,\"Of those, refunded\",Refund rate",
    );

    // And the figures read as the screen does, not as the database stores them.
    expect((await refunds.text()).split("\r\n")[1]).toMatch(/^(VIP|Standard),\d+,\d+,\d+%$/);
  });

  test("an export is written as it is read, not built whole", async ({ page }) => {
    await signIn(page, "catalog_manager");

    const asked = await page.request.get(`${OPS}/ops/catalog/export.csv`);

    expect(asked.status()).toBe(200);
    expect(asked.headers()["content-type"]).toContain("text/csv");

    // A chunked response carries no length, because the length is not known when it starts.
    expect(asked.headers()["content-length"]).toBeUndefined();

    const lines = (await asked.text()).trim().split("\r\n");
    expect(lines[0]).toBe("Product,SKU,Category,Price,Selling at,Stock,State");
    expect(lines.length).toBeGreaterThan(1);
  });

  test("a search carrying a control character narrows, rather than dying", async ({ page }) => {
    await signIn(page, "catalog_manager");
    await openSection(page, "catalog");

    await page.getByLabel("Search").focus();
    await page.keyboard.insertText("cable\u0000");
    await page.getByRole("button", { name: "Search" }).click();

    await expect(page.locator("tbody tr").first()).toBeVisible();
    await expect(page.locator("h2")).toContainText("product");

    // The export takes the same text, and finishes the file it started.
    const asked = await page.request.get(
      `${OPS}/ops/catalog/export.csv?search=${encodeURIComponent("cable\u0000")}&showing=listed`,
    );

    expect(asked.status()).toBe(200);
    const lines = (await asked.text()).trim().split("\r\n");
    expect(lines[0]).toBe("Product,SKU,Category,Price,Selling at,Stock,State");
    expect(lines.length).toBeGreaterThan(1);
  });

  test("an export the console does not offer is refused, not served", async ({ page }) => {
    await signIn(page, "analyst");
    await openSection(page, "reports");

    for (const asked of ["bogus", "../../etc/passwd", "selling%0d%0aX-Injected:%20yes"]) {
      const refused = await page.request.get(
        `${OPS}/ops/reports/export.csv?report=${asked}&period=0`,
      );

      expect(refused.status(), `report=${asked}`).toBe(404);
      expect(refused.headers()["content-disposition"]).toBeUndefined();
      expect(refused.headers()["content-type"]).toContain("text/html");
    }
  });

  test("an export asked for a period the console does not offer is still a CSV", async ({
    page,
  }) => {
    await signIn(page, "analyst");
    await openSection(page, "reports");

    for (const period of ["2147483647", "9223372036854775807", "99999999999999999999", "-1"]) {
      const asked = await page.request.get(
        `${OPS}/ops/reports/export.csv?report=selling&period=${period}`,
      );

      expect(asked.status(), `period=${period}`).toBe(200);
      expect(asked.headers()["content-type"], `period=${period}`).toContain("text/csv");
      expect((await asked.text()).split("\r\n")[0]).toBe(
        "Product,Category,Units,Orders containing,Revenue",
      );
    }
  });

  test("order lines are a report on screen, and export for the period on screen", async ({
    page,
  }) => {
    await signIn(page, "analyst");
    await openSection(page, "reports");

    await page.getByRole("button", { name: "Order lines" }).click();
    const rows = page.locator("#report tbody tr");
    await expect(rows.first()).toBeVisible();

    const shown = await rows.count();
    const note = await page.locator("#report .meta").last().innerText();
    const total = Number(note.match(/of (\d+)/)[1]);
    expect(shown).toBeLessThanOrEqual(total);

    const link = page.getByRole("link", { name: "Export CSV" });
    await expect(link).toHaveAttribute("href", /report=order-lines&period=0/);

    const everything = await page.request.get(`${OPS}${await link.getAttribute("href")}`);
    expect(everything.status()).toBe(200);

    const lines = (await everything.text()).trim().split("\r\n");
    expect(lines[0]).toBe(
      "Order,Placed,Customer,Product,Category,Quantity,Unit price,Line total,Carrier,Tracking,Delivered",
    );
    expect(lines.length - 1).toBe(total);

    // The order is named the way every other console screen names it.
    expect(lines[1].split(",")[0]).toMatch(/^TWR-\d{5}$/);
    const named = rows.first().locator("td.reference").getByRole("link");
    await expect(named).toHaveText(/^TWR-\d{5}$/);

    // An analyst may read the figures without reading who bought them.
    expect(lines[1].split(",")[2]).toBe("Withheld");

    // The period travels with the export, so it holds no more than the report says.
    await page.getByLabel("Period").selectOption("7");
    await expect(link).toHaveAttribute("href", /period=7/);

    const week = await page.request.get(`${OPS}${await link.getAttribute("href")}`);
    const weekLines = (await week.text()).trim().split("\r\n");
    expect(weekLines.length).toBeLessThan(lines.length);

    // The link leads to the order it names, rather than to another one.
    await page.getByLabel("Period").selectOption("0");
    await expect(link).toHaveAttribute("href", /period=0/);

    const reference = await named.innerText();
    await named.click();
    await mounted(page, OPS_PAGES.order);
    await expect(page.getByRole("heading", { name: reference })).toBeVisible();
  });

  test("an order's trail agrees with the date the order says it was placed", async ({ page }) => {
    await signIn(page, "shipping_coordinator");
    await openSection(page, "shipments");

    // A seeded order, which was backdated after its trail was written. An order bought
    // during this run would agree by accident, because both dates would be today.
    await page.locator("table").last().locator("tbody tr").first().getByRole("link").click();
    await mounted(page, OPS_PAGES.order);

    const placed = (await page.locator(".lede").first().innerText()).match(/placed (.+)$/)[1];
    const trail = page.locator("tr", { hasText: "Placed" }).last();

    await expect(trail).toContainText(placed);
    await expect(page.locator("tr", { hasText: "Charged" }).last()).toContainText(placed);

    // And the trail runs in the order the events happened.
    const dates = await page
      .locator("h2:has-text('What has been done to it') + .scroller tbody tr td:nth-child(1)")
      .allInnerTexts();
    const times = dates.map((d) => Date.parse(d.replace(" UTC", " GMT")));

    expect(times.length).toBeGreaterThan(1);
    expect(times).toEqual([...times].sort((a, b) => b - a));
  });

  test("a duplicate SKU is refused in the operator's words", async ({ page }) => {
    await signIn(page, "catalog_manager");
    await openSection(page, "catalog");
    await page.getByRole("link", { name: "List a product" }).click();
    await mounted(page, OPS_PAGES.newProduct);

    await page.getByLabel("Name", { exact: true }).fill(`Clash ${uniqueSuffix()}`);
    await page.getByLabel("Brand").fill("Meridian");
    await page.getByLabel("SKU").fill("LMN-ARC");
    await page.getByLabel("Category").selectOption("lighting");
    await page.getByLabel("Illustration").selectOption("lighting");
    await page.getByLabel("One-line summary").fill("A clash.");
    await page.getByLabel("Description").fill("Shares a code with the desk lamp.");
    await page.getByLabel("Price", { exact: true }).fill("40.00");
    await page.getByLabel("Stock on hand").fill("5");
    await page.getByLabel("Warranty in months").fill("12");
    await page.getByRole("button", { name: "Add product" }).click();

    await expect(page.locator(".banner.problem")).toContainText("SKU has already been taken");
  });

  test("the dispatch screen names where the parcel goes", async ({ page, browser }) => {
    const shopper = await browser.newPage();
    await buy(shopper, ["Meridian Dock 8"]);
    const order = await orderReference(shopper);
    await shopper.close();

    await signIn(page, "shipping_coordinator");
    await openSection(page, "shipments");
    await openOrder(page, order);

    // A staff role reads the delivery details through an action written for it, not
    // through the customer's own profile read.
    const delivery = page.locator("dl.facts").nth(1);
    await expect(delivery).toContainText("Buyer ");
    await expect(delivery).toContainText("5 Delivery Drive");
    await expect(page.getByRole("button", { name: "Book a label" })).toBeVisible();
  });

  test("the record says who did it, not only which role", async ({ page, browser }) => {
    const shopper = await browser.newPage();
    await buy(shopper, ["Clearfield 27 4K monitor"]);
    const order = await orderReference(shopper);
    await shopper.close();

    await signIn(page, "shipping_coordinator");
    await openSection(page, "shipments");
    await openOrder(page, order);
    await sendOrder(page, "Parcel co", uniqueTracking());

    const entry = page.locator("tr", { hasText: "Label made" }).last();
    await expect(entry).toContainText("Tom Farrell");
    await expect(entry).toContainText("Shipping coordinator");
  });

  test("a button that destroys something stays readable under the pointer", async ({ page }) => {
    await signIn(page, "catalog_manager");
    await openSection(page, "catalog");
    await page.getByRole("link").filter({ hasText: "Meridian 87" }).click();
    await mounted(page, OPS_PAGES.product);

    await page.getByRole("button", { name: "Delist this product" }).click();
    const destroy = page.getByRole("button", { name: "Yes, delist it" });

    await destroy.hover();
    expect(await contrast(destroy)).toBeGreaterThan(4.5);
  });
});

test.describe("leaving", () => {
  test("signing out forgets the session", async ({ page }) => {
    await signIn(page, "analyst");
    await expect(page.locator(".whoami")).toContainText("Ken Ibori");
    await expect(page.locator(".whoami")).toContainText("Analyst");

    await page.getByRole("link", { name: "Sign out" }).click();
    await mounted(page, OPS_PAGES.signOut);

    await visit(page, `${OPS}/ops/reports`, OPS_PAGES.signIn);
    await expect(page).toHaveURL(`${OPS}/ops/sign-in`);
  });
});
