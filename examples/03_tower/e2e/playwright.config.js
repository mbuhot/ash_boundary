module.exports = {
  testDir: ".",
  timeout: 30_000,
  fullyParallel: false,
  workers: 1,
  reporter: process.env.CI ? [["github"], ["list"]] : [["list"]],
  use: { screenshot: "only-on-failure", trace: "retain-on-failure" },
  webServer: {
    command:
      "mix ash.reset --quiet && mix run priv/repo/seeds.exs && PHX_SERVER=1 mix holo",
    env: { TOWER_DB: "tower_e2e" },
    cwd: "..",
    url: "http://localhost:4000/",
    reuseExistingServer: false,
    timeout: 180_000,
  },
};
