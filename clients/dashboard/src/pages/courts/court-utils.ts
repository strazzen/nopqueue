import { useQuery } from "@tanstack/react-query";
import {
  searchCourts,
  type CourtDto,
  type CourtSurface,
  type CourtType,
  type DayOfWeek,
  type Sport,
} from "@/api/courts";
import i18n from "@/i18n";
import { cn } from "@/lib/cn";

// Non-component helpers shared by the Club pages (courts, schedule, pricing).
// Labels are functions (not constants) so they follow the current UI language.

export const DAYS: readonly DayOfWeek[] = [
  "Monday",
  "Tuesday",
  "Wednesday",
  "Thursday",
  "Friday",
  "Saturday",
  "Sunday",
];

export const WEEKDAYS: DayOfWeek[] = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday"];

export const SPORTS: readonly Sport[] = ["Padel", "Tennis", "Pickleball", "Other"];
export const COURT_TYPES: readonly CourtType[] = ["Indoor", "Outdoor", "Covered"];
export const SURFACES: readonly CourtSurface[] = ["ArtificialGrass", "Carpet", "Concrete", "Clay", "Hard", "Other"];

export function dayLabel(day: DayOfWeek): string {
  return i18n.t(`club.days.long.${day}`);
}

export function dayShort(day: DayOfWeek): string {
  return i18n.t(`club.days.short.${day}`);
}

export function dayChipOptions(): Array<{ value: DayOfWeek; label: string }> {
  return DAYS.map((d) => ({ value: d, label: dayShort(d) }));
}

export function sportLabel(sport: Sport): string {
  return i18n.t(`club.sports.${sport}`);
}

export function courtTypeLabel(type: CourtType): string {
  return i18n.t(`club.courtTypes.${type}`);
}

export function surfaceLabel(surface: CourtSurface): string {
  return i18n.t(`club.surfaces.${surface}`);
}

/** "08:00:00" → "08:00". */
export function hhmm(time: string): string {
  return time.slice(0, 5);
}

/** "08:00:00", "00:00:00" → "08:00–24:00" (an end of 00:00 is midnight). */
export function formatRange(start: string, end: string): string {
  const e = hhmm(end);
  return `${hhmm(start)}–${e === "00:00" ? "24:00" : e}`;
}

/** Compact weekday summary: "Mon–Fri", "Sat, Sun", "Every day". */
export function formatDays(days: readonly DayOfWeek[]): string {
  const idx = DAYS.map((d, i) => (days.includes(d) ? i : -1)).filter((i) => i >= 0);
  if (idx.length === 7) return i18n.t("club.days.everyDay");
  const runs: string[] = [];
  let i = 0;
  while (i < idx.length) {
    let j = i;
    while (j + 1 < idx.length && idx[j + 1] === idx[j] + 1) j++;
    runs.push(
      j - i >= 2
        ? `${dayShort(DAYS[idx[i]])}–${dayShort(DAYS[idx[j]])}`
        : idx
            .slice(i, j + 1)
            .map((k) => dayShort(DAYS[k]))
            .join(", "),
    );
    i = j + 1;
  }
  return runs.join(", ");
}

export const selectClass = cn(
  "h-9 w-full min-w-0 rounded-lg border border-[var(--color-input)] bg-transparent px-3 py-1 text-sm shadow-xs outline-none",
  "dark:bg-[oklch(from_var(--color-input)_l_c_h_/_0.3)]",
  "focus-visible:border-[var(--color-ring)] focus-visible:ring-[3px] focus-visible:ring-[oklch(from_var(--color-ring)_l_c_h_/_0.5)]",
  "disabled:cursor-not-allowed disabled:opacity-50",
);

export const textareaClass = cn(
  "flex w-full rounded-lg border border-[var(--color-input)] bg-transparent px-3 py-2 text-sm shadow-xs",
  "placeholder:text-[oklch(from_var(--color-muted-foreground)_l_c_h_/_0.6)]",
  "focus-visible:border-[var(--color-ring)] focus-visible:outline-none focus-visible:ring-[3px] focus-visible:ring-[oklch(from_var(--color-ring)_l_c_h_/_0.5)]",
);

/** Every court of the club, for pickers and labels (a club has a handful). */
export function useAllCourts() {
  return useQuery({
    queryKey: ["courts", "all"],
    queryFn: () => searchCourts({ pageNumber: 1, pageSize: 200 }),
    select: (page) => page.items,
  });
}

export function courtName(courts: CourtDto[] | undefined, id: string | null | undefined): string {
  if (!id) return i18n.t("club.wholeClub");
  return courts?.find((c) => c.id === id)?.name ?? i18n.t("club.deletedCourt");
}

/** Today's date in the browser's local time zone, "YYYY-MM-DD" (toISOString would give the UTC date). */
export function localToday(): string {
  const d = new Date();
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")}`;
}
