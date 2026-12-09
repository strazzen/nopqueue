import { useEffect, useState, type FormEvent } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { Banknote, BadgeCheck, CircleDollarSign, CreditCard, Pencil, Trash2, Undo2, UserPlus, X } from "lucide-react";
import { useTranslation } from "react-i18next";
import { toast } from "sonner";
import {
  cancelBooking,
  createBooking,
  createBookingPayment,
  getBooking,
  removeBookingSeat,
  MATCH_CATEGORIES,
  setBookingCategory,
  setBookingSeat,
  setBookingWantedSide,
  setSeatPrice,
  voidBookingPayment,
  type BookingDto,
  type BookingPaymentDto,
  type PaymentMethod,
  type BookingSeatDto,
  type BookingType,
  type DaySlotDto,
  type Gender,
  type MatchCategory,
  type SeatInput,
  type WantedSide,
} from "@/api/bookings";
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
import { Combobox, EntityStatusBadge, Field, type ComboboxOption } from "@/components/list";
import { cn } from "@/lib/cn";
import { dateLocale, describe, formatMoney } from "@/lib/list-helpers";
import { formatRange, selectClass } from "@/pages/courts/court-utils";
import { formatLongDate, LEVELS, useLinkedPlayers } from "./booking-utils";
import { MatchResultPanel } from "./match-result";

export type NewBookingTarget = { courtId: string; courtName: string; date: string; slot: DaySlotDto };

type PersonMode = "player" | "anonymous";

/** Linked players as picker options: "Mario Rossi", hint "socio" / phone. */
function usePlayerOptions(enabled: boolean): ComboboxOption[] {
  const { t } = useTranslation();
  const players = useLinkedPlayers(enabled);
  return (players.data ?? []).map((p) => ({
    value: p.playerId,
    label: `${p.firstName} ${p.lastName}`,
    hint: [
      p.gender ? t(`members.genders.${p.gender}`) : null,
      p.side && p.side !== "Unspecified" ? t(`members.sides.${p.side}`) : null,
      p.isMember ? t("members.member") : p.phone,
    ]
      .filter(Boolean)
      .join(" · "),
  }));
}

/** Two pill buttons to choose among a few values (radio group). */
function Pills<T extends string>({
  value,
  values,
  label,
  onChange,
  ariaLabel,
}: {
  value: T | null;
  values: readonly T[];
  label: (v: T) => string;
  onChange: (v: T) => void;
  ariaLabel?: string;
}) {
  return (
    <div role="radiogroup" aria-label={ariaLabel} className="flex flex-wrap gap-1.5">
      {values.map((v) => (
        <button
          key={v}
          type="button"
          role="radio"
          aria-checked={value === v}
          onClick={() => onChange(v)}
          className={cn(
            "h-8 cursor-pointer rounded-full border px-3 text-[12px] font-semibold transition-colors",
            value === v
              ? "border-transparent bg-[var(--color-primary)] text-[var(--color-primary-foreground)]"
              : "border-[var(--color-border)] text-[var(--color-muted-foreground)] hover:text-[var(--color-foreground)]",
          )}
        >
          {label(v)}
        </button>
      ))}
    </div>
  );
}

const GENDERS: Gender[] = ["Male", "Female"];

/**
 * Toggle + inputs to pick a linked player or a person without an account (optional name, and sex —
 * needed for a men's, women's or mixed match).
 */
function PersonPicker({
  idPrefix,
  mode,
  onModeChange,
  playerId,
  onPlayerChange,
  name,
  onNameChange,
  gender,
  onGenderChange,
  options,
}: {
  idPrefix: string;
  mode: PersonMode;
  onModeChange: (mode: PersonMode) => void;
  playerId: string | null;
  onPlayerChange: (id: string | null) => void;
  name: string;
  onNameChange: (name: string) => void;
  gender: Gender | null;
  onGenderChange: (gender: Gender) => void;
  options: ComboboxOption[];
}) {
  const { t } = useTranslation();
  return (
    <div className="space-y-2">
      <div role="radiogroup" className="flex gap-1.5">
        {(["player", "anonymous"] as const).map((m) => (
          <button
            key={m}
            type="button"
            role="radio"
            aria-checked={mode === m}
            onClick={() => onModeChange(m)}
            className={cn(
              "h-8 cursor-pointer rounded-full border px-3 text-[12px] font-semibold transition-colors",
              mode === m
                ? "border-transparent bg-[var(--color-primary)] text-[var(--color-primary-foreground)]"
                : "border-[var(--color-border)] text-[var(--color-muted-foreground)] hover:text-[var(--color-foreground)]",
            )}
          >
            {m === "player" ? t("bookings.person.linked") : t("bookings.person.anonymous")}
          </button>
        ))}
      </div>
      {mode === "player" ? (
        <Combobox
          id={`${idPrefix}-player`}
          label={t("bookings.person.player")}
          value={playerId}
          onChange={onPlayerChange}
          options={options}
          placeholder={t("bookings.person.choosePlayer")}
          searchable
        />
      ) : (
        <>
          <Input
            id={`${idPrefix}-name`}
            aria-label={t("bookings.person.name")}
            value={name}
            onChange={(e) => onNameChange(e.target.value)}
            placeholder={t("bookings.person.namePlaceholder")}
            maxLength={64}
          />
          <Pills
            ariaLabel={t("bookings.person.gender")}
            value={gender}
            values={GENDERS}
            label={(g) => t(`members.genders.${g}`)}
            onChange={onGenderChange}
          />
        </>
      )}
    </div>
  );
}

