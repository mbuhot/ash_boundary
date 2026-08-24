const { test, expect } = require("@playwright/test");
const { SHOP, OPS } = require("./support");

test.describe("the two front ends are split across the two ports", () => {
  test("the console is not served on the public port", async ({ request }) => {
    for (const path of ["/ops", "/ops/sign-in", "/ops/reports", "/ops/catalog"]) {
      expect((await request.get(`${SHOP}${path}`)).status(), path).toBe(404);
    }
  });

  test("the storefront is not served on the internal port", async ({ request }) => {
    for (const path of ["/", "/basket", "/account", "/orders"]) {
      expect((await request.get(`${OPS}${path}`)).status(), path).toBe(404);
    }
  });

  test("each port serves only its own stylesheet", async ({ request }) => {
    expect((await request.get(`${SHOP}/shop.css`)).status()).toBe(200);
    expect((await request.get(`${SHOP}/ops.css`)).status()).toBe(404);
    expect((await request.get(`${OPS}/ops.css`)).status()).toBe(200);
    expect((await request.get(`${OPS}/shop.css`)).status()).toBe(404);
  });

  test("the JSON:API is served under its own prefix on the public port", async ({ request }) => {
    const response = await request.get(`${SHOP}/api/products`, {
      headers: { accept: "application/vnd.api+json" },
    });

    expect(response.status()).toBe(200);
    expect((await response.json()).data.length).toBeGreaterThan(0);
  });
});
