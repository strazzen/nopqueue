import { useEffect, useState, type FormEvent, type ReactNode } from "react";
import {
  keepPreviousData,
  useMutation,
  useQuery,
  useQueryClient,
} from "@tanstack/react-query";
import { Clock, LandPlot, Lightbulb, Pencil, Plus, Search, Trash2 } from "lucide-react";
import { Trans, useTranslation } from "react-i18next";
import { toast } from "sonner";
import {
  createCourt,
  deleteCourt,
  getClubOpeningHours,
  searchCourts,
  setCourtOpeningHours,
  updateCourt,
  type CourtDto,
  type CourtInput,
  type CourtSurface,
  type CourtType,
  type OpeningHoursDto,
  type Sport,
  type UpdateCourtInput,
} from "@/api/courts";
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
import { Switch } from "@/components/ui/switch";
import {
  EntityEmpty,
  EntityFilterPill,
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
import { describe } from "@/lib/list-helpers";
import { WeeklyHoursEditor, WeeklyHoursSummary } from "./shared";
import {
  COURT_TYPES,
  SPORTS,
  SURFACES,
  courtTypeLabel,
  selectClass,
  sportLabel,
  surfaceLabel,
  textareaClass,
} from "./court-utils";

const PAGE_SIZE = 20;
const COLUMNS = "grid-cols-[1fr_190px_120px_110px_96px]";
const SLOT_DURATION_OPTIONS = [45, 60, 75, 90, 105, 120, 150, 180];
const DEFAULT_SLOT_DURATION = 90;

type ActiveFilter = "all" | "active" | "inactive";

type EditorState =
  | { mode: "closed" }
  | { mode: "create" }
  | { mode: "edit"; court: CourtDto }
  | { mode: "hours"; court: CourtDto }
  | { mode: "delete"; court: CourtDto };

// ───────────────────────────────────────────────────────────────────────
//  Page
// ───────────────────────────────────────────────────────────────────────

export function CourtsPage() {
  const { t } = useTranslation();
  const [search, setSearch] = useState("");
  const [debouncedSearch, setDebouncedSearch] = useState("");
  const [activeFilter, setActiveFilter] = useState<ActiveFilter>("all");
  const [pageNumber, setPageNumber] = useState(1);
  const [editor, setEditor] = useState<EditorState>({ mode: "closed" });

  useEffect(() => {
    const timer = setTimeout(() => {
      setDebouncedSearch(search.trim());
      setPageNumber(1);
    }, 250);
    return () => clearTimeout(timer);
  }, [search]);

  const query = useQuery({
    queryKey: ["courts", "list", { search: debouncedSearch, activeFilter, pageNumber, pageSize: PAGE_SIZE }],
    queryFn: () =>
      searchCourts({
        search: debouncedSearch || undefined,
        isActive: activeFilter === "all" ? undefined : activeFilter === "active",
        pageNumber,
        pageSize: PAGE_SIZE,
      }),
    placeholderData: keepPreviousData,
  });

  const data = query.data;
  const items = data?.items ?? [];
  const filtered = debouncedSearch.length > 0 || activeFilter !== "all";

  return (
    <div className="space-y-4 sm:space-y-6">
      <EntityPageHeader
        icon={LandPlot}
        title={t("club.courts.title")}
        total={data?.totalCount ?? null}
        unitKey="club.courts.unit"
        description={t("club.courts.description")}
      >
        <Button
          onClick={() => setEditor({ mode: "create" })}
          className="h-9 flex-1 gap-1.5 rounded-lg px-4 text-[13px] font-semibold sm:flex-none"
        >
          <Plus className="size-4" />
          {t("club.courts.newCourt")}
        </Button>
      </EntityPageHeader>

      <div className="flex flex-col gap-2 sm:flex-row sm:items-center">
        <div className="flex-1">
          <EntitySearch value={search} onChange={setSearch} placeholder={t("club.courts.searchPlaceholder")} />
        </div>
        <EntityFilterPill<ActiveFilter>
          label={t("club.status")}
          value={activeFilter}
          onChange={(v) => {
            setActiveFilter(v);
            setPageNumber(1);
          }}
          options={[
            { value: "all", label: t("common.all") },
            { value: "active", label: t("common.active") },
            { value: "inactive", label: t("common.inactive") },
          ]}
        />
      </div>

      {query.isLoading && items.length === 0 ? (
        <EntityListLoading desktopColumns={COLUMNS} />
      ) : items.length === 0 ? (
        <EntityEmpty
          icon={filtered ? Search : LandPlot}
          title={filtered ? t("club.courts.emptySearchTitle") : t("club.courts.emptyTitle")}
          body={
            filtered
              ? t("common.noSearchMatch")
              : t("club.courts.emptyBody")
          }
          action={
            filtered ? (
              <Button
                variant="outline"
                onClick={() => {
                  setSearch("");
                  setActiveFilter("all");
                }}
                className="h-9 rounded-lg px-4 text-[13px]"
              >
                {t("club.clearFilters")}
              </Button>
            ) : (
              <Button onClick={() => setEditor({ mode: "create" })} className="h-9 rounded-lg px-4 text-[13px]">
                <Plus className="mr-1.5 size-4" />
                {t("club.courts.addCourt")}
              </Button>
            )
          }
        />
      ) : (
        <div>
          {/* Mobile: card list */}
          <div className="space-y-2 md:hidden">
            {items.map((court) => (
              <EntityMobileCard
                key={court.id}
                href="#"
                onClick={(e) => {
                  e.preventDefault();
                  setEditor({ mode: "edit", court });
                }}
                aria-label={t("club.courts.editAria", { name: court.name })}
              >
                <div className="flex items-center justify-between gap-3">
                  <div className="min-w-0">
                    <p className="truncate text-[14px] font-medium text-[var(--color-foreground)]">{court.name}</p>
                    <p className="mt-0.5 text-[12px] text-[var(--color-muted-foreground)]">
                      {courtTypeLabel(court.type)} · {surfaceLabel(court.surface)} ·{" "}
                      {t("club.courts.slotLabel", { n: court.slotDurationMinutes })}
                    </p>
                  </div>
                  <StatusBadge court={court} />
                </div>
              </EntityMobileCard>
            ))}
          </div>

          {/* Desktop: list card */}
          <EntityListCard className="hidden md:block">
            <EntityListHeader className={COLUMNS}>
              <span>{t("club.courts.colCourt")}</span>
              <span>{t("club.courts.colType")}</span>
              <span>{t("club.courts.colSlot")}</span>
              <span>{t("club.courts.colHours")}</span>
              <span />
            </EntityListHeader>
            {items.map((court, i) => (
              <EntityListRow key={court.id} className={COLUMNS} isLast={i === items.length - 1}>
                <div className="min-w-0">
                  <div className="flex items-center gap-2">
                    <span className="truncate text-[14px] font-medium text-[var(--color-foreground)]">
                      {court.name}
                    </span>
                    <StatusBadge court={court} />
                  </div>
                  {court.description && (
                    <div className="mt-0.5 truncate text-[12px] text-[var(--color-muted-foreground)]" title={court.description}>
                      {court.description}
                    </div>
                  )}
                </div>
                <div className="min-w-0 text-[12.5px] text-[var(--color-foreground)]">
                  <div className="flex items-center gap-1.5">
                    {courtTypeLabel(court.type)}
                    {court.hasLighting && (
                      <Lightbulb className="size-3.5 text-[var(--color-muted-foreground)]" aria-label={t("club.courts.lighting")} />
                    )}
                  </div>
                  <div className="truncate text-[11.5px] text-[var(--color-muted-foreground)]">
                    {sportLabel(court.sport)} · {surfaceLabel(court.surface)}
                  </div>
                </div>
                <div className="text-[12.5px] tabular-nums">
                  {t("club.courts.slotLabel", { n: court.slotDurationMinutes })}
                </div>
                <div className="text-[12.5px]">
                  {court.hasCustomOpeningHours ? (
                    <EntityStatusBadge tone="info">{t("club.courts.ownHours")}</EntityStatusBadge>
                  ) : (
                    <span className="text-[var(--color-muted-foreground)]">{t("club.courts.clubHours")}</span>
                  )}
                </div>
                <div className="flex items-center justify-end gap-1">
                  <RowAction label={t("club.courts.hoursAria", { name: court.name })} onClick={() => setEditor({ mode: "hours", court })}>
                    <Clock className="size-3.5" />
                  </RowAction>
                  <RowAction label={t("common.editName", { name: court.name })} onClick={() => setEditor({ mode: "edit", court })}>
                    <Pencil className="size-3.5" />
                  </RowAction>
                  <RowAction label={t("common.deleteName", { name: court.name })} danger onClick={() => setEditor({ mode: "delete", court })}>
                    <Trash2 className="size-3.5" />
                  </RowAction>
                </div>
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
        <div
          role="alert"
          className="rounded-lg border border-[oklch(from_var(--color-destructive)_l_c_h_/_0.30)] bg-[oklch(from_var(--color-destructive)_l_c_h_/_0.06)] px-3 py-2 text-sm text-[var(--color-destructive)]"
        >
          {describe(query.error)}
        </div>
      )}

      <CourtEditorDialog state={editor} onClose={() => setEditor({ mode: "closed" })} />
      <CourtHoursDialog state={editor} onClose={() => setEditor({ mode: "closed" })} />
      <DeleteCourtDialog state={editor} onClose={() => setEditor({ mode: "closed" })} />
    </div>
  );
}

function StatusBadge({ court }: { court: CourtDto }) {
  const { t } = useTranslation();
  return court.isActive ? (
    <EntityStatusBadge tone="success" withDot>
      {t("common.active")}
    </EntityStatusBadge>
  ) : (
    <EntityStatusBadge tone="default">{t("common.inactive")}</EntityStatusBadge>
  );
}

function RowAction({
  label,
  danger,
  onClick,
  children,
}: {
  label: string;
  danger?: boolean;
  onClick: () => void;
  children: ReactNode;
}) {
  return (
    <button
      type="button"
      aria-label={label}
      title={label}
      onClick={onClick}
      className={
        "grid size-7 cursor-pointer place-items-center rounded-md text-[var(--color-muted-foreground)] transition-all hover:bg-[var(--color-muted)] " +
        (danger ? "hover:text-[var(--color-destructive)]" : "hover:text-[var(--color-foreground)]")
      }
    >
      {children}
    </button>
  );
}

// ───────────────────────────────────────────────────────────────────────
//  Create / edit dialog
// ───────────────────────────────────────────────────────────────────────

function CourtEditorDialog({ state, onClose }: { state: EditorState; onClose: () => void }) {
  const isOpen = state.mode === "create" || state.mode === "edit";
  const court = state.mode === "edit" ? state.court : undefined;
  const queryClient = useQueryClient();
  const { t } = useTranslation();

  const [name, setName] = useState("");
  const [description, setDescription] = useState("");
  const [sport, setSport] = useState<Sport>("Padel");
  const [type, setType] = useState<CourtType>("Indoor");
  const [surface, setSurface] = useState<CourtSurface>("ArtificialGrass");
  const [hasLighting, setHasLighting] = useState(true);
  const [isActive, setIsActive] = useState(true);
  const [displayOrder, setDisplayOrder] = useState("0");
  const [slotDuration, setSlotDuration] = useState(DEFAULT_SLOT_DURATION);

  useEffect(() => {
    if (!isOpen) return;
    setName(court?.name ?? "");
    setDescription(court?.description ?? "");
    setSport(court?.sport ?? "Padel");
    setType(court?.type ?? "Indoor");
    setSurface(court?.surface ?? "ArtificialGrass");
    setHasLighting(court?.hasLighting ?? true);
    setIsActive(court?.isActive ?? true);
    setDisplayOrder(String(court?.displayOrder ?? 0));
    setSlotDuration(court?.slotDurationMinutes ?? DEFAULT_SLOT_DURATION);
  }, [isOpen, court]);

  const onSaved = (message: string) => {
    toast.success(message);
    queryClient.invalidateQueries({ queryKey: ["courts"] });
    onClose();
  };

  const createMutation = useMutation({
    mutationFn: (input: CourtInput) => createCourt(input),
    onSuccess: () => onSaved(t("club.courts.toastCreated")),
    onError: (err) => toast.error(t("common.createFailed"), { description: describe(err) }),
  });

  const updateMutation = useMutation({
    mutationFn: (input: UpdateCourtInput) => updateCourt(input),
    onSuccess: () => onSaved(t("club.courts.toastUpdated")),
    onError: (err) => toast.error(t("common.updateFailed"), { description: describe(err) }),
  });

  const isPending = createMutation.isPending || updateMutation.isPending;
  const trimmedName = name.trim();
  const canSubmit = trimmedName.length > 0 && !isPending;

  const onSubmit = (e: FormEvent<HTMLFormElement>) => {
    e.preventDefault();
    if (!canSubmit) return;
    const payload: CourtInput = {
      name: trimmedName,
      description: description.trim() || null,
      sport,
      type,
      surface,
      hasLighting,
      displayOrder: Math.max(0, Number.parseInt(displayOrder, 10) || 0),
      slotDurationMinutes: slotDuration,
    };
    if (court) {
      updateMutation.mutate({ ...payload, courtId: court.id, isActive });
    } else {
      createMutation.mutate(payload);
    }
  };

  return (
    <Dialog open={isOpen} onOpenChange={(o) => (!o ? onClose() : undefined)}>
      <DialogContent className="!max-w-lg">
        <form onSubmit={onSubmit}>
          <DialogHeader>
            <DialogTitle>{court ? t("club.courts.editCourt") : t("club.courts.addACourt")}</DialogTitle>
            <DialogDescription>
              {court ? t("club.courts.editDescription", { name: court.name }) : t("club.courts.createDescription")}
            </DialogDescription>
          </DialogHeader>

          <DialogBody className="space-y-5">
            <div className="grid grid-cols-[1fr_96px] gap-3">
              <Field id="court-name" label={t("club.name")} required>
                <Input
                  id="court-name"
                  value={name}
                  onChange={(e) => setName(e.target.value)}
                  placeholder="Campo 1"
                  autoFocus
                  required
                  maxLength={64}
                />
              </Field>
              <Field id="court-order" label={t("club.courts.order")}>
                <Input
                  id="court-order"
                  type="number"
                  min={0}
                  value={displayOrder}
                  onChange={(e) => setDisplayOrder(e.target.value)}
                />
              </Field>
            </div>

            <div className="grid grid-cols-1 gap-3 sm:grid-cols-3">
              <Field id="court-sport" label={t("club.courts.sport")}>
                <select id="court-sport" value={sport} onChange={(e) => setSport(e.target.value as Sport)} className={selectClass}>
                  {SPORTS.map((v) => (
                    <option key={v} value={v}>{sportLabel(v)}</option>
                  ))}
                </select>
              </Field>
              <Field id="court-type" label={t("club.courts.colType")}>
                <select id="court-type" value={type} onChange={(e) => setType(e.target.value as CourtType)} className={selectClass}>
                  {COURT_TYPES.map((v) => (
                    <option key={v} value={v}>{courtTypeLabel(v)}</option>
                  ))}
                </select>
              </Field>
              <Field id="court-surface" label={t("club.courts.surface")}>
                <select
                  id="court-surface"
                  value={surface}
                  onChange={(e) => setSurface(e.target.value as CourtSurface)}
                  className={selectClass}
                >
                  {SURFACES.map((v) => (
                    <option key={v} value={v}>{surfaceLabel(v)}</option>
                  ))}
                </select>
              </Field>
            </div>

            <Field id="court-slot" label={t("club.courts.slotDuration")} hint={t("club.courts.slotDurationHint")}>
              <select
                id="court-slot"
                value={slotDuration}
                onChange={(e) => setSlotDuration(Number(e.target.value))}
                className={selectClass + " sm:w-40"}
              >
                {/* Keep a non-standard value saved through the API selectable. */}
                {[...new Set([...SLOT_DURATION_OPTIONS, slotDuration])]
                  .sort((a, b) => a - b)
                  .map((m) => (
                    <option key={m} value={m}>
                      {t("club.pricing.minutes", { n: m })}
                    </option>
                  ))}
              </select>
            </Field>

            <div className="flex flex-wrap gap-6">
              <div className="flex items-center gap-2 text-[13px]">
                <Switch id="court-lighting" checked={hasLighting} onCheckedChange={setHasLighting} />
                <label htmlFor="court-lighting">{t("club.courts.lighting")}</label>
              </div>
              {court && (
                <div className="flex items-center gap-2 text-[13px]">
                  <Switch id="court-active" checked={isActive} onCheckedChange={setIsActive} />
                  <label htmlFor="court-active">{t("club.courts.activeBookable")}</label>
                </div>
              )}
            </div>

            <Field id="court-description" label={t("club.description")}>
              <textarea
                id="court-description"
                value={description}
                onChange={(e) => setDescription(e.target.value)}
                rows={2}
                maxLength={1024}
                className={textareaClass}
                placeholder={t("club.courts.descriptionPlaceholder")}
              />
            </Field>
          </DialogBody>

          <DialogFooter>
            <DialogClose asChild>
              <Button type="button" variant="outline" disabled={isPending}>
                {t("common.cancel")}
              </Button>
            </DialogClose>
            <Button type="submit" disabled={!canSubmit}>
              {isPending ? t("common.saving") : court ? t("common.saveChanges") : t("club.courts.addCourt")}
            </Button>
          </DialogFooter>
        </form>
      </DialogContent>
    </Dialog>
  );
}

// ───────────────────────────────────────────────────────────────────────
//  Court's own opening hours
// ───────────────────────────────────────────────────────────────────────

function CourtHoursDialog({ state, onClose }: { state: EditorState; onClose: () => void }) {
  const isOpen = state.mode === "hours";
  const court = state.mode === "hours" ? state.court : undefined;
  const queryClient = useQueryClient();
  const { t } = useTranslation();

  const clubHours = useQuery({
    queryKey: ["courts", "club-hours"],
    queryFn: getClubOpeningHours,
    enabled: isOpen,
  });

  const [useOwn, setUseOwn] = useState(false);
  const [hours, setHours] = useState<OpeningHoursDto[]>([]);

  useEffect(() => {
    if (!isOpen || !court) return;
    setUseOwn(court.hasCustomOpeningHours);
    setHours(court.customOpeningHours);
  }, [isOpen, court]);

  const mutation = useMutation({
    mutationFn: (input: { courtId: string; hours: OpeningHoursDto[] }) => setCourtOpeningHours(input.courtId, input.hours),
    onSuccess: () => {
      toast.success(t("club.hours.toastSaved"));
      queryClient.invalidateQueries({ queryKey: ["courts"] });
      onClose();
    },
    onError: (err) => toast.error(t("club.saveFailed"), { description: describe(err) }),
  });

  const toggleOwn = (next: boolean) => {
    setUseOwn(next);
    // Start the override from the club's week so the manager only edits the differences.
    if (next && hours.length === 0 && clubHours.data) setHours(clubHours.data);
  };

  const canSave = !mutation.isPending && (!useOwn || hours.length > 0);

  return (
    <Dialog open={isOpen} onOpenChange={(o) => (!o ? onClose() : undefined)}>
      <DialogContent className="!max-w-2xl">
        <DialogHeader>
          <DialogTitle>{t("club.courts.hoursDialogTitle", { name: court?.name ?? "" })}</DialogTitle>
          <DialogDescription>{t("club.courts.hoursDialogDescription")}</DialogDescription>
        </DialogHeader>
        <DialogBody className="space-y-4">
          <div className="flex items-center gap-2 text-[13px] font-medium">
            <Switch id="court-own-hours" checked={useOwn} onCheckedChange={toggleOwn} />
            <label htmlFor="court-own-hours">{t("club.courts.useOwnHours")}</label>
          </div>
          {useOwn ? (
            <WeeklyHoursEditor value={hours} onChange={setHours} disabled={mutation.isPending} />
          ) : (
            <div className="rounded-lg bg-[var(--color-muted)] p-3">
              <p className="mb-2 text-[12px] font-medium text-[var(--color-muted-foreground)]">{t("club.hours.clubHoursTitle")}</p>
              <WeeklyHoursSummary hours={clubHours.data ?? []} />
            </div>
          )}
        </DialogBody>
        <DialogFooter>
          <DialogClose asChild>
            <Button type="button" variant="outline" disabled={mutation.isPending}>
              {t("common.cancel")}
            </Button>
          </DialogClose>
          <Button
            disabled={!canSave || !court}
            onClick={() => court && mutation.mutate({ courtId: court.id, hours: useOwn ? hours : [] })}
          >
            {mutation.isPending ? t("common.saving") : t("club.hours.saveHours")}
          </Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}

// ───────────────────────────────────────────────────────────────────────
//  Delete confirmation
// ───────────────────────────────────────────────────────────────────────

function DeleteCourtDialog({ state, onClose }: { state: EditorState; onClose: () => void }) {
  const isOpen = state.mode === "delete";
  const court = state.mode === "delete" ? state.court : undefined;
  const queryClient = useQueryClient();
  const { t } = useTranslation();

  const mutation = useMutation({
    mutationFn: (id: string) => deleteCourt(id),
    onSuccess: () => {
      toast.success(t("club.courts.toastDeleted"));
      queryClient.invalidateQueries({ queryKey: ["courts"] });
      onClose();
    },
    onError: (err) => toast.error(t("common.deleteFailed"), { description: describe(err) }),
  });

  return (
    <Dialog open={isOpen} onOpenChange={(o) => (!o ? onClose() : undefined)}>
      <DialogContent>
        <DialogHeader>
          <DialogTitle className="text-[var(--color-destructive)]">{t("club.courts.deleteCourt")}</DialogTitle>
          <DialogDescription>
            <Trans
              i18nKey="club.courts.deleteBody"
              values={{ name: court?.name ?? "" }}
              components={{ name: <span className="font-medium text-[var(--color-foreground)]" /> }}
            />
          </DialogDescription>
        </DialogHeader>
        <DialogFooter>
          <DialogClose asChild>
            <Button type="button" variant="outline" disabled={mutation.isPending}>
              {t("common.cancel")}
            </Button>
          </DialogClose>
          <Button
            variant="destructive"
            onClick={() => court && mutation.mutate(court.id)}
            disabled={mutation.isPending || !court}
          >
            {mutation.isPending ? t("common.deleting") : t("club.courts.deleteCourt")}
          </Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}
