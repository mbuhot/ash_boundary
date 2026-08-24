const { expect } = require("@playwright/test");

const SHOP = "http://localhost:4000";
const OPS = "http://localhost:4001";

let counter = 0;
const uniqueSuffix = () => `${process.pid}-${++counter}`;

// The console accepts three letters and seven digits, so a test tracking number is one.
const uniqueTracking = () => `PCO${`${process.pid}${++counter}`.slice(-7).padStart(7, "0")}`;

const SHOP_PAGES = {
  products: "TowerShop.Pages.ProductListPage",
  category: "TowerShop.Pages.CategoryPage",
  product: "TowerShop.Pages.ProductPage",
  basket: "TowerShop.Pages.BasketPage",
  checkout: "TowerShop.Pages.CheckoutPage",
  orders: "TowerShop.Pages.OrderListPage",
  order: "TowerShop.Pages.OrderPage",
  account: "TowerShop.Pages.AccountPage",
};

const OPS_PAGES = {
  signIn: "TowerOps.Pages.SignInPage",
  signOut: "TowerOps.Pages.SignOutPage",
  dashboard: "TowerOps.Pages.DashboardPage",
  catalog: "TowerOps.Pages.CatalogPage",
  promotions: "TowerOps.Pages.PromotionsPage",
  shipments: "TowerOps.Pages.ShipmentsPage",
  refunds: "TowerOps.Pages.RefundsPage",
  reports: "TowerOps.Pages.ReportsPage",
  newProduct: "TowerOps.Pages.NewProductPage",
  newPromotion: "TowerOps.Pages.NewPromotionPage",
  product: "TowerOps.Pages.ProductPage",
  order: "TowerOps.Pages.OrderPage",
};

async function mounted(page, pageModule) {
  await page.waitForFunction(
    (expected) => globalThis.Hologram?.mountedPage === expected,
    pageModule,
    { timeout: 15_000 },
  );
}

async function visit(page, url, pageModule) {
  await page.goto(url);
  await mounted(page, pageModule);
}

async function follow(page, linkName, pageModule) {
  await page.getByRole("link", { name: linkName }).click();
  await mounted(page, pageModule);
}

async function addToBasket(page, productName) {
  await visit(page, SHOP, SHOP_PAGES.products);
  await page.locator(".card", { hasText: productName }).getByRole("button").first().click();
  await expect(page.locator(".notice")).toContainText("added to your basket");
}

async function openProduct(page, productName) {
  await page.locator(".card-name", { hasText: productName }).click();
  await mounted(page, SHOP_PAGES.product);
}

async function openBasket(page) {
  await follow(page, "Basket", SHOP_PAGES.basket);
}

async function fillDelivery(page) {
  await page.getByLabel("Full name").fill(`Buyer ${uniqueSuffix()}`);
  await page.getByLabel("Email").fill("buyer@example.com");
  await page.getByLabel("Address", { exact: true }).fill("5 Delivery Drive");
  await page.getByLabel("Suburb or city").fill("Melbourne");
  await page.getByLabel("State").selectOption("VIC");
  await page.getByLabel("Postcode").fill("3000");
  await page.getByLabel("Name on card").fill("Buyer");
  await page.getByLabel("Card number").fill("4242 4242 4242 4242");
  await page.getByLabel("Expiry").fill("12/29");
  await page.getByLabel("Security code").fill("123");
}

async function buy(page, productNames) {
  for (const name of productNames) {
    await addToBasket(page, name);
  }

  await openBasket(page);
  await follow(page, "Check out", SHOP_PAGES.checkout);
  await fillDelivery(page);

  await page.getByRole("button", { name: /^Pay / }).click();
  await mounted(page, SHOP_PAGES.order);
  await expect(page.getByRole("heading", { name: "Order confirmed" })).toBeVisible();
}

async function orderReference(page) {
  const meta = await page.locator("main .meta").first().innerText();

  return meta.split(" · ")[0].trim();
}

const STAFF = {
  admin: "Nadia Ostrowski",
  analyst: "Ken Ibori",
  catalog_manager: "Priya Raman",
  pricing_manager: "Marcus Doyle",
  returns_handler: "Lena Vasquez",
  shipping_coordinator: "Tom Farrell",
};

// The number inside a money cell, whatever it is dressed in.
async function money(locator) {
  return Number((await locator.innerText()).replace(/[^0-9.]/g, ""));
}

// What a browser will answer about a rendered button, which is what a reader sees.
async function contrast(locator) {
  const [text, background] = await locator.evaluate((el) => {
    const style = getComputedStyle(el);
    return [style.color, style.backgroundColor];
  });

  const luminance = (colour) => {
    const [r, g, b] = colour.match(/[\d.]+/g).slice(0, 3).map(Number);
    const channel = (c) => {
      const v = c / 255;
      return v <= 0.03928 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4;
    };
    return 0.2126 * channel(r) + 0.7152 * channel(g) + 0.0722 * channel(b);
  };

  const [light, dark] = [luminance(text), luminance(background)].sort((a, b) => b - a);
  return (light + 0.05) / (dark + 0.05);
}

async function signIn(page, role) {
  await visit(page, `${OPS}/ops/sign-in`, OPS_PAGES.signIn);
  await page.getByLabel("Your name").fill(STAFF[role] ?? "Staff member");
  await page.getByLabel("Role").selectOption(role);
  await page.getByRole("button", { name: "Sign in" }).click();
  await mounted(page, OPS_PAGES.dashboard);
  await expect(page.getByRole("heading", { name: "Operations" })).toBeVisible();
}

async function openSection(page, section) {
  await page.locator("nav").getByRole("link", { name: section }).click();
  await mounted(page, OPS_PAGES[section]);
}

module.exports = {
  SHOP,
  fillDelivery,
  orderReference,
  openProduct,
  OPS,
  SHOP_PAGES,
  OPS_PAGES,
  mounted,
  visit,
  follow,
  addToBasket,
  openBasket,
  buy,
  contrast,
  money,
  signIn,
  openSection,
  uniqueSuffix,
  uniqueTracking,
};
