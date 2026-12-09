import { useState } from "react";
import { useQuery } from "@tanstack/react-query";
import { CalendarDays, ChevronLeft, ChevronRight, Lock, Plus, Users } from "lucide-react";
import { useTranslation } from "react-i18next";
import { getBookingDay, SEAT_COUNT, type DayCourtDto, type DaySlotDto } from "@/api/bookings";
import { useAuth } from "@/auth/use-auth";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { EntityEmpty, EntityPageHeader } from "@/components/list";
import { cn } from "@/lib/cn";
import { describe } from "@/lib/list-helpers";
import { formatRange, localToday } from "@/pages/courts/court-utils";
import { BookingDetailDialog, CreateBookingDialog, type NewBookingTarget } from "./booking-dialogs";
import { addDays, formatLongDate, isSlotOver } from "./booking-utils";

const MANAGE_PERMISSION = "Permissions.Bookings.Bookings.Manage";
const COLLECT_PERMISSION = "Permissions.Bookings.Payments.Manage";

/** Staff day board: every active court with its slot grid; free slots open a booking, booked ones its detail. */
export function BookingsPage() {
  const { t } = useTranslation();
  const { user } = useAuth();
  const canManage = (user?.permissions ?? []).includes(MANAGE_PERMISSION);
  const canCollect = (user?.permissions ?? []).includes(COLLECT_PERMISSION);

  const [date, setDate] = useState(localToday());
  const [creating, setCreating] = useState<NewBookingTarget | null>(null);
  const [openBookingId, setOpenBookingId] = useState<string | null>(null);

  const day = useQuery({ queryKey: ["bookings", "day", date], queryFn: () => getBookingDay(date) });
  const courts = day.data?.courts ?? [];

  return (
    <div className="space-y-4 sm:space-y-6">
      <EntityPageHeader icon={CalendarDays} title={t("bookings.title")} description={t("bookings.description")} />

      <div className="flex flex-wrap items-center gap-2">
        <Button variant="outline" size="icon" aria-label={t("bookings.previousDay")} onClick={() => setDate(addDays(date, -1))}>
          <ChevronLeft className="size-4" />
        </Button>
        <Input
          type="date"
          aria-label={t("bookings.date")}
          value={date}
          onChange={(e) => e.target.value && setDate(e.target.value)}
          className="w-44"
        />
        <Button variant="outline" size="icon" aria-label={t("bookings.nextDay")} onClick={() => setDate(addDays(date, 1))}>
          <ChevronRight className="size-4" />
        </Button>
        <Button variant="ghost" onClick={() => setDate(localToday())} disabled={date === localToday()}>
          {t("bookings.today")}
        </Button>
        <span className="text-[13px] capitalize text-[var(--color-muted-foreground)]">{formatLongDate(date)}</span>
      </div>

      {day.isLoading ? (
        <p className="text-[13px] text-[var(--color-muted-foreground)]">{t("club.loading")}</p>
      ) : day.isError ? (
        <p role="alert" className="text-[13px] text-[var(--color-destructive)]">{describe(day.error)}</p>
      ) : courts.length === 0 ? (
        <EntityEmpty icon={CalendarDays} title={t("bookings.noCourtsTitle")} body={t("bookings.noCourtsBody")} />
      ) : (
        <div className="grid gap-3 sm:grid-cols-2 xl:grid-cols-[repeat(auto-fit,minmax(220px,1fr))]">
          {courts.map((court) => (
            <CourtColumn
              key={court.courtId}
              court={court}
              date={date}
              canManage={canManage}
              onFree={(slot) => setCreating({ courtId: court.courtId, courtName: court.courtName, date, slot })}
              onBooked={setOpenBookingId}
            />
          ))}
        </div>
      )}

      <CreateBookingDialog
        target={creating}
        onClose={() => setCreating(null)}
        onCreated={(id) => {
          setCreating(null);
          setOpenBookingId(id);
        }}
      />
      <BookingDetailDialog bookingId={openBookingId} canManage={canManage} canCollect={canCollect} onClose={() => setOpenBookingId(null)} />
    </div>
  );
}

