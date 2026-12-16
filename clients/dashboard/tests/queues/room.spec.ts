// E2E coverage for the doctor's call: the room page (one button / one key closes the current visitor
// and calls the next, another calls again) and the call buttons page (links for the Wi-Fi button).
// All /api/v1/queues calls are mocked.

import { expect, test, type Page } from "@playwright/test";
import { mockJsonResponse } from "../helpers/api-mocks";
import { seedAuthedSession, TEST_USER } from "../helpers/auth-seed";
import { installShellMocks } from "../helpers/shell-mocks";

const SITE = {
  id: "00000000-0000-0000-0000-0000000051e1",
  name: "Poliambulatorio",
  timeZoneId: "Europe/Rome",
  isActive: true,
  qrEnabled: false,
  qrCode: null,
};
const ROOM = {
  id: "00000000-0000-0000-0000-0000000000a1",
  siteId: SITE.id,
  name: "Ambulatorio 1",
  kind: "Room",
  isActive: true,
  isOpen: true,
  sortOrder: 0,
  serviceIds: [],
};

const ticket = (number: string, status: string, extra: Record<string, unknown> = {}) => ({
  id: `00000000-0000-0000-0000-${number.padStart(12, "0")}`,
  number,
  serviceId: "s",
  serviceCode: "V",
  priority: "Normal",
  status,
  source: "Kiosk",
  issuedAtUtc: "2026-12-15T08:00:00Z",
  referenceAtUtc: "2026-12-15T08:00:00Z",
  calledAtUtc: status === "Waiting" ? null : "2026-12-15T08:10:00Z",
  counterId: status === "Waiting" ? null : ROOM.id,
  recallCount: 0,
  hasApp: false,
  visitorName: null,
  visitorPhone: null,
  appointmentId: null,
  scheduledAtUtc: null,
  assignedCounterId: null,
  ...extra,
});

async function setup(page: Page, permissions: string[]) {
  await seedAuthedSession(page, TEST_USER);
  await installShellMocks(page);
  await mockJsonResponse(page, "**/api/v1/identity/permissions", permissions);
  await mockJsonResponse(page, "**/api/v1/queues/sites", [SITE]);
  await mockJsonResponse(page, `**/api/v1/queues/sites/${SITE.id}/counters`, [ROOM]);
}

/** A tiny in-memory room: the board follows the calls the page makes. */
async function mockRoom(page: Page) {
  const state = {
    current: ticket("V001", "Called", { visitorName: "Mario Rossi", visitorPhone: "333 1234567" }) as ReturnType<typeof ticket> | null,
    waiting: [ticket("V002", "Waiting"), ticket("V003", "Waiting", { priority: "Priority" })],
    nextCalls: 0,
    recallCalls: 0,
  };
  await page.route(`**/api/v1/queues/counters/${ROOM.id}/board`, (route) =>
    route.fulfill({ json: { counter: ROOM, current: state.current, waiting: state.waiting } }),
  );
  await page.route(`**/api/v1/queues/counters/${ROOM.id}/next`, (route) => {
    state.nextCalls++;
    const completed = state.current ? { ...state.current, status: "Done" } : null;
    const nextOne = state.waiting.shift();
    state.current = nextOne ? { ...nextOne, status: "Called", counterId: ROOM.id } : null;
    return route.fulfill({ json: { completed, called: state.current } });
  });
  await page.route(`**/api/v1/queues/counters/${ROOM.id}/recall`, (route) => {
    state.recallCalls++;
    if (state.current) state.current = { ...state.current, recallCount: state.current.recallCount + 1 };
    return route.fulfill({ json: state.current });
  });
  return state;
}

test.describe("room page", () => {
  test("closes and calls the next with the button and with the keys", async ({ page }) => {
    await setup(page, ["Permissions.Queues.Desk.View", "Permissions.Queues.Desk.Operate"]);
    const state = await mockRoom(page);
    await page.goto("/queues/room");

    // One site and one room: chosen by themselves.
    const current = page.getByTestId("room-current");
    await expect(current.getByText("V001")).toBeVisible();
    await expect(current.getByText(/Mario Rossi/)).toBeVisible();
    await expect(page.getByText("Priority", { exact: true })).toBeVisible();

    await page.getByRole("button", { name: "Close and call the next" }).click();
    await expect(current.getByText("V002")).toBeVisible();
    expect(state.nextCalls).toBe(1);

    await page.keyboard.press("PageUp");
    await expect(current.getByText("1 recall")).toBeVisible();
    expect(state.recallCalls).toBe(1);

    await page.keyboard.press("PageDown");
    await expect(current.getByText("V003")).toBeVisible();
    expect(state.nextCalls).toBe(2);

    // Queue empty: the next press closes V003 and nobody is inside.
    await page.keyboard.press("ArrowRight");
    await expect(page.getByText("No patient called. Press the button to call the first one.")).toBeVisible();
    await expect(page.getByText("Nobody is waiting.").first()).toBeVisible();
    await expect(page.getByRole("button", { name: "Call again" })).toBeDisabled();
  });

  test("keys typed in a field do not call", async ({ page }) => {
    await setup(page, ["Permissions.Queues.Desk.View", "Permissions.Queues.Desk.Operate"]);
    const state = await mockRoom(page);
    await page.goto("/queues/room");
    await expect(page.getByTestId("room-current").getByText("V001")).toBeVisible();
    await page.getByLabel("Room or desk").focus();
    await page.keyboard.press("Enter");
    await page.keyboard.press("PageDown");
    await page.waitForTimeout(300);
    expect(state.nextCalls).toBe(0);
  });

  test("without the operate permission the buttons are off", async ({ page }) => {
    await setup(page, ["Permissions.Queues.Desk.View"]);
    const state = await mockRoom(page);
    await page.goto("/queues/room");
    await expect(page.getByTestId("room-current").getByText("V001")).toBeVisible();
    await expect(page.getByRole("button", { name: "Close and call the next" })).toBeDisabled();
    await page.keyboard.press("PageDown");
    await page.waitForTimeout(300);
    expect(state.nextCalls).toBe(0);
  });
});

