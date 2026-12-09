// E2E coverage for the Club pages (Courts module): courts list + editor,
// schedule (club hours, closures) and pricing (rules, price check). All
// /api/v1/courts calls are mocked; the shell is stubbed by installShellMocks.
//
// The courts list renders a hidden mobile card and a desktop row for each
// court, so row text assertions use .last() to hit a single match.

import { expect, test } from "@playwright/test";
import { captureRequest, mockJsonResponse } from "../helpers/api-mocks";
import { seedAuthedSession, TEST_USER } from "../helpers/auth-seed";
import { installShellMocks, paged } from "../helpers/shell-mocks";

// ─── Fixtures ────────────────────────────────────────────────────────────

const CENTRALE = {
  id: "00000000-0000-0000-0000-00000000c001",
  name: "Centrale",
  description: "Campo panoramico",
  sport: "Padel",
  type: "Indoor",
  surface: "ArtificialGrass",
  hasLighting: true,
  isActive: true,
  displayOrder: 0,
  slotDurationMinutes: 90,
  hasCustomOpeningHours: false,
  customOpeningHours: [],
  createdAtUtc: "2026-10-05T10:00:00Z",
  updatedAtUtc: null,
};

const CAMPO_2 = {
  ...CENTRALE,
  id: "00000000-0000-0000-0000-00000000c002",
  name: "Campo 2",
  description: null,
  type: "Outdoor",
  isActive: false,
  displayOrder: 2,
  slotDurationMinutes: 60,
  hasCustomOpeningHours: true,
  customOpeningHours: [{ day: "Monday", opens: "09:00:00", closes: "21:00:00" }],
};

const WEEK = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday"].map((day) => ({
  day,
  opens: "08:00:00",
  closes: "00:00:00",
}));

const RULE_DAY = {
  id: "00000000-0000-0000-0000-00000000a001",
  name: "Feriale diurna",
  courtId: null,
  days: ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday"],
  startTime: "08:00:00",
  endTime: "17:00:00",
  memberPricePerSlot: 24,
  nonMemberPricePerSlot: 32,
  currency: "EUR",
};

const RULE_CENTRALE = {
  ...RULE_DAY,
  id: "00000000-0000-0000-0000-00000000a002",
  name: "Centrale serale",
  courtId: CENTRALE.id,
  startTime: "17:00:00",
  endTime: "00:00:00",
  memberPricePerSlot: 45,
  nonMemberPricePerSlot: 55,
};

test.beforeEach(async ({ page }) => {
  await seedAuthedSession(page, TEST_USER);
  await installShellMocks(page);
});

// ─── Courts ──────────────────────────────────────────────────────────────

test.describe("courts/list", () => {
  test("renders courts with type, slot duration, status and hours source", async ({ page }) => {
    await mockJsonResponse(page, "**/api/v1/courts?**", paged([CENTRALE, CAMPO_2]));

    await page.goto("/courts");

    await expect(page.getByRole("heading", { name: /^courts/i })).toBeVisible();
    await expect(page.getByText("Centrale", { exact: true }).last()).toBeVisible();
    await expect(page.getByText("90' slots").last()).toBeVisible();
    await expect(page.getByText("Inactive").last()).toBeVisible();
    await expect(page.getByText("Own hours")).toBeVisible();
  });

  test("shows the empty state when the club has no courts", async ({ page }) => {
    await mockJsonResponse(page, "**/api/v1/courts?**", paged([]));

    await page.goto("/courts");

    await expect(page.getByRole("heading", { name: /no courts yet/i })).toBeVisible();
  });

  test("creates a court with the chosen slot duration", async ({ page }) => {
    await mockJsonResponse(page, "**/api/v1/courts?**", paged([]));
    const create = captureRequest(page, "**/api/v1/courts");

    await page.goto("/courts");
    await page.getByRole("button", { name: /new court/i }).click();

    const dialog = page.getByRole("dialog");
    await expect(dialog.getByRole("heading", { name: /add a court/i })).toBeVisible();
    await dialog.getByLabel(/^name/i).fill("Campo 3");
    await dialog.getByLabel(/^type/i).selectOption("Outdoor");
    await expect(dialog.getByLabel(/slot duration/i)).toHaveValue("90");
    await dialog.getByLabel(/slot duration/i).selectOption("60");
    await dialog.getByRole("button", { name: /add court/i }).click();

    const { body } = await create.value();
    expect(body).toMatchObject({
      name: "Campo 3",
      sport: "Padel",
      type: "Outdoor",
      slotDurationMinutes: 60,
    });
  });
});