function toSeatInput(mode: PersonMode, playerId: string | null, name: string, gender: Gender | null): SeatInput {
  return mode === "player"
    ? { playerId, anonymousName: null, anonymousGender: null }
    : { playerId: null, anonymousName: name.trim() || null, anonymousGender: gender };
}

// ───────────────────────────────────────────────────────────────────────
//  Create
// ───────────────────────────────────────────────────────────────────────

export function CreateBookingDialog({
  target,
  onClose,
  onCreated,
}: {
  target: NewBookingTarget | null;
  onClose: () => void;
  onCreated: (bookingId: string) => void;
}) {
  const { t } = useTranslation();
  const queryClient = useQueryClient();
  const isOpen = target !== null;
  const options = usePlayerOptions(isOpen);

  const [type, setType] = useState<BookingType>("Private");
  const [mode, setMode] = useState<PersonMode>("player");
  const [playerId, setPlayerId] = useState<string | null>(null);
  const [name, setName] = useState("");
  const [gender, setGender] = useState<Gender | null>(null);
  const [category, setCategory] = useState<MatchCategory>("Any");
  const [wantedSide, setWantedSide] = useState<WantedSide | "">("");
  const [minLevel, setMinLevel] = useState("");
  const [maxLevel, setMaxLevel] = useState("");

  useEffect(() => {
    if (!isOpen) return;
    setType("Private");
    setMode("player");
    setPlayerId(null);
    setName("");
    setGender(null);
    setCategory("Any");
    setWantedSide("");
    setMinLevel("");
    setMaxLevel("");
  }, [isOpen]);

  const mutation = useMutation({
    mutationFn: (input: Parameters<typeof createBooking>[0]) => createBooking(input),
    onSuccess: (id) => {
      toast.success(t("bookings.toastCreated"));
      void queryClient.invalidateQueries({ queryKey: ["bookings"] });
      onCreated(id);
    },
    onError: (err) => toast.error(t("common.createFailed"), { description: describe(err) }),
  });

  const levelsSet = minLevel !== "" || maxLevel !== "";
  const levelsValid = !levelsSet || (minLevel !== "" && maxLevel !== "" && Number(minLevel) <= Number(maxLevel));
  // A guest organizer of a men's, women's or mixed match needs their sex.
  const guestGenderMissing = mode === "anonymous" && category !== "Any" && gender === null;
  const valid = (mode === "anonymous" || playerId !== null) && (type === "Private" || levelsValid) && !guestGenderMissing;

  const onSubmit = (e: FormEvent<HTMLFormElement>) => {
    e.preventDefault();
    if (!target || !valid || mutation.isPending) return;
    const seat = toSeatInput(mode, playerId, name, gender);
    mutation.mutate({
      courtId: target.courtId,
      date: target.date,
      start: target.slot.start.slice(0, 5),
      type,
      organizerPlayerId: seat.playerId,
      organizerName: seat.anonymousName,
      minLevel: type === "OpenMatch" && levelsSet ? Number(minLevel) : null,
      maxLevel: type === "OpenMatch" && levelsSet ? Number(maxLevel) : null,
      category,
      organizerGender: seat.anonymousGender,
      wantedSide: type === "OpenMatch" && wantedSide !== "" ? wantedSide : null,
    });
  };

  return (
    <Dialog open={isOpen} onOpenChange={(o) => (!o ? onClose() : undefined)}>
      <DialogContent className="!max-w-md">
        {target && (
          <form onSubmit={onSubmit}>
            <DialogHeader>
              <DialogTitle>{t("bookings.newBooking")}</DialogTitle>
              <DialogDescription className="capitalize">
                {target.courtName} · {formatLongDate(target.date)} · {formatRange(target.slot.start, target.slot.end)}
              </DialogDescription>
            </DialogHeader>
            <DialogBody className="space-y-4">
              <Field id="booking-type" label={t("bookings.type")}>
                <select
                  id="booking-type"
                  value={type}
                  onChange={(e) => setType(e.target.value as BookingType)}
                  className={selectClass}
                >
                  <option value="Private">{t("bookings.types.Private")}</option>
                  <option value="OpenMatch">{t("bookings.types.OpenMatch")}</option>
                </select>
              </Field>
              <Field id="booking-category" label={t("bookings.category")} hint={t("bookings.categoryHint")}>
                <select
                  id="booking-category"
                  value={category}
                  onChange={(e) => setCategory(e.target.value as MatchCategory)}
                  className={selectClass}
                >
                  {MATCH_CATEGORIES.map((c) => (
                    <option key={c} value={c}>{t(`bookings.categories.${c}`)}</option>
                  ))}
                </select>
              </Field>
              <Field id="booking-organizer" label={t("bookings.organizer")} hint={t("bookings.organizerHint")}>
                <PersonPicker
                  idPrefix="booking-organizer"
                  mode={mode}
                  onModeChange={setMode}
                  playerId={playerId}
                  onPlayerChange={setPlayerId}
                  name={name}
                  onNameChange={setName}
                  gender={gender}
                  onGenderChange={setGender}
                  options={options}
                />
                {guestGenderMissing && (
                  <p className="mt-1 text-[12px] text-[var(--color-destructive)]">{t("bookings.person.genderNeeded")}</p>
                )}
              </Field>
              {type === "OpenMatch" && (
                <Field id="booking-min-level" label={t("bookings.levelRangeLabel")} hint={t("bookings.levelRangeHint")}>
                  <div className="grid grid-cols-2 gap-2">
                    <select
                      id="booking-min-level"
                      aria-label={t("bookings.minLevel")}
                      value={minLevel}
                      onChange={(e) => setMinLevel(e.target.value)}
                      className={selectClass}
                    >
                      <option value="">{t("bookings.anyLevel")}</option>
                      {LEVELS.map((l) => (
                        <option key={l} value={String(l)}>{l.toFixed(1)}</option>
                      ))}
                    </select>
                    <select
                      aria-label={t("bookings.maxLevel")}
                      value={maxLevel}
                      onChange={(e) => setMaxLevel(e.target.value)}
                      className={selectClass}
                    >
                      <option value="">{t("bookings.anyLevel")}</option>
                      {LEVELS.map((l) => (
                        <option key={l} value={String(l)}>{l.toFixed(1)}</option>
                      ))}
                    </select>
                  </div>
                  {!levelsValid && (
                    <p className="mt-1 text-[12px] text-[var(--color-destructive)]">{t("bookings.levelRangeInvalid")}</p>
                  )}
                </Field>
              )}
              {type === "OpenMatch" && (
                <Field id="booking-wanted-side" label={t("bookings.wantedSide")} hint={t("bookings.wantedSideHint")}>
                  <select
                    id="booking-wanted-side"
                    value={wantedSide}
                    onChange={(e) => setWantedSide(e.target.value as WantedSide | "")}
                    className={selectClass}
                  >
                    <option value="">{t("bookings.anySide")}</option>
                    <option value="Right">{t("members.sides.Right")}</option>
                    <option value="Left">{t("members.sides.Left")}</option>
                  </select>
                </Field>
              )}
            </DialogBody>
            <DialogFooter>
              <DialogClose asChild>
                <Button type="button" variant="outline" disabled={mutation.isPending}>
                  {t("common.cancel")}
                </Button>
              </DialogClose>
              <Button type="submit" disabled={!valid || mutation.isPending}>
                {mutation.isPending ? t("common.saving") : t("bookings.book")}
              </Button>
            </DialogFooter>
          </form>
        )}
      </DialogContent>
    </Dialog>
  );
}

