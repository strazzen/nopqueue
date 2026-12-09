import { useState } from "react";
import { useMutation } from "@tanstack/react-query";
import { BadgeCheck, Pencil, Trash2, Trophy } from "lucide-react";
import { useTranslation } from "react-i18next";
import { toast } from "sonner";
import {
  confirmMatchResult,
  removeMatchResult,
  setMatchResult,
  type BookingDto,
  type MatchResultDto,
  type SetScore,
} from "@/api/bookings";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { EntityStatusBadge, Field } from "@/components/list";
import { cn } from "@/lib/cn";
import { dateLocale, describe } from "@/lib/list-helpers";
import { selectClass } from "@/pages/courts/court-utils";

const MAX_SETS = 3;

/** "Mario Rossi / Ospite" for the seats of a pair. */
function pairName(booking: BookingDto, positions: number[], anonymous: string): string {
  return positions.map((p) => booking.seats.find((s) => s.position === p)?.name || anonymous).join(" / ");
}

const dateTime = (iso: string) =>
  new Date(iso).toLocaleString(dateLocale(), { day: "numeric", month: "short", hour: "2-digit", minute: "2-digit" });

/**
 * The score of a played match in the booking detail. Players enter it from the app and confirm or contest
 * it; the staff can enter or correct it (players can still contest), confirm it as it is (final) or delete it.
 */
export function MatchResultPanel({
  booking,
  canManage,
  onChanged,
}: {
  booking: BookingDto;
  /** Bookings.Manage. */
  canManage: boolean;
  onChanged: () => void;
}) {
  const { t } = useTranslation();
  const [editing, setEditing] = useState(false);
  const [deleting, setDeleting] = useState(false);
  const result = booking.result ?? null;

  const confirmMutation = useMutation({
    mutationFn: (id: string) => confirmMatchResult(id),
    onSuccess: () => {
      toast.success(t("bookings.result.toastConfirmed"));
      onChanged();
    },
    onError: (err) => toast.error(t("bookings.actionFailed"), { description: describe(err) }),
  });
  const removeMutation = useMutation({
    mutationFn: (id: string) => removeMatchResult(id),
    onSuccess: () => {
      setDeleting(false);
      toast.success(t("bookings.result.toastRemoved"));
      onChanged();
    },
    onError: (err) => toast.error(t("bookings.actionFailed"), { description: describe(err) }),
  });

  if (!result && !booking.canEnterResult) return null;

  return (
    <section aria-label={t("bookings.result.title")} className="space-y-2 rounded-lg border border-[var(--color-border)] p-3">
      <div className="flex flex-wrap items-center gap-2">
        <h3 className="flex items-center gap-1.5 text-[12px] font-semibold uppercase tracking-wider text-[var(--color-muted-foreground)]">
          <Trophy className="size-3.5" /> {t("bookings.result.title")}
        </h3>
        {result && <StatusBadge result={result} />}
      </div>

      {editing ? (
        <ResultEditor
          booking={booking}
          onDone={() => {
            setEditing(false);
            onChanged();
          }}
          onCancel={() => setEditing(false)}
        />
      ) : result ? (
        <ResultView booking={booking} result={result} />
      ) : (
        <p className="text-[12.5px] text-[var(--color-muted-foreground)]">{t("bookings.result.none")}</p>
      )}

      {canManage && !editing && (
        <div className="flex flex-wrap gap-1.5">
          {booking.canEnterResult && (
            <Button size="xs" variant={result ? "outline" : "default"} onClick={() => setEditing(true)}>
              <Pencil /> {result ? t("bookings.result.correct") : t("bookings.result.enter")}
            </Button>
          )}
          {result && result.status !== "Confirmed" && (
            <Button size="xs" variant="outline" disabled={confirmMutation.isPending} onClick={() => confirmMutation.mutate(booking.id)}>
              <BadgeCheck /> {t("bookings.result.confirm")}
            </Button>
          )}
          {result &&
            (deleting ? (
              <span className="inline-flex gap-1">
                <Button size="xs" variant="destructive" disabled={removeMutation.isPending} onClick={() => removeMutation.mutate(booking.id)}>
                  {t("bookings.result.confirmRemove")}
                </Button>
                <Button size="xs" variant="ghost" onClick={() => setDeleting(false)}>
                  {t("common.cancel")}
                </Button>
              </span>
            ) : (
              <Button size="xs" variant="ghost" onClick={() => setDeleting(true)}>
                <Trash2 /> {t("bookings.result.remove")}
              </Button>
            ))}
        </div>
      )}
      {canManage && result && result.status !== "Confirmed" && !editing && (
        <p className="text-[11.5px] text-[var(--color-muted-foreground)]">{t("bookings.result.confirmHint")}</p>
      )}
    </section>
  );
}

