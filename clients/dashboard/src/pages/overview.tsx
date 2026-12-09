import { useState, type ReactNode } from "react";
import { Link } from "react-router-dom";
import { useQuery } from "@tanstack/react-query";
import {
  BadgeCheck,
  CalendarDays,
  ChevronRight,
  Gauge,
  LayoutDashboard,
  Swords,
  Trophy,
  UserPlus,
  Users,
  UsersRound,
  Wallet,
  type LucideIcon,
} from "lucide-react";
import { useTranslation } from "react-i18next";
import { getBookingDay, getClubCashSummary, getClubOverview, listDisputedMatchResults } from "@/api/bookings";
import { useAuth } from "@/auth/use-auth";
import { EntityPageHeader } from "@/components/list";
import { cn } from "@/lib/cn";
import { describe, formatMoney } from "@/lib/list-helpers";
import { BookingDetailDialog } from "@/pages/bookings/booking-dialogs";
import { addDays, formatLongDate } from "@/pages/bookings/booking-utils";
import { formatRange, localToday } from "@/pages/courts/court-utils";

// NopQueue home page for the club staff: the club's numbers for a period. Money only for who manages the
// cash desk (Bookings.Payments.View) — the API refuses it to everybody else as well.

const VIEW_BOOKINGS = "Permissions.Bookings.Bookings.View";
const VIEW_CASH = "Permissions.Bookings.Payments.View";
const MANAGE_BOOKINGS = "Permissions.Bookings.Bookings.Manage";
const COLLECT = "Permissions.Bookings.Payments.Manage";

type Period = "today" | "7d" | "30d" | "month";
const PERIODS: Period[] = ["today", "7d", "30d", "month"];

function periodRange(period: Period, today: string): { from: string; to: string } {
  switch (period) {
    case "today":
      return { from: today, to: today };
    case "7d":
      return { from: addDays(today, -6), to: today };
    case "30d":
      return { from: addDays(today, -29), to: today };
    case "month":
      return { from: `${today.slice(0, 8)}01`, to: today };
  }
}

