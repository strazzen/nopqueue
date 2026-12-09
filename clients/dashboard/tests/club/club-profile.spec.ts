// Club profile page: description and position (coordinates from a pasted Google Maps link) and the gallery.
import { expect, test } from "@playwright/test";
import { mockJsonResponse } from "../helpers/api-mocks";
import { installShellMocks } from "../helpers/shell-mocks";
import { seedAuthedSession, TEST_USER } from "../helpers/auth-seed";

const PROFILE = {
  clubId: "acme",
  clubName: "Acme Corp",
  description: null,
  address: null,
  city: null,
  phone: null,
  website: null,
  latitude: null,
  longitude: null,
  media: [
    { id: "m1", kind: "Photo", url: "/tenants/acme/clubgallery/campo.png", caption: "Campo centrale", isCover: true, sortOrder: 0 },
    { id: "m2", kind: "VideoLink", url: "https://youtu.be/abc123xyz", caption: null, isCover: false, sortOrder: 1 },
  ],
};

test.beforeEach(async ({ page }) => {
  await seedAuthedSession(page, TEST_USER);
  await installShellMocks(page);
  await mockJsonResponse(page, "**/api/v1/identity/permissions", [
    "Permissions.Members.ClubProfile.View",
    "Permissions.Members.ClubProfile.Manage",
  ]);
  await mockJsonResponse(page, "**/api/v1/members/club-profile", PROFILE);
});

test.describe("club/profile", () => {
  test("fills the coordinates from a Google Maps link and saves", async ({ page }) => {
    await page.goto("/club/profile");
    await page.getByLabel("Address").fill("Via dello Sport 10");
    await page.getByLabel("Google Maps link").fill("https://www.google.com/maps/place/Acme/@41.4921,13.8318,17z");
    await expect(page.getByLabel("Latitude")).toHaveValue("41.4921");
    await expect(page.getByLabel("Longitude")).toHaveValue("13.8318");
    await expect(page.getByRole("link", { name: "Open in Google Maps" })).toHaveAttribute(
      "href",
      "https://www.google.com/maps/search/?api=1&query=41.4921,13.8318",
    );

    // Wait for the PUT itself: a background refetch (GET) of the same URL may come first.
    const save = page.waitForRequest((r) => r.url().endsWith("/api/v1/members/club-profile") && r.method() === "PUT");
    await page.getByRole("button", { name: "Save" }).click();
    expect((await save).postDataJSON()).toMatchObject({ address: "Via dello Sport 10", latitude: 41.4921, longitude: 13.8318, description: null });
  });

  test("finds the coordinates from the address, Italy preselected", async ({ page }) => {
    await mockJsonResponse(page, "**/api/v1/members/club-profile/locate", {
      latitude: 41.479697,
      longitude: 13.81585,
      placeName: "Via Casilina Nord, Cassino, Frosinone, Lazio, Italia",
    });
    await page.goto("/club/profile");
    await expect(page.getByLabel("Country")).toHaveValue("IT");
    await page.getByLabel("Address").fill("Via Casilina Nord 1");
    await page.getByLabel("City").fill("Cassino");

    const locate = page.waitForRequest((r) => r.url().endsWith("/club-profile/locate") && r.method() === "POST");
    await page.getByRole("button", { name: "Find on the map" }).click();
    expect((await locate).postDataJSON()).toEqual({ address: "Via Casilina Nord 1", city: "Cassino", country: "IT" });
    await expect(page.getByLabel("Latitude")).toHaveValue("41.479697");
    await expect(page.getByLabel("Longitude")).toHaveValue("13.81585");
    await expect(page.getByText(/Found: Via Casilina Nord/)).toBeVisible();
  });

  test("shows the gallery with the cover and adds a YouTube link", async ({ page }) => {
    await page.goto("/club/profile");
    await expect(page.getByText("Campo centrale")).toBeVisible();
    await expect(page.getByText("Cover", { exact: true })).toBeVisible();
    await expect(page.getByText("Video link")).toBeVisible();

    await mockJsonResponse(page, "**/api/v1/members/club-profile/media", "00000000-0000-0000-0000-0000000000m3");
    const add = page.waitForRequest((r) => r.url().endsWith("/club-profile/media") && r.method() === "POST");
    await page.getByLabel("YouTube or Vimeo link").fill("https://www.youtube.com/watch?v=dQw4w9WgXcQ");
    await page.getByRole("button", { name: "Add link" }).click();
    expect((await add).postDataJSON()).toEqual({ fileId: null, videoUrl: "https://www.youtube.com/watch?v=dQw4w9WgXcQ", caption: null });
  });

  test("uploads a photo to the gallery as a public file", async ({ page }) => {
    await mockJsonResponse(page, "**/api/v1/files/upload-url", {
      fileAssetId: "f1",
      uploadUrl: "https://uploads.test/put/f1",
      requiredHeaders: { "Content-Type": "image/png" },
      expiresAt: "2030-01-01T00:00:00Z",
    });
    await page.route("https://uploads.test/**", (route) =>
      route.fulfill({ status: 200, headers: { "Access-Control-Allow-Origin": "*" }, body: "" }),
    );
    await mockJsonResponse(page, "**/api/v1/files/f1/finalize", {
      id: "f1", ownerType: "ClubGallery", ownerId: null, originalFileName: "campo.png", contentType: "image/png",
      sizeBytes: 3, visibility: "Public", status: "Available", scanStatus: 1, createdAtUtc: "2026-10-27T10:00:00Z",
      publicUrl: "/tenants/acme/clubgallery/campo.png",
    });
    await mockJsonResponse(page, "**/api/v1/members/club-profile/media", "00000000-0000-0000-0000-0000000000m4");

    await page.goto("/club/profile");
    const request = page.waitForRequest((r) => r.url().endsWith("/api/v1/files/upload-url") && r.method() === "POST");
    const add = page.waitForRequest((r) => r.url().endsWith("/club-profile/media") && r.method() === "POST");
    await page.locator('input[type="file"]').setInputFiles({ name: "campo.png", mimeType: "image/png", buffer: Buffer.from([1, 2, 3]) });

    expect((await request).postDataJSON()).toMatchObject({ ownerType: "ClubGallery", visibility: "Public", category: "Image" });
    expect((await add).postDataJSON()).toEqual({ fileId: "f1", videoUrl: null, caption: null });
  });
});
