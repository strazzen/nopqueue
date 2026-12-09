// NopQueue home page (/): the club's numbers for a period; money only with the cash desk permission.
import { expect, test, type Page } from "@playwright/test";
import { captureRequest, mockJsonResponse } from "../helpers/api-mocks";
import { installShellMocks } from "../helpers/shell-mocks";
import { seedAuthedSession, TEST_USER } from "../helpers/auth-seed";

const OVERVIEW = {
  activity: {
    from: "2026-09-15",
    to: "2026-10-14",
    matches: 12,
    privateMatches: 8,
    openMatches: 4,
    cancelledMatches: 1,
    openSlots: 200,
    bookedSlots: 50,
    occupancyPercent: 25,
    averagePlayers: 3.75,
    distinctPlayers: 21,
  },
  linkedPlayers: 34,
  members: 18,
  newLinks: 5,
  upcomingOpenMatches: 2,
};

const CASH = {
  from: "2026-09-15",
  to: "2026-10-14",
  currency: "EUR",
  collected: 480,
  cash: 300,
  card: 180,
  payments: 20,
  outstanding: 66,
};

async function setup(page: Page, permissions: string[]) {
  await seedAuthedSession(page, TEST_USER);
  await installShellMocks(page);
  await mockJsonResponse(page, "**/api/v1/identity/permissions", permissions);
  await mockJsonResponse(page, "**/api/v1/bookings/overview?**", OVERVIEW);
  await mockJsonResponse(page, "**/api/v1/bookings/overview/cash?**", CASH);
  await mockJsonResponse(page, "**/api/v1/bookings/day?**", { date: "2026-10-14", courts: [] });
}

test.describe("home (/)", () => {
  test("shows the club's numbers without money for staff outside the cash desk", async ({ page }) => {
    await setup(page, ["Permissions.Bookings.Bookings.View"]);
    await page.goto("/");

    const numbers = page.getByRole("region", { name: "Club numbers" });
    await expect(numbers.getByText("34")).toBeVisible();
    await expect(numbers.getByText("5 new in the period")).toBeVisible();
    await expect(numbers.getByText("8 private · 4 open · 1 cancelled")).toBeVisible();
    await expect(numbers.getByText(/^25[.,]0%$/)).toBeVisible();
    await expect(numbers.getByText(/^3[.,]8$/)).toBeVisible();
    await expect(page.getByText("Collected")).toHaveCount(0);
    await expect(page.getByText("No bookings today.")).toBeVisible();
  });

  test("adds the takings for the cash desk and follows the chosen period", async ({ page }) => {
    await setup(page, ["Permissions.Bookings.Bookings.View", "Permissions.Bookings.Payments.View"]);
    await page.goto("/");
    await expect(page.getByText("Collected")).toBeVisible();
    await expect(page.getByText(/480[.,]00/)).toBeVisible();

    const request = captureRequest(page, "**/api/v1/bookings/overview?**");
    await page.getByRole("tab", { name: "Last 7 days" }).click();
    const { body } = await request.value();
    expect(body).toBeUndefined(); // a GET: the period is in the query string
  });
});