// ───────────────────────────────────────────────────────────────────────
//  Detail: seats, prices, payments, cancel
// ───────────────────────────────────────────────────────────────────────

export function BookingDetailDialog({
  bookingId,
  canManage,
  canCollect,
  onClose,
}: {
  bookingId: string | null;
  /** Bookings.Manage: seats, prices, cancel. */
  canManage: boolean;
  /** Bookings.Payments.Manage: collect, settle, void. */
  canCollect: boolean;
  onClose: () => void;
}) {
  const { t } = useTranslation();
  const queryClient = useQueryClient();
  const isOpen = bookingId !== null;
  const [cancelling, setCancelling] = useState(false);
  const [reason, setReason] = useState("");

  useEffect(() => {
    setCancelling(false);
    setReason("");
  }, [bookingId]);

  const query = useQuery({
    queryKey: ["bookings", "detail", bookingId],
    queryFn: () => getBooking(bookingId!),
    enabled: isOpen,
  });
  const booking = query.data;

  const refresh = () => queryClient.invalidateQueries({ queryKey: ["bookings"] });

  const cancelMutation = useMutation({
    mutationFn: (input: { id: string; reason: string | null }) => cancelBooking(input.id, input.reason),
    onSuccess: () => {
      toast.success(t("bookings.toastCancelled"));
      void refresh();
      onClose();
    },
    onError: (err) => toast.error(t("bookings.actionFailed"), { description: describe(err) }),
  });

  const active = booking?.status === "Confirmed";
  const due = booking?.due ?? 0;
  const hasActivePayments = booking?.payments.some((p) => !p.isVoided) ?? false;

  return (
    <Dialog open={isOpen} onOpenChange={(o) => (!o ? onClose() : undefined)}>
      <DialogContent className="!max-w-xl">
        <DialogHeader>
          <DialogTitle>
            {booking ? `${booking.courtName} · ${formatRange(booking.start, booking.end)}` : t("bookings.booking")}
          </DialogTitle>
          <DialogDescription className="capitalize">
            {booking ? formatLongDate(booking.date) : t("club.loading")}
          </DialogDescription>
        </DialogHeader>
        <DialogBody className="space-y-4">
          {query.isError && (
            <p role="alert" className="text-[13px] text-[var(--color-destructive)]">{describe(query.error)}</p>
          )}
          {booking && (
            <>
              <div className="flex flex-wrap items-center gap-2">
                <EntityStatusBadge tone={booking.type === "OpenMatch" ? "info" : "default"}>
                  {t(`bookings.types.${booking.type}`)}
                </EntityStatusBadge>
                {booking.minLevel != null && booking.maxLevel != null && (
                  <EntityStatusBadge tone="default">
                    {t("bookings.levelRange", { min: booking.minLevel.toFixed(1), max: booking.maxLevel.toFixed(1) })}
                  </EntityStatusBadge>
                )}
                {booking.type === "OpenMatch" &&
                  (canManage && active ? (
                    <WantedSideSelect booking={booking} onChanged={refresh} />
                  ) : (
                    booking.wantedSide && (
                      <EntityStatusBadge tone="info">{t("bookings.lookingFor", { side: t(`members.sides.${booking.wantedSide}`) })}</EntityStatusBadge>
                    )
                  ))}
                {canManage && active ? (
                  <CategorySelect booking={booking} onChanged={refresh} />
                ) : (
                  (booking.category ?? "Any") !== "Any" && (
                    <EntityStatusBadge tone="default">{t(`bookings.categories.${booking.category}`)}</EntityStatusBadge>
                  )
                )}
                {!active && (
                  <EntityStatusBadge tone="danger">
                    {t("bookings.cancelledBy", { by: t(`bookings.cancelledByWho.${booking.cancelledBy ?? "Staff"}`) })}
                  </EntityStatusBadge>
                )}
              </div>
              {!active && booking.cancelReason && (
                <p className="text-[12.5px] text-[var(--color-muted-foreground)]">{booking.cancelReason}</p>
              )}

              <ul className="divide-y divide-[var(--color-border)] rounded-lg border border-[var(--color-border)]">
                {booking.seats.map((seat) => (
                  <SeatRow
                    key={seat.position}
                    booking={booking}
                    seat={seat}
                    editable={canManage && active}
                    collectable={canCollect && active}
                    onChanged={refresh}
                  />
                ))}
              </ul>

              <dl className="grid grid-cols-3 gap-2 text-[12.5px]">
                <div>
                  <dt className="text-[var(--color-muted-foreground)]">{t("bookings.total")}</dt>
                  <dd className="font-semibold tabular-nums">{formatMoney(booking.total, booking.currency)}</dd>
                </div>
                <div>
                  <dt className="text-[var(--color-muted-foreground)]">{t("bookings.paid")}</dt>
                  <dd className="font-semibold tabular-nums">{formatMoney(booking.paid, booking.currency)}</dd>
                </div>
                <div>
                  <dt className="text-[var(--color-muted-foreground)]">{t("bookings.due")}</dt>
                  <dd className={cn("font-semibold tabular-nums", due > 0 && "text-[var(--color-destructive)]")}>
                    {formatMoney(due, booking.currency)}
                  </dd>
                </div>
              </dl>
              {canCollect && active && due > 0 && <SettlePanel booking={booking} onChanged={refresh} />}
              {booking.payments.length > 0 && (
                <PaymentsList booking={booking} canVoid={canCollect} onChanged={refresh} />
              )}

              {active && <MatchResultPanel booking={booking} canManage={canManage} onChanged={refresh} />}

              <p className="text-[11.5px] text-[var(--color-muted-foreground)]">
                {t("bookings.seatPrices", {
                  member: formatMoney(booking.memberSeatPrice, booking.currency),
                  nonMember: formatMoney(booking.nonMemberSeatPrice, booking.currency),
                })}
              </p>

              {canManage && active && cancelling && (
                <div className="space-y-2 rounded-lg border border-[oklch(from_var(--color-destructive)_l_c_h_/_0.3)] p-3">
                  <Field id="cancel-reason" label={t("bookings.cancelReason")}>
                    <Input
                      id="cancel-reason"
                      value={reason}
                      onChange={(e) => setReason(e.target.value)}
                      maxLength={256}
                      placeholder={t("bookings.cancelReasonPlaceholder")}
                    />
                  </Field>
                  <div className="flex gap-2">
                    <Button
                      variant="destructive"
                      size="sm"
                      disabled={cancelMutation.isPending}
                      onClick={() => cancelMutation.mutate({ id: booking.id, reason: reason.trim() || null })}
                    >
                      {cancelMutation.isPending ? t("common.saving") : t("bookings.confirmCancel")}
                    </Button>
                    <Button variant="ghost" size="sm" onClick={() => setCancelling(false)}>
                      {t("bookings.keepBooking")}
                    </Button>
                  </div>
                </div>
              )}
            </>
          )}
        </DialogBody>
        <DialogFooter>
          {canManage && active && !cancelling && (
            <Button
              variant="outline"
              className="mr-auto text-[var(--color-destructive)]"
              disabled={hasActivePayments}
              title={hasActivePayments ? t("bookings.cash.cancelBlocked") : undefined}
              onClick={() => setCancelling(true)}
            >
              {t("bookings.cancelBooking")}
            </Button>
          )}
          <DialogClose asChild>
            <Button type="button" variant="outline">
              {t("common.close")}
            </Button>
          </DialogClose>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}

function SeatRow({
  booking,
  seat,
  editable,
  collectable,
  onChanged,
}: {
  booking: BookingDto;
  seat: BookingSeatDto;
  editable: boolean;
  collectable: boolean;
  onChanged: () => void;
}) {
  const { t } = useTranslation();
  // A match with a result keeps its players: the API refuses seat changes until the result is deleted.
  const locked = !!booking.result;
  const [adding, setAdding] = useState(false);
  const [editingPrice, setEditingPrice] = useState(false);
  const [price, setPrice] = useState("");
  const [mode, setMode] = useState<PersonMode>("player");
  const [playerId, setPlayerId] = useState<string | null>(null);
  const [name, setName] = useState("");
  const [gender, setGender] = useState<Gender | null>(null);
  const [collecting, setCollecting] = useState(false);
  const options = usePlayerOptions(adding);

  const onError = (err: unknown) => toast.error(t("bookings.actionFailed"), { description: describe(err) });

  const seatMutation = useMutation({
    mutationFn: (input: { id: string; position: number; seat: SeatInput }) =>
      setBookingSeat(input.id, input.position, input.seat),
    onSuccess: () => {
      setAdding(false);
      onChanged();
    },
    onError,
  });
  const removeMutation = useMutation({
    mutationFn: (input: { id: string; position: number }) => removeBookingSeat(input.id, input.position),
    onSuccess: onChanged,
    onError,
  });
  const priceMutation = useMutation({
    mutationFn: (input: { id: string; position: number; amount: number | null }) =>
      setSeatPrice(input.id, input.position, input.amount),
    onSuccess: () => {
      setEditingPrice(false);
      onChanged();
    },
    onError,
  });
  const collectMutation = useMutation({
    mutationFn: (input: { id: string; position: number; method: PaymentMethod }) =>
      createBookingPayment(input.id, { positions: [input.position], method: input.method, payerName: null }),
    onSuccess: () => {
      setCollecting(false);
      toast.success(t("bookings.cash.toastCollected"));
      onChanged();
    },
    onError,
  });

  const busy = seatMutation.isPending || removeMutation.isPending || priceMutation.isPending || collectMutation.isPending;
  const isOrganizerSeat = seat.position === 0;
  const empty = seat.kind === "Empty";
  const paid = seat.payment === "Paid";
  const paidWith = booking.payments.find((p) => p.id === seat.paymentId)?.method;
  // An empty seat of an open match is not owed by anyone yet.
  const payable = !(empty && booking.type === "OpenMatch");
  const parsedPrice = Number.parseFloat(price.replace(",", "."));
  const guestNeedsGender = mode === "anonymous" && (booking.category ?? "Any") !== "Any" && gender === null;

  const label = empty
    ? t("bookings.emptySeat")
    : seat.name ?? t("bookings.anonymous");

  return (
    <li className="space-y-2 px-3 py-2.5">
      <div className="flex flex-wrap items-center gap-x-3 gap-y-1.5">
        <span className="w-5 text-[12px] font-semibold tabular-nums text-[var(--color-muted-foreground)]">{seat.position + 1}</span>
        <div className="min-w-0 flex-1">
          <div className={cn("truncate text-[13.5px] font-medium", empty && "text-[var(--color-muted-foreground)]")}>{label}</div>
          <div className="flex flex-wrap gap-x-2 text-[11px] text-[var(--color-muted-foreground)]">
            {isOrganizerSeat && <span>{t("bookings.organizer")}</span>}
            {seat.kind === "Anonymous" && <span>{t("bookings.person.anonymous")}</span>}
            {seat.gender && <span>{t(`members.genders.${seat.gender}`)}</span>}
            {seat.side && seat.side !== "Unspecified" && <span>{t(`members.sides.${seat.side}`)}</span>}
            {seat.isMember && (
              <span className="inline-flex items-center gap-0.5">
                <BadgeCheck className="size-3" /> {t("members.member")}
              </span>
            )}
            {empty && booking.type === "Private" && <span>{t("bookings.emptyChargedToOrganizer")}</span>}
          </div>
        </div>

        {editingPrice ? (
          <span className="flex items-center gap-1">
            <Input
              aria-label={t("bookings.seatPrice")}
              inputMode="decimal"
              value={price}
              onChange={(e) => setPrice(e.target.value)}
              className="h-8 w-20"
              autoFocus
            />
            <Button
              size="xs"
              disabled={busy || !(parsedPrice >= 0)}
              onClick={() => priceMutation.mutate({ id: booking.id, position: seat.position, amount: parsedPrice })}
            >
              {t("common.save")}
            </Button>
            <Button size="xs" variant="ghost" aria-label={t("common.cancel")} onClick={() => setEditingPrice(false)}>
              <X />
            </Button>
          </span>
        ) : (
          <span className="text-right text-[13px] tabular-nums">
            {formatMoney(seat.amount, booking.currency)}
            {seat.isPriceOverridden && (
              <span className="block text-[10.5px] text-[var(--color-muted-foreground)]">{t("bookings.priceOverridden")}</span>
            )}
          </span>
        )}

        {payable ? (
          <EntityStatusBadge tone={paid ? "success" : "warning"}>
            {paid ? t("bookings.payment.Paid") : t("bookings.payment.Due")}
            {paid && paidWith ? ` · ${t(`bookings.cash.methods.${paidWith}`)}` : ""}
          </EntityStatusBadge>
        ) : (
          <span className="w-12" />
        )}
      </div>

      {(editable || collectable) && (
        <div className="flex flex-wrap gap-1.5 pl-8">
          {editable && !locked && empty && !isOrganizerSeat && !adding && (
            <Button size="xs" variant="outline" disabled={busy} onClick={() => setAdding(true)}>
              <UserPlus /> {t("bookings.fillSeat")}
            </Button>
          )}
          {editable && !locked && !empty && !isOrganizerSeat && !paid && (
            <Button size="xs" variant="ghost" disabled={busy} onClick={() => removeMutation.mutate({ id: booking.id, position: seat.position })}>
              <Trash2 /> {t("bookings.freeSeat")}
            </Button>
          )}
          {collectable && payable && !paid && !collecting && (
            <Button size="xs" variant="ghost" disabled={busy} onClick={() => setCollecting(true)}>
              <CircleDollarSign /> {t("bookings.cash.collect")}
            </Button>
          )}
          {collecting && (
            <span className="inline-flex items-center gap-1">
              <MethodButtons
                disabled={busy}
                onPick={(method) => collectMutation.mutate({ id: booking.id, position: seat.position, method })}
              />
              <Button size="xs" variant="ghost" aria-label={t("common.cancel")} onClick={() => setCollecting(false)}>
                <X />
              </Button>
            </span>
          )}
          {editable && !editingPrice && !paid && (
            <Button
              size="xs"
              variant="ghost"
              disabled={busy}
              onClick={() => {
                setPrice(String(seat.amount));
                setEditingPrice(true);
              }}
            >
              <Pencil /> {t("bookings.changePrice")}
            </Button>
          )}
          {editable && seat.isPriceOverridden && !paid && (
            <Button
              size="xs"
              variant="ghost"
              disabled={busy}
              onClick={() => priceMutation.mutate({ id: booking.id, position: seat.position, amount: null })}
            >
              {t("bookings.ratePrice")}
            </Button>
          )}
        </div>
      )}

      {adding && (
        <div className="space-y-2 pl-8">
          <PersonPicker
            idPrefix={`seat-${seat.position}`}
            mode={mode}
            onModeChange={setMode}
            playerId={playerId}
            onPlayerChange={setPlayerId}
            name={name}
            onNameChange={setName}
            gender={gender}
            onGenderChange={setGender}
            options={options}
          />
          {guestNeedsGender && (
            <p className="text-[12px] text-[var(--color-destructive)]">{t("bookings.person.genderNeeded")}</p>
          )}
          <div className="flex gap-1.5">
            <Button
              size="sm"
              disabled={busy || (mode === "player" && playerId === null) || guestNeedsGender}
              onClick={() =>
                seatMutation.mutate({ id: booking.id, position: seat.position, seat: toSeatInput(mode, playerId, name, gender) })
              }
            >
              {t("common.save")}
            </Button>
            <Button size="sm" variant="ghost" onClick={() => setAdding(false)}>
              {t("common.cancel")}
            </Button>
          </div>
        </div>
      )}
    </li>
  );
}

/** Who may play, changeable while the players already in fit (the API checks it). */
function CategorySelect({ booking, onChanged }: { booking: BookingDto; onChanged: () => void }) {
  const { t } = useTranslation();
  const mutation = useMutation({
    mutationFn: (input: { id: string; category: MatchCategory }) => setBookingCategory(input.id, input.category),
    onSuccess: () => {
      toast.success(t("bookings.toastCategory"));
      onChanged();
    },
    onError: (err) => toast.error(t("bookings.categoryFailed"), { description: describe(err) }),
  });
  return (
    <select
      aria-label={t("bookings.category")}
      value={booking.category ?? "Any"}
      disabled={mutation.isPending}
      onChange={(e) => mutation.mutate({ id: booking.id, category: e.target.value as MatchCategory })}
      className={cn(selectClass, "h-7 w-auto py-0 text-[12px]")}
    >
      {MATCH_CATEGORIES.map((c) => (
        <option key={c} value={c}>{t(`bookings.categories.${c}`)}</option>
      ))}
    </select>
  );
}

/** Open matches: the side looked for (a hint for who joins). */
function WantedSideSelect({ booking, onChanged }: { booking: BookingDto; onChanged: () => void }) {
  const { t } = useTranslation();
  const mutation = useMutation({
    mutationFn: (input: { id: string; side: WantedSide | null }) => setBookingWantedSide(input.id, input.side),
    onSuccess: () => {
      toast.success(t("bookings.toastWantedSide"));
      onChanged();
    },
    onError: (err) => toast.error(t("bookings.actionFailed"), { description: describe(err) }),
  });
  return (
    <select
      aria-label={t("bookings.wantedSide")}
      value={booking.wantedSide ?? ""}
      disabled={mutation.isPending}
      onChange={(e) => mutation.mutate({ id: booking.id, side: (e.target.value || null) as WantedSide | null })}
      className={cn(selectClass, "h-7 w-auto py-0 text-[12px]")}
    >
      <option value="">{t("bookings.anySide")}</option>
      <option value="Right">{t("bookings.lookingFor", { side: t("members.sides.Right") })}</option>
      <option value="Left">{t("bookings.lookingFor", { side: t("members.sides.Left") })}</option>
    </select>
  );
}

/** Cash and POS buttons: collecting always asks how the money came in. */
function MethodButtons({ disabled, onPick }: { disabled: boolean; onPick: (method: PaymentMethod) => void }) {
  const { t } = useTranslation();
  return (
    <>
      <Button size="xs" variant="outline" disabled={disabled} onClick={() => onPick("Cash")}>
        <Banknote /> {t("bookings.cash.methods.Cash")}
      </Button>
      <Button size="xs" variant="outline" disabled={disabled} onClick={() => onPick("Card")}>
        <CreditCard /> {t("bookings.cash.methods.Card")}
      </Button>
    </>
  );
}

/** "Settle the court": every seat still due in one payment, optionally naming who paid. */
function SettlePanel({ booking, onChanged }: { booking: BookingDto; onChanged: () => void }) {
  const { t } = useTranslation();
  const [open, setOpen] = useState(false);
  const [payer, setPayer] = useState("");
  const people = booking.seats.filter((s) => s.kind !== "Empty" && s.name).map((s) => s.name!);

  const mutation = useMutation({
    mutationFn: (method: PaymentMethod) =>
      createBookingPayment(booking.id, { positions: null, method, payerName: payer || null }),
    onSuccess: () => {
      setOpen(false);
      setPayer("");
      toast.success(t("bookings.cash.toastSettled"));
      onChanged();
    },
    onError: (err) => toast.error(t("bookings.actionFailed"), { description: describe(err) }),
  });

  if (!open) {
    return (
      <Button size="sm" onClick={() => setOpen(true)}>
        <CircleDollarSign /> {t("bookings.cash.settleAll", { amount: formatMoney(booking.due, booking.currency) })}
      </Button>
    );
  }

  return (
    <div className="space-y-2 rounded-lg border border-[var(--color-border)] p-3">
      <p className="text-[13px] font-medium">
        {t("bookings.cash.settleAll", { amount: formatMoney(booking.due, booking.currency) })}
      </p>
      <Field id="settle-payer" label={t("bookings.cash.payer")} hint={t("bookings.cash.payerHint")}>
        <select id="settle-payer" value={payer} onChange={(e) => setPayer(e.target.value)} className={selectClass}>
          <option value="">—</option>
          {people.map((name) => (
            <option key={name} value={name}>{name}</option>
          ))}
        </select>
      </Field>
      <div className="flex flex-wrap items-center gap-1.5">
        <MethodButtons disabled={mutation.isPending} onPick={(method) => mutation.mutate(method)} />
        <Button size="xs" variant="ghost" onClick={() => setOpen(false)}>
          {t("common.cancel")}
        </Button>
      </div>
    </div>
  );
}

/** The booking's payments; a payment can be voided (it stays listed, struck through). */
function PaymentsList({ booking, canVoid, onChanged }: { booking: BookingDto; canVoid: boolean; onChanged: () => void }) {
  const { t } = useTranslation();
  const [confirming, setConfirming] = useState<string | null>(null);

  const mutation = useMutation({
    mutationFn: (paymentId: string) => voidBookingPayment(booking.id, paymentId),
    onSuccess: () => {
      setConfirming(null);
      toast.success(t("bookings.cash.toastVoided"));
      onChanged();
    },
    onError: (err) => toast.error(t("bookings.actionFailed"), { description: describe(err) }),
  });

  const time = (iso: string) => new Date(iso).toLocaleTimeString(dateLocale(), { hour: "2-digit", minute: "2-digit" });
  const seats = (p: BookingPaymentDto) => p.positions.map((n) => n + 1).join(", ");

  return (
    <div className="space-y-1.5">
      <h3 className="text-[12px] font-semibold uppercase tracking-wider text-[var(--color-muted-foreground)]">
        {t("bookings.cash.payments")}
      </h3>
      <ul className="divide-y divide-[var(--color-border)] rounded-lg border border-[var(--color-border)]">
        {booking.payments.map((p) => (
          <li key={p.id} className="flex flex-wrap items-center gap-x-3 gap-y-1 px-3 py-2 text-[12.5px]">
            <span className={cn("min-w-0 flex-1", p.isVoided && "text-[var(--color-muted-foreground)] line-through")}>
              <span className="font-medium tabular-nums">{time(p.paidAtUtc)}</span>
              {" · "}
              {t(`bookings.cash.methods.${p.method}`)}
              {" · "}
              {t("bookings.cash.seats", { seats: seats(p) })}
              {p.payerName ? ` · ${t("bookings.cash.paidBy", { name: p.payerName })}` : ""}
              <span className="block text-[11px] text-[var(--color-muted-foreground)] no-underline">
                {t("bookings.cash.operator", { name: p.operatorName })}
                {p.isVoided && p.voidedByName ? ` · ${t("bookings.cash.voidedBy", { name: p.voidedByName })}` : ""}
              </span>
            </span>
            <span className={cn("font-semibold tabular-nums", p.isVoided && "text-[var(--color-muted-foreground)] line-through")}>
              {formatMoney(p.amount, booking.currency)}
            </span>
            {canVoid && !p.isVoided && (
              confirming === p.id ? (
                <span className="inline-flex gap-1">
                  <Button size="xs" variant="destructive" disabled={mutation.isPending} onClick={() => mutation.mutate(p.id)}>
                    {t("bookings.cash.confirmVoid")}
                  </Button>
                  <Button size="xs" variant="ghost" onClick={() => setConfirming(null)}>
                    {t("bookings.cash.keep")}
                  </Button>
                </span>
              ) : (
                <Button size="xs" variant="ghost" onClick={() => setConfirming(p.id)}>
                  <Undo2 /> {t("bookings.cash.void")}
                </Button>
              )
            )}
          </li>
        ))}
      </ul>
    </div>
  );
}
