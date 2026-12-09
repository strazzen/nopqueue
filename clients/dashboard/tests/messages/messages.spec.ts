// Club inbox and announcements (Messaging module). All /api/v1/messaging calls are mocked.
import { expect, test } from "@playwright/test";
import { mockJsonResponse } from "../helpers/api-mocks";
import { installShellMocks } from "../helpers/shell-mocks";
import { seedAuthedSession, TEST_USER } from "../helpers/auth-seed";

const CONVERSATION = {
  id: "c1",
  playerId: "p1",
  playerName: "Mario Rossi",
  playerPhotoUrl: null,
  lastMessageAtUtc: "2026-10-14T09:00:00Z",
  lastMessagePreview: "Il campo 2 ha le luci rotte",
  unreadCount: 1,
  canWrite: true,
};

const MESSAGES = [
  {
    id: "m2",
    conversationId: "c1",
    senderKind: "Player",
    senderPlayerId: "p1",
    senderName: "Mario Rossi",
    operatorName: null,
    body: "Il campo 2 ha le luci rotte",
    sentAtUtc: "2026-10-14T09:00:00Z",
    isMine: false,
  },
];

test.beforeEach(async ({ page }) => {
  await seedAuthedSession(page, TEST_USER);
  await installShellMocks(page);
  await mockJsonResponse(page, "**/api/v1/identity/permissions", [
    "Permissions.Messaging.Inbox.View",
    "Permissions.Messaging.Inbox.Manage",
    "Permissions.Messaging.Announcements.View",
    "Permissions.Messaging.Announcements.Manage",
  ]);
  await mockJsonResponse(page, "**/api/v1/members?**", { items: [], pageNumber: 1, pageSize: 200, totalCount: 0, totalPages: 0 });
  await mockJsonResponse(page, "**/api/v1/messaging/inbox", [CONVERSATION]);
  await mockJsonResponse(page, "**/api/v1/messaging/inbox/c1/messages?**", MESSAGES);
  await mockJsonResponse(page, "**/api/v1/messaging/inbox/c1/read", "");
  await mockJsonResponse(page, "**/api/v1/messaging/announcements", []);
});

test.describe("club/messages", () => {
  test("opens a conversation, marks it read and replies", async ({ page }) => {
    await page.goto("/club/messages");
    const read = page.waitForRequest((r) => r.url().endsWith("/messaging/inbox/c1/read") && r.method() === "POST");
    await page.getByRole("button", { name: /Mario Rossi/ }).click();
    await read;
    await expect(page.getByText("Il campo 2 ha le luci rotte").last()).toBeVisible();

    await mockJsonResponse(page, "**/api/v1/messaging/inbox/c1/messages", { ...MESSAGES[0], id: "m3", isMine: true });
    const send = page.waitForRequest((r) => r.url().endsWith("/messaging/inbox/c1/messages") && r.method() === "POST");
    await page.getByLabel("Reply").fill("Grazie, interveniamo oggi.");
    await page.getByRole("button", { name: "Send" }).click();
    expect((await send).postDataJSON()).toEqual({ body: "Grazie, interveniamo oggi." });
  });

  test("a conversation with an unlinked player is read-only", async ({ page }) => {
    await mockJsonResponse(page, "**/api/v1/messaging/inbox", [{ ...CONVERSATION, canWrite: false }]);
    await page.goto("/club/messages");
    await page.getByRole("button", { name: /Mario Rossi/ }).click();
    await expect(page.getByText(/no longer linked/)).toBeVisible();
    await expect(page.getByLabel("Reply")).toHaveCount(0);
  });

  test("writes a formatted announcement with the editor and publishes it to members", async ({ page }) => {
    await page.goto("/club/messages");
    await page.getByRole("tab", { name: "Announcements" }).click();
    await page.getByRole("button", { name: "New announcement" }).click();
    await mockJsonResponse(page, "**/api/v1/messaging/announcements", "a1");
    const publish = page.waitForRequest((r) => r.url().endsWith("/messaging/announcements") && r.method() === "POST");
    await page.locator("#ann-title").fill("Torneo sociale");
    await page.getByRole("textbox", { name: "Text", exact: true }).click();
    await page.keyboard.type("Sabato torneo ");
    await page.getByRole("button", { name: "Bold" }).click();
    await page.keyboard.type("per i soci");
    await page.getByLabel("Recipients").selectOption("Members");
    await page.locator("#ann-action-label").fill("Iscriviti");
    await page.locator("#ann-action-url").fill("https://nopqueue.tech/torneo");
    // The preview shows the announcement as the app will.
    await expect(page.locator(".announcement-html strong", { hasText: "per i soci" }).last()).toBeVisible();
    await page.getByRole("button", { name: "Publish" }).click();
    expect((await publish).postDataJSON()).toEqual({
      title: "Torneo sociale",
      audience: "Members",
      bodyHtml: "<p>Sabato torneo <strong>per i soci</strong></p>",
      coverFileId: null,
      actionLabel: "Iscriviti",
      actionUrl: "https://nopqueue.tech/torneo",
      publish: true,
    });
  });

  test("a draft is published from the list; a published one is edited, notifying again only on request", async ({ page }) => {
    const base = {
      clubId: "acme",
      clubName: "Acme",
      audience: "AllLinked",
      operatorName: "Staff",
      isRead: true,
      bodyHtml: "<h2>Sabato</h2><p>Torneo</p>",
      coverFileId: null,
      coverImageUrl: null,
      actionLabel: null,
      actionUrl: null,
      editedAtUtc: null,
    };
    await mockJsonResponse(page, "**/api/v1/messaging/announcements", [
      { ...base, id: "d1", title: "Bozza torneo", body: "Sabato\nTorneo", publishedAtUtc: "2026-11-25T09:00:00Z", isPublished: false },
      { ...base, id: "p1", title: "Chiusura", body: "Luned\u00ec chiusi", bodyHtml: null, publishedAtUtc: "2026-11-20T09:00:00Z", isPublished: true },
    ]);
    await mockJsonResponse(page, "**/api/v1/messaging/announcements/d1/publish", "");
    await page.goto("/club/messages");
    await page.getByRole("tab", { name: "Announcements" }).click();

    const draft = page.locator("article", { hasText: "Bozza torneo" });
    await expect(draft.getByText("Draft")).toBeVisible();
    const publish = page.waitForRequest((r) => r.url().endsWith("/messaging/announcements/d1/publish") && r.method() === "POST");
    await draft.getByRole("button", { name: "Publish" }).click();
    await publish;

    await page.locator("article", { hasText: "Chiusura" }).getByRole("button", { name: "Edit" }).click();
    await expect(page.getByText(/only if you choose to notify them again/)).toBeVisible();
    await expect(page.locator(".tiptap")).toContainText("Luned\u00ec chiusi");
    await expect(page.getByRole("button", { name: "Save changes" })).toBeVisible();

    await mockJsonResponse(page, "**/api/v1/messaging/announcements/p1", "");
    await page.getByLabel(/Notify the players again/).check();
    const update = page.waitForRequest((r) => r.url().endsWith("/messaging/announcements/p1") && r.method() === "PUT");
    await page.getByRole("button", { name: "Save and notify" }).click();
    expect((await update).postDataJSON()).toMatchObject({ title: "Chiusura", notify: true });
  });
});
