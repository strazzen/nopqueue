import { expect, test, type Page } from "@playwright/test";
import { mockJsonResponse } from "../helpers/api-mocks";
import { seedAuthedSession, TEST_USER } from "../helpers/auth-seed";
import { installShellMocks, paged } from "../helpers/shell-mocks";

// Trash is tabbed. Default tab = Tickets → GET /api/v1/tickets/trash.
// The trash row VM only reads { id, title, number, deletedOnUtc, deletedBy } for
// tickets, so we send a lean ticket shape.
function trashedTicket(over: Record<string, unknown> = {}) {
  return {
    id: "t-1",
    number: "TCK-0042",
    title: "Lights broken on court 3",
    createdAtUtc: "2026-05-01T00:00:00.000Z",
    deletedOnUtc: "2026-05-20T12:00:00.000Z",
    deletedBy: "11111111-2222-3333-4444-555555555555",
    ...over,
  };
}

function trashedFile(over: Record<string, unknown> = {}) {
  return {
    id: "f-9",
    originalFileName: "tournament-poster.pdf",
    contentType: "application/pdf",
    createdAtUtc: "2026-05-01T00:00:00.000Z",
    deletedOnUtc: "2026-05-19T09:00:00.000Z",
    deletedBy: "11111111-2222-3333-4444-555555555555",
    ...over,
  };
}

// Trash tabs are permission-gated (mirrors src/lib/trash-permissions.ts). The
// dashboard reads the user's permission set from GET /identity/permissions, so
// tests grant tabs by re-mocking that endpoint AFTER installShellMocks (which
// defaults it to []); Playwright matches the most-recently-registered route.
const TRASH_PERMS = {
  tickets: "Permissions.Tickets.Restore",
  files: "Permissions.Files.ViewTrash",
} as const;

const ALL_TRASH_PERMS = Object.values(TRASH_PERMS);

async function grantPermissions(page: Page, perms: readonly string[]): Promise<void> {
  await mockJsonResponse(page, "**/api/v1/identity/permissions", perms);
}

test.beforeEach(async ({ page }) => {
  await seedAuthedSession(page, TEST_USER);
  await installShellMocks(page);
  // Default: the user can reach every trash tab. Gating-specific tests override.
  await grantPermissions(page, ALL_TRASH_PERMS);
});

test.describe("system/trash", () => {
  test("renders the 'Recycle bin' heading + a trashed ticket row (default tab)", async ({
    page,
  }) => {
    await mockJsonResponse(
      page,
      "**/api/v1/tickets/trash**",
      paged([trashedTicket()], { totalCount: 1 }),
    );

    await page.goto("/system/trash");

    await expect(
      page.getByRole("heading", { name: "Recycle bin", level: 1 }),
    ).toBeVisible();

    // Row title renders in the hidden mobile card AND the desktop row →
    // assert on the last (visible desktop) occurrence.
    await expect(page.getByText("Lights broken on court 3").last()).toBeVisible();
    await expect(page.getByText(/1 tickets in trash/i)).toBeVisible();
    // Each row has a Restore action.
    await expect(page.getByRole("button", { name: /restore/i }).last()).toBeVisible();
  });

  test("renders the empty state for the tickets tab", async ({ page }) => {
    await mockJsonResponse(page, "**/api/v1/tickets/trash**", paged([], { totalCount: 0 }));

    await page.goto("/system/trash");

    await expect(
      page.getByRole("heading", { name: /the tickets trash is empty/i }),
    ).toBeVisible();
    await expect(page.getByRole("button", { name: /back to tickets/i })).toBeVisible();
  });

  test("switching to the Files tab loads the files trash endpoint", async ({ page }) => {
    await mockJsonResponse(
      page,
      "**/api/v1/tickets/trash**",
      paged([trashedTicket()], { totalCount: 1 }),
    );
    await mockJsonResponse(page, "**/api/v1/files/trash**", paged([trashedFile()], { totalCount: 1 }));

    await page.goto("/system/trash");
    await expect(
      page.getByRole("heading", { name: "Recycle bin", level: 1 }),
    ).toBeVisible();

    const reqPromise = page.waitForRequest(
      (r) => r.url().includes("/api/v1/files/trash"),
      { timeout: 5_000 },
    );
    // Tab pills are buttons; scope to the nav landmark to avoid ambiguity.
    await page
      .getByRole("navigation", { name: /trash sections/i })
      .getByRole("button", { name: "Files" })
      .click();
    await reqPromise;

    await expect(page.getByText("tournament-poster.pdf").last()).toBeVisible();
    await expect(page.getByText(/1 files in trash/i)).toBeVisible();
  });

  test("hides tabs the user lacks permission for, defaulting to the first visible one", async ({
    page,
  }) => {
    // Only Files is reachable — Tickets (the hard-coded default tab) is gated
    // away, so the page must fall back to the first visible tab (Files).
    await grantPermissions(page, [TRASH_PERMS.files]);
    await mockJsonResponse(page, "**/api/v1/files/trash**", paged([trashedFile()], { totalCount: 1 }));

    await page.goto("/system/trash");

    const tabs = page.getByRole("navigation", { name: /trash sections/i });
    await expect(tabs.getByRole("button", { name: "Files" })).toBeVisible();
    // Gated tabs are absent entirely — not just disabled.
    await expect(tabs.getByRole("button", { name: "Tickets" })).toHaveCount(0);

    // Defaulted to Files (first visible) and loaded its data, not a 403.
    await expect(page.getByText(/1 files in trash/i)).toBeVisible();
  });

  test("shows a no-access empty state when the user has no trash permissions", async ({
    page,
  }) => {
    await grantPermissions(page, []);

    await page.goto("/system/trash");

    await expect(
      page.getByRole("heading", { name: /no recycle bins available/i }),
    ).toBeVisible();
    // No tab rail at all.
    await expect(
      page.getByRole("navigation", { name: /trash sections/i }),
    ).toHaveCount(0);
  });
});