export function OverviewPage() {
  const { t } = useTranslation();
  const { user } = useAuth();
  const permissions = user?.permissions ?? [];
  const canView = permissions.includes(VIEW_BOOKINGS);
  const canSeeCash = permissions.includes(VIEW_CASH);
  const [period, setPeriod] = useState<Period>("30d");
  const today = localToday();
  const { from, to } = periodRange(period, today);

  const overview = useQuery({
    queryKey: ["home", "overview", from, to],
    queryFn: () => getClubOverview(from, to),
    enabled: canView,
  });
  const cash = useQuery({
    queryKey: ["home", "cash", from, to],
    queryFn: () => getClubCashSummary(from, to),
    enabled: canSeeCash,
  });

  const o = overview.data;
  const a = o?.activity;
  const decimal = (v: number | null | undefined, digits = 1) =>
    v == null ? "—" : v.toLocaleString(undefined, { minimumFractionDigits: digits, maximumFractionDigits: digits });

  return (
    <div className="space-y-4 sm:space-y-6">
      <EntityPageHeader icon={LayoutDashboard} title={t("home.title")} description={t("home.description")} />

      <div role="tablist" aria-label={t("home.period")} className="flex flex-wrap gap-1.5">
        {PERIODS.map((p) => (
          <button
            key={p}
            type="button"
            role="tab"
            aria-selected={period === p}
            onClick={() => setPeriod(p)}
            className={cn(
              "h-9 cursor-pointer rounded-full border px-4 text-[13px] font-semibold transition-colors",
              period === p
                ? "border-transparent bg-[var(--color-primary)] text-[var(--color-primary-foreground)]"
                : "border-[var(--color-border)] text-[var(--color-muted-foreground)] hover:text-[var(--color-foreground)]",
            )}
          >
            {t(`home.periods.${p}`)}
          </button>
        ))}
      </div>

      {!canView && <p className="text-[13px] text-[var(--color-muted-foreground)]">{t("home.noAccess")}</p>}
      {overview.isError && (
        <p role="alert" className="text-[13px] text-[var(--color-destructive)]">{describe(overview.error)}</p>
      )}

      {canView && (
        <section aria-label={t("home.clubNumbers")} className="grid gap-3 sm:grid-cols-2 xl:grid-cols-4">
          <Kpi icon={UsersRound} label={t("home.kpi.players")} value={o?.linkedPlayers} hint={o && t("home.kpi.newLinks", { count: o.newLinks })} />
          <Kpi icon={BadgeCheck} label={t("home.kpi.members")} value={o?.members} hint={o && t("home.kpi.membersHint")} />
          <Kpi
            icon={Swords}
            label={t("home.kpi.matches")}
            value={a?.matches}
            hint={a && t("home.kpi.matchesHint", { private: a.privateMatches, open: a.openMatches, cancelled: a.cancelledMatches })}
          />
          <Kpi
            icon={Gauge}
            label={t("home.kpi.occupancy")}
            value={a ? `${decimal(a.occupancyPercent)}%` : undefined}
            hint={a && t("home.kpi.occupancyHint", { booked: a.bookedSlots, open: a.openSlots })}
          />
          <Kpi icon={Users} label={t("home.kpi.averagePlayers")} value={a ? decimal(a.averagePlayers) : undefined} hint={t("home.kpi.averagePlayersHint")} />
          <Kpi icon={UserPlus} label={t("home.kpi.distinctPlayers")} value={a?.distinctPlayers} hint={t("home.kpi.distinctPlayersHint")} />
          <Kpi
            icon={Trophy}
            label={t("home.kpi.results")}
            value={a?.matchesWithResult}
            hint={o && t("home.kpi.resultsHint", { count: o.disputedResults })}
          />
          <Kpi
            icon={CalendarDays}
            label={t("home.kpi.openMatches")}
            value={o?.upcomingOpenMatches}
            hint={t("home.kpi.openMatchesHint")}
            to="/bookings"
          />
          {canSeeCash && (
            <Kpi
              icon={Wallet}
              label={t("home.kpi.collected")}
              value={cash.data ? formatMoney(cash.data.collected, cash.data.currency) : undefined}
              hint={
                cash.data &&
                t("home.kpi.collectedHint", {
                  cash: formatMoney(cash.data.cash, cash.data.currency),
                  card: formatMoney(cash.data.card, cash.data.currency),
                  outstanding: formatMoney(cash.data.outstanding, cash.data.currency),
                })
              }
              to="/bookings/cash"
              tone="money"
            />
          )}
        </section>
      )}

      {canView && (o?.disputedResults ?? 0) > 0 && (
        <DisputedResults
          canManage={permissions.includes(MANAGE_BOOKINGS)}
          canCollect={permissions.includes(COLLECT)}
        />
      )}
      {canView && <TodayBookings date={today} />}
    </div>
  );
}

function Kpi({
  icon: Icon,
  label,
  value,
  hint,
  to,
  tone,
}: {
  icon: LucideIcon;
  label: string;
  value: ReactNode;
  hint?: ReactNode;
  to?: string;
  tone?: "money";
}) {
  const body = (
    <>
      <div className="flex items-center gap-2 text-[12px] font-medium text-[var(--color-muted-foreground)]">
        <Icon className="size-4" /> {label}
        {to && <ChevronRight className="ml-auto size-4" />}
      </div>
      <div className="mt-1.5 text-[24px] font-semibold tabular-nums">{value ?? "…"}</div>
      {hint && <div className="mt-0.5 text-[11.5px] text-[var(--color-muted-foreground)]">{hint}</div>}
    </>
  );
  const className = cn(
    "block rounded-xl border border-[var(--color-border)] bg-[var(--color-card)] p-4",
    tone === "money" && "border-[oklch(from_var(--color-primary)_l_c_h_/_0.4)]",
    to && "transition-colors hover:bg-[var(--color-muted)]",
  );
  return to ? (
    <Link to={to} className={className}>
      {body}
    </Link>
  ) : (
    <div className={className}>{body}</div>
  );
}

