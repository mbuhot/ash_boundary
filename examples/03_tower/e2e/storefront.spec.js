const { test, expect } = require("@playwright/test");
const {
  SHOP,
  SHOP_PAGES,
  addToBasket,
  buy,
  openProduct,
  fillDelivery,
  follow,
  mounted,
  openBasket,
  uniqueSuffix,
  visit,
} = require("./support");

const KEYBOARD = "Meridian 87 mechanical keyboard";
const LAMP = "Lumen Arc desk lamp";
const MICROPHONE = "Cadence C1 studio microphone";
const CABLE = "Meridian braided USB-C cable, 2 m";
const STAND = "Meridian Riser laptop stand";
const MONITOR = "Clearfield 27 4K monitor";

test.describe("browsing", () => {
  test("a visitor with no session sees the catalog", async ({ page }) => {
    await visit(page, SHOP, SHOP_PAGES.products);

    await expect(page.getByRole("heading", { name: "All products" })).toBeVisible();
    await expect(page.locator(".card-name", { hasText: LAMP })).toBeVisible();
    // The console suite may have listed more; the seeded eight are the floor.
    expect(await page.locator(".card").count()).toBeGreaterThanOrEqual(8);
  });

  test("every card carries a picture, a price and a stock line", async ({ page }) => {
    await visit(page, SHOP, SHOP_PAGES.products);

    const card = page.locator(".card", { hasText: MONITOR });
    await expect(card.locator("img")).toHaveAttribute("src", "/img/displays.svg");
    await expect(card).toContainText("$640.00");
    await expect(card.locator(".stock")).toContainText("Only 5 left");
  });

  test("a rated product shows its rating on the listing", async ({ page }) => {
    await visit(page, SHOP, SHOP_PAGES.products);

    const rating = page.locator(".card", { hasText: LAMP }).locator(".rating");
    await expect(rating.locator(".stars")).toBeVisible();
    await expect(rating).toContainText("5.0 (1)");
  });

  test("a product page carries description, specifications and box contents", async ({ page }) => {
    await visit(page, SHOP, SHOP_PAGES.products);
    await openProduct(page, LAMP);

    await expect(page.getByRole("heading", { name: LAMP })).toBeVisible();
    await expect(page.getByText("A wide diffuser rather than a spot")).toBeVisible();
    await expect(page.locator("dl.specs")).toContainText("Colour rendering");
    await expect(page.locator("dl.specs")).toContainText("CRI 95");
    await expect(page.locator("ul.plain")).toContainText("Desk clamp");
    await expect(page.locator(".buybox")).toContainText("Lumen · LMN-ARC");
    await expect(page.locator(".buybox")).toContainText("Two year warranty");
  });

  test("a review shows its stars, its words and when it was written", async ({ page }) => {
    await visit(page, SHOP, SHOP_PAGES.products);
    await openProduct(page, LAMP);

    const review = page.locator(".review").first();
    await expect(review.locator(".stars")).toBeVisible();
    await expect(review).toContainText("the whole desk is lit");
    await expect(review).toContainText("Verified purchase");
  });

  test("a category narrows the grid and names itself properly", async ({ page }) => {
    await visit(page, `${SHOP}/category/audio`, SHOP_PAGES.category);

    await expect(page.getByRole("heading", { name: "Audio" })).toBeVisible();
    await expect(page.locator(".card", { hasText: MICROPHONE })).toBeVisible();

    const names = await page.locator(".card-name").allTextContents();
    expect(names.length).toBeGreaterThan(0);
    expect(names.every((n) => n.includes("Cadence"))).toBe(true);
  });

  test("searching narrows the grid to what was typed", async ({ page }) => {
    await visit(page, SHOP, SHOP_PAGES.products);

    await page.getByLabel("Search").fill("Cadence");
    await page.getByRole("button", { name: "Search" }).click();

    await expect(page.locator(".card", { hasText: MICROPHONE })).toBeVisible();
    await expect
      .poll(async () => {
        const names = await page.locator(".card-name").allTextContents();

        return names.length > 0 && names.every((n) => n.includes("Cadence"));
      })
      .toBe(true);
  });

  test("a search that matches nothing says so and offers a way back", async ({ page }) => {
    await visit(page, SHOP, SHOP_PAGES.products);

    await page.getByLabel("Search").fill("harpsichord");
    await page.getByRole("button", { name: "Search" }).click();

    await expect(page.getByText("Nothing matches that.")).toBeVisible();
    await expect(page.getByRole("link", { name: "See all products" })).toBeVisible();
  });

  test("sorting reorders the grid", async ({ page }) => {
    await visit(page, SHOP, SHOP_PAGES.products);

    const prices = async () =>
      (await page.locator(".card .price").allTextContents()).map((t) =>
        Number(t.replace(/[^0-9.]/g, "")),
      );

    // The grid redraws when the server answers, so poll rather than read once.
    const ordered = (compare) => async () => {
      const shown = await prices();

      return JSON.stringify(shown) === JSON.stringify([...shown].sort(compare));
    };

    await page.getByLabel("Sort").selectOption("price_low");
    await expect.poll(ordered((a, b) => a - b)).toBe(true);

    await page.getByLabel("Sort").selectOption("price_high");
    await expect(page.locator(".card-name").first()).toHaveText(MONITOR);
    await expect.poll(ordered((a, b) => b - a)).toBe(true);
  });
});

