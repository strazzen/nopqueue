import { apiFetch, ApiRequestError } from "@/lib/api-client";

// The club's public card (Members module, /api/v1/members/club-profile): description, position and
// gallery. Every player sees it in the app; the staff edits it here.

export type ClubMediaKind = "Photo" | "Video" | "VideoLink";

export type ClubMediaDto = {
  id: string;
  kind: ClubMediaKind;
  /** Public URL: server-relative for local storage (use assetUrl), absolute for S3 and links. */
  url: string;
  caption?: string | null;
  isCover: boolean;
  sortOrder: number;
};

export type ClubProfileDto = {
  clubId: string;
  clubName: string;
  description?: string | null;
  address?: string | null;
  city?: string | null;
  phone?: string | null;
  website?: string | null;
  latitude?: number | null;
  longitude?: number | null;
  /** ISO 3166 two-letter code (IT, ES, …). */
  country?: string | null;
  countryName?: string | null;
  media: ClubMediaDto[];
};

export type ClubProfileInput = Omit<ClubProfileDto, "clubId" | "clubName" | "media" | "countryName">;

/** Coordinates found for an address (OpenStreetMap) and the place they belong to. */
export type ClubLocationDto = { latitude: number; longitude: number; placeName: string };

const base = "/api/v1/members/club-profile";
const mediaUrl = (id: string) => `${base}/media/${encodeURIComponent(id)}`;

export function getClubProfile(): Promise<ClubProfileDto> {
  return apiFetch<ClubProfileDto>(base);
}

export async function updateClubProfile(input: ClubProfileInput): Promise<void> {
  await apiFetch<void>(base, { method: "PUT", body: JSON.stringify(input) });
}

/** The coordinates of an address, or null when OpenStreetMap does not find it. */
export async function findClubLocation(input: { address: string | null; city: string | null; country: string | null }): Promise<ClubLocationDto | null> {
  try {
    return await apiFetch<ClubLocationDto>(`${base}/locate`, { method: "POST", body: JSON.stringify(input) });
  } catch (err) {
    if (err instanceof ApiRequestError && err.status === 404) return null;
    throw err;
  }
}

/** An uploaded public file (fileId) or a YouTube/Vimeo link (videoUrl). */
export function addClubMedia(input: { fileId: string | null; videoUrl: string | null; caption: string | null }): Promise<string> {
  return apiFetch<string>(`${base}/media`, { method: "POST", body: JSON.stringify(input) });
}

export async function updateClubMedia(id: string, caption: string | null): Promise<void> {
  await apiFetch<void>(mediaUrl(id), { method: "PUT", body: JSON.stringify({ caption }) });
}

export async function setClubMediaCover(id: string): Promise<void> {
  await apiFetch<void>(`${mediaUrl(id)}/cover`, { method: "POST" });
}

export async function reorderClubMedia(mediaIds: string[]): Promise<void> {
  await apiFetch<void>(`${base}/media/order`, { method: "PUT", body: JSON.stringify({ mediaIds }) });
}

export async function removeClubMedia(id: string): Promise<void> {
  await apiFetch<void>(mediaUrl(id), { method: "DELETE" });
}