function StatusBadge({ result }: { result: MatchResultDto }) {
  const { t } = useTranslation();
  switch (result.status) {
    case "Pending":
      return (
        <EntityStatusBadge tone="info">
          {t("bookings.result.pendingUntil", { when: dateTime(result.confirmDeadlineUtc) })}
        </EntityStatusBadge>
      );
    case "Disputed":
      return <EntityStatusBadge tone="danger">{t("bookings.result.disputed")}</EntityStatusBadge>;
    default:
      return (
        <EntityStatusBadge tone="success">
          {t(`bookings.result.confirmedBy.${result.resolvedBy ?? "Deadline"}`)}
        </EntityStatusBadge>
      );
  }
}

function ResultView({ booking, result }: { booking: BookingDto; result: MatchResultDto }) {
  const { t } = useTranslation();
  const anonymous = t("bookings.anonymous");
  const rows = [
    { team: "A" as const, name: pairName(booking, result.teamA, anonymous), games: result.sets.map((s) => s.a) },
    { team: "B" as const, name: pairName(booking, result.teamB, anonymous), games: result.sets.map((s) => s.b) },
  ];

  return (
    <div className="space-y-1.5">
      <table className="w-full text-[13px]">
        <tbody>
          {rows.map((row) => (
            <tr key={row.team} className={cn(result.winner === row.team && "font-semibold")}>
              <td className="py-0.5 pr-2">
                {row.name}
                {result.winner === row.team && <Trophy className="ml-1.5 inline size-3.5 text-[var(--color-primary)]" />}
              </td>
              {row.games.map((g, i) => (
                <td key={i} className="w-8 text-center tabular-nums">{g}</td>
              ))}
            </tr>
          ))}
        </tbody>
      </table>
      <p className="text-[11.5px] text-[var(--color-muted-foreground)]">
        {t(result.submittedByStaff ? "bookings.result.enteredByStaff" : "bookings.result.enteredBy", {
          name: result.submittedByName,
          when: dateTime(result.submittedAtUtc),
        })}
        {result.status === "Confirmed" && result.resolvedByName && result.resolvedBy !== "Deadline"
          ? ` · ${t("bookings.result.confirmedByName", { name: result.resolvedByName })}`
          : ""}
      </p>
      {result.status === "Disputed" && (
        <p className="text-[12.5px] text-[var(--color-destructive)]">
          {t("bookings.result.disputedBy", { name: result.disputedByName ?? "—" })}
          {result.disputeNote ? `: “${result.disputeNote}”` : ""}
        </p>
      )}
    </div>
  );
}

