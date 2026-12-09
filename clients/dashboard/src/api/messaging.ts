import { apiFetch } from "@/lib/api-client";

// Club side of the Messaging module (/api/v1/messaging): the club's shared inbox with its linked
// players and its announcements. Players write to the club from the app; any staff member with the
// permission reads and replies, each reply signed with the operator's name.

export type SenderKind = "Player" | "Club";
export type AnnouncementAudience = "AllLinked" | "Members";

/** Server event (SignalR) after a new message in a conversation the club takes part in. */
export const MESSAGING_EVENT = "MessagingChanged";

export type InboxConversationDto = {
  id: string;
  playerId: string;
  playerName: string;
  playerPhotoUrl?: string | null;
  lastMessageAtUtc?: string | null;
  lastMessagePreview?: string | null;
  unreadCount: number;
  /** False once the player unlinked: the history stays, the club can't write. */
  canWrite: boolean;
};

export type MessageDto = {
  id: string;
  conversationId: string;
  senderKind: SenderKind;
  senderPlayerId?: string | null;
  senderName: string;
  senderPhotoUrl?: string | null;
  operatorName?: string | null;
  body: string;
  sentAtUtc: string;
  isMine: boolean;
};

export type AnnouncementDto = {
  id: string;
  clubId: string;
  clubName: string;
  title: string;
  body: string;
  audience: AnnouncementAudience;
  operatorName: string;
  publishedAtUtc: string;
  isRead: boolean;
  /** Formatted text (server-cleaned HTML); null for the older plain-text announcements. */
  bodyHtml?: string | null;
  coverFileId?: string | null;
  /** Server-relative ("/tenants/…") or absolute: pass it through assetUrl. */
  coverImageUrl?: string | null;
  actionLabel?: string | null;
  actionUrl?: string | null;
  /** False for a draft, which only the staff sees. */
  isPublished: boolean;
  editedAtUtc?: string | null;
};

/** What the editor sends; images in bodyHtml are server-relative paths. */
export type AnnouncementInput = {
  title: string;
  audience: AnnouncementAudience;
  bodyHtml: string;
  coverFileId: string | null;
  actionLabel: string | null;
  actionUrl: string | null;
};

/** Owner type of the announcement images in the Files module. */
export const ANNOUNCEMENT_FILES = "ClubAnnouncement";

const base = "/api/v1/messaging";
const conv = (id: string) => `${base}/inbox/${encodeURIComponent(id)}`;

export function listInbox(): Promise<InboxConversationDto[]> {
  return apiFetch<InboxConversationDto[]>(`${base}/inbox`);
}

/** Newest first; pass `before` (the oldest loaded) for older pages. */
export function getInboxMessages(id: string, before?: string): Promise<MessageDto[]> {
  const q = new URLSearchParams({ take: "50" });
  if (before) q.set("before", before);
  return apiFetch<MessageDto[]>(`${conv(id)}/messages?${q.toString()}`);
}

export function sendInboxMessage(id: string, body: string): Promise<MessageDto> {
  return apiFetch<MessageDto>(`${conv(id)}/messages`, { method: "POST", body: JSON.stringify({ body }) });
}

export async function markInboxRead(id: string): Promise<void> {
  await apiFetch<void>(`${conv(id)}/read`, { method: "POST" });
}

/** The conversation with a linked player (created on first use). */
export function startInboxConversation(playerId: string): Promise<string> {
  return apiFetch<string>(`${base}/inbox/players/${encodeURIComponent(playerId)}`, { method: "POST" });
}

export function listClubAnnouncements(): Promise<AnnouncementDto[]> {
  return apiFetch<AnnouncementDto[]>(`${base}/announcements`);
}

/** Creates an announcement: published at once (push to the players) or kept as a draft. */
export function createAnnouncement(input: AnnouncementInput & { publish: boolean }): Promise<string> {
  return apiFetch<string>(`${base}/announcements`, { method: "POST", body: JSON.stringify(input) });
}

/** Changes a draft or a published announcement; `notify` sends the players an "updated" push (published only). */
export async function updateAnnouncement(id: string, input: AnnouncementInput, notify = false): Promise<void> {
  await apiFetch<void>(`${base}/announcements/${encodeURIComponent(id)}`, {
    method: "PUT",
    body: JSON.stringify({ ...input, notify }),
  });
}

/** Publishes a draft and notifies the players. */
export async function publishAnnouncement(id: string): Promise<void> {
  await apiFetch<void>(`${base}/announcements/${encodeURIComponent(id)}/publish`, { method: "POST" });
}

export async function deleteAnnouncement(id: string): Promise<void> {
  await apiFetch<void>(`${base}/announcements/${encodeURIComponent(id)}`, { method: "DELETE" });
}
