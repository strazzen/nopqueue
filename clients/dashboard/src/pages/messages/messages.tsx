import { useEffect, useRef, useState, type FormEvent } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { Lock, Megaphone, MessagesSquare, Pencil, Plus, Send, Trash2 } from "lucide-react";
import { useTranslation } from "react-i18next";
import { toast } from "sonner";
import {
  MESSAGING_EVENT,
  deleteAnnouncement,
  getInboxMessages,
  listClubAnnouncements,
  listInbox,
  markInboxRead,
  publishAnnouncement,
  sendInboxMessage,
  startInboxConversation,
  type AnnouncementDto,
  type InboxConversationDto,
} from "@/api/messaging";
import { useAuth } from "@/auth/use-auth";
import { Button } from "@/components/ui/button";
import { EntityInitialsAvatar, EntityPageHeader, EntityStatusBadge } from "@/components/list";
import { env } from "@/env";
import { assetUrl } from "@/lib/asset-url";
import { cn } from "@/lib/cn";
import { dateLocale, describe } from "@/lib/list-helpers";
import { useLinkedPlayers } from "@/pages/bookings/booking-utils";
import { selectClass, textareaClass } from "@/pages/courts/court-utils";
import { useRealtimeEvent } from "@/realtime/realtime-context";
import { AnnouncementEditor } from "./announcement-editor";

const MANAGE_INBOX = "Permissions.Messaging.Inbox.Manage";
const MANAGE_ANNOUNCEMENTS = "Permissions.Messaging.Announcements.Manage";

type Tab = "inbox" | "announcements";

const when = (iso?: string | null) =>
  iso ? new Date(iso).toLocaleString(dateLocale(), { day: "2-digit", month: "short", hour: "2-digit", minute: "2-digit" }) : "";

/** The club's messages with its players (shared inbox) and its announcements. */
export function MessagesPage() {
  const { t } = useTranslation();
  const [tab, setTab] = useState<Tab>("inbox");
  const queryClient = useQueryClient();

  // A new message in one of the club's conversations: reload the inbox and the open thread.
  useRealtimeEvent(MESSAGING_EVENT, () => void queryClient.invalidateQueries({ queryKey: ["messaging"] }));

  return (
    <div className="space-y-4 sm:space-y-6">
      <EntityPageHeader icon={MessagesSquare} title={t("messaging.title")} description={t("messaging.description")} />
      <div role="tablist" className="flex gap-1.5">
        {(["inbox", "announcements"] as const).map((key) => (
          <button
            key={key}
            type="button"
            role="tab"
            aria-selected={tab === key}
            onClick={() => setTab(key)}
            className={cn(
              "h-9 cursor-pointer rounded-full border px-4 text-[13px] font-semibold transition-colors",
              tab === key
                ? "border-transparent bg-[var(--color-primary)] text-[var(--color-primary-foreground)]"
                : "border-[var(--color-border)] text-[var(--color-muted-foreground)] hover:text-[var(--color-foreground)]",
            )}
          >
            {t(`messaging.tabs.${key}`)}
          </button>
        ))}
      </div>
      {tab === "inbox" ? <Inbox /> : <Announcements />}
    </div>
  );
}

function Avatar({ name, photoUrl }: { name: string; photoUrl?: string | null }) {
  const src = assetUrl(photoUrl);
  return src ? (
    <img src={src} alt="" className="size-9 shrink-0 rounded-full object-cover" />
  ) : (
    <EntityInitialsAvatar name={name} size={36} />
  );
}