test.describe("call buttons page", () => {
  test("adds a button and shows its two links once", async ({ page }) => {
    await setup(page, ["Permissions.Queues.Devices.View", "Permissions.Queues.Devices.Manage"]);
    const button = {
      id: "00000000-0000-0000-0000-0000000000b1",
      name: "Dr. Rossi",
      siteId: SITE.id,
      siteName: SITE.name,
      counterId: ROOM.id,
      counterName: ROOM.name,
      createdAtUtc: "2026-12-15T08:00:00Z",
      lastPressedAtUtc: null,
    };
    let list: (typeof button)[] = [];
    let body: unknown = null;
    await page.route("**/api/v1/queues/buttons", (route) => {
      if (route.request().method() === "POST") {
        body = route.request().postDataJSON();
        list = [button];
        return route.fulfill({ json: { button, token: "SECRET-token_123" } });
      }
      return route.fulfill({ json: list });
    });
    await page.goto("/queues/buttons");
    await expect(page.getByText(/No buttons/)).toBeVisible();

    await page.getByRole("button", { name: "Add button" }).click();
    await page.getByLabel("Site").selectOption(SITE.id);
    await page.getByLabel("Room or desk").selectOption(ROOM.id);
    await page.getByLabel("Name").fill("Dr. Rossi");
    await page.getByRole("button", { name: "Create" }).click();

    const urls = page.getByTestId("button-url");
    await expect(urls.nth(0)).toHaveText(/\/api\/v1\/queues\/buttons\/SECRET-token_123\/next$/);
    await expect(urls.nth(1)).toHaveText(/\/api\/v1\/queues\/buttons\/SECRET-token_123\/recall$/);
    expect(body).toEqual({ counterId: ROOM.id, name: "Dr. Rossi" });

    await page.getByRole("button", { name: "Done" }).click();
    await expect(page.getByTestId("call-button-row")).toContainText("Dr. Rossi");
    await expect(page.getByTestId("call-button-row")).toContainText("Never pressed");
    await expect(page.getByTestId("button-url")).toHaveCount(0);
  });

  test("a new link replaces the old one", async ({ page }) => {
    await setup(page, ["Permissions.Queues.Devices.View", "Permissions.Queues.Devices.Manage"]);
    const button = {
      id: "00000000-0000-0000-0000-0000000000b1",
      name: "Dr. Rossi",
      siteId: SITE.id,
      siteName: SITE.name,
      counterId: ROOM.id,
      counterName: ROOM.name,
      createdAtUtc: "2026-12-15T08:00:00Z",
      lastPressedAtUtc: "2026-12-15T09:00:00Z",
    };
    await mockJsonResponse(page, "**/api/v1/queues/buttons", [button]);
    let renewed = false;
    await page.route(`**/api/v1/queues/buttons/${button.id}/new-link`, (route) => {
      renewed = true;
      return route.fulfill({ json: { button, token: "NEW-secret" } });
    });
    await page.goto("/queues/buttons");
    await page.getByRole("button", { name: "New link" }).click();
    await page.getByRole("button", { name: "Generate new link" }).click();
    await expect(page.getByTestId("button-url").first()).toHaveText(/NEW-secret\/next$/);
    expect(renewed).toBe(true);
  });

  test("read-only staff cannot add buttons", async ({ page }) => {
    await setup(page, ["Permissions.Queues.Devices.View"]);
    await mockJsonResponse(page, "**/api/v1/queues/buttons", []);
    await page.goto("/queues/buttons");
    await expect(page.getByText(/No buttons/)).toBeVisible();
    await expect(page.getByRole("button", { name: "Add button" })).toHaveCount(0);
  });
});
