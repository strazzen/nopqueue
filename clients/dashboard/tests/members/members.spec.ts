// E2E coverage for the club-staff Members pages: linked players (with
// consent-gated fields) and invitations. All /api/v1/members calls are mocked.
//
// The players list renders a hidden mobile card and a desktop row per player,
// so row assertions use .last() to hit a single match.

import { expect, test } from "@playwright/test";
import { captureRequest, mockJsonResponse } from "../helpers/api-mocks";
import { seedAuthedSession, TEST_USER } from "../helpers/auth-seed";
import { installShellMocks, paged } from "../helpers/shell-mocks";

const MARIO = {
  playerId: "00000000-0000-0000-0000-00000000b001",
  firstName: "Mario",
  lastName: "Rossi",
  nickname: "Mariolone",
  phone: "+39 333 1234567",
  email: "mario@example.com",
  federationCards: [{ federation: "FITP", number: "PD-1", validUntil: "2027-12-31" }],
  selfLevel: 4,
  peerLevel: { average: 4.5, count: 2 },
  clubLevel: 4.5,
  membershipType: "Annuale",
  membershipValidUntil: "2027-10-06",
  isMember: true,
  linkedAtUtc: "2026-10-06T08:00:00Z",
};

const LUCIA = {
  ...MARIO,
  playerId: "00000000-0000-0000-0000-00000000b002",
  firstName: "Lucia",
  lastName: "Bianchi",
  nickname: null,
  phone: "347 7654321",
  email: null,
  federationCards: null,
  selfLevel: 3,
  peerLevel: { average: null, count: 0 },
  clubLevel: null,
  membershipType: null,
  membershipValidUntil: null,
  isMember: false,
};

test.beforeEach(async ({ page }) => {
  await seedAuthedSession(page, TEST_USER);
  await installShellMocks(page);
});

test.describe("members/players", () => {
  test("lists linked players and hides what they don't share", async ({ page }) => {
    await mockJsonResponse(page, "**/api/v1/members?**", paged([LUCIA, MARIO]));

    await page.goto("/members");

    await expect(page.getByRole("heading", { name: /^players/i })).toBeVisible();
    await expect(page.getByText("Mario Rossi").last()).toBeVisible();
    await expect(page.getByText("mario@example.com")).toBeVisible();
    await expect(page.getByText("email not shared")).toBeVisible();
    await expect(page.getByText("Annuale")).toBeVisible();
    await expect(page.getByText("Not a member")).toBeVisible();
  });

  test("shows the empty state when no player linked yet", async ({ page }) => {
    await mockJsonResponse(page, "**/api/v1/members?**", paged([]));

    await page.goto("/members");

    await expect(page.getByRole("heading", { name: /no players linked yet/i })).toBeVisible();
  });

  test("sets the club level of a player from the dialog", async ({ page }) => {
    await mockJsonResponse(page, "**/api/v1/members?**", paged([LUCIA]));
    const save = captureRequest(page, `**/api/v1/members/${LUCIA.playerId}/club-level`);

    await page.goto("/members");
    await page.getByRole("button", { name: "Open Lucia Bianchi" }).last().click();

    const dialog = page.getByRole("dialog");
    await expect(dialog.getByText("not shared by the player").first()).toBeVisible();
    await dialog.getByLabel(/club level/i).selectOption("3.5");
    await dialog.getByRole("button", { name: "Save" }).click();

    const { body } = await save.value();
    expect(body).toEqual({ level: 3.5 });
  });

  test("shows the signed opinions the player received", async ({ page }) => {
    await mockJsonResponse(page, "**/api/v1/members?**", paged([MARIO]));
    await mockJsonResponse(page, `**/api/v1/members/${MARIO.playerId}/ratings`, {
      ratings: [
        {
          raterPlayerId: LUCIA.playerId,
          raterFirstName: "Lucia",
          raterLastName: "Bianchi",
          raterNickname: null,
          level: 4.5,
          comment: "Forte a rete",
          updatedAtUtc: "2026-10-14T08:00:00Z",
        },
      ],
      otherClubsCount: 1,
    });

    await page.goto("/members");
    await page.getByRole("button", { name: "Open Mario Rossi" }).last().click();

    const dialog = page.getByRole("dialog");
    await expect(dialog.getByText("Opinions received")).toBeVisible();
    await expect(dialog.getByText("Lucia Bianchi")).toBeVisible();
    await expect(dialog.getByText("Forte a rete")).toBeVisible();
    await expect(dialog.getByText("+ 1 opinion from players of other clubs")).toBeVisible();
  });
});

test.describe("members/invitations", () => {
  test("sends an invitation and lists pending ones", async ({ page }) => {
    await mockJsonResponse(page, "**/api/v1/members/invitations?status=Pending", [
      {
        invitationId: "00000000-0000-0000-0000-00000000c001",
        email: "anna@example.com",
        status: "Pending",
        createdAtUtc: "2026-10-06T08:00:00Z",
        respondedAtUtc: null,
      },
    ]);
    const send = captureRequest(page, "**/api/v1/members/invitations");

    await page.goto("/members/invitations");

    await expect(page.getByText("anna@example.com")).toBeVisible();
    await page.getByLabel("Player email").fill("luca@example.com");
    await page.getByRole("button", { name: /send invitation/i }).click();

    const { body } = await send.value();
    expect(body).toEqual({ email: "luca@example.com" });
  });
});
