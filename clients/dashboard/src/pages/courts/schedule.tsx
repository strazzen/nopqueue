import { useEffect, useMemo, useState, type FormEvent } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { CalendarClock, CalendarX, Plus, Trash2 } from "lucide-react";
import { useTranslation } from "react-i18next";
import { toast } from "sonner";
import {
  createClosure,
  deleteClosure,
  getClubOpeningHours,
  listClosures,
  setClubOpeningHours,
  type ClosureDto,
  type ClosureInput,
  type CourtDto,
  type OpeningHoursDto,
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
import { EntityEmpty, EntityPageHeader, EntityStatusBadge, Field } from "@/components/list";
import { dateLocale, describe } from "@/lib/list-helpers";
import { SectionCard, WeeklyHoursEditor } from "./shared";
import { courtName, hhmm, localToday, selectClass, useAllCourts } from "./court-utils";

/** Wall-clock "2026-10-12T12:00:00" → "Mon 12 Oct 2026, 12:00" without any time-zone shift. */
function formatLocal(value: string): string {
  const [date, time = "00:00"] = value.split("T");
  const [y, m, d] = date.split("-").map(Number);
  const label = new Date(y, m - 1, d).toLocaleDateString(dateLocale(), {
    weekday: "short",
    day: "numeric",
    month: "short",
    year: "numeric",
  });
  return `${label}, ${hhmm(time)}`;
}

function formatClosurePeriod(c: ClosureDto): string {
  const sameDay = c.startsAt.slice(0, 10) === c.endsAt.slice(0, 10);
  return sameDay
    ? `${formatLocal(c.startsAt)} → ${hhmm(c.endsAt.split("T")[1] ?? "00:00")}`
    : `${formatLocal(c.startsAt)} → ${formatLocal(c.endsAt)}`;
}

function sameHours(a: OpeningHoursDto[], b: OpeningHoursDto[]): boolean {
  const key = (h: OpeningHoursDto) => `${h.day}|${hhmm(h.opens)}|${hhmm(h.closes)}`;
  return a.map(key).sort().join(",") === b.map(key).sort().join(",");
}

// ───────────────────────────────────────────────────────────────────────
//  Page
// ───────────────────────────────────────────────────────────────────────

export function SchedulePage() {
  const { t } = useTranslation();
  return (
    <div className="space-y-4 sm:space-y-6">
      <EntityPageHeader
        icon={CalendarClock}
        title={t("club.schedule.title")}
        description={t("club.schedule.description")}
      />
      <ClubHoursCard />
      <ClosuresCard />
    </div>
  );
}

// ───────────────────────────────────────────────────────────────────────
//  Club opening hours
// ───────────────────────────────────────────────────────────────────────

function ClubHoursCard() {
  const { t } = useTranslation();
  const queryClient = useQueryClient();
  const query = useQuery({ queryKey: ["courts", "club-hours"], queryFn: getClubOpeningHours });
  const [hours, setHours] = useState<OpeningHoursDto[]>([]);

  useEffect(() => {
    if (query.data) setHours(query.data);
  }, [query.data]);

  const mutation = useMutation({
    mutationFn: (next: OpeningHoursDto[]) => setClubOpeningHours(next),
    onSuccess: () => {
      toast.success(t("club.schedule.toastClubHoursSaved"));
      queryClient.invalidateQueries({ queryKey: ["courts", "club-hours"] });
    },
    onError: (err) => toast.error(t("club.saveFailed"), { description: describe(err) }),
  });

  const dirty = query.data !== undefined && !sameHours(hours, query.data);

  return (
    <SectionCard
      title={t("club.hours.clubHoursTitle")}
      description={t("club.schedule.clubHoursDescription")}
      actions={
        <>
          {dirty && (
            <Button variant="ghost" size="sm" onClick={() => setHours(query.data ?? [])} disabled={mutation.isPending}>
              {t("club.schedule.discard")}
            </Button>
          )}
          <Button size="sm" onClick={() => mutation.mutate(hours)} disabled={!dirty || mutation.isPending}>
            {mutation.isPending ? t("common.saving") : t("club.hours.saveHours")}
          </Button>
        </>
      }
    >
      {query.isLoading ? (
        <p className="text-[13px] text-[var(--color-muted-foreground)]">{t("club.loading")}</p>
      ) : query.isError ? (
        <p role="alert" className="text-[13px] text-[var(--color-destructive)]">{describe(query.error)}</p>
      ) : (
        <WeeklyHoursEditor value={hours} onChange={setHours} disabled={mutation.isPending} />
      )}
    </SectionCard>
  );
}

// ───────────────────────────────────────────────────────────────────────
//  Closures
// ───────────────────────────────────────────────────────────────────────

function ClosuresCard() {
  const { t } = useTranslation();
  const queryClient = useQueryClient();
  const courts = useAllCourts();
  const [courtFilter, setCourtFilter] = useState("");
  const [creating, setCreating] = useState(false);

  const query = useQuery({
    queryKey: ["courts", "closures", { courtId: courtFilter }],
    queryFn: () => listClosures({ courtId: courtFilter || undefined }),
  });

  const deleteMutation = useMutation({
    mutationFn: (id: string) => deleteClosure(id),
    onSuccess: () => {
      toast.success(t("club.schedule.toastClosureRemoved"));
      queryClient.invalidateQueries({ queryKey: ["courts", "closures"] });
    },
    onError: (err) => toast.error(t("common.deleteFailed"), { description: describe(err) }),
  });

  const closures = query.data ?? [];

  return (
    <SectionCard
      title={t("club.schedule.closuresTitle")}
      description={t("club.schedule.closuresDescription")}
      actions={
        <>
          <select
            aria-label={t("club.schedule.filterByCourt")}
            value={courtFilter}
            onChange={(e) => setCourtFilter(e.target.value)}
            className={selectClass + " h-8 w-44"}
          >
            <option value="">{t("club.allCourts")}</option>
            {courts.data?.map((c) => (
              <option key={c.id} value={c.id}>{c.name}</option>
            ))}
          </select>
          <Button size="sm" onClick={() => setCreating(true)}>
            <Plus />
            {t("club.schedule.addClosure")}
          </Button>
        </>
      }
    >
      {query.isLoading ? (
        <p className="text-[13px] text-[var(--color-muted-foreground)]">{t("club.loading")}</p>
      ) : closures.length === 0 ? (
        <EntityEmpty icon={CalendarX} title={t("club.schedule.emptyTitle")} body={t("club.schedule.emptyBody")} />
      ) : (
        <ul className="divide-y divide-[var(--color-border)]">
          {closures.map((c) => (
            <li key={c.id} className="flex items-center gap-3 py-2.5">
              <div className="min-w-0 flex-1">
                <div className="flex flex-wrap items-center gap-2">
                  <span className="text-[13.5px] font-medium text-[var(--color-foreground)]">{c.reason}</span>
                  <EntityStatusBadge tone={c.courtId ? "info" : "warning"}>
                    {courtName(courts.data, c.courtId)}
                  </EntityStatusBadge>
                </div>
                <div className="mt-0.5 text-[12px] tabular-nums text-[var(--color-muted-foreground)]">
                  {formatClosurePeriod(c)}
                </div>
              </div>
              <button
                type="button"
                aria-label={t("club.schedule.removeClosureAria", { reason: c.reason })}
                disabled={deleteMutation.isPending}
                onClick={() => deleteMutation.mutate(c.id)}
                className="grid size-7 cursor-pointer place-items-center rounded-md text-[var(--color-muted-foreground)] hover:bg-[var(--color-muted)] hover:text-[var(--color-destructive)]"
              >
                <Trash2 className="size-3.5" />
              </button>
            </li>
          ))}
        </ul>
      )}
      {query.isError && (
        <p role="alert" className="mt-2 text-[13px] text-[var(--color-destructive)]">{describe(query.error)}</p>
      )}

      <ClosureDialog open={creating} courts={courts.data ?? []} onClose={() => setCreating(false)} />
    </SectionCard>
  );
}

function ClosureDialog({ open, courts, onClose }: { open: boolean; courts: CourtDto[]; onClose: () => void }) {
  const { t } = useTranslation();
  const queryClient = useQueryClient();
  const today = useMemo(() => localToday(), []);
  const [courtId, setCourtId] = useState("");
  const [startsAt, setStartsAt] = useState("");
  const [endsAt, setEndsAt] = useState("");
  const [reason, setReason] = useState("");

  useEffect(() => {
    if (!open) return;
    setCourtId("");
    setStartsAt(`${today}T08:00`);
    setEndsAt(`${today}T12:00`);
    setReason("");
  }, [open, today]);

  const mutation = useMutation({
    mutationFn: (input: ClosureInput) => createClosure(input),
    onSuccess: () => {
      toast.success(t("club.schedule.toastClosureAdded"));
      queryClient.invalidateQueries({ queryKey: ["courts", "closures"] });
      onClose();
    },
    onError: (err) => toast.error(t("common.createFailed"), { description: describe(err) }),
  });

  const valid = reason.trim().length > 0 && startsAt !== "" && endsAt > startsAt;

  const onSubmit = (e: FormEvent<HTMLFormElement>) => {
    e.preventDefault();
    if (!valid) return;
    mutation.mutate({ courtId: courtId || null, startsAt, endsAt, reason: reason.trim() });
  };

  return (
    <Dialog open={open} onOpenChange={(o) => (!o ? onClose() : undefined)}>
      <DialogContent className="!max-w-md">
        <form onSubmit={onSubmit}>
          <DialogHeader>
            <DialogTitle>{t("club.schedule.addAClosure")}</DialogTitle>
            <DialogDescription>{t("club.schedule.dialogDescription")}</DialogDescription>
          </DialogHeader>
          <DialogBody className="space-y-4">
            <Field id="closure-court" label={t("club.appliesTo")}>
              <select id="closure-court" value={courtId} onChange={(e) => setCourtId(e.target.value)} className={selectClass}>
                <option value="">{t("club.wholeClub")}</option>
                {courts.map((c) => (
                  <option key={c.id} value={c.id}>{c.name}</option>
                ))}
              </select>
            </Field>
            <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
              <Field id="closure-start" label={t("club.from")} required>
                <Input id="closure-start" type="datetime-local" value={startsAt} onChange={(e) => setStartsAt(e.target.value)} required />
              </Field>
              <Field id="closure-end" label={t("club.to")} required>
                <Input id="closure-end" type="datetime-local" value={endsAt} onChange={(e) => setEndsAt(e.target.value)} required />
              </Field>
            </div>
            {startsAt && endsAt && endsAt <= startsAt && (
              <p className="text-[12px] text-[var(--color-destructive)]">{t("club.schedule.endAfterStart")}</p>
            )}
            <Field id="closure-reason" label={t("club.schedule.reason")} required>
              <Input
                id="closure-reason"
                value={reason}
                onChange={(e) => setReason(e.target.value)}
                placeholder={t("club.schedule.reasonPlaceholder")}
                maxLength={256}
                required
              />
            </Field>
          </DialogBody>
          <DialogFooter>
            <DialogClose asChild>
              <Button type="button" variant="outline" disabled={mutation.isPending}>
                {t("common.cancel")}
              </Button>
            </DialogClose>
            <Button type="submit" disabled={!valid || mutation.isPending}>
              {mutation.isPending ? t("common.saving") : t("club.schedule.addClosure")}
            </Button>
          </DialogFooter>
        </form>
      </DialogContent>
    </Dialog>
  );
}
