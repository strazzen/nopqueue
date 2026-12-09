import { useState } from "react";
import { useQuery } from "@tanstack/react-query";
import { Banknote, CreditCard, Wallet } from "lucide-react";
import { useTranslation } from "react-i18next";
import { getCashReport, listOutstandingBookings, type BookingDto } from "@/api/bookings";
import { useAuth } from "@/auth/use-auth";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { EntityEmpty, EntityPageHeader, EntityStatusBadge, Field } from "@/components/list";
import { cn } from "@/lib/cn";
import { dateLocale, describe, formatMoney } from "@/lib/list-helpers";
import { formatRange, localToday } from "@/pages/courts/court-utils";
import { SectionCard } from "@/pages/courts/shared";
import { BookingDetailDialog } from "./booking-dialogs";
import { addDays, formatLongDate } from "./booking-utils";

const MANAGE_PERMISSION = "Permissions.Bookings.Bookings.Manage";
const COLLECT_PERMISSION = "Permissions.Bookings.Payments.Manage";

type Tab = "outstanding" | "close";

/** The desk: what is still to collect, and the day's takings. */
export function CashPage() {
  const { t } = useTranslation();
  const { user } = useAuth();
  const canManage = (user?.permissions ?? []).includes(MANAGE_PERMISSION);
  const canCollect = (user?.permissions ?? []).includes(COLLECT_PERMISSION);
  const [tab, setTab] = useState<Tab>("outstanding");
  const [openBookingId, setOpenBookingId] = useState<string | null>(null);

  return (
    <div className="space-y-4 sm:space-y-6">
      <EntityPageHeader icon={Wallet} title={t("bookings.cash.title")} description={t("bookings.cash.description")} />

      <div role="tablist" className="flex gap-1.5">
        {(["outstanding", "close"] as const).map((key) => (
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
            {key === "outstanding" ? t("bookings.cash.outstandingTab") : t("bookings.cash.closeTab")}
          </button>
        ))}
      </div>

      {tab === "outstanding" ? <Outstanding onOpen={setOpenBookingId} /> : <CashClose onOpen={setOpenBookingId} />}

      <BookingDetailDialog bookingId={openBookingId} canManage={canManage} canCollect={canCollect} onClose={() => setOpenBookingId(null)} />
    </div>
  );
}

function Outstanding({ onOpen }: { onOpen: (bookingId: string) => void }) {
  const { t } = useTranslation();
  const today = localToday();
  const [from, setFrom] = useState(addDays(today, -7));
  const [to, setTo] = useState(today);
  const valid = from !== "" && to !== "" && from <= to;

  const query = useQuery({
    queryKey: ["bookings", "outstanding", from, to],
    queryFn: () => listOutstandingBookings(from, to),
    enabled: valid,
  });
  const list = query.data ?? [];
  const currency = list[0]?.currency ?? "EUR";
  const totalDue = list.reduce((sum, b) => sum + b.due, 0);

  return (
    <SectionCard
      title={t("bookings.cash.outstandingTitle")}
      description={t("bookings.cash.outstandingDescription")}
      actions={
        <div className="flex flex-wrap items-end gap-2">
          <Field id="out-from" label={t("bookings.cash.from")}>
            <Input id="out-from" type="date" value={from} onChange={(e) => setFrom(e.target.value)} className="h-8 w-40" />
          </Field>
          <Field id="out-to" label={t("bookings.cash.to")}>
            <Input id="out-to" type="date" value={to} onChange={(e) => setTo(e.target.value)} className="h-8 w-40" />
          </Field>
        </div>
      }
    >
      {query.isLoading ? (
        <p className="text-[13px] text-[var(--color-muted-foreground)]">{t("club.loading")}</p>
      ) : query.isError ? (
        <p role="alert" className="text-[13px] text-[var(--color-destructive)]">{describe(query.error)}</p>
      ) : list.length === 0 ? (
        <EntityEmpty icon={Wallet} title={t("bookings.cash.nothingDue")} body={t("bookings.cash.nothingDueBody")} />
      ) : (
        <>
          <ul className="divide-y divide-[var(--color-border)]">
            {list.map((b) => (
              <OutstandingRow key={b.id} booking={b} onOpen={() => onOpen(b.id)} />
            ))}
          </ul>
          <p className="mt-3 text-right text-[13px]">
            {t("bookings.cash.totalDue")}{" "}
            <span className="font-semibold tabular-nums text-[var(--color-destructive)]">{formatMoney(totalDue, currency)}</span>
          </p>
        </>
      )}
    </SectionCard>
  );
}

