import { useEffect, useState, type FormEvent } from "react";
import { keepPreviousData, useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { BadgeCheck, ChevronRight, Lock, Search, UsersRound } from "lucide-react";
import { useTranslation } from "react-i18next";
import { toast } from "sonner";
import {
  LEVELS,
  levelLabel,
  listClubPlayerRatings,
  removeMembership,
  searchClubPlayers,
  setClubLevel,
  setMembership,
  type ClubPlayerDto,
  type PeerLevelDto,
} from "@/api/members";
import { Button } from "@/components/ui/button";
import {
  Dialog,
  DialogBody,
  DialogClose,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import { Input } from "@/components/ui/input";
import {
  EntityEmpty,
  EntityFilterPill,
  EntityInitialsAvatar,
  EntityListCard,
  EntityListHeader,
  EntityListLoading,
  EntityListRow,
  EntityMobileCard,
  EntityPageHeader,
  EntityPager,
  EntitySearch,
  EntityStatusBadge,
  Field,
} from "@/components/list";
import { assetUrl } from "@/lib/asset-url";
import { describe, formatDate } from "@/lib/list-helpers";
import { localToday, selectClass } from "@/pages/courts/court-utils";
import { useCanReviewDocuments } from "@/hooks/use-document-permissions";
import { PlayerDocumentsSection } from "@/pages/club/document-widgets";

const PAGE_SIZE = 20;
const COLUMNS = "grid-cols-[1fr_170px_150px_150px_24px]";

type MemberFilter = "all" | "members";

function fullName(p: ClubPlayerDto) {
  return `${p.firstName} ${p.lastName}`;
}

/** The player's photo, or the initials when there is none. */
function PlayerAvatar({ player, size }: { player: ClubPlayerDto; size: number }) {
  const src = assetUrl(player.photoUrl);
  return src ? (
    <img src={src} alt="" width={size} height={size} className="shrink-0 rounded-full object-cover" style={{ width: size, height: size }} />
  ) : (
    <EntityInitialsAvatar name={fullName(player)} size={size} />
  );
}

function formatLevel(level?: number | null) {
  return level == null ? "—" : level.toFixed(1);
}

function formatPeer(peer: PeerLevelDto) {
  return peer.average == null ? "—" : `${peer.average.toFixed(1)} (${peer.count})`;
}

// ───────────────────────────────────────────────────────────────────────
//  Page
// ───────────────────────────────────────────────────────────────────────

export function PlayersPage() {
  const { t } = useTranslation();
  const [search, setSearch] = useState("");
  const [debouncedSearch, setDebouncedSearch] = useState("");
  const [filter, setFilter] = useState<MemberFilter>("all");
  const [pageNumber, setPageNumber] = useState(1);
  const [selected, setSelected] = useState<ClubPlayerDto | null>(null);

  useEffect(() => {
    const timer = setTimeout(() => {
      setDebouncedSearch(search.trim());
      setPageNumber(1);
    }, 250);
    return () => clearTimeout(timer);
  }, [search]);

  const query = useQuery({
    queryKey: ["members", "players", { search: debouncedSearch, filter, pageNumber, pageSize: PAGE_SIZE }],
    queryFn: () =>
      searchClubPlayers({
        search: debouncedSearch || undefined,
        onlyMembers: filter === "members",
        pageNumber,
        pageSize: PAGE_SIZE,
      }),
    placeholderData: keepPreviousData,
  });

  const data = query.data;
  const items = data?.items ?? [];
  const filtered = debouncedSearch.length > 0 || filter !== "all";

  // Keep the open dialog in sync with refreshed data after a mutation.
  const current = selected ? items.find((p) => p.playerId === selected.playerId) ?? selected : null;

  return (
    <div className="space-y-4 sm:space-y-6">
      <EntityPageHeader
        icon={UsersRound}
        title={t("members.players.title")}
        total={data?.totalCount ?? null}
        unitKey="members.players.unit"
        description={t("members.players.description")}
      />

      <div className="flex flex-col gap-2 sm:flex-row sm:items-center">
        <div className="flex-1">
          <EntitySearch value={search} onChange={setSearch} placeholder={t("members.players.searchPlaceholder")} />
        </div>
        <EntityFilterPill<MemberFilter>
          label={t("members.membership")}
          value={filter}
          onChange={(v) => {
            setFilter(v);
            setPageNumber(1);
          }}
          options={[
            { value: "all", label: t("common.all") },
            { value: "members", label: t("members.players.filterMembers") },
          ]}
        />
      </div>

      {query.isLoading && items.length === 0 ? (
        <EntityListLoading desktopColumns={COLUMNS} />
      ) : items.length === 0 ? (
        <EntityEmpty
          icon={filtered ? Search : UsersRound}
          title={filtered ? t("members.players.emptySearchTitle") : t("members.players.emptyTitle")}
          body={
            filtered
              ? t("common.noSearchMatch")
              : t("members.players.emptyBody")
          }
        />
      ) : (
        <div>
          <div className="space-y-2 md:hidden">
            {items.map((p) => (
              <EntityMobileCard
                key={p.playerId}
                href="#"
                onClick={(e) => {
                  e.preventDefault();
                  setSelected(p);
                }}
                aria-label={t("members.players.openAria", { name: fullName(p) })}
              >
                <div className="flex items-center justify-between gap-3">
                  <div className="flex min-w-0 items-center gap-3">
                    <PlayerAvatar player={p} size={36} />
                    <div className="min-w-0">
                      <p className="truncate text-[14px] font-medium">{fullName(p)}</p>
                      <p className="text-[12px] text-[var(--color-muted-foreground)]">{p.phone}</p>
                    </div>
                  </div>
                  {p.isMember && <EntityStatusBadge tone="success">{t("members.member")}</EntityStatusBadge>}
                </div>
              </EntityMobileCard>
            ))}
          </div>

          <EntityListCard className="hidden md:block">
            <EntityListHeader className={COLUMNS}>
              <span>{t("members.players.colPlayer")}</span>
              <span>{t("members.players.colContact")}</span>
              <span>{t("members.players.colLevel")}</span>
              <span>{t("members.membership")}</span>
              <span />
            </EntityListHeader>
            {items.map((p, i) => (
              <EntityListRow key={p.playerId} className={COLUMNS} isLast={i === items.length - 1}>
                <button
                  type="button"
                  onClick={() => setSelected(p)}
                  className="flex min-w-0 cursor-pointer items-center gap-3 text-left"
                  aria-label={t("members.players.openAria", { name: fullName(p) })}
                >
                  <PlayerAvatar player={p} size={34} />
                  <div className="min-w-0">
                    <div className="truncate text-[14px] font-medium group-hover:text-[var(--color-primary)]">
                      {fullName(p)}
                    </div>
                    {p.nickname && (
                      <div className="truncate text-[12px] text-[var(--color-muted-foreground)]">“{p.nickname}”</div>
                    )}
                  </div>
                </button>
                <div className="min-w-0 text-[12.5px]">
                  <div className="tabular-nums">{p.phone}</div>
                  <div className="truncate text-[11.5px] text-[var(--color-muted-foreground)]">
                    {p.email ?? (
                      <span className="inline-flex items-center gap-1">
                        <Lock className="size-3" /> {t("members.players.emailNotShared")}
                      </span>
                    )}
                  </div>
                </div>
                <div className="text-[12.5px] tabular-nums">
                  {formatLevel(p.selfLevel)} · {formatPeer(p.peerLevel)} ·{" "}
                  <span className="font-semibold">{formatLevel(p.clubLevel)}</span>
                </div>
                <div className="text-[12.5px]">
                  {p.isMember ? (
                    <div>
                      <EntityStatusBadge tone="success">{p.membershipType}</EntityStatusBadge>
                      <div className="mt-0.5 text-[11px] text-[var(--color-muted-foreground)]">
                        {t("members.until", { date: formatDate(p.membershipValidUntil) })}
                      </div>
                    </div>
                  ) : p.membershipType ? (
                    <EntityStatusBadge tone="warning">{t("members.expired")}</EntityStatusBadge>
                  ) : (
                    <span className="text-[var(--color-muted-foreground)]">{t("members.notMember")}</span>
                  )}
                </div>
                <ChevronRight className="size-4 text-[var(--color-border)]" />
              </EntityListRow>
            ))}
          </EntityListCard>

          <EntityPager
            page={data?.pageNumber ?? 1}
            totalPages={data?.totalPages ?? 1}
            hasPrev={!!data?.hasPrevious}
            hasNext={!!data?.hasNext}
            onPrev={() => setPageNumber((p) => Math.max(1, p - 1))}
            onNext={() => setPageNumber((p) => p + 1)}
          />
        </div>
      )}

      {query.isError && (
        <p role="alert" className="text-[13px] text-[var(--color-destructive)]">
          {describe(query.error)}
        </p>
      )}

      <PlayerDialog player={current} onClose={() => setSelected(null)} />
    </div>
  );
}

// ───────────────────────────────────────────────────────────────────────
//  Player dialog: shared data, club level, membership
// ───────────────────────────────────────────────────────────────────────

function PlayerDialog({ player, onClose }: { player: ClubPlayerDto | null; onClose: () => void }) {
  const { t } = useTranslation();
  const queryClient = useQueryClient();
  const { canView: canViewDocuments } = useCanReviewDocuments();
  const [clubLevel, setClubLevelValue] = useState("");
  const [membershipType, setMembershipType] = useState("");
  const [validUntil, setValidUntil] = useState("");

  useEffect(() => {
    if (!player) return;
    setClubLevelValue(player.clubLevel == null ? "" : String(player.clubLevel));
    setMembershipType(player.membershipType ?? t("members.players.defaultMembershipType"));
    setValidUntil(player.membershipValidUntil ?? `${new Date().getFullYear()}-12-31`);
  }, [player, t]);

  const refresh = () => queryClient.invalidateQueries({ queryKey: ["members", "players"] });

  const levelMutation = useMutation({
    mutationFn: (input: { playerId: string; level: number | null }) => setClubLevel(input.playerId, input.level),
    onSuccess: () => {
      toast.success(t("members.players.toastLevelSaved"));
      void refresh();
    },
    onError: (err) => toast.error(t("members.saveFailed"), { description: describe(err) }),
  });

  const membershipMutation = useMutation({
    mutationFn: (input: { playerId: string; type: string; validUntil: string }) =>
      setMembership(input.playerId, input.type, input.validUntil),
    onSuccess: () => {
      toast.success(t("members.players.toastMembershipSaved"));
      void refresh();
    },
    onError: (err) => toast.error(t("members.saveFailed"), { description: describe(err) }),
  });

  const removeMutation = useMutation({
    mutationFn: (playerId: string) => removeMembership(playerId),
    onSuccess: () => {
      toast.success(t("members.players.toastMembershipRemoved"));
      void refresh();
    },
    onError: (err) => toast.error(t("members.players.removeFailed"), { description: describe(err) }),
  });

  const busy = levelMutation.isPending || membershipMutation.isPending || removeMutation.isPending;

  const onSaveMembership = (e: FormEvent<HTMLFormElement>) => {
    e.preventDefault();
    if (!player || !membershipType.trim() || !validUntil) return;
    membershipMutation.mutate({ playerId: player.playerId, type: membershipType.trim(), validUntil });
  };

  return (
    <Dialog open={player !== null} onOpenChange={(o) => (!o ? onClose() : undefined)}>
      <DialogContent className="!max-w-lg">
        {player && (
          <>
            <DialogHeader>
              <DialogTitle>{fullName(player)}</DialogTitle>
              <DialogDescription>
                {t("members.players.dialogDescription", { date: formatDate(player.linkedAtUtc) })}
              </DialogDescription>
            </DialogHeader>
            <DialogBody className="space-y-5">
              <dl className="grid grid-cols-[120px_1fr] gap-x-3 gap-y-1.5 text-[13px]">
                <dt className="text-[var(--color-muted-foreground)]">{t("members.players.nickname")}</dt>
                <dd>{player.nickname ?? "—"}</dd>
                <dt className="text-[var(--color-muted-foreground)]">{t("members.players.phone")}</dt>
                <dd className="tabular-nums">{player.phone}</dd>
                <dt className="text-[var(--color-muted-foreground)]">{t("members.players.email")}</dt>
                <dd>{player.email ?? <NotShared />}</dd>
                <dt className="text-[var(--color-muted-foreground)]">{t("members.players.federationCards")}</dt>
                <dd>
                  {player.federationCards == null ? (
                    <NotShared />
                  ) : player.federationCards.length === 0 ? (
                    "—"
                  ) : (
                    player.federationCards.map((c) => (
                      <div key={`${c.federation}-${c.number}`}>
                        {c.federation} {c.number}
                        {c.validUntil && (
                          <span className="text-[var(--color-muted-foreground)]"> · {t("members.until", { date: formatDate(c.validUntil) })}</span>
                        )}
                      </div>
                    ))
                  )}
                </dd>
                <dt className="text-[var(--color-muted-foreground)]">{t("members.players.gender")}</dt>
                <dd>{player.gender ? t(`members.genders.${player.gender}`) : "—"}</dd>
                <dt className="text-[var(--color-muted-foreground)]">{t("members.players.side")}</dt>
                <dd>{t(`members.sides.${player.side ?? "Unspecified"}`)}</dd>
                <dt className="text-[var(--color-muted-foreground)]">{t("members.players.ownLevel")}</dt>
                <dd>{player.selfLevel == null ? "—" : `${formatLevel(player.selfLevel)} · ${levelLabel(player.selfLevel)}`}</dd>
                <dt className="text-[var(--color-muted-foreground)]">{t("members.players.peersOpinion")}</dt>
                <dd>
                  {player.peerLevel.average == null
                    ? t("members.players.noOpinions")
                    : t("members.players.peerAverage", {
                        level: formatLevel(player.peerLevel.average),
                        count: player.peerLevel.count,
                      })}
                </dd>
              </dl>

              {player.peerLevel.count > 0 && <PlayerRatings playerId={player.playerId} />}
              {canViewDocuments && <PlayerDocumentsSection playerId={player.playerId} />}

              <Field id="club-level" label={t("members.players.clubLevel")} hint={t("members.players.clubLevelHint")}>
                <div className="flex gap-2">
                  <select
                    id="club-level"
                    value={clubLevel}
                    onChange={(e) => setClubLevelValue(e.target.value)}
                    className={selectClass}
                    disabled={busy}
                  >
                    <option value="">{t("members.players.notSet")}</option>
                    {LEVELS.map((l) => (
                      <option key={l} value={String(l)}>
                        {l.toFixed(1)} · {levelLabel(l)}
                      </option>
                    ))}
                  </select>
                  <Button
                    type="button"
                    variant="outline"
                    disabled={busy || clubLevel === (player.clubLevel == null ? "" : String(player.clubLevel))}
                    onClick={() =>
                      levelMutation.mutate({ playerId: player.playerId, level: clubLevel === "" ? null : Number(clubLevel) })
                    }
                  >
                    {t("common.save")}
                  </Button>
                </div>
              </Field>

              <form onSubmit={onSaveMembership} className="space-y-2">
                <div className="flex items-center justify-between">
                  <span className="text-[13px] font-medium">{t("members.membership")}</span>
                  {player.isMember ? (
                    <EntityStatusBadge tone="success" withDot>
                      <BadgeCheck className="size-3" /> {t("members.member")}
                    </EntityStatusBadge>
                  ) : (
                    <EntityStatusBadge tone="default">{t("members.notMember")}</EntityStatusBadge>
                  )}
                </div>
                <div className="grid grid-cols-[1fr_150px] gap-2">
                  <Input
                    aria-label={t("members.players.membershipType")}
                    value={membershipType}
                    onChange={(e) => setMembershipType(e.target.value)}
                    placeholder={t("members.players.defaultMembershipType")}
                    maxLength={64}
                    disabled={busy}
                  />
                  <Input
                    aria-label={t("members.players.validUntil")}
                    type="date"
                    value={validUntil}
                    min={localToday()}
                    onChange={(e) => setValidUntil(e.target.value)}
                    disabled={busy}
                  />
                </div>
                <div className="flex gap-2">
                  <Button type="submit" size="sm" disabled={busy || !membershipType.trim() || !validUntil}>
                    {player.membershipType ? t("members.players.renewMembership") : t("members.players.grantMembership")}
                  </Button>
                  {player.membershipType && (
                    <Button
                      type="button"
                      size="sm"
                      variant="ghost"
                      disabled={busy}
                      onClick={() => removeMutation.mutate(player.playerId)}
                    >
                      {t("members.players.remove")}
                    </Button>
                  )}
                </div>
              </form>
            </DialogBody>
            <DialogFooter>
              <DialogClose asChild>
                <Button type="button" variant="outline">
                  {t("common.close")}
                </Button>
              </DialogClose>
            </DialogFooter>
          </>
        )}
      </DialogContent>
    </Dialog>
  );
}

function NotShared() {
  const { t } = useTranslation();
  return (
    <span className="inline-flex items-center gap-1 text-[var(--color-muted-foreground)]">
      <Lock className="size-3" /> {t("members.players.notShared")}
    </span>
  );
}

/** The signed opinions the player received from the players of this club. */
function PlayerRatings({ playerId }: { playerId: string }) {
  const { t } = useTranslation();
  const query = useQuery({
    queryKey: ["members", "players", playerId, "ratings"],
    queryFn: () => listClubPlayerRatings(playerId),
  });
  const data = query.data;

  return (
    <section className="space-y-1.5">
      <h3 className="text-[12px] font-semibold uppercase tracking-wider text-[var(--color-muted-foreground)]">
        {t("members.players.ratingsTitle")}
      </h3>
      {query.isError && (
        <p role="alert" className="text-[12.5px] text-[var(--color-destructive)]">{describe(query.error)}</p>
      )}
      {data && (
        <>
          {data.ratings.length > 0 && (
            <ul className="divide-y divide-[var(--color-border)] rounded-lg border border-[var(--color-border)]">
              {data.ratings.map((r) => (
                <li key={r.raterPlayerId} className="space-y-0.5 px-3 py-2 text-[12.5px]">
                  <div className="flex items-center gap-2">
                    <span className="min-w-0 flex-1 truncate font-medium">
                      {r.raterFirstName} {r.raterLastName}
                      {r.raterNickname && <span className="text-[var(--color-muted-foreground)]"> · {r.raterNickname}</span>}
                    </span>
                    <span className="font-semibold tabular-nums">{formatLevel(r.level)}</span>
                    <span className="text-[11px] text-[var(--color-muted-foreground)]">{formatDate(r.updatedAtUtc)}</span>
                  </div>
                  {r.comment && <p className="whitespace-pre-line text-[var(--color-muted-foreground)]">{r.comment}</p>}
                </li>
              ))}
            </ul>
          )}
          {data.otherClubsCount > 0 && (
            <p className="text-[11.5px] text-[var(--color-muted-foreground)]">
              {t("members.players.ratingsOtherClubs", { count: data.otherClubsCount })}
            </p>
          )}
        </>
      )}
    </section>
  );
}
