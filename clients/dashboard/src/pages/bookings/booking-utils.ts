import { useQuery } from "@tanstack/react-query";
import { searchClubPlayers } from "@/api/members";
import { dateLocale } from "@/lib/list-helpers";

// Non-component helpers shared by the Bookings pages.

/** Shifts a "YYYY-MM-DD" date by whole days (local calendar, no time-zone drift). */
export function addDays(date: string, days: number): string {
  const [y, m, d] = date.split("-").map(Number);
  const next = new Date(y, m - 1, d + days);
  return `${next.getFullYear()}-${String(next.getMonth() + 1).padStart(2, "0")}-${String(next.getDate()).padStart(2, "0")}`;
}

/** "2026-10-13" → "martedì 13 ottobre 2026" in the UI language. */
export function formatLongDate(date: string): string {
  const [y, m, d] = date.split("-").map(Number);
  return new Date(y, m - 1, d).toLocaleDateString(dateLocale(), {
    weekday: "long",
    day: "numeric",
    month: "long",
    year: "numeric",
  });
}

/**
 * True when the slot of `date` ending at `end` is over by the browser clock (the club and the
 * staff are in the same place). An end of "00:00" is midnight.
 */
export function isSlotOver(date: string, end: string): boolean {
  const [y, m, d] = date.split("-").map(Number);
  const [hh, mm] = end.split(":").map(Number);
  const endsAt = hh === 0 && mm === 0 ? new Date(y, m - 1, d + 1) : new Date(y, m - 1, d, hh, mm);
  return endsAt.getTime() <= Date.now();
}

export const LEVELS: number[] = Array.from({ length: 13 }, (_, i) => 1 + i * 0.5);

/** Players linked to the club, for seat and organizer pickers (a club has hundreds at most). */
export function useLinkedPlayers(enabled: boolean) {
  return useQuery({
    queryKey: ["members", "players", "picker"],
    queryFn: () => searchClubPlayers({ pageNumber: 1, pageSize: 200 }),
    select: (page) => page.items,
    enabled,
    staleTime: 60_000,
  });
}