/** Contested match results: each opens the booking detail, where the staff settles it. */
function DisputedResults({ canManage, canCollect }: { canManage: boolean; canCollect: boolean }) {
  const { t } = useTranslation();
  const [openId, setOpenId] = useState<string | null>(null);
  const list = useQuery({ queryKey: ["bookings", "results", "disputed"], queryFn: listDisputedMatchResults });

  return (
    <section className="rounded-xl border border-[oklch(from_var(--color-destructive)_l_c_h_/_0.35)] bg-[var(--color-card)] p-4 sm:p-5">
      <h2 className="mb-1 flex items-center gap-2 text-[14px] font-semibold">
        <Trophy className="size-4" /> {t("home.disputed.title")}
      </h2>
      <p className="mb-3 text-[12.5px] text-[var(--color-muted-foreground)]">{t("home.disputed.description")}</p>
      <ul className="divide-y divide-[var(--color-border)]">
        {(list.data ?? []).map((b) => (
          <li key={b.id}>
            <button
              type="button"
              onClick={() => setOpenId(b.id)}
              className="flex w-full cursor-pointer flex-wrap items-center gap-x-3 gap-y-0.5 py-2 text-left text-[13px] hover:text-[var(--color-primary)]"
            >
              <span className="font-semibold capitalize">{formatLongDate(b.date)}</span>
              <span className="tabular-nums">{formatRange(b.start, b.end)}</span>
              <span className="min-w-0 flex-1 truncate">{b.courtName}</span>
              <span className="text-[12px] text-[var(--color-destructive)]">
                {t("home.disputed.by", { name: b.result?.disputedByName ?? "—" })}
              </span>
              <ChevronRight className="size-4" />
            </button>
          </li>
        ))}
      </ul>
      <BookingDetailDialog bookingId={openId} canManage={canManage} canCollect={canCollect} onClose={() => setOpenId(null)} />
    </section>
  );
}

/** Today's bookings, court by court, in time order. */
function TodayBookings({ date }: { date: string }) {
  const { t } = useTranslation();
  const day = useQuery({ queryKey: ["bookings", "day", date], queryFn: () => getBookingDay(date) });
  const rows = (day.data?.courts ?? [])
    .flatMap((c) => c.slots.filter((s) => s.booking).map((s) => ({ court: c.courtName, slot: s })))
    .sort((x, y) => x.slot.start.localeCompare(y.slot.start));

  return (
    <section className="rounded-xl border border-[var(--color-border)] bg-[var(--color-card)] p-4 sm:p-5">
      <div className="mb-3 flex items-center justify-between">
        <h2 className="text-[14px] font-semibold">{t("home.today")}</h2>
        <Link to="/bookings" className="text-[12.5px] font-medium text-[var(--color-primary)] hover:underline">
          {t("home.openBoard")}
        </Link>
      </div>
      {day.isLoading ? (
        <p className="text-[13px] text-[var(--color-muted-foreground)]">…</p>
      ) : rows.length === 0 ? (
        <p className="text-[13px] text-[var(--color-muted-foreground)]">{t("home.noBookingsToday")}</p>
      ) : (
        <ul className="divide-y divide-[var(--color-border)]">
          {rows.map(({ court, slot }) => (
            <li key={`${court}-${slot.start}`} className="flex flex-wrap items-center gap-x-3 gap-y-0.5 py-2 text-[13px]">
              <span className="w-24 font-semibold tabular-nums">{formatRange(slot.start, slot.end)}</span>
              <span className="min-w-0 flex-1 truncate">
                {court} · {slot.booking!.organizerName ?? t("bookings.anonymous")}
              </span>
              <span className="text-[12px] text-[var(--color-muted-foreground)]">
                {t(`bookings.types.${slot.booking!.type}`)} · {slot.booking!.occupiedSeats}/4
              </span>
            </li>
          ))}
        </ul>
      )}
    </section>
  );
}
