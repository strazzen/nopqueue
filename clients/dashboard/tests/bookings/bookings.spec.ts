// E2E coverage for the Bookings pages: day board, create booking, booking detail (seats,
// payments) and booking rules. All /api/v1/bookings and /api/v1/members calls are mocked;
// the shell is stubbed by installShellMocks.

import { expect, test } from "@playwright/test";
import { captureRequest, mockJsonResponse } from "../helpers/api-mocks";
import { seedAuthedSession, TEST_USER } from "../helpers/auth-seed";
import { installShellMocks, paged } from "../helpers/shell-mocks";

// ─── Fixtures ────────────────────────────────────────────────────────────

const COURT_ID = "00000000-0000-0000-0000-00000000c001";
const BOOKING_ID = "00000000-0000-0000-0000-00000000b001";
const LUCIA = "00000000-0000-0000-0000-00000000p001";
const FAR_DATE = "2030-06-10";

const DAY = {
  date: FAR_DATE,
  courts: [
    {
      courtId: COURT_ID,
      courtName: "Centrale",
      slotDurationMinutes: 90,
      slots: [
        { start: "08:00:00", end: "09:30:00", isClosed: true, booking: null },
        { start: "09:30:00", end: "11:00:00", isClosed: false, booking: null },
        {
          start: "11:00:00",
          end: "12:30:00",
          isClosed: false,
          booking: { id: BOOKING_ID, type: "OpenMatch", occupiedSeats: 3, organizerName: "Lucia Bianchi", minLevel: 3, maxLevel: 4.5, isMine: false },
        },
      ],
    },
  ],
};

const BOOKING = {
  id: BOOKING_ID,
  clubId: "acme",
  courtId: COURT_ID,
  courtName: "Centrale",
  date: FAR_DATE,
  start: "11:00:00",
  end: "12:30:00",
  type: "OpenMatch",
  status: "Confirmed",
  organizerPlayerId: LUCIA,
  minLevel: 3,
  maxLevel: 4.5,
  currency: "EUR",
  memberSeatPrice: 10,
  nonMemberSeatPrice: 12,
  total: 44,
  paid: 0,
  due: 44,
  payments: [],
  seats: [
    { position: 0, kind: "Player", playerId: LUCIA, name: "Lucia Bianchi", isMember: true, amount: 10, isPriceOverridden: false, payment: "Due", paidAtUtc: null, paymentId: null },
    { position: 1, kind: "Anonymous", playerId: null, name: "Marco", isMember: false, amount: 12, isPriceOverridden: false, payment: "Due", paidAtUtc: null },
    { position: 2, kind: "Anonymous", playerId: null, name: null, isMember: false, amount: 12, isPriceOverridden: false, payment: "Due", paidAtUtc: null },
    { position: 3, kind: "Empty", playerId: null, name: null, isMember: false, amount: 12, isPriceOverridden: false, payment: "Due", paidAtUtc: null },
  ],
  createdAtUtc: "2030-06-01T10:00:00Z",
  cancelledAtUtc: null,
  cancelledBy: null,
  cancelReason: null,
};

const LUCIA_PLAYER = {
  playerId: LUCIA,
  firstName: "Lucia",
  lastName: "Bianchi",
  nickname: null,
  phone: "3471234567",
  email: null,
  federationCards: null,
  selfLevel: 3.5,
  peerLevel: { average: null, count: 0 },
  clubLevel: 3.5,
  membershipType: "Annuale",
  membershipValidUntil: "2030-12-31",
  isMember: true,
  linkedAtUtc: "2026-10-01T10:00:00Z",
};

test.beforeEach(async ({ page }) => {
  await seedAuthedSession(page, TEST_USER);
  await installShellMocks(page);
  // The dashboard reads the user's permissions from GET /identity/permissions.
  await mockJsonResponse(page, "**/api/v1/identity/permissions", [
    "Permissions.Bookings.Bookings.View",
    "Permissions.Bookings.Bookings.Manage",
    "Permissions.Bookings.Payments.View",
    "Permissions.Bookings.Payments.Manage",
    "Permissions.Bookings.Settings.View",
    "Permissions.Bookings.Settings.Manage",
  ]);
});

async function openBoard(page: import("@playwright/test").Page) {
  await mockJsonResponse(page, "**/api/v1/bookings/day?**", DAY);
  await page.goto("/bookings");
  await page.getByLabel("Date", { exact: true }).fill(FAR_DATE);
}

// ─── Day board ───────────────────────────────────────────────────────────