// ─── Schedule ────────────────────────────────────────────────────────────

test.describe("courts/schedule", () => {
  test("shows the club week and enables Save only after a change", async ({ page }) => {
    await mockJsonResponse(page, "**/api/v1/courts/opening-hours", WEEK);
    await mockJsonResponse(page, "**/api/v1/courts/closures**", []);
    await mockJsonResponse(page, "**/api/v1/courts?**", paged([CENTRALE]));

    await page.goto("/courts/schedule");

    await expect(page.getByRole("heading", { name: /club opening hours/i })).toBeVisible();
    await expect(page.getByLabel("Monday opens")).toHaveValue("08:00");
    const save = page.getByRole("button", { name: /save hours/i });
    await expect(save).toBeDisabled();

    await page.getByLabel("Monday closes").fill("22:00");
    await expect(save).toBeEnabled();
    await expect(page.getByRole("heading", { name: /no closures planned/i })).toBeVisible();
  });
});

// ─── Pricing ─────────────────────────────────────────────────────────────

test.describe("courts/pricing", () => {
  test("groups rules by scope and prices a slot of the court's grid", async ({ page }) => {
    await mockJsonResponse(page, "**/api/v1/courts/price-rules**", [RULE_DAY, RULE_CENTRALE]);
    await mockJsonResponse(page, "**/api/v1/courts?**", paged([CENTRALE]));
    await mockJsonResponse(page, "**/api/v1/courts/*/slots?**", {
      courtId: CENTRALE.id,
      date: "2026-10-12",
      slotDurationMinutes: 90,
      slots: [
        { start: "16:30:00", end: "18:00:00", isClosed: false },
        { start: "18:00:00", end: "19:30:00", isClosed: true },
      ],
    });
    await mockJsonResponse(page, "**/api/v1/courts/*/quote?**", {
      courtId: CENTRALE.id,
      date: "2026-10-12",
      start: "16:30:00",
      durationMinutes: 90,
      rate: "Member",
      total: 36,
      currency: "EUR",
      lines: [
        { start: "16:30:00", end: "18:00:00", priceRuleId: RULE_DAY.id, priceRuleName: "Feriale diurna", pricePerSlot: 36, amount: 36 },
      ],
    });

    await page.goto("/courts/pricing");

    await expect(page.getByRole("heading", { name: "All courts" })).toBeVisible();
    await expect(page.getByRole("heading", { name: "Centrale" })).toBeVisible();
    await expect(page.getByRole("cell", { name: "Feriale diurna", exact: true })).toBeVisible();
    await expect(page.getByRole("cell", { name: "17:00–24:00", exact: true })).toBeVisible();

    const slot = page.getByLabel(/^slot/i);
    await expect(slot).toHaveValue("16:30");
    await expect(slot.locator("option", { hasText: "18:00–19:30" })).toBeDisabled();

    const quoteRequest = page.waitForRequest("**/api/v1/courts/*/quote?**");
    await page.getByRole("button", { name: /calculate/i }).click();
    const quoteUrl = new URL((await quoteRequest).url());
    expect(quoteUrl.searchParams.get("start")).toBe("16:30");
    expect(quoteUrl.searchParams.has("durationMinutes")).toBe(false);
    await expect(page.getByText(/36[.,]00/)).toBeVisible();
    await expect(page.getByText(/16:30–18:00 · Feriale diurna/)).toBeVisible();
    await expect(page.getByText(/9[.,]00.*each/)).toBeVisible();
  });
});