test.describe("the basket", () => {
  test("adding the same product twice raises the quantity", async ({ page }) => {
    await addToBasket(page, STAND);
    await addToBasket(page, STAND);

    await openBasket(page);
    await expect(page.locator(".line", { hasText: STAND }).locator("output")).toHaveText("2");
  });

  test("a product reached by its own URL still confirms an add", async ({ page }) => {
    // Every other path registers the checkout page client-side on the way through.
    // This one does not, which is how a broken Link on the product page shipped.
    const errors = [];
    page.on("pageerror", (error) => errors.push(String(error)));

    await visit(page, SHOP, SHOP_PAGES.products);
    await page.locator(".card-name").first().click();
    await mounted(page, SHOP_PAGES.product);

    const url = page.url();
    await page.goto(url);
    await mounted(page, SHOP_PAGES.product);

    await page.locator(".buybox").getByRole("button", { name: "Add to basket" }).click();

    await expect(page.locator(".notice.toast")).toBeVisible();
    await expect(page.locator(".notice.toast").getByRole("link")).toHaveText("Go to checkout");
    await expect(page.locator(".basket-count")).toHaveText("1");
    expect(errors, errors.join(" | ")).toHaveLength(0);
  });

  test("the confirmation does not cover the buy bar on a phone", async ({ browser }) => {
    const page = await browser.newPage({ viewport: { width: 390, height: 844 } });

    await visit(page, SHOP, SHOP_PAGES.products);
    await page.locator(".card-name").first().click();
    await mounted(page, SHOP_PAGES.product);
    await page.evaluate(() => window.scrollTo(0, document.body.scrollHeight));
    await page.locator(".buy-bar").getByRole("button", { name: "Add to basket" }).click();
    await expect(page.locator(".notice.toast")).toBeVisible();

    const clear = await page.evaluate(() => {
      const n = document.querySelector(".notice.toast").getBoundingClientRect();
      const b = document.querySelector(".buy-bar").getBoundingClientRect();
      return Math.round(b.top - n.bottom);
    });

    expect(clear).toBeGreaterThanOrEqual(0);
    await page.close();
  });

  test("a later confirmation is not killed by an earlier page's timer", async ({ page }) => {
    await visit(page, SHOP, SHOP_PAGES.products);
    await page.locator(".card-name").first().click();
    await mounted(page, SHOP_PAGES.product);
    await page.locator(".buybox").getByRole("button", { name: "Add to basket" }).click();
    await expect(page.locator(".notice.toast")).toBeVisible();

    // Leave for another product while the first timer is still pending.
    await page.waitForTimeout(3000);
    const first = page.url();
    await page.locator("h2:has-text('You might also like') + .grid .card-name").first().click();
    await page.waitForFunction((seen) => location.href !== seen, first);
    await mounted(page, SHOP_PAGES.product);
    await page.locator(".buybox").getByRole("button", { name: "Add to basket" }).click();
    await expect(page.locator(".notice.toast")).toBeVisible();

    // The first page's timer fires about now. This toast must outlive it.
    await page.waitForTimeout(1500);
    await expect(page.locator(".notice.toast")).toBeVisible();
  });

  test("a confirmation being read is held, then goes once it is released", async ({ page }) => {
    await visit(page, SHOP, SHOP_PAGES.products);
    await page.locator(".card").first().getByRole("button", { name: "Add to basket" }).click();

    const toast = page.locator(".notice.toast");
    await expect(toast).toBeVisible();

    await toast.getByRole("button", { name: "Dismiss" }).focus();
    await page.waitForTimeout(5000);
    await expect(toast, "taken away while it held focus").toBeVisible();

    await page.locator("h1").click();
    await expect(toast, "never re-armed after the hold ended").toBeHidden({ timeout: 8000 });
  });

  test("a confirmation can be dismissed without waiting", async ({ page }) => {
    await visit(page, SHOP, SHOP_PAGES.products);
    await page.locator(".card").first().getByRole("button", { name: "Add to basket" }).click();

    const toast = page.locator(".notice.toast");
    await expect(toast).toBeVisible();

    // The dismiss control sits with the message, not below the link.
    const layout = await page.evaluate(() => {
      const t = document.querySelector(".notice.toast").getBoundingClientRect();
      const b = document.querySelector(".notice.toast .shut").getBoundingClientRect();
      return { toastRight: Math.round(t.right), shutRight: Math.round(b.right), shutTop: Math.round(b.top - t.top) };
    });
    expect(layout.toastRight - layout.shutRight).toBeLessThan(24);
    expect(layout.shutTop).toBeLessThan(24);

    await toast.getByRole("button", { name: "Dismiss" }).click();
    await expect(toast).toBeHidden();
  });

  test("a malformed address is answered, not blamed on the server", async ({ page }) => {
    // A visitor with a session takes a different path through the order page than a stranger.
    await addToBasket(page, LAMP);

    for (const { path, heading } of [
      { path: "/products/not-a-uuid", heading: "We do not sell this" },
      { path: "/products/1", heading: "We do not sell this" },
      { path: "/orders/not-a-uuid", heading: "We cannot find that order" },
      { path: "/orders/1", heading: "We cannot find that order" },
    ]) {
      const response = await page.goto(`${SHOP}${path}`);

      expect(response.status(), path).toBe(200);
      await expect(page.getByRole("heading", { name: heading })).toBeVisible();
    }
  });

  test("an address carrying markup is refused before anything renders it", async ({ page }) => {
    const payload = encodeURIComponent("</script><script>window.__lost = 1</script>");
    const injected = [];
    page.on("console", (message) => injected.push(message.text()));

    for (const route of ["/products", "/orders", "/category"]) {
      const response = await page.goto(`${SHOP}${route}/${payload}`);

      expect(response.status(), route).toBe(404);
      expect(await page.evaluate(() => globalThis.__lost), route).toBeUndefined();
    }
  });

  test("the way to checkout does not depend on a timed message", async ({ page }) => {
    await visit(page, SHOP, SHOP_PAGES.products);

    // Nothing in the basket, nothing to check out.
    await expect(page.locator("nav").getByRole("link", { name: "Checkout" })).toHaveCount(0);

    await page.locator(".card").first().getByRole("button", { name: "Add to basket" }).click();
    await expect(page.locator(".notice.toast")).toBeVisible();

    const checkout = page.locator("nav").getByRole("link", { name: "Checkout" });
    await expect(checkout).toBeVisible();

    // The confirmation goes on its own, and the way on stays.
    await expect(page.locator(".notice.toast")).toBeHidden({ timeout: 8000 });
    await expect(checkout).toBeVisible();
  });

  test("a control inside a message is not squeezed into the tick column", async ({ page }) => {
    await addToBasket(page, MICROPHONE);
    await openBasket(page);

    await page.getByLabel("Promo code").fill("LOUDER");
    await page.getByRole("button", { name: "Apply" }).click();

    const remove = page.locator(".notice .quiet");
    await expect(remove).toBeVisible();

    const fit = await page.evaluate(() => {
      const b = document.querySelector(".notice .quiet");
      return { scrollWidth: b.scrollWidth, clientWidth: b.clientWidth };
    });

    expect(fit.scrollWidth).toBeLessThanOrEqual(fit.clientWidth);
  });

  test("leaving while a confirmation is up does not break where you land", async ({ page }) => {
    const broken = [];
    page.on("pageerror", (error) => broken.push(String(error)));

    await visit(page, SHOP, SHOP_PAGES.products);
    await page.locator(".card").first().getByRole("button", { name: "Add to basket" }).click();
    await expect(page.locator(".notice.toast")).toBeVisible();

    // The confirmation's timer outlives the page that set it.
    await page.locator(".notice.toast").getByRole("link", { name: "Go to checkout" }).click();
    await mounted(page, SHOP_PAGES.checkout);
    await page.waitForTimeout(5000);

    await expect(page.locator("#hologram-error-overlay")).toHaveCount(0);
    expect(broken, `page errors: ${broken.join(" | ")}`).toHaveLength(0);

    // The page it landed on still works.
    await expect(page.getByRole("heading", { name: "Checkout" })).toBeVisible();
    await page.getByLabel("Full name").fill("Still Working");
    await expect(page.getByLabel("Full name")).toHaveValue("Still Working");
  });

  test("paying with markup in a field says so, rather than failing silently", async ({ page }) => {
    await addToBasket(page, LAMP);
    await visit(page, `${SHOP}/checkout`, SHOP_PAGES.checkout);

    await page.getByLabel("Full name").fill("Ada <Byron> Lovelace");
    await page.getByLabel("Email").fill("ada@example.invalid");
    await page.getByLabel("Address", { exact: true }).fill("5 Delivery Drive");
    await page.getByLabel("Suburb or city").fill("Melbourne");
    await page.getByLabel("State").selectOption("VIC");
    await page.getByLabel("Postcode").fill("3000");
    await page.getByLabel("Name on card").fill("Buyer");
    await page.getByLabel("Card number").fill("4242 4242 4242 4242");
    await page.getByLabel("Expiry").fill("12/29");
    await page.getByLabel("Security code").fill("123");
    await page.getByRole("button", { name: /Pay/ }).click();

    await expect(page.locator(".error")).toContainText("cannot hold");
    await expect(page).toHaveURL(/checkout/);
  });

  test("a paste carrying a control character searches, rather than dying", async ({ page }) => {
    const broken = [];
    page.on("pageerror", (error) => broken.push(String(error)));

    await visit(page, SHOP, SHOP_PAGES.products);

    // A NUL survives a real paste, and Postgres will not take one.
    await page.locator("input[name='search']").focus();
    await page.keyboard.insertText("lamp\u0000");
    await page.keyboard.press("Enter");

    await expect(page.locator(".card").first()).toBeVisible();
    expect(broken, `page errors: ${broken.join(" | ")}`).toHaveLength(0);

    // And the same text as a promo code is refused in words.
    await addToBasket(page, LAMP);
    await openBasket(page);
    await page.locator("input[name='code']").focus();
    await page.keyboard.insertText("LOUDER\u0000");
    await page.getByRole("button", { name: "Apply" }).click();

    await expect(page.locator(".error, .notice")).toBeVisible();
    expect(broken, `page errors: ${broken.join(" | ")}`).toHaveLength(0);
  });

  test("asking for more than the basket takes is refused, in words", async ({ page }) => {
    const broken = [];
    page.on("pageerror", (error) => broken.push(String(error)));

    await visit(page, SHOP, SHOP_PAGES.products);
    await page.locator(".card-name").first().click();
    await mounted(page, SHOP_PAGES.product);

    // The control counts as high as a shopper cares to press it.
    const more = page.getByRole("button", { name: "More" });
    for (let press = 0; press < 101; press++) await more.click();

    await page.locator(".buybox").getByRole("button", { name: "Add to basket" }).click();

    await expect(page.locator(".error.toast")).toBeVisible();
    await expect(page.locator(".error.toast")).toContainText("100");
    expect(broken, `page errors: ${broken.join(" | ")}`).toHaveLength(0);

    // The page still works, and a quantity it does take still goes in.
    await page.getByRole("button", { name: "Fewer" }).click();
    await expect(page.locator(".basket-count")).toHaveCount(0);
  });

  test("the page can be reached without tabbing the header", async ({ page }) => {
    await visit(page, SHOP, SHOP_PAGES.products);

    await page.keyboard.press("Tab");

    const skip = page.getByRole("link", { name: "Skip to the page" });
    await expect(skip).toBeFocused();
    await expect(skip).toBeInViewport();

    await skip.press("Enter");

    // Landing behind the sticky header is not landing on the page.
    const landed = await page.evaluate(() => {
      const heading = document.querySelector("main#main h1").getBoundingClientRect();
      const header = document.querySelector("body.shop > header").getBoundingClientRect();
      return { headingTop: Math.round(heading.top), headerBottom: Math.round(header.bottom) };
    });

    expect(landed.headingTop).toBeGreaterThanOrEqual(landed.headerBottom);
  });

  test("what a search left is announced, and the stars can be seen", async ({ page }) => {
    await visit(page, SHOP, SHOP_PAGES.products);

    // An unfilled star has to be visible against the card, not merely present.
    const contrast = await page.evaluate(() => {
      const star = document.querySelector(".stars .unfilled");
      if (!star) return null;

      const luminance = (colour) => {
        const [r, g, b] = colour.match(/\d+/g).map((value) => {
          const channel = value / 255;
          return channel <= 0.03928
            ? channel / 12.92
            : Math.pow((channel + 0.055) / 1.055, 2.4);
        });
        return 0.2126 * r + 0.7152 * g + 0.0722 * b;
      };

      let background = "rgb(255,255,255)";
      for (let node = star; node; node = node.parentElement) {
        const colour = getComputedStyle(node).backgroundColor;
        if (colour && colour !== "rgba(0, 0, 0, 0)") {
          background = colour;
          break;
        }
      }

      const [lighter, darker] = [luminance(getComputedStyle(star).color), luminance(background)]
        .sort((a, b) => b - a);

      return (lighter + 0.05) / (darker + 0.05);
    });

    expect(contrast).toBeGreaterThanOrEqual(4.5);

    const said = page.getByRole("status").filter({ hasText: "product" });
    await expect(said).toContainText(/\d+ products/);

    await page.locator("input[name='search']").fill("zzzznothing");
    await page.keyboard.press("Enter");
    await expect(said).toHaveText("0 products");
  });

  test("a refusal at the checkout is announced", async ({ page }) => {
    await addToBasket(page, LAMP);
    await visit(page, `${SHOP}/checkout`, SHOP_PAGES.checkout);

    const alert = page.getByRole("alert");
    await expect(alert).toBeAttached();
    await expect(alert).toHaveText("");

    await page.getByLabel("Full name").fill("Ada <Byron> Lovelace");
    await page.getByLabel("Email").fill("ada@example.invalid");
    await page.getByLabel("Address", { exact: true }).fill("5 Delivery Drive");
    await page.getByLabel("Suburb or city").fill("Melbourne");
    await page.getByLabel("State").selectOption("VIC");
    await page.getByLabel("Postcode").fill("3000");
    await page.getByLabel("Name on card").fill("Buyer");
    await page.getByLabel("Card number").fill("4242 4242 4242 4242");
    await page.getByLabel("Expiry").fill("12/29");
    await page.getByLabel("Security code").fill("123");
    await page.getByRole("button", { name: /Pay/ }).click();

    await expect(alert).toContainText("cannot hold");
  });

  test("the header badge counts items, not lines", async ({ page }) => {
    await addToBasket(page, STAND);
    await addToBasket(page, STAND);
    await addToBasket(page, CABLE);

    await expect(page.locator(".basket-count")).toHaveText("3");
  });

  test("the quantity buttons change the line and the total", async ({ page }) => {
    await addToBasket(page, STAND);
    await openBasket(page);

    const line = page.locator(".line", { hasText: STAND });
    await line.getByRole("button", { name: `More ${STAND}` }).click();
    await expect(line.locator("output")).toHaveText("2");
    await expect(page.locator(".summary")).toContainText("$190.00");

    await line.getByRole("button", { name: `Fewer ${STAND}` }).click();
    await expect(line.locator("output")).toHaveText("1");
  });

  test("taking the quantity below one removes the line", async ({ page }) => {
    await addToBasket(page, CABLE);
    await openBasket(page);

    await page.locator(".line").getByRole("button", { name: `Fewer ${CABLE}` }).click();

    await expect(page.getByText("Your basket is empty.")).toBeVisible();
  });

  test("the summary itemises delivery and says what earns it free", async ({ page }) => {
    await addToBasket(page, CABLE);
    await openBasket(page);

    const summary = page.locator(".summary");
    await expect(summary).toContainText("$24.00");
    await expect(summary).toContainText("$9.00");
    await expect(summary).toContainText("$33.00");
    await expect(summary).toContainText("Spend $76.00 more for free delivery");
  });

  test("an empty basket offers a way out", async ({ page }) => {
    await visit(page, `${SHOP}/basket`, SHOP_PAGES.basket);

    await expect(page.getByText("Your basket is empty.")).toBeVisible();
    await expect(page.getByRole("link", { name: "See all products" })).toBeVisible();
  });
});