function Inbox() {
  const { t } = useTranslation();
  const { user } = useAuth();
  const canManage = (user?.permissions ?? []).includes(MANAGE_INBOX);
  const queryClient = useQueryClient();
  const [selected, setSelected] = useState<string | null>(null);
  const [newPlayer, setNewPlayer] = useState("");
  const inbox = useQuery({ queryKey: ["messaging", "inbox"], queryFn: listInbox });
  const players = useLinkedPlayers(canManage);

  const startMutation = useMutation({
    mutationFn: (playerId: string) => startInboxConversation(playerId),
    onSuccess: (id) => {
      setNewPlayer("");
      setSelected(id);
      void queryClient.invalidateQueries({ queryKey: ["messaging", "inbox"] });
    },
    onError: (err) => toast.error(t("messaging.failed"), { description: describe(err) }),
  });

  const conversations = inbox.data ?? [];
  const current = conversations.find((c) => c.id === selected) ?? null;

  return (
    <div className="grid gap-4 lg:grid-cols-[320px_1fr]">
      <section className="space-y-3 rounded-xl border border-[var(--color-border)] bg-[var(--color-card)] p-3">
        {canManage && (
          <div className="flex gap-2">
            <select
              aria-label={t("messaging.writeTo")}
              value={newPlayer}
              onChange={(e) => setNewPlayer(e.target.value)}
              className={selectClass}
            >
              <option value="">{t("messaging.writeTo")}</option>
              {(players.data ?? []).map((p) => (
                <option key={p.playerId} value={p.playerId}>
                  {p.firstName} {p.lastName}
                </option>
              ))}
            </select>
            <Button size="sm" disabled={!newPlayer || startMutation.isPending} onClick={() => startMutation.mutate(newPlayer)}>
              {t("messaging.open")}
            </Button>
          </div>
        )}
        {inbox.isError && <p role="alert" className="text-[12.5px] text-[var(--color-destructive)]">{describe(inbox.error)}</p>}
        {conversations.length === 0 && !inbox.isLoading ? (
          <p className="px-1 py-6 text-center text-[13px] text-[var(--color-muted-foreground)]">{t("messaging.emptyInbox")}</p>
        ) : (
          <ul className="divide-y divide-[var(--color-border)]">
            {conversations.map((c) => (
              <li key={c.id}>
                <button
                  type="button"
                  onClick={() => setSelected(c.id)}
                  className={cn(
                    "flex w-full items-center gap-3 rounded-lg px-2 py-2.5 text-left transition-colors hover:bg-[var(--color-muted)]",
                    c.id === selected && "bg-[var(--color-muted)]",
                  )}
                >
                  <Avatar name={c.playerName} photoUrl={c.playerPhotoUrl} />
                  <span className="min-w-0 flex-1">
                    <span className="flex items-center gap-2">
                      <span className={cn("truncate text-[13.5px]", c.unreadCount > 0 ? "font-semibold" : "font-medium")}>
                        {c.playerName}
                      </span>
                      <span className="ml-auto shrink-0 text-[11px] text-[var(--color-muted-foreground)]">{when(c.lastMessageAtUtc)}</span>
                    </span>
                    <span className="flex items-center gap-2">
                      <span className="truncate text-[12px] text-[var(--color-muted-foreground)]">
                        {c.lastMessagePreview ?? t("messaging.noMessages")}
                      </span>
                      {c.unreadCount > 0 && (
                        <span className="ml-auto shrink-0 rounded-full bg-[var(--color-primary)] px-1.5 text-[11px] font-semibold text-[var(--color-primary-foreground)]">
                          {c.unreadCount}
                        </span>
                      )}
                    </span>
                  </span>
                </button>
              </li>
            ))}
          </ul>
        )}
      </section>

      {current ? (
        <Thread conversation={current} canManage={canManage} />
      ) : (
        <section className="flex min-h-[320px] items-center justify-center rounded-xl border border-dashed border-[var(--color-border)] text-[13px] text-[var(--color-muted-foreground)]">
          {t("messaging.pickConversation")}
        </section>
      )}
    </div>
  );
}