function CourtColumn({
  court,
  date,
  canManage,
  onFree,
  onBooked,
}: {
  court: DayCourtDto;
  date: string;
  canManage: boolean;
  onFree: (slot: DaySlotDto) => void;
  onBooked: (bookingId: string) => void;
}) {
  const { t } = useTranslation();
  return (
    <section className="rounded-xl border border-[var(--color-border)] bg-[var(--color-card)] p-3">
      <header className="mb-2 flex items-baseline justify-between gap-2 px-1">
        <h2 className="truncate text-[14px] font-semibold text-[var(--color-foreground)]">{court.courtName}</h2>
        <span className="shrink-0 text-[11px] text-[var(--color-muted-foreground)]">
          {t("club.courts.slotLabel", { n: court.slotDurationMinutes })}
        </span>
      </header>
      {court.slots.length === 0 ? (
        <p className="px-1 py-3 text-[12px] text-[var(--color-muted-foreground)]">{t("bookings.closedAllDay")}</p>
      ) : (
        <ul className="space-y-1.5">
          {court.slots.map((slot) => (
            <li key={slot.start}>
              <SlotCell slot={slot} date={date} canManage={canManage} onFree={() => onFree(slot)} onBooked={onBooked} />
            </li>
          ))}
        </ul>
      )}
    </section>
  );
}

function SlotCell({
  slot,
  date,
  canManage,
  onFree,
  onBooked,
}: {
  slot: DaySlotDto;
  date: string;
  canManage: boolean;
  onFree: () => void;
  onBooked: (bookingId: string) => void;
}) {
  const { t } = useTranslation();
  const time = formatRange(slot.start, slot.end);
  const over = slot.isPast ?? isSlotOver(date, slot.end);
  const booking = slot.booking;

  if (booking) {
    const open = booking.type === "OpenMatch";
    return (
      <button
        type="button"
        onClick={() => onBooked(booking.id)}
        className={cn(
          "flex w-full cursor-pointer flex-col gap-0.5 rounded-lg border px-3 py-2 text-left transition-colors",
          open
            ? "border-[oklch(from_var(--color-info)_l_c_h_/_0.35)] bg-[oklch(from_var(--color-info)_l_c_h_/_0.08)]"
            : "border-[oklch(from_var(--color-primary)_l_c_h_/_0.35)] bg-[oklch(from_var(--color-primary)_l_c_h_/_0.08)]",
          over && "opacity-60",
        )}
      >
        <span className="flex items-center justify-between gap-2 text-[12px] tabular-nums text-[var(--color-muted-foreground)]">
          {time}
          <span className="inline-flex items-center gap-1">
            <Users className="size-3" />
            {booking.occupiedSeats}/{SEAT_COUNT}
          </span>
        </span>
        <span className="truncate text-[13px] font-medium text-[var(--color-foreground)]">
          {booking.organizerName ?? t("bookings.anonymous")}
        </span>
        <span className="text-[11px] text-[var(--color-muted-foreground)]">
          {open ? t("bookings.types.OpenMatch") : t("bookings.types.Private")}
          {open && booking.minLevel != null && booking.maxLevel != null
            ? ` · ${t("bookings.levelRange", { min: booking.minLevel.toFixed(1), max: booking.maxLevel.toFixed(1) })}`
            : ""}
          {booking.category && booking.category !== "Any" ? ` · ${t(`bookings.categories.${booking.category}`)}` : ""}
          {open && booking.wantedSide ? ` · ${t("bookings.lookingFor", { side: t(`members.sides.${booking.wantedSide}`) })}` : ""}
        </span>
      </button>
    );
  }

  if (slot.isClosed) {
    return (
      <div className="flex items-center justify-between rounded-lg border border-[var(--color-border)] bg-[var(--color-muted)] px-3 py-2 text-[12px] tabular-nums text-[var(--color-muted-foreground)]">
        {time}
        <span className="inline-flex items-center gap-1">
          <Lock className="size-3" />
          {t("club.hours.closed")}
        </span>
      </div>
    );
  }

  const bookable = canManage && !over;
  return (
    <button
      type="button"
      onClick={onFree}
      disabled={!bookable}
      aria-label={t("bookings.bookSlotAria", { time })}
      className={cn(
        "flex w-full items-center justify-between rounded-lg border border-dashed border-[var(--color-border)] px-3 py-2 text-[12px] tabular-nums text-[var(--color-muted-foreground)] transition-colors",
        bookable ? "cursor-pointer hover:border-[var(--color-primary)] hover:text-[var(--color-foreground)]" : "opacity-50",
      )}
    >
      {time}
      <span className="inline-flex items-center gap-1">
        {bookable && <Plus className="size-3" />}
        {/* A free slot that is over can't be booked any more: say so instead of "free". */}
        {over ? t("bookings.past") : t("bookings.free")}
      </span>
    </button>
  );
}