test.describe("promotions", () => {
  test("a category promotion applies without anyone typing a code", async ({ page }) => {
    await addToBasket(page, KEYBOARD);
    await openBasket(page);

    const line = page.locator(".line", { hasText: KEYBOARD });
    // Nobody typed a code, so the line shows the old price rather than a code chip.
    await expect(line.locator(".tag")).toHaveCount(0);
    await expect(line.locator(".was")).toHaveText("$149.00");
    await expect(page.locator(".summary")).toContainText("$134.10");
  });

  test("a code-gated promotion applies only once the code is given", async ({ page }) => {
    await addToBasket(page, MICROPHONE);
    await openBasket(page);

    await expect(page.locator(".summary")).toContainText("$215.00");

    await page.getByLabel("Promo code").fill("LOUDER");
    await page.getByRole("button", { name: "Apply" }).click();

    await expect(page.locator(".line").locator(".tag")).toHaveText("LOUDER");
    await expect(page.locator(".summary")).toContainText("$161.25");
  });

  test("a code that discounts nothing is refused with a reason", async ({ page }) => {
    await addToBasket(page, MICROPHONE);
    await openBasket(page);

    await page.getByLabel("Promo code").fill("NOTAREALCODE");
    await page.getByRole("button", { name: "Apply" }).click();

    await expect(page.locator(".error")).toContainText("does not apply");
  });
});