function Thread({ conversation, canManage }: { conversation: InboxConversationDto; canManage: boolean }) {
  const { t } = useTranslation();
  const queryClient = useQueryClient();
  const [text, setText] = useState("");
  const bottomRef = useRef<HTMLDivElement>(null);
  const messages = useQuery({
    queryKey: ["messaging", "thread", conversation.id],
    queryFn: () => getInboxMessages(conversation.id),
  });
  const list = [...(messages.data ?? [])].reverse();

  // Reading the thread marks it read for the whole staff.
  useEffect(() => {
    if (conversation.unreadCount > 0) {
      void markInboxRead(conversation.id).then(() => queryClient.invalidateQueries({ queryKey: ["messaging", "inbox"] }));
    }
  }, [conversation.id, conversation.unreadCount, messages.dataUpdatedAt, queryClient]);
  useEffect(() => {
    // Braces matter: scrollIntoView returns a Promise in recent browsers, and an effect may only return a cleanup.
    bottomRef.current?.scrollIntoView({ block: "end" });
  }, [list.length]);

  const send = useMutation({
    mutationFn: (input: { id: string; body: string }) => sendInboxMessage(input.id, input.body),
    onSuccess: () => {
      setText("");
      void queryClient.invalidateQueries({ queryKey: ["messaging"] });
    },
    onError: (err) => toast.error(t("messaging.failed"), { description: describe(err) }),
  });

  const onSubmit = (e: FormEvent<HTMLFormElement>) => {
    e.preventDefault();
    if (text.trim()) send.mutate({ id: conversation.id, body: text.trim() });
  };

  return (
    <section className="flex min-h-[420px] flex-col rounded-xl border border-[var(--color-border)] bg-[var(--color-card)]">
      <header className="flex items-center gap-3 border-b border-[var(--color-border)] px-4 py-3">
        <Avatar name={conversation.playerName} photoUrl={conversation.playerPhotoUrl} />
        <h2 className="text-[14px] font-semibold">{conversation.playerName}</h2>
      </header>
      <div className="max-h-[520px] flex-1 space-y-2 overflow-y-auto p-4" aria-live="polite">
        {list.map((m) => (
          <div key={m.id} className={cn("flex", m.isMine ? "justify-end" : "justify-start")}>
            <div
              className={cn(
                "max-w-[75%] rounded-2xl px-3 py-2 text-[13px]",
                m.isMine ? "bg-[var(--color-primary)] text-[var(--color-primary-foreground)]" : "bg-[var(--color-muted)]",
              )}
            >
              <p className="whitespace-pre-line">{m.body}</p>
              <p className={cn("mt-1 text-[10.5px]", m.isMine ? "opacity-80" : "text-[var(--color-muted-foreground)]")}>
                {m.isMine && m.operatorName ? `${m.operatorName} · ` : ""}
                {when(m.sentAtUtc)}
              </p>
            </div>
          </div>
        ))}
        <div ref={bottomRef} />
      </div>
      {conversation.canWrite ? (
        canManage && (
          <form onSubmit={onSubmit} className="flex items-end gap-2 border-t border-[var(--color-border)] p-3">
            <textarea
              aria-label={t("messaging.reply")}
              placeholder={t("messaging.replyPlaceholder")}
              value={text}
              onChange={(e) => setText(e.target.value)}
              onKeyDown={(e) => {
                if (e.key === "Enter" && !e.shiftKey) {
                  e.preventDefault();
                  e.currentTarget.form?.requestSubmit();
                }
              }}
              maxLength={2000}
              rows={2}
              className={cn(textareaClass, "min-h-0 flex-1")}
            />
            <Button type="submit" disabled={!text.trim() || send.isPending}>
              <Send /> {t("messaging.send")}
            </Button>
          </form>
        )
      ) : (
        <p className="flex items-center gap-2 border-t border-[var(--color-border)] p-3 text-[12.5px] text-[var(--color-muted-foreground)]">
          <Lock className="size-4" /> {t("messaging.closed")}
        </p>
      )}
    </section>
  );
}