function OutstandingRow({ booking, onOpen }: { booking: BookingDto; onOpen: () => void }) {
  const { t } = useTranslation();
  const organizer = booking.seats.find((s) => s.position === 0)?.name ?? t("bookings.anonymous");
  return (
    <li className="flex flex-wrap items-center gap-3 py-2.5">
      <div className="min-w-0 flex-1">
        <div className="text-[13.5px] font-medium">
          <span className="capitalize">{formatLongDate(booking.date)}</span> · {formatRange(booking.start, booking.end)}
        </div>
        <div className="text-[12px] text-[var(--color-muted-foreground)]">
          {booking.courtName} · {organizer} · {t(`bookings.types.${booking.type}`)}
        </div>
      </div>
      <span className="text-right text-[12px] text-[var(--color-muted-foreground)]">
        {t("bookings.paid")} {formatMoney(booking.paid, booking.currency)}
      </span>
      <span className="font-semibold tabular-nums text-[var(--color-destructive)]">{formatMoney(booking.due, booking.currency)}</span>
      <Button size="sm" variant="outline" onClick={onOpen}>
        {t("bookings.cash.collectAction")}
      </Button>
    </li>
  );
}

function CashClose({ onOpen }: { onOpen: (bookingId: string) => void }) {
  const { t } = useTranslation();
  const [date, setDate] = useState(localToday());
  const query = useQuery({ queryKey: ["bookings", "cash-report", date], queryFn: () => getCashReport(date), enabled: date !== "" });
  const report = query.data;
  const time = (iso: string) => new Date(iso).toLocaleTimeString(dateLocale(), { hour: "2-digit", minute: "2-digit" });
  const amountOf = (method: "Cash" | "Card") => report?.totals.find((x) => x.method === method);

  return (
    <div className="space-y-4">
      <div className="flex flex-wrap items-end gap-2">
        <Field id="close-date" label={t("bookings.cash.day")}>
          <Input id="close-date" type="date" value={date} onChange={(e) => setDate(e.target.value)} className="w-44" />
        </Field>
        {date && <span className="pb-2 text-[13px] capitalize text-[var(--color-muted-foreground)]">{formatLongDate(date)}</span>}
      </div>

      {query.isLoading ? (
        <p className="text-[13px] text-[var(--color-muted-foreground)]">{t("club.loading")}</p>
      ) : query.isError ? (
        <p role="alert" className="text-[13px] text-[var(--color-destructive)]">{describe(query.error)}</p>
      ) : report ? (
        <>
          <div className="grid gap-3 sm:grid-cols-3">
            <TotalTile label={t("bookings.cash.total")} amount={formatMoney(report.total, report.currency)} strong />
            <TotalTile
              icon={<Banknote className="size-4" />}
              label={t("bookings.cash.methods.Cash")}
              amount={formatMoney(amountOf("Cash")?.amount ?? 0, report.currency)}
              hint={t("bookings.cash.count", { count: amountOf("Cash")?.count ?? 0 })}
            />
            <TotalTile
              icon={<CreditCard className="size-4" />}
              label={t("bookings.cash.methods.Card")}
              amount={formatMoney(amountOf("Card")?.amount ?? 0, report.currency)}
              hint={t("bookings.cash.count", { count: amountOf("Card")?.count ?? 0 })}
            />
          </div>

          <SectionCard title={t("bookings.cash.byOperator")}>
            {report.operators.length === 0 ? (
              <p className="text-[13px] text-[var(--color-muted-foreground)]">{t("bookings.cash.noPayments")}</p>
            ) : (
              <div className="overflow-x-auto">
                <table className="w-full min-w-[420px] text-[13px]">
                  <thead>
                    <tr className="text-left text-[11px] text-[var(--color-muted-foreground)]">
                      <th className="py-1.5 font-medium">{t("bookings.cash.operatorCol")}</th>
                      <th className="py-1.5 text-right font-medium">{t("bookings.cash.methods.Cash")}</th>
                      <th className="py-1.5 text-right font-medium">{t("bookings.cash.methods.Card")}</th>
                      <th className="py-1.5 text-right font-medium">{t("bookings.cash.total")}</th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-[var(--color-border)] border-t border-[var(--color-border)]">
                    {report.operators.map((o) => (
                      <tr key={o.operatorName}>
                        <td className="py-2">{o.operatorName}</td>
                        <td className="py-2 text-right tabular-nums">{formatMoney(o.cash, report.currency)}</td>
                        <td className="py-2 text-right tabular-nums">{formatMoney(o.card, report.currency)}</td>
                        <td className="py-2 text-right font-semibold tabular-nums">{formatMoney(o.total, report.currency)}</td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            )}
          </SectionCard>

          <SectionCard title={t("bookings.cash.payments")} description={t("bookings.cash.paymentsDescription")}>
            {report.payments.length === 0 ? (
              <p className="text-[13px] text-[var(--color-muted-foreground)]">{t("bookings.cash.noPayments")}</p>
            ) : (
              <ul className="divide-y divide-[var(--color-border)]">
                {report.payments.map((p) => (
                  <li key={p.paymentId} className="flex flex-wrap items-center gap-3 py-2 text-[12.5px]">
                    <span className="w-12 font-medium tabular-nums">{time(p.paidAtUtc)}</span>
                    <button
                      type="button"
                      onClick={() => onOpen(p.bookingId)}
                      className={cn(
                        "min-w-0 flex-1 cursor-pointer text-left hover:underline",
                        p.isVoided && "text-[var(--color-muted-foreground)] line-through",
                      )}
                    >
                      {p.courtName} ·{" "}
                      {new Date(`${p.bookingDate}T00:00:00`).toLocaleDateString(dateLocale(), { day: "numeric", month: "short" })}{" "}
                      {p.bookingStart.slice(0, 5)}
                      {p.payerName ? ` · ${p.payerName}` : ""}
                      <span className="block text-[11px] text-[var(--color-muted-foreground)]">
                        {t("bookings.cash.operator", { name: p.operatorName })}
                      </span>
                    </button>
                    <EntityStatusBadge tone={p.isVoided ? "danger" : "default"}>
                      {p.isVoided ? t("bookings.cash.voided") : t(`bookings.cash.methods.${p.method}`)}
                    </EntityStatusBadge>
                    <span className={cn("w-20 text-right font-semibold tabular-nums", p.isVoided && "line-through opacity-60")}>
                      {formatMoney(p.amount, report.currency)}
                    </span>
                  </li>
                ))}
              </ul>
            )}
          </SectionCard>
        </>
      ) : null}
    </div>
  );
}

function TotalTile({
  label,
  amount,
  hint,
  icon,
  strong,
}: {
  label: string;
  amount: string;
  hint?: string;
  icon?: React.ReactNode;
  strong?: boolean;
}) {
  return (
    <div
      className={cn(
        "rounded-xl border border-[var(--color-border)] bg-[var(--color-card)] p-4",
        strong && "border-transparent bg-[oklch(from_var(--color-primary)_l_c_h_/_0.10)]",
      )}
    >
      <div className="flex items-center gap-1.5 text-[12px] text-[var(--color-muted-foreground)]">
        {icon}
        {label}
      </div>
      <div className={cn("mt-1 tabular-nums", strong ? "text-[24px] font-semibold" : "text-[20px] font-semibold")}>{amount}</div>
      {hint && <div className="text-[11.5px] text-[var(--color-muted-foreground)]">{hint}</div>}
    </div>
  );
}
