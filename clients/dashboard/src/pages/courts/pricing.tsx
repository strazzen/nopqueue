import { useEffect, useMemo, useState, type FormEvent } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { Calculator, Euro, Pencil, Plus, Trash2 } from "lucide-react";
import { useTranslation } from "react-i18next";
import { toast } from "sonner";
import {
  createPriceRule,
  deletePriceRule,
  getCourtPriceQuote,
  getCourtSlots,
  listPriceRules,
  updatePriceRule,
  type CourtDto,
  type DayOfWeek,
  type PlayerRate,
  type PriceRuleDto,
  type PriceRuleInput,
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
import { EntityEmpty, EntityPageHeader, Field } from "@/components/list";
import { describe, formatMoney } from "@/lib/list-helpers";
import { ChipToggleGroup, SectionCard } from "./shared";
import {
  WEEKDAYS,
  courtName,
  dayChipOptions,
  formatDays,
  formatRange,
  hhmm,
  localToday,
  selectClass,
  useAllCourts,
} from "./court-utils";

type EditorState = { mode: "closed" } | { mode: "create" } | { mode: "edit"; rule: PriceRuleDto };

// ───────────────────────────────────────────────────────────────────────
//  Page
// ───────────────────────────────────────────────────────────────────────

export function PricingPage() {
  const { t } = useTranslation();
  const courts = useAllCourts();
  const [editor, setEditor] = useState<EditorState>({ mode: "closed" });

  return (
    <div className="space-y-4 sm:space-y-6">
      <EntityPageHeader
        icon={Euro}
        title={t("club.pricing.title")}
        description={t("club.pricing.description")}
      >
        <Button
          onClick={() => setEditor({ mode: "create" })}
          className="h-9 flex-1 gap-1.5 rounded-lg px-4 text-[13px] font-semibold sm:flex-none"
        >
          <Plus className="size-4" />
          {t("club.pricing.newRule")}
        </Button>
      </EntityPageHeader>

      <PriceRulesCard courts={courts.data ?? []} onEdit={(rule) => setEditor({ mode: "edit", rule })} />
      <QuoteCard courts={courts.data ?? []} />

      <PriceRuleDialog state={editor} courts={courts.data ?? []} onClose={() => setEditor({ mode: "closed" })} />
    </div>
  );
}

// ───────────────────────────────────────────────────────────────────────
//  Rules, grouped by scope (club-wide first, then each court)
// ───────────────────────────────────────────────────────────────────────

function PriceRulesCard({ courts, onEdit }: { courts: CourtDto[]; onEdit: (rule: PriceRuleDto) => void }) {
  const { t } = useTranslation();
  const queryClient = useQueryClient();
  const query = useQuery({ queryKey: ["courts", "price-rules"], queryFn: () => listPriceRules() });

  const deleteMutation = useMutation({
    mutationFn: (id: string) => deletePriceRule(id),
    onSuccess: () => {
      toast.success(t("club.pricing.toastDeleted"));
      queryClient.invalidateQueries({ queryKey: ["courts", "price-rules"] });
    },
    onError: (err) => toast.error(t("common.deleteFailed"), { description: describe(err) }),
  });

  const groups = useMemo(() => {
    const rules = query.data ?? [];
    const scopes = [...new Set(rules.map((r) => r.courtId ?? ""))].sort((a, b) =>
      a === "" ? -1 : b === "" ? 1 : courtName(courts, a).localeCompare(courtName(courts, b)),
    );
    return scopes.map((scope) => ({
      scope,
      title: scope === "" ? t("club.allCourts") : courtName(courts, scope),
      rules: rules.filter((r) => (r.courtId ?? "") === scope),
    }));
  }, [query.data, courts, t]);

  return (
    <SectionCard title={t("club.pricing.rulesTitle")} description={t("club.pricing.rulesDescription")}>
      {query.isLoading ? (
        <p className="text-[13px] text-[var(--color-muted-foreground)]">{t("club.loading")}</p>
      ) : groups.length === 0 ? (
        <EntityEmpty
          icon={Euro}
          title={t("club.pricing.emptyTitle")}
          body={t("club.pricing.emptyBody")}
        />
      ) : (
        <div className="space-y-5">
          {groups.map((g) => (
            <div key={g.scope}>
              <h3 className="mb-1.5 text-[11px] font-semibold uppercase tracking-wider text-[var(--color-muted-foreground)]">
                {g.title}
              </h3>
              <div className="overflow-x-auto">
                <table className="w-full min-w-[560px] table-fixed text-[13px]">
                  <thead>
                    <tr className="text-left text-[11px] text-[var(--color-muted-foreground)]">
                      <th className="w-[28%] py-1.5 font-medium">{t("club.pricing.colRule")}</th>
                      <th className="w-[16%] py-1.5 font-medium">{t("club.pricing.days")}</th>
                      <th className="w-[16%] py-1.5 font-medium">{t("club.pricing.colBand")}</th>
                      <th className="py-1.5 text-right font-medium">{t("club.pricing.colMember")}</th>
                      <th className="py-1.5 text-right font-medium">{t("club.pricing.colNonMember")}</th>
                      <th className="w-16" />
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-[var(--color-border)] border-t border-[var(--color-border)]">
                    {g.rules.map((r) => (
                      <tr key={r.id}>
                        <td className="py-2 font-medium text-[var(--color-foreground)]">{r.name}</td>
                        <td className="py-2">{formatDays(r.days)}</td>
                        <td className="py-2 tabular-nums">{formatRange(r.startTime, r.endTime)}</td>
                        <td className="py-2 text-right tabular-nums">{formatMoney(r.memberPricePerSlot, r.currency)}</td>
                        <td className="py-2 text-right tabular-nums">{formatMoney(r.nonMemberPricePerSlot, r.currency)}</td>
                        <td className="py-2">
                          <div className="flex justify-end gap-1">
                            <button
                              type="button"
                              aria-label={t("common.editName", { name: r.name })}
                              onClick={() => onEdit(r)}
                              className="grid size-7 cursor-pointer place-items-center rounded-md text-[var(--color-muted-foreground)] hover:bg-[var(--color-muted)] hover:text-[var(--color-foreground)]"
                            >
                              <Pencil className="size-3.5" />
                            </button>
                            <button
                              type="button"
                              aria-label={t("common.deleteName", { name: r.name })}
                              disabled={deleteMutation.isPending}
                              onClick={() => deleteMutation.mutate(r.id)}
                              className="grid size-7 cursor-pointer place-items-center rounded-md text-[var(--color-muted-foreground)] hover:bg-[var(--color-muted)] hover:text-[var(--color-destructive)]"
                            >
                              <Trash2 className="size-3.5" />
                            </button>
                          </div>
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            </div>
          ))}
        </div>
      )}
      {query.isError && (
        <p role="alert" className="mt-2 text-[13px] text-[var(--color-destructive)]">{describe(query.error)}</p>
      )}
    </SectionCard>
  );
}

// ───────────────────────────────────────────────────────────────────────
//  Create / edit a rule
// ───────────────────────────────────────────────────────────────────────

function PriceRuleDialog({ state, courts, onClose }: { state: EditorState; courts: CourtDto[]; onClose: () => void }) {
  const { t } = useTranslation();
  const isOpen = state.mode !== "closed";
  const rule = state.mode === "edit" ? state.rule : undefined;
  const queryClient = useQueryClient();

  const [name, setName] = useState("");
  const [courtId, setCourtId] = useState("");
  const [days, setDays] = useState<DayOfWeek[]>(WEEKDAYS);
  const [startTime, setStartTime] = useState("08:00");
  const [endTime, setEndTime] = useState("17:00");
  const [memberPrice, setMemberPrice] = useState("");
  const [nonMemberPrice, setNonMemberPrice] = useState("");
  const [currency, setCurrency] = useState("EUR");

  useEffect(() => {
    if (!isOpen) return;
    setName(rule?.name ?? "");
    setCourtId(rule?.courtId ?? "");
    setDays(rule?.days ?? WEEKDAYS);
    setStartTime(rule ? hhmm(rule.startTime) : "08:00");
    setEndTime(rule ? hhmm(rule.endTime) : "17:00");
    setMemberPrice(rule ? String(rule.memberPricePerSlot) : "");
    setNonMemberPrice(rule ? String(rule.nonMemberPricePerSlot) : "");
    setCurrency(rule?.currency ?? "EUR");
  }, [isOpen, rule]);

  const onSaved = (message: string) => {
    toast.success(message);
    queryClient.invalidateQueries({ queryKey: ["courts", "price-rules"] });
    onClose();
  };

  const createMutation = useMutation({
    mutationFn: (input: PriceRuleInput) => createPriceRule(input),
    onSuccess: () => onSaved(t("club.pricing.toastCreated")),
    onError: (err) => toast.error(t("club.saveFailed"), { description: describe(err) }),
  });
  const updateMutation = useMutation({
    mutationFn: (input: PriceRuleInput & { priceRuleId: string }) => updatePriceRule(input),
    onSuccess: () => onSaved(t("club.pricing.toastUpdated")),
    onError: (err) => toast.error(t("club.saveFailed"), { description: describe(err) }),
  });

  const isPending = createMutation.isPending || updateMutation.isPending;
  const member = Number.parseFloat(memberPrice.replace(",", "."));
  const nonMember = Number.parseFloat(nonMemberPrice.replace(",", "."));
  // "00:00" as the end of a band means midnight.
  const bandValid = endTime === "00:00" ? startTime !== "00:00" : endTime > startTime;
  const valid =
    name.trim().length > 0 &&
    days.length > 0 &&
    bandValid &&
    member >= 0 &&
    nonMember >= 0 &&
    /^[A-Za-z]{3}$/.test(currency);

  const onSubmit = (e: FormEvent<HTMLFormElement>) => {
    e.preventDefault();
    if (!valid || isPending) return;
    const payload: PriceRuleInput = {
      name: name.trim(),
      courtId: courtId || null,
      days,
      startTime,
      endTime,
      memberPricePerSlot: member,
      nonMemberPricePerSlot: nonMember,
      currency: currency.toUpperCase(),
    };
    if (rule) updateMutation.mutate({ ...payload, priceRuleId: rule.id });
    else createMutation.mutate(payload);
  };

  return (
    <Dialog open={isOpen} onOpenChange={(o) => (!o ? onClose() : undefined)}>
      <DialogContent className="!max-w-lg">
        <form onSubmit={onSubmit}>
          <DialogHeader>
            <DialogTitle>{rule ? t("club.pricing.editRule") : t("club.pricing.addARule")}</DialogTitle>
            <DialogDescription>{t("club.pricing.dialogDescription")}</DialogDescription>
          </DialogHeader>
          <DialogBody className="space-y-4">
            <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
              <Field id="rule-name" label={t("club.name")} required>
                <Input id="rule-name" value={name} onChange={(e) => setName(e.target.value)} placeholder={t("club.pricing.namePlaceholder")} maxLength={64} autoFocus required />
              </Field>
              <Field id="rule-court" label={t("club.appliesTo")}>
                <select id="rule-court" value={courtId} onChange={(e) => setCourtId(e.target.value)} className={selectClass}>
                  <option value="">{t("club.allCourts")}</option>
                  {courts.map((c) => (
                    <option key={c.id} value={c.id}>{c.name}</option>
                  ))}
                </select>
              </Field>
            </div>
            <Field id="rule-days" label={t("club.pricing.days")} required>
              <ChipToggleGroup label={t("club.pricing.days")} options={dayChipOptions()} value={days} onChange={setDays} />
            </Field>
            <div className="grid grid-cols-2 gap-3">
              <Field id="rule-start" label={t("club.from")} required>
                <Input id="rule-start" type="time" value={startTime} onChange={(e) => setStartTime(e.target.value)} required />
              </Field>
              <Field id="rule-end" label={t("club.to")} hint={t("club.pricing.midnightHint")} required>
                <Input id="rule-end" type="time" value={endTime} onChange={(e) => setEndTime(e.target.value)} required />
              </Field>
            </div>
            {!bandValid && <p className="text-[12px] text-[var(--color-destructive)]">{t("club.pricing.bandEndAfterStart")}</p>}
            <div className="grid grid-cols-[1fr_1fr_80px] gap-3">
              <Field id="rule-member" label={t("club.pricing.memberPerSlot")} required>
                <Input id="rule-member" inputMode="decimal" value={memberPrice} onChange={(e) => setMemberPrice(e.target.value)} placeholder="24" required />
              </Field>
              <Field id="rule-nonmember" label={t("club.pricing.nonMemberPerSlot")} required>
                <Input id="rule-nonmember" inputMode="decimal" value={nonMemberPrice} onChange={(e) => setNonMemberPrice(e.target.value)} placeholder="32" required />
              </Field>
              <Field id="rule-currency" label={t("club.pricing.currency")}>
                <Input id="rule-currency" value={currency} onChange={(e) => setCurrency(e.target.value)} maxLength={3} />
              </Field>
            </div>
          </DialogBody>
          <DialogFooter>
            <DialogClose asChild>
              <Button type="button" variant="outline" disabled={isPending}>
                {t("common.cancel")}
              </Button>
            </DialogClose>
            <Button type="submit" disabled={!valid || isPending}>
              {isPending ? t("common.saving") : rule ? t("common.saveChanges") : t("club.pricing.addRule")}
            </Button>
          </DialogFooter>
        </form>
      </DialogContent>
    </Dialog>
  );
}

// ───────────────────────────────────────────────────────────────────────
//  Quote calculator — checks the rules the way Bookings will use them
// ───────────────────────────────────────────────────────────────────────

type QuoteParams = { courtId: string; date: string; start: string; rate: PlayerRate };

function QuoteCard({ courts }: { courts: CourtDto[] }) {
  const { t } = useTranslation();
  const today = useMemo(() => localToday(), []);
  const [courtId, setCourtId] = useState("");
  const [date, setDate] = useState(today);
  const [start, setStart] = useState("");
  const [rate, setRate] = useState<PlayerRate>("Member");
  const [params, setParams] = useState<QuoteParams | null>(null);

  const court = courts.find((c) => c.id === courtId) ?? courts[0];

  // Price only real slots: the court's grid on that date, as a booking would see it.
  const slots = useQuery({
    queryKey: ["courts", "slots", court?.id, date],
    queryFn: () => getCourtSlots(court!.id, date),
    enabled: !!court && date !== "",
  });
  const slotList = useMemo(() => slots.data?.slots ?? [], [slots.data]);

  // Keep the selected slot valid when the court or the date changes.
  useEffect(() => {
    if (slotList.some((s) => hhmm(s.start) === start)) return;
    const firstOpen = slotList.find((s) => !s.isClosed);
    setStart(firstOpen ? hhmm(firstOpen.start) : "");
  }, [slotList, start]);

  const quote = useQuery({
    queryKey: ["courts", "quote", params],
    queryFn: () => getCourtPriceQuote(params!),
    enabled: params !== null,
    retry: false,
  });

  return (
    <SectionCard title={t("club.pricing.quoteTitle")} description={t("club.pricing.quoteDescription")}>
      {courts.length === 0 ? (
        <p className="text-[13px] text-[var(--color-muted-foreground)]">{t("club.pricing.addCourtFirst")}</p>
      ) : (
        <div className="space-y-4">
          <div className="grid grid-cols-2 gap-3 sm:grid-cols-4">
            <Field id="quote-court" label={t("club.courts.colCourt")}>
              <select id="quote-court" value={court?.id ?? ""} onChange={(e) => setCourtId(e.target.value)} className={selectClass}>
                {courts.map((c) => (
                  <option key={c.id} value={c.id}>{c.name}</option>
                ))}
              </select>
            </Field>
            <Field id="quote-date" label={t("club.pricing.date")}>
              <Input id="quote-date" type="date" value={date} onChange={(e) => setDate(e.target.value)} />
            </Field>
            <Field id="quote-slot" label={t("club.pricing.slot")}>
              <select
                id="quote-slot"
                value={start}
                onChange={(e) => setStart(e.target.value)}
                disabled={slotList.length === 0}
                className={selectClass}
              >
                {slotList.length === 0 && (
                  <option value="">{slots.isLoading ? t("club.loading") : t("club.pricing.noSlots")}</option>
                )}
                {slotList.map((s) => (
                  <option key={s.start} value={hhmm(s.start)} disabled={s.isClosed}>
                    {formatRange(s.start, s.end)}
                    {s.isClosed ? ` · ${t("club.hours.closed")}` : ""}
                  </option>
                ))}
              </select>
            </Field>
            <Field id="quote-rate" label={t("club.pricing.player")}>
              <select id="quote-rate" value={rate} onChange={(e) => setRate(e.target.value as PlayerRate)} className={selectClass}>
                <option value="Member">{t("club.pricing.member")}</option>
                <option value="NonMember">{t("club.pricing.nonMember")}</option>
              </select>
            </Field>
          </div>
          <Button
            variant="outline"
            disabled={!court || !date || !start}
            onClick={() => court && setParams({ courtId: court.id, date, start, rate })}
          >
            <Calculator />
            {t("club.pricing.calculate")}
          </Button>

          {quote.isFetching ? (
            <p className="text-[13px] text-[var(--color-muted-foreground)]">{t("club.pricing.calculating")}</p>
          ) : quote.isError ? (
            <p role="alert" className="text-[13px] text-[var(--color-destructive)]">{describe(quote.error)}</p>
          ) : quote.data ? (
            <div className="rounded-lg bg-[var(--color-muted)] p-3">
              <div className="flex items-baseline justify-between">
                <span className="text-[13px] text-[var(--color-muted-foreground)]">
                  {courtName(courts, quote.data.courtId)} · {t("club.pricing.minutes", { n: quote.data.durationMinutes })}
                </span>
                <span className="text-[20px] font-semibold tabular-nums">
                  {formatMoney(quote.data.total, quote.data.currency)}
                </span>
              </div>
              <ul className="mt-2 space-y-0.5 text-[12px] tabular-nums text-[var(--color-muted-foreground)]">
                {quote.data.lines.map((l) => (
                  <li key={`${l.start}-${l.priceRuleId}`} className="flex justify-between">
                    <span>
                      {formatRange(l.start, l.end)} · {l.priceRuleName}
                    </span>
                    <span>{t("club.pricing.perSeat", { price: formatMoney(l.amount / 4, quote.data.currency) })}</span>
                  </li>
                ))}
              </ul>
            </div>
          ) : null}
        </div>
      )}
    </SectionCard>
  );
}