test.describe("bookings/board", () => {
  test("shows closed, free and booked slots of each court", async ({ page }) => {
    await openBoard(page);

    await expect(page.getByRole("heading", { name: "Centrale" })).toBeVisible();
    await expect(page.getByText("Closed", { exact: true })).toBeVisible();
    await expect(page.getByRole("button", { name: "Book 09:30–11:00" })).toBeEnabled();
    await expect(page.getByText("Lucia Bianchi")).toBeVisible();
    await expect(page.getByText("3/4")).toBeVisible();
    await expect(page.getByText(/Open match · level 3\.0–4\.5/)).toBeVisible();
  });

  test("books a free slot for a linked player", async ({ page }) => {
    await mockJsonResponse(page, "**/api/v1/members?**", paged([LUCIA_PLAYER]));
    await mockJsonResponse(page, `**/api/v1/bookings/${BOOKING_ID}`, BOOKING);
    await openBoard(page);
    const create = captureRequest(page, "**/api/v1/bookings");

    await page.getByRole("button", { name: "Book 09:30–11:00" }).click();
    const dialog = page.getByRole("dialog");
    await expect(dialog.getByRole("heading", { name: "New booking" })).toBeVisible();
    await dialog.getByText("Choose a player…").click();
    await page.getByText("Lucia Bianchi", { exact: true }).last().click();
    await dialog.getByRole("button", { name: "Book", exact: true }).click();

    const { body } = await create.value();
    expect(body).toMatchObject({
      courtId: COURT_ID,
      date: FAR_DATE,
      start: "09:30",
      type: "Private",
      organizerPlayerId: LUCIA,
      organizerName: null,
      minLevel: null,
      maxLevel: null,
      category: "Any",
    });
  });

  test("an open match can say which side it is looking for", async ({ page }) => {
    await mockJsonResponse(page, "**/api/v1/members?**", paged([LUCIA_PLAYER]));
    await mockJsonResponse(page, `**/api/v1/bookings/${BOOKING_ID}`, BOOKING);
    await openBoard(page);
    const create = captureRequest(page, "**/api/v1/bookings");

    await page.getByRole("button", { name: "Book 09:30–11:00" }).click();
    const dialog = page.getByRole("dialog");
    await expect(dialog.getByLabel("Looking for")).toHaveCount(0); // private: no side
    await dialog.getByLabel("Type").selectOption("OpenMatch");
    await dialog.getByLabel("Looking for").selectOption("Left");
    await dialog.getByText("Choose a player…").click();
    await page.getByText("Lucia Bianchi", { exact: true }).last().click();
    await dialog.getByRole("button", { name: "Book", exact: true }).click();

    const { body } = await create.value();
    expect(body).toMatchObject({ type: "OpenMatch", wantedSide: "Left" });
  });

  test("a mixed match booked for a guest needs the guest's sex", async ({ page }) => {
    await mockJsonResponse(page, "**/api/v1/members?**", paged([LUCIA_PLAYER]));
    await mockJsonResponse(page, `**/api/v1/bookings/${BOOKING_ID}`, BOOKING);
    await openBoard(page);
    const create = captureRequest(page, "**/api/v1/bookings");

    await page.getByRole("button", { name: "Book 09:30–11:00" }).click();
    const dialog = page.getByRole("dialog");
    await dialog.getByLabel("Who plays").selectOption("Mixed");
    await dialog.getByRole("radio", { name: "No account" }).click();
    await expect(dialog.getByText(/Choose the guest's sex/)).toBeVisible();
    await expect(dialog.getByRole("button", { name: "Book", exact: true })).toBeDisabled();

    await dialog.getByRole("radio", { name: "Woman" }).click();
    await dialog.getByRole("button", { name: "Book", exact: true }).click();

    const { body } = await create.value();
    expect(body).toMatchObject({ category: "Mixed", organizerPlayerId: null, organizerGender: "Female" });
  });
});

// ─── Booking detail ──────────────────────────────────────────────────────

test.describe("bookings/detail", () => {
  test("lists the seats with amounts and collects a seat in cash", async ({ page }) => {
    await mockJsonResponse(page, `**/api/v1/bookings/${BOOKING_ID}`, BOOKING);
    await openBoard(page);
    const payment = captureRequest(page, `**/api/v1/bookings/${BOOKING_ID}/payments`);

    await page.getByText("Lucia Bianchi").click();
    const dialog = page.getByRole("dialog");
    await expect(dialog.getByText("Marco")).toBeVisible();
    await expect(dialog.getByText("Free seat", { exact: true })).toBeVisible();
    await expect(dialog.getByText(/44[.,]00/)).toHaveCount(3); // total, due and the "settle" button

    await dialog.getByRole("button", { name: "Collect", exact: true }).nth(1).click();
    await dialog.getByRole("button", { name: "Cash", exact: true }).click();
    const { body } = await payment.value();
    expect(body).toEqual({ positions: [1], method: "Cash", payerName: null });
  });

  test("changes who may play from the detail", async ({ page }) => {
    await mockJsonResponse(page, `**/api/v1/bookings/${BOOKING_ID}`, BOOKING);
    await openBoard(page);
    const change = captureRequest(page, `**/api/v1/bookings/${BOOKING_ID}/category`);

    await page.getByText("Lucia Bianchi").click();
    const dialog = page.getByRole("dialog");
    await dialog.getByLabel("Who plays").selectOption("Women");
    const { body } = await change.value();
    expect(body).toEqual({ category: "Women" });
  });

  test("without the payments permission manages seats but does not collect", async ({ page }) => {
    // Later routes win: this user may manage bookings, not the cash desk.
    await mockJsonResponse(page, "**/api/v1/identity/permissions", [
      "Permissions.Bookings.Bookings.View",
      "Permissions.Bookings.Bookings.Manage",
    ]);
    await mockJsonResponse(page, `**/api/v1/bookings/${BOOKING_ID}`, BOOKING);
    await openBoard(page);
    await expect(page.getByRole("link", { name: "Cash desk" })).toHaveCount(0);

    await page.getByText("Lucia Bianchi").click();
    const dialog = page.getByRole("dialog");
    await expect(dialog.getByRole("button", { name: "Price", exact: true }).first()).toBeVisible();
    await expect(dialog.getByRole("button", { name: "Collect", exact: true })).toHaveCount(0);
    await expect(dialog.getByRole("button", { name: /settle the court/i })).toHaveCount(0);
  });
});

// ─── Rules ───────────────────────────────────────────────────────────────

test.describe("bookings/settings", () => {
  test("enables Save only after a change and sends the new rules", async ({ page }) => {
    await mockJsonResponse(page, "**/api/v1/bookings/settings", {
      timeZoneId: "Europe/Rome",
      cancellationDeadlineHours: 24,
      advanceBookingDays: 7,
      openMatchDeadlineHours: 6,
      resultConfirmationHours: 24,
    });

    await page.goto("/bookings/settings");
    const save = page.getByRole("button", { name: /save changes/i });
    await expect(page.getByLabel(/advance booking/i)).toHaveValue("7");
    await expect(save).toBeDisabled();

    // Wait for the PUT itself: a background refetch (GET) of the same URL may come first.
    const update = page.waitForRequest((r) => r.url().endsWith("/api/v1/bookings/settings") && r.method() === "PUT");
    await page.getByLabel(/advance booking/i).fill("14");
    await save.click();

    expect((await update).postDataJSON()).toEqual({
      timeZoneId: "Europe/Rome",
      cancellationDeadlineHours: 24,
      advanceBookingDays: 14,
      openMatchDeadlineHours: 6,
      resultConfirmationHours: 24,
    });
  });
});

// ─── Cash desk ───────────────────────────────────────────────────────────

test.describe("bookings/cash", () => {
  test("settles the whole court naming who paid", async ({ page }) => {
    await mockJsonResponse(page, `**/api/v1/bookings/${BOOKING_ID}`, BOOKING);
    await openBoard(page);
    const payment = captureRequest(page, `**/api/v1/bookings/${BOOKING_ID}/payments`);

    await page.getByText("Lucia Bianchi").click();
    const dialog = page.getByRole("dialog");
    await dialog.getByRole("button", { name: /settle the court/i }).click();
    await dialog.getByLabel("Paid by").selectOption("Lucia Bianchi");
    await dialog.getByRole("button", { name: "POS", exact: true }).click();

    const { body } = await payment.value();
    expect(body).toEqual({ positions: null, method: "Card", payerName: "Lucia Bianchi" });
  });

  test("shows the day's takings by method, voided payments not counted", async ({ page }) => {
    await mockJsonResponse(page, "**/api/v1/bookings/outstanding?**", []);
    await mockJsonResponse(page, "**/api/v1/bookings/cash-report?**", {
      date: FAR_DATE,
      currency: "EUR",
      total: 30,
      totals: [
        { method: "Cash", count: 1, amount: 10 },
        { method: "Card", count: 1, amount: 20 },
      ],
      operators: [{ operatorName: "Alice Nguyen", cash: 10, card: 20, total: 30 }],
      payments: [
        { paymentId: "p1", bookingId: BOOKING_ID, courtName: "Centrale", bookingDate: FAR_DATE, bookingStart: "11:00:00", payerName: null, method: "Cash", amount: 10, paidAtUtc: "2030-06-10T09:00:00Z", operatorName: "Alice Nguyen", isVoided: false },
        { paymentId: "p2", bookingId: BOOKING_ID, courtName: "Centrale", bookingDate: FAR_DATE, bookingStart: "11:00:00", payerName: "Marco", method: "Card", amount: 20, paidAtUtc: "2030-06-10T09:05:00Z", operatorName: "Alice Nguyen", isVoided: false },
        { paymentId: "p3", bookingId: BOOKING_ID, courtName: "Centrale", bookingDate: FAR_DATE, bookingStart: "11:00:00", payerName: null, method: "Card", amount: 99, paidAtUtc: "2030-06-10T08:00:00Z", operatorName: "Alice Nguyen", isVoided: true },
      ],
    });

    await page.goto("/bookings/cash");
    await expect(page.getByRole("heading", { name: /nothing to collect/i })).toBeVisible();
    await page.getByRole("tab", { name: "Cash close" }).click();

    await expect(page.getByText(/30[.,]00/).first()).toBeVisible();
    await expect(page.getByRole("cell", { name: "Alice Nguyen" })).toBeVisible();
    await expect(page.getByText("Voided", { exact: true })).toBeVisible();
  });
});
