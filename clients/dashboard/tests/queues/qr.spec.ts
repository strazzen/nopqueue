// E2E coverage for the site QR code: the staff page (switch the QR and the services on) and the
// public page behind the printed QR (take a number with the phone's position, follow it until the
// call). All /api/v1/queues calls are mocked; the hub is refused, so the page relies on its reloads.

import { expect, test, type Page } from "@playwright/test";
import { captureRequest, mockJsonResponse, mockProblemDetails } from "../helpers/api-mocks";
import { seedAuthedSession, TEST_USER } from "../helpers/auth-seed";
import { installShellMocks } from "../helpers/shell-mocks";

const CODE = "WD5VYZ3M55PJUD7V";
const SITE = {
  id: "00000000-0000-0000-0000-0000000051e1",
  name: "Ospedale Centro",
  address: "Via Roma 1",
  city: "Cassino",
  latitude: 41.49,
  longitude: 13.83,
  timeZoneId: "Europe/Rome",
  remoteRadiusKm: null,
  isActive: true,
  qrEnabled: false,
  qrCode: null as string | null,
};
const SERVICE = {
  id: "00000000-0000-0000-0000-00000000a001",
  siteId: SITE.id,
  code: "A",
  name: "Accettazione",
  description: null,
  averageMinutes: 5,
  allowRemote: false,
  isActive: true,
  sortOrder: 0,
  hours: [],
  allowQr: false,
};
const TICKET = {
  number: "A012",
  siteName: SITE.name,
  serviceName: "Accettazione",
  status: "Waiting",
  priority: "Normal",
  issuedAtUtc: "2026-12-14T09:00:00Z",
  calledAtUtc: null,
  counterName: null,
  counterKind: null,
  recallCount: 0,
};

// ─── Staff page ──────────────────────────────────────────────────────────

test.describe("staff QR page", () => {
  test.beforeEach(async ({ page }) => {
    await seedAuthedSession(page, TEST_USER);
    await installShellMocks(page);
    await mockJsonResponse(page, "**/api/v1/identity/permissions", [
      "Permissions.Queues.Setup.View",
      "Permissions.Queues.Setup.Manage",
    ]);
    await mockJsonResponse(page, "**/api/v1/queues/sites", [SITE]);
    await mockJsonResponse(page, `**/api/v1/queues/sites/${SITE.id}/services`, [SERVICE]);
  });

  test("switches the QR on and shows the link to print", async ({ page }) => {
    await page.route(`**/api/v1/queues/sites/${SITE.id}/qr`, (route) =>
      route.fulfill({ json: { ...SITE, qrEnabled: true, qrCode: CODE } }),
    );
    await page.goto("/queues/qr");
    await expect(page.getByRole("heading", { name: SITE.name })).toBeVisible();
    await expect(page.getByTestId("qr-url")).toHaveCount(0);

    const toggle = page.waitForRequest((r) => r.url().endsWith(`/sites/${SITE.id}/qr`) && r.method() === "PUT");
    await page.getByRole("switch", { name: /QR/ }).first().click();
    expect((await toggle).postDataJSON()).toMatchObject({ siteId: SITE.id, enabled: true });
    await expect(page.getByTestId("qr-url")).toContainText(`/q/${CODE}`);
    await expect(page.getByRole("link", { name: /Print the poster|Stampa il cartello/ })).toBeVisible();
  });

  test("lets a service give numbers from the QR", async ({ page }) => {
    const update = captureRequest(page, `**/api/v1/queues/services/${SERVICE.id}`);
    await page.goto("/queues/qr");
    await page.getByRole("switch", { name: /Accettazione/ }).click();
    const sent = await update.value();
    expect(sent.body).toMatchObject({ serviceId: SERVICE.id, code: "A", name: "Accettazione", allowQr: true, isActive: true });
  });
});

// ─── Public page ─────────────────────────────────────────────────────────

async function mockPublicSite(page: Page) {
  // No hub in tests: the page falls back to reloading its number.
  await page.route("**/api/v1/queues/devices/hub**", (route) => route.abort());
  await mockJsonResponse(page, `**/api/v1/queues/web/sites/${CODE}`, {
    companyName: "Acme",
    siteName: SITE.name,
    address: null,
    city: null,
    services: [
      { id: SERVICE.id, code: "A", name: "Accettazione", description: null, openNow: true },
      { id: "00000000-0000-0000-0000-00000000a002", code: "P", name: "Prelievi", description: null, openNow: false },
    ],
  });
}

test.describe("public QR page", () => {
  test.use({ permissions: ["geolocation"], geolocation: { latitude: 41.4901, longitude: 13.8301, accuracy: 20 } });

  test("takes a number at the site and alerts when it is called", async ({ page }) => {
    await mockPublicSite(page);
    await page.route(`**/api/v1/queues/web/sites/${CODE}/tickets`, (route) =>
      route.fulfill({ json: { key: "secret-key", ticket: TICKET } }),
    );
    let called = false;
    await page.route("**/api/v1/queues/web/ticket", (route) => {
      expect(route.request().headers()["x-ticket-key"]).toBe("secret-key");
      return route.fulfill({
        json: called ? { ...TICKET, status: "Called", calledAtUtc: "2026-12-14T09:10:00Z", counterName: "Sportello 3", counterKind: "Desk" } : TICKET,
      });
    });

    await page.goto(`/q/${CODE}`);
    await expect(page.getByText(SITE.name)).toBeVisible();
    await expect(page.getByRole("radio", { name: /Prelievi/ })).toBeDisabled();
    await page.getByText(/Yes, priority|Sì, prioritario/).click();
    const issue = page.waitForRequest((r) => r.url().endsWith(`/web/sites/${CODE}/tickets`));
    await page.getByRole("button", { name: /Take a number|Prendi il numero/ }).click();

    expect((await issue).postDataJSON()).toMatchObject({ serviceId: SERVICE.id, priority: "Priority", latitude: 41.4901, longitude: 13.8301 });
    await expect(page.getByTestId("web-ticket-number")).toHaveText("A012");
    await expect(page.getByTestId("web-ticket-status")).toContainText(/Waiting|In attesa/);

    // Scanning the poster again shows the same number (key kept in this browser).
    called = true;
    await page.goto(`/q/${CODE}`);
    await expect(page.getByTestId("web-ticket-number")).toHaveText("A012");
    await expect(page.getByTestId("web-ticket-status")).toContainText(/Sportello 3/);
  });

  test("explains when the phone is not at the site", async ({ page }) => {
    await mockPublicSite(page);
    await mockProblemDetails(page, `**/api/v1/queues/web/sites/${CODE}/tickets`, 409, {
      title: "Conflict",
      detail: "You are 1200 m from the site",
      errors: { codes: ["queues.qr.distance"] },
    });
    await page.goto(`/q/${CODE}`);
    await page.getByRole("button", { name: /Take a number|Prendi il numero/ }).click();
    await expect(page.getByRole("alert")).toContainText(/not seem to be here|non sia in struttura/);
  });

  test("shows an inactive QR code", async ({ page }) => {
    await mockProblemDetails(page, "**/api/v1/queues/web/sites/OLDCODE", 404, { title: "Not Found" });
    await page.goto("/q/OLDCODE");
    await expect(page.getByText(/This QR code is not active|Questo QR code non è attivo/)).toBeVisible();
  });
});