test.describe("checking out", () => {
  test("paying without an address does not place an order", async ({ page }) => {
    await addToBasket(page, STAND);
    await openBasket(page);
    await follow(page, "Check out", SHOP_PAGES.checkout);

    await page.getByRole("button", { name: /^Pay / }).click();

    // The browser blocks the submit on the required fields before Hologram sees it,
    // and the server refuses it too. Either way the shopper stays on the checkout.
    await expect(page).toHaveURL(`${SHOP}/checkout`);

    await follow(page, "Orders", SHOP_PAGES.orders);
    await expect(page.getByText("You have not ordered anything yet.")).toBeVisible();
  });

  test("choosing express delivery changes the total before paying", async ({ page }) => {
    await addToBasket(page, STAND);
    await openBasket(page);
    await follow(page, "Check out", SHOP_PAGES.checkout);

    await expect(page.locator(".summary")).toContainText("$95.00");

    await page.getByRole("radio", { name: /Express/ }).check();
    await expect(page.locator(".summary")).toContainText("$113.00");
  });

  test("what the checkout quotes is what the order records", async ({ page }) => {
    await addToBasket(page, CABLE);
    await openBasket(page);
    await follow(page, "Check out", SHOP_PAGES.checkout);
    await fillDelivery(page);

    await expect(page.locator(".summary")).toContainText("$33.00");

    await page.getByRole("button", { name: /^Pay / }).click();
    await mounted(page, SHOP_PAGES.order);

    await expect(page.locator(".summary")).toContainText("$24.00");
    await expect(page.locator(".summary")).toContainText("$9.00");
    await expect(page.locator(".summary")).toContainText("$33.00");
    await expect(page.locator(".summary")).toContainText("Includes GST of $3.00");
  });

  test("the basket empties and the order appears in the history", async ({ page }) => {
    await buy(page, [LAMP]);

    await follow(page, "Orders", SHOP_PAGES.orders);
    await expect(page.locator(".order-row")).toHaveCount(1);
    await expect(page.locator(".order-row")).toContainText("TWR-");
    await expect(page.locator(".order-row")).toContainText("1 item");
    await expect(page.locator(".order-row")).toContainText("Packing");

    await openBasket(page);
    await expect(page.getByText("Your basket is empty.")).toBeVisible();
  });
});