/** Pairs (the partner of seat 1) and up to three sets; the third set is optional. */
function ResultEditor({ booking, onDone, onCancel }: { booking: BookingDto; onDone: () => void; onCancel: () => void }) {
  const { t } = useTranslation();
  const anonymous = t("bookings.anonymous");
  const existing = booking.result;
  const [partner, setPartner] = useState<number>(existing ? existing.teamA.find((p) => p !== 0) ?? existing.teamB.find((p) => p !== 0)! : 1);
  // Team A always holds seat 1 in the editor; an existing result with seat 1 in team B is flipped.
  const flipped = !!existing && !existing.teamA.includes(0);
  const [sets, setSets] = useState<{ a: string; b: string }[]>(
    existing
      ? existing.sets.map((s) => (flipped ? { a: String(s.b), b: String(s.a) } : { a: String(s.a), b: String(s.b) }))
      : [{ a: "", b: "" }, { a: "", b: "" }],
  );

  const teamA = [0, partner];
  const teamB = [1, 2, 3].filter((p) => p !== partner);
  const parsed: SetScore[] = sets
    .filter((s) => s.a.trim() !== "" || s.b.trim() !== "")
    .map((s) => ({ a: Number.parseInt(s.a, 10), b: Number.parseInt(s.b, 10) }));
  const valid =
    parsed.length > 0 &&
    parsed.every((s) => Number.isInteger(s.a) && Number.isInteger(s.b) && s.a >= 0 && s.b >= 0 && s.a <= 99 && s.b <= 99 && s.a !== s.b) &&
    parsed.filter((s) => s.a > s.b).length !== parsed.filter((s) => s.b > s.a).length;

  const mutation = useMutation({
    mutationFn: (input: { id: string; teamA: number[]; teamB: number[]; sets: SetScore[] }) =>
      setMatchResult(input.id, { teamA: input.teamA, teamB: input.teamB, sets: input.sets }),
    onSuccess: () => {
      toast.success(t("bookings.result.toastSaved"));
      onDone();
    },
    onError: (err) => toast.error(t("bookings.actionFailed"), { description: describe(err) }),
  });

  const setGame = (i: number, key: "a" | "b", value: string) =>
    setSets((all) => all.map((s, j) => (j === i ? { ...s, [key]: value.replace(/\D/g, "").slice(0, 2) } : s)));

  return (
    <div className="space-y-3">
      <Field id="result-partner" label={t("bookings.result.partnerOf", { name: pairName(booking, [0], anonymous) })}>
        <select id="result-partner" value={partner} onChange={(e) => setPartner(Number(e.target.value))} className={selectClass}>
          {[1, 2, 3].map((p) => (
            <option key={p} value={p}>{pairName(booking, [p], anonymous)}</option>
          ))}
        </select>
      </Field>

      <table className="text-[13px]">
        <thead>
          <tr className="text-[11.5px] text-[var(--color-muted-foreground)]">
            <th className="pr-3 text-left font-medium">{t("bookings.result.pair")}</th>
            {sets.map((_, i) => (
              <th key={i} className="w-14 font-medium">{t("bookings.result.set", { n: i + 1 })}</th>
            ))}
          </tr>
        </thead>
        <tbody>
          {(["a", "b"] as const).map((key) => (
            <tr key={key}>
              <td className="py-1 pr-3">{pairName(booking, key === "a" ? teamA : teamB, anonymous)}</td>
              {sets.map((s, i) => (
                <td key={i} className="px-1">
                  <Input
                    aria-label={`${t("bookings.result.set", { n: i + 1 })} ${key.toUpperCase()}`}
                    inputMode="numeric"
                    value={s[key]}
                    onChange={(e) => setGame(i, key, e.target.value)}
                    className="h-8 w-12 text-center"
                  />
                </td>
              ))}
            </tr>
          ))}
        </tbody>
      </table>
      <div className="flex flex-wrap gap-1.5">
        {sets.length < MAX_SETS && (
          <Button size="xs" variant="ghost" onClick={() => setSets((all) => [...all, { a: "", b: "" }])}>
            {t("bookings.result.addSet")}
          </Button>
        )}
        {sets.length > 1 && (
          <Button size="xs" variant="ghost" onClick={() => setSets((all) => all.slice(0, -1))}>
            {t("bookings.result.removeSet")}
          </Button>
        )}
      </div>
      {!valid && parsed.length > 0 && <p className="text-[12px] text-[var(--color-destructive)]">{t("bookings.result.invalid")}</p>}
      <div className="flex gap-2">
        <Button
          size="sm"
          disabled={!valid || mutation.isPending}
          onClick={() => mutation.mutate({ id: booking.id, teamA, teamB, sets: parsed })}
        >
          {mutation.isPending ? t("common.saving") : t("bookings.result.save")}
        </Button>
        <Button size="sm" variant="ghost" onClick={onCancel}>
          {t("common.cancel")}
        </Button>
      </div>
      <p className="text-[11.5px] text-[var(--color-muted-foreground)]">{t("bookings.result.saveHint")}</p>
    </div>
  );
}
