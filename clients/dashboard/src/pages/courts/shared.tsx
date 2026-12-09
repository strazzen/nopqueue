import type { ReactNode } from "react";
import { Copy, Plus, X } from "lucide-react";
import { useTranslation } from "react-i18next";
import type { DayOfWeek, OpeningHoursDto } from "@/api/courts";
import { Button } from "@/components/ui/button";
import { cn } from "@/lib/cn";
import { DAYS, WEEKDAYS, dayLabel, dayShort, formatRange, hhmm } from "./court-utils";

// Components shared by the Club pages (courts, schedule, pricing).

const timeInputClass = cn(
  "h-8 w-[104px] rounded-md border border-[var(--color-input)] bg-transparent px-2 text-sm tabular-nums shadow-xs outline-none",
  "dark:bg-[oklch(from_var(--color-input)_l_c_h_/_0.3)]",
  "focus-visible:border-[var(--color-ring)] focus-visible:ring-[3px] focus-visible:ring-[oklch(from_var(--color-ring)_l_c_h_/_0.5)]",
);

/** Toggle chips to pick a set of options (weekdays, durations…), kept in option order. */
export function ChipToggleGroup<T extends string | number>({
  options,
  value,
  onChange,
  label,
}: {
  options: ReadonlyArray<{ value: T; label: string }>;
  value: readonly T[];
  onChange: (next: T[]) => void;
  label: string;
}) {
  return (
    <div role="group" aria-label={label} className="flex flex-wrap gap-1.5">
      {options.map((opt) => {
        const active = value.includes(opt.value);
        return (
          <button
            key={String(opt.value)}
            type="button"
            aria-pressed={active}
            onClick={() =>
              onChange(
                options
                  .map((o) => o.value)
                  .filter((v) => (v === opt.value ? !active : value.includes(v))),
              )
            }
            className={cn(
              "h-8 min-w-11 cursor-pointer rounded-full border px-3 text-[12px] font-semibold transition-colors",
              active
                ? "border-transparent bg-[var(--color-primary)] text-[var(--color-primary-foreground)]"
                : "border-[var(--color-border)] bg-[var(--color-card)] text-[var(--color-muted-foreground)] hover:text-[var(--color-foreground)]",
            )}
          >
            {opt.label}
          </button>
        );
      })}
    </div>
  );
}

/**
 * Edits a week of opening intervals. Each weekday can hold several
 * intervals; a day with none is closed. Times are club local time and a
 * closing time of 00:00 means midnight. Overlaps are validated by the API.
 */