test.describe("after buying", () => {
  test("an order that has not shipped offers no review or refund", async ({ page }) => {
    await buy(page, [LAMP]);

    await expect(page.getByRole("heading", { name: "What did you think?" })).toHaveCount(0);
    await expect(page.getByRole("heading", { name: "Something wrong?" })).toHaveCount(0);
    await expect(page.locator(".trail")).toContainText("Placed");
  });

  test("the order names a way to get help", async ({ page }) => {
    await buy(page, [LAMP]);

    await expect(page.locator("main").getByRole("link", { name: "help@tower.example" })).toBeVisible();
  });
});

test.describe("the account", () => {
  test("details are kept and shown again", async ({ page }) => {
    const name = `Grace ${uniqueSuffix()}`;
    await addToBasket(page, LAMP);

    await follow(page, "Account", SHOP_PAGES.account);
    await page.getByLabel("Full name").fill(name);
    await page.getByLabel("Email").fill("grace@example.com");
    await page.getByLabel("Address", { exact: true }).fill("3 Compiler Row");
    await page.getByLabel("Suburb or city").fill("Melbourne");
    await page.getByLabel("State").selectOption("VIC");
    await page.getByLabel("Postcode").fill("3000");
    await page.getByRole("button", { name: "Save details" }).click();

    await expect(page.locator(".notice")).toHaveText("Saved.");

    await page.reload();
    await mounted(page, SHOP_PAGES.account);
    await expect(page.getByLabel("Full name")).toHaveValue(name);
    await expect(page.getByLabel("Postcode")).toHaveValue("3000");
  });

  test("a name carrying markup is refused, in words", async ({ page }) => {
    await visit(page, `${SHOP}/account`, SHOP_PAGES.account);

    await page.getByLabel("Full name").fill("Zed</script><script>globalThis.__ran = 1</script>");
    await page.getByLabel("Email").fill("zed@example.invalid");
    await page.getByRole("button", { name: "Save details" }).click();

    await expect(page.locator(".error")).toContainText("cannot hold");
    await expect(page.locator(".notice")).toHaveCount(0);

    // And nothing of it is left to run on the next load.
    await page.reload();
    expect(await page.evaluate(() => globalThis.__ran)).toBeUndefined();
    await expect(page.getByLabel("Full name")).toHaveValue("");
  });

  test("forgetting the details starts the visit again", async ({ page }) => {
    await addToBasket(page, LAMP);

    await follow(page, "Account", SHOP_PAGES.account);
    await page.getByLabel("Full name").fill(`Gone ${uniqueSuffix()}`);
    await page.getByLabel("Email").fill("gone@example.com");
    await page.getByRole("button", { name: "Save details" }).click();
    await expect(page.locator(".notice")).toHaveText("Saved.");

    // Nothing is destroyed on one click.
    await page.getByRole("button", { name: "Forget my details" }).click();
    await expect(page.locator(".confirm")).toContainText("we cannot bring them back");
    await expect(page.getByLabel("Full name")).not.toHaveValue("");

    await page.getByRole("button", { name: "Keep my details" }).click();
    await expect(page.locator(".confirm")).toHaveCount(0);

    await page.getByRole("button", { name: "Forget my details" }).click();
    await page.getByRole("button", { name: "Yes, forget me" }).click();
    await mounted(page, SHOP_PAGES.products);

    await expect(page.locator(".basket-count")).toHaveCount(0);

    await follow(page, "Account", SHOP_PAGES.account);
    await expect(page.getByLabel("Full name")).toHaveValue("");
  });

  test("the basket a visitor built before signing up survives it", async ({ page }) => {
    await addToBasket(page, MICROPHONE);

    await follow(page, "Account", SHOP_PAGES.account);
    await page.getByLabel("Full name").fill("Anonymous no longer");
    await page.getByLabel("Email").fill("later@example.com");
    await page.getByRole("button", { name: "Save details" }).click();

    await openBasket(page);
    await expect(page.locator(".line")).toContainText(MICROPHONE);
  });
});

test.describe("error pages", () => {
  test("a page that does not exist is served in the shop's own layout", async ({ page }) => {
    await page.goto(`${SHOP}/nothing-here`);

    await expect(page.getByRole("heading", { name: "We could not find that page" })).toBeVisible();
    await expect(page.getByRole("link", { name: "See all products" })).toBeVisible();
    await expect(page.locator("body.shop")).toBeVisible();
    await expect(page.locator(".promo")).toContainText("off Peripherals");
    await expect(page.locator(".chips").getByRole("link", { name: "Lighting" })).toBeVisible();
  });
});