function Announcements() {
  const { t } = useTranslation();
  const { user } = useAuth();
  const canManage = (user?.permissions ?? []).includes(MANAGE_ANNOUNCEMENTS);
  const queryClient = useQueryClient();
  const [editing, setEditing] = useState<AnnouncementDto | "new" | null>(null);
  const list = useQuery({ queryKey: ["messaging", "announcements"], queryFn: listClubAnnouncements });
  const clubName = list.data?.[0]?.clubName ?? user?.tenant ?? "";

  const onError = (err: unknown) => toast.error(t("messaging.failed"), { description: describe(err) });
  const refresh = () => void queryClient.invalidateQueries({ queryKey: ["messaging", "announcements"] });
  const publish = useMutation({
    mutationFn: (id: string) => publishAnnouncement(id),
    onSuccess: () => {
      toast.success(t("messaging.published"));
      refresh();
    },
    onError,
  });
  const remove = useMutation({
    mutationFn: (id: string) => deleteAnnouncement(id),
    onSuccess: refresh,
    onError,
  });

  if (editing !== null) {
    return (
      <AnnouncementEditor
        key={editing === "new" ? "new" : editing.id}
        announcement={editing === "new" ? null : editing}
        clubName={clubName}
        onClose={() => setEditing(null)}
      />
    );
  }

  return (
    <section className="space-y-3">
      {canManage && (
        <Button onClick={() => setEditing("new")}>
          <Plus /> {t("messaging.newAnnouncement")}
        </Button>
      )}
      {(list.data ?? []).length === 0 && !list.isLoading && (
        <p className="text-[13px] text-[var(--color-muted-foreground)]">{t("messaging.noAnnouncements")}</p>
      )}
      <div className="grid gap-3 lg:grid-cols-2">
        {(list.data ?? []).map((a) => (
          <article
            key={a.id}
            className={cn(
              "overflow-hidden rounded-xl border bg-[var(--color-card)]",
              a.isPublished ? "border-[var(--color-border)]" : "border-dashed border-[var(--color-primary)]",
            )}
          >
            {a.coverImageUrl && <img src={assetUrl(a.coverImageUrl)} alt="" className="aspect-[16/7] w-full object-cover" />}
            <div className="space-y-2 p-4">
              <div className="flex flex-wrap items-center gap-2">
                <Megaphone className="size-4 text-[var(--color-primary)]" />
                <h3 className="text-[14px] font-semibold">{a.title}</h3>
                {!a.isPublished && <EntityStatusBadge tone="warning">{t("messaging.editor.draft")}</EntityStatusBadge>}
                <EntityStatusBadge tone={a.audience === "Members" ? "info" : "default"}>{t(`messaging.audience.${a.audience}`)}</EntityStatusBadge>
              </div>
              {a.bodyHtml ? (
                // Cleaned by the server: only formatting, links and images survive.
                <div className="announcement-html line-clamp-6 text-[13px]" dangerouslySetInnerHTML={{ __html: toDisplayHtml(a.bodyHtml) }} />
              ) : (
                <p className="line-clamp-6 whitespace-pre-line text-[13px]">{a.body}</p>
              )}
              {a.actionLabel && (
                <p className="text-[12px]">
                  <span className="rounded-full bg-[var(--color-primary-soft)] px-2.5 py-1 font-semibold text-[var(--color-primary)]">{a.actionLabel}</span>{" "}
                  <span className="text-[var(--color-muted-foreground)]">{a.actionUrl}</span>
                </p>
              )}
              <p className="text-[11.5px] text-[var(--color-muted-foreground)]">
                {a.operatorName} · {a.isPublished ? when(a.publishedAtUtc) : t("messaging.editor.savedAt", { when: when(a.publishedAtUtc) })}
                {a.editedAtUtc && ` · ${t("messaging.editor.edited", { when: when(a.editedAtUtc) })}`}
              </p>
              {canManage && (
                <div className="flex flex-wrap gap-1.5 pt-1">
                  {!a.isPublished && (
                    <Button size="xs" onClick={() => publish.mutate(a.id)} disabled={publish.isPending || !a.body.trim()}>
                      <Megaphone /> {t("messaging.publish")}
                    </Button>
                  )}
                  <Button size="xs" variant="outline" onClick={() => setEditing(a)}>
                    <Pencil /> {t("messaging.editor.edit")}
                  </Button>
                  <Button
                    size="xs"
                    variant="ghost"
                    className="text-[var(--color-destructive)]"
                    onClick={() => {
                      if (window.confirm(t("messaging.editor.deleteConfirm", { title: a.title }))) remove.mutate(a.id);
                    }}
                  >
                    <Trash2 /> {t("messaging.delete")}
                  </Button>
                </div>
              )}
            </div>
          </article>
        ))}
      </div>
    </section>
  );
}

/** Server-relative image paths ("/tenants/…") against the API address. */
function toDisplayHtml(html: string): string {
  return html.replace(/(<img\b[^>]*\bsrc=")\/(?!\/)/g, `$1${env.apiBase}/`);
}
