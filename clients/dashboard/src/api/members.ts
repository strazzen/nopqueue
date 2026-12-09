import i18n from "@/i18n";
import { apiFetch } from "@/lib/api-client";
import type { PagedResponse } from "@/lib/api-types";

// Club-staff side of the Members module. Players own their profile and decide
// which clubs they link to; the club only sees linked players, and email /
// federation cards only when the player shares them with this club.

export type InvitationStatus = "Pending" | "Accepted" | "Declined" | "Cancelled";

export type FederationCardDto = { federation: string; number: string; validUntil?: string | null };

export type PeerLevelDto = { average?: number | null; count: number };

export type ClubPlayerDto = {
  playerId: string;
  firstName: string;
  lastName: string;
  nickname?: string | null;
  phone: string;
  /** null unless the player shares it with this club. */
  email?: string | null;
  /** null unless the player shares them with this club. */
  federationCards?: FederationCardDto[] | null;
  selfLevel?: number | null;
  peerLevel: PeerLevelDto;
  clubLevel?: number | null;
  membershipType?: string | null;
  membershipValidUntil?: string | null;
  isMember: boolean;
  linkedAtUtc: string;
  /** Public URL of the player's photo (server-relative in development: use assetUrl). */
  photoUrl?: string | null;
  /** null only for profiles created before the app asked it. */
  gender?: "Male" | "Female" | null;
  /** Side of the court (padel). */
  side?: "Unspecified" | "Right" | "Left" | "Both";
};

/** A signed opinion of a player: who gave it, level and optional comment. */
export type PlayerRatingDto = {
  raterPlayerId: string;
  raterFirstName: string;
  raterLastName: string;
  raterNickname?: string | null;
  level: number;
  comment?: string | null;
  updatedAtUtc: string;
};

/** Opinions from players linked to this club; the others are only counted. */
export type ClubPlayerRatingsDto = { ratings: PlayerRatingDto[]; otherClubsCount: number };

export type ClubInvitationDto = {
  invitationId: string;
  email: string;
  status: InvitationStatus;
  createdAtUtc: string;
  respondedAtUtc?: string | null;
};

/** Padel level scale: 1.0–7.0 in steps of 0.5. */
export const LEVELS: number[] = Array.from({ length: 13 }, (_, i) => 1 + i * 0.5);

/**
 * The band of a level and its step inside it: the first score of a band is "base", the second
 * "pieno", the third "avanzato" (e.g. 3.0 = Intermedio pieno).
 */
export function levelLabel(level: number): string {
  const bands: [string, number][] = [["pro", 6], ["competitive", 5], ["advanced", 4], ["intermediate", 2.5], ["beginner", 1]];
  const [band, start] = bands.find(([, from]) => level >= from) ?? bands[bands.length - 1];
  const step = Math.min(2, Math.max(0, Math.round((level - start) / 0.5)));
  return i18n.t(`members.levels.steps.${step}`, { band: i18n.t(`members.levels.${band}`) });
}

export function searchClubPlayers(params: {
  search?: string;
  onlyMembers?: boolean;
  pageNumber?: number;
  pageSize?: number;
}): Promise<PagedResponse<ClubPlayerDto>> {
  const query = new URLSearchParams();
  if (params.search) query.set("search", params.search);
  if (params.onlyMembers) query.set("onlyMembers", "true");
  query.set("pageNumber", String(params.pageNumber ?? 1));
  query.set("pageSize", String(params.pageSize ?? 20));
  return apiFetch<PagedResponse<ClubPlayerDto>>(`/api/v1/members?${query.toString()}`);
}

export function getClubPlayer(playerId: string): Promise<ClubPlayerDto> {
  return apiFetch<ClubPlayerDto>(`/api/v1/members/${encodeURIComponent(playerId)}`);
}

export function listClubPlayerRatings(playerId: string): Promise<ClubPlayerRatingsDto> {
  return apiFetch<ClubPlayerRatingsDto>(`/api/v1/members/${encodeURIComponent(playerId)}/ratings`);
}

/** null clears the club's assessment. */
export async function setClubLevel(playerId: string, level: number | null): Promise<void> {
  await apiFetch<void>(`/api/v1/members/${encodeURIComponent(playerId)}/club-level`, {
    method: "PUT",
    body: JSON.stringify({ level }),
  });
}

export async function setMembership(playerId: string, membershipType: string, validUntil: string): Promise<void> {
  await apiFetch<void>(`/api/v1/members/${encodeURIComponent(playerId)}/membership`, {
    method: "PUT",
    body: JSON.stringify({ membershipType, validUntil }),
  });
}

export async function removeMembership(playerId: string): Promise<void> {
  await apiFetch<void>(`/api/v1/members/${encodeURIComponent(playerId)}/membership`, { method: "DELETE" });
}

export function listClubInvitations(status?: InvitationStatus): Promise<ClubInvitationDto[]> {
  const qs = status ? `?status=${status}` : "";
  return apiFetch<ClubInvitationDto[]>(`/api/v1/members/invitations${qs}`);
}

export function invitePlayer(email: string): Promise<string> {
  return apiFetch<string>("/api/v1/members/invitations", {
    method: "POST",
    body: JSON.stringify({ email }),
  });
}

export async function cancelInvitation(invitationId: string): Promise<void> {
  await apiFetch<void>(`/api/v1/members/invitations/${encodeURIComponent(invitationId)}`, { method: "DELETE" });
}