export function WeeklyHoursEditor({
  value,
  onChange,
  disabled,
}: {
  value: OpeningHoursDto[];
  onChange: (next: OpeningHoursDto[]) => void;
  disabled?: boolean;
}) {
  const { t } = useTranslation();
  const byDay = (day: DayOfWeek) => value.filter((h) => h.day === day);

  const replaceDay = (day: DayOfWeek, intervals: OpeningHoursDto[]) =>
    onChange([...value.filter((h) => h.day !== day), ...intervals]);

  const copyMondayToWeekdays = () => {
    const monday = byDay("Monday");
    onChange([
      ...value.filter((h) => !WEEKDAYS.includes(h.day)),
      ...WEEKDAYS.flatMap((day) => monday.map((h) => ({ ...h, day }))),
    ]);
  };

  return (
    <div className="space-y-1">
      <div className="mb-2 flex justify-end">
        <Button
          type="button"
          variant="ghost"
          size="xs"
          onClick={copyMondayToWeekdays}
          disabled={disabled || byDay("Monday").length === 0}
        >
          <Copy />
          {t("club.hours.copyMonday")}
        </Button>
      </div>
      {DAYS.map((d) => {
        const intervals = byDay(d);
        const label = dayLabel(d);
        return (
          <div
            key={d}
            className="flex flex-wrap items-start gap-x-3 gap-y-2 border-b border-[var(--color-border)] py-2 last:border-b-0"
          >
            <div className="w-24 pt-1.5 text-[13px] font-medium text-[var(--color-foreground)]">{label}</div>
            <div className="flex min-w-0 flex-1 flex-col gap-2">
              {intervals.length === 0 && (
                <span className="pt-1.5 text-[12px] text-[var(--color-muted-foreground)]">{t("club.hours.closed")}</span>
              )}
              {intervals.map((h, i) => (
                <div key={i} className="flex items-center gap-2">
                  <input
                    type="time"
                    aria-label={t("club.hours.opensAria", { day: label })}
                    value={hhmm(h.opens)}
                    disabled={disabled}
                    onChange={(e) =>
                      replaceDay(
                        d,
                        intervals.map((x, k) => (k === i ? { ...x, opens: e.target.value } : x)),
                      )
                    }
                    className={timeInputClass}
                  />
                  <span className="text-[var(--color-muted-foreground)]">–</span>
                  <input
                    type="time"
                    aria-label={t("club.hours.closesAria", { day: label })}
                    value={hhmm(h.closes)}
                    disabled={disabled}
                    onChange={(e) =>
                      replaceDay(
                        d,
                        intervals.map((x, k) => (k === i ? { ...x, closes: e.target.value } : x)),
                      )
                    }
                    className={timeInputClass}
                  />
                  <button
                    type="button"
                    aria-label={t("club.hours.removeIntervalAria", { day: label })}
                    disabled={disabled}
                    onClick={() =>
                      replaceDay(
                        d,
                        intervals.filter((_, k) => k !== i),
                      )
                    }
                    className="grid size-7 cursor-pointer place-items-center rounded-md text-[var(--color-muted-foreground)] hover:bg-[var(--color-muted)] hover:text-[var(--color-destructive)]"
                  >
                    <X className="size-3.5" />
                  </button>
                </div>
              ))}
            </div>
            <Button
              type="button"
              variant="outline"
              size="xs"
              className="mt-0.5"
              aria-label={t("club.hours.addIntervalAria", { day: label })}
              disabled={disabled}
              onClick={() =>
                replaceDay(d, [
                  ...intervals,
                  {
                    day: d,
                    opens: intervals.length === 0 ? "08:00" : hhmm(intervals[intervals.length - 1].closes),
                    closes: "00:00",
                  },
                ])
              }
            >
              <Plus />
              {t("club.hours.interval")}
            </Button>
          </div>
        );
      })}
      <p className="pt-2 text-[11px] text-[var(--color-muted-foreground)]">
        {t("club.hours.localTimeNote")}
      </p>
    </div>
  );
}

/** Read-only summary of a week. */
export function WeeklyHoursSummary({ hours }: { hours: OpeningHoursDto[] }) {
  const { t } = useTranslation();
  if (hours.length === 0) {
    return <span className="text-[12px] text-[var(--color-muted-foreground)]">{t("club.hours.notSet")}</span>;
  }
  return (
    <ul className="space-y-0.5">
      {DAYS.map((d) => {
        const day = hours.filter((h) => h.day === d);
        return (
          <li key={d} className="flex gap-3 text-[12px] tabular-nums">
            <span className="w-9 text-[var(--color-muted-foreground)]">{dayShort(d)}</span>
            <span className={cn(day.length === 0 && "text-[var(--color-muted-foreground)]")}>
              {day.length === 0 ? t("club.hours.closed") : day.map((h) => formatRange(h.opens, h.closes)).join(", ")}
            </span>
          </li>
        );
      })}
    </ul>
  );
}

export function SectionCard({
  title,
  description,
  actions,
  children,
}: {
  title: string;
  description?: ReactNode;
  actions?: ReactNode;
  children: ReactNode;
}) {
  return (
    <section className="rounded-xl border border-[var(--color-border)] bg-[var(--color-card)] p-4 sm:p-5">
      <div className="mb-4 flex flex-wrap items-start justify-between gap-3">
        <div className="min-w-0">
          <h2 className="text-[15px] font-semibold text-[var(--color-foreground)]">{title}</h2>
          {description && <p className="mt-0.5 text-[12.5px] text-[var(--color-muted-foreground)]">{description}</p>}
        </div>
        {actions && <div className="flex shrink-0 flex-wrap items-center gap-2">{actions}</div>}
      </div>
      {children}
    </section>
  );
}
