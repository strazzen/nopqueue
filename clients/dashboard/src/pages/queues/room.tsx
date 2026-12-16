import { useCallback, useEffect, useRef, useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { BellRing, Keyboard, PhoneCall, Stethoscope } from "lucide-react";
import { useTranslation } from "react-i18next";
import { toast } from "sonner";
import {
  callNextAtCounter,
  closeCounter,
  getCounterBoard,
  listCounters,
  listSites,
  recallAtCounter,
  webErrorCode,
  type StaffTicketDto,
} from "@/api/queues";
import { useAuth } from "@/auth/use-auth";
import { EntityPageHeader } from "@/components/list";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import { Skeleton } from "@/components/ui/skeleton";
import { cn } from "@/lib/cn";
import { useRealtimeEvent } from "@/realtime/realtime-context";

const DESK_OPERATE = "Permissions.Queues.Desk.Operate";
const STORAGE_KEY = "nopqueue.room";

/** Keys of keyboards, USB presenters and Bluetooth clickers: they all send one of these. */
const NEXT_KEYS = new Set(["PageDown", "ArrowRight", "ArrowDown", " ", "Enter", "MediaTrackNext"]);
const RECALL_KEYS = new Set(["PageUp", "ArrowLeft", "ArrowUp", "MediaTrackPrevious"]);

type Choice = { siteId: string; counterId: string };

function loadChoice(): Choice {
  try {
    const parsed = JSON.parse(localStorage.getItem(STORAGE_KEY) ?? "{}") as Partial<Choice>;
    return { siteId: parsed.siteId ?? "", counterId: parsed.counterId ?? "" };
  } catch {
    return { siteId: "", counterId: "" };
  }
}

function errorText(error: unknown, t: (key: string) => string): string {
  const code = webErrorCode(error);
  if (code === "queues.counter.closed") return t("room.errors.inactive");
  if (code === "queues.counter.busy") return t("room.errors.busy");
  return error instanceof Error ? error.message : String(error);
}

function isTyping(target: EventTarget | null): boolean {
  if (!(target instanceof HTMLElement)) return false;
  return target.isContentEditable || ["INPUT", "SELECT", "TEXTAREA"].includes(target.tagName) || !!target.closest("[role=dialog]");
}

const time = (iso?: string | null) =>
  iso ? new Date(iso).toLocaleTimeString([], { hour: "2-digit", minute: "2-digit" }) : "";

export function RoomPage() {
  const { t } = useTranslation();
  const { user } = useAuth();
  const canOperate = (user?.permissions ?? []).includes(DESK_OPERATE);
  const queryClient = useQueryClient();
  const [choice, setChoice] = useState<Choice>(loadChoice);

  useEffect(() => localStorage.setItem(STORAGE_KEY, JSON.stringify(choice)), [choice]);

  const sites = useQuery({ queryKey: ["queues", "sites"], queryFn: listSites });
  const siteId = choice.siteId || (sites.data?.length === 1 ? sites.data[0].id : "");
  const counters = useQuery({
    queryKey: ["queues", "counters", siteId],
    queryFn: () => listCounters(siteId),
    enabled: !!siteId,
  });
  const activeCounters = (counters.data ?? []).filter((c) => c.isActive);
  const counterId = activeCounters.some((c) => c.id === choice.counterId)
    ? choice.counterId
    : activeCounters.length === 1
      ? activeCounters[0].id
      : "";

  const boardKey = ["queues", "room", counterId];
  const board = useQuery({
    queryKey: boardKey,
    queryFn: () => getCounterBoard(counterId),
    enabled: !!counterId,
    refetchInterval: 20_000,
  });

  useRealtimeEvent<{ siteId?: string }>("QueuesChanged", (payload) => {
    if (payload?.siteId === siteId) void queryClient.invalidateQueries({ queryKey: ["queues", "room"] });
  });

  const refresh = () => queryClient.invalidateQueries({ queryKey: ["queues", "room"] });

  const next = useMutation({
    mutationFn: (id: string) => callNextAtCounter(id),
    onSuccess: (result) => {
      if (result.called) toast.success(t("room.calledToast", { number: result.called.number }));
      else toast.info(result.completed ? t("room.closedNobody", { number: result.completed.number }) : t("room.nobody"));
    },
    onError: (error) => toast.error(errorText(error, t)),
    onSettled: refresh,
  });

  const recall = useMutation({
    mutationFn: (id: string) => recallAtCounter(id),
    onSuccess: (ticket) => {
      if (ticket) toast.success(t("room.recalledToast", { number: ticket.number }));
      else toast.info(t("room.nobodyCalled"));
    },
    onError: (error) => toast.error(errorText(error, t)),
    onSettled: refresh,
  });

  const close = useMutation({
    mutationFn: (id: string) => closeCounter(id),
    onError: (error) => toast.error(errorText(error, t)),
    onSettled: refresh,
  });

  const busy = next.isPending || recall.isPending;
  const current = board.data?.current ?? null;
  const canRecall = current?.status === "Called";

  // Latest values for the key handler, without re-binding it on every render.
  const state = useRef({ counterId, busy, canOperate, canRecall });
  state.current = { counterId, busy, canOperate, canRecall };
  const nextMutate = next.mutate;
  const recallMutate = recall.mutate;

  const onKey = useCallback(
    (event: KeyboardEvent) => {
      const s = state.current;
      if (!s.counterId || !s.canOperate || event.repeat || event.altKey || event.ctrlKey || event.metaKey) return;
      if (isTyping(event.target)) return;
      if (NEXT_KEYS.has(event.key)) {
        event.preventDefault();
        if (!s.busy) nextMutate(s.counterId);
      } else if (RECALL_KEYS.has(event.key)) {
        event.preventDefault();
        if (!s.busy && s.canRecall) recallMutate(s.counterId);
      }
    },
    [nextMutate, recallMutate],
  );

  useEffect(() => {
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, [onKey]);

  const press = (action: "next" | "recall") => {
    // A focused button would also react to Space/Enter from a clicker: drop the focus.
    (document.activeElement as HTMLElement | null)?.blur();
    if (action === "next") next.mutate(counterId);
    else recall.mutate(counterId);
  };

  const selectClass =
    "h-9 rounded-md border border-[var(--color-border)] bg-[var(--color-background)] px-2 text-sm focus:outline-none focus:ring-2 focus:ring-[var(--color-ring)]";

  return (
    <div className="space-y-4 sm:space-y-6">
      <EntityPageHeader icon={Stethoscope} title={t("room.title")} total={null} description={t("room.description")} />

      <div className="flex flex-wrap items-end gap-3">
        <label className="flex flex-col gap-1 text-xs text-[var(--color-muted-foreground)]">
          {t("room.site")}
          <select
            aria-label={t("room.site")}
            className={selectClass}
            value={siteId}
            onChange={(e) => setChoice({ siteId: e.target.value, counterId: "" })}
          >
            <option value="">{t("room.chooseSite")}</option>
            {(sites.data ?? []).map((s) => (
              <option key={s.id} value={s.id}>
                {s.name}
              </option>
            ))}
          </select>
        </label>
        <label className="flex flex-col gap-1 text-xs text-[var(--color-muted-foreground)]">
          {t("room.counter")}
          <select
            aria-label={t("room.counter")}
            className={selectClass}
            value={counterId}
            disabled={!siteId}
            onChange={(e) => setChoice({ siteId, counterId: e.target.value })}
          >
            <option value="">{t("room.chooseCounter")}</option>
            {activeCounters.map((c) => (
              <option key={c.id} value={c.id}>
                {c.name}
              </option>
            ))}
          </select>
        </label>
        {board.data && (
          <Badge variant={board.data.counter.isOpen ? "success" : "outline"} className="mb-1.5">
            {board.data.counter.isOpen ? t("room.open") : t("room.closed")}
          </Badge>
        )}
      </div>

      {!counterId ? (
        <p className="text-sm text-[var(--color-muted-foreground)]">{t("room.pick")}</p>
      ) : board.isPending ? (
        <Skeleton className="h-72 w-full rounded-xl" />
      ) : board.isError ? (
        <p className="text-sm text-[var(--color-destructive)]">{errorText(board.error, t)}</p>
      ) : (
        <div className="grid gap-4 lg:grid-cols-[minmax(0,2fr)_minmax(0,1fr)]">
          <Card className="flex flex-col gap-6 p-6">
            <CurrentTicket ticket={current} />
            <div className="grid gap-3 sm:grid-cols-[2fr_1fr]">
              <Button
                size="lg"
                className="h-20 text-lg"
                disabled={!canOperate || busy}
                onClick={() => press("next")}
              >
                <PhoneCall className="mr-2 h-6 w-6" />
                {current ? t("room.closeAndNext") : t("room.callNext")}
              </Button>
              <Button
                size="lg"
                variant="outline"
                className="h-20 text-lg"
                disabled={!canOperate || busy || !canRecall}
                onClick={() => press("recall")}
              >
                <BellRing className="mr-2 h-6 w-6" />
                {t("room.recall")}
              </Button>
            </div>
            <div className="flex flex-wrap items-center justify-between gap-3 text-xs text-[var(--color-muted-foreground)]">
              <span className="flex items-center gap-1.5">
                <Keyboard className="h-4 w-4" />
                {t("room.keys")}
              </span>
              {board.data.counter.isOpen && !current && canOperate && (
                <Button variant="ghost" size="sm" disabled={close.isPending} onClick={() => close.mutate(counterId)}>
                  {t("room.closeRoom")}
                </Button>
              )}
            </div>
            {!canOperate && <p className="text-sm text-[var(--color-muted-foreground)]">{t("room.readOnly")}</p>}
          </Card>

          <Card className="p-4">
            <h2 className="mb-3 text-sm font-medium">
              {t("room.waiting")} <span className="text-[var(--color-muted-foreground)]">({board.data.waiting.length})</span>
            </h2>
            {board.data.waiting.length === 0 ? (
              <p className="text-sm text-[var(--color-muted-foreground)]">{t("room.nobodyWaiting")}</p>
            ) : (
              <ol className="space-y-1.5" aria-label={t("room.waiting")}>
                {board.data.waiting.slice(0, 15).map((w, i) => (
                  <li
                    key={w.id}
                    className={cn(
                      "flex items-center justify-between gap-2 rounded-md px-2 py-1.5 text-sm",
                      i === 0 && "bg-[var(--color-muted)]",
                    )}
                  >
                    <span className="font-mono font-semibold">{w.number}</span>
                    <span className="min-w-0 flex-1 truncate text-[var(--color-muted-foreground)]">
                      {w.visitorName ?? ""}
                      {w.scheduledAtUtc ? ` · ${t("room.appointmentAt", { time: time(w.scheduledAtUtc) })}` : ""}
                    </span>
                    {w.priority !== "Normal" && (
                      <Badge variant={w.priority === "Urgent" ? "danger" : "warning"}>
                        {t(`room.priority.${w.priority}`)}
                      </Badge>
                    )}
                  </li>
                ))}
              </ol>
            )}
          </Card>
        </div>
      )}
    </div>
  );
}

function CurrentTicket({ ticket }: { ticket: StaffTicketDto | null }) {
  const { t } = useTranslation();
  if (!ticket) {
    return (
      <div className="py-6 text-center">
        <p className="text-sm text-[var(--color-muted-foreground)]">{t("room.nobodyInside")}</p>
      </div>
    );
  }
  return (
    <div className="text-center" data-testid="room-current">
      <p className="text-xs uppercase tracking-wide text-[var(--color-muted-foreground)]">
        {ticket.status === "Called" ? t("room.called") : t("room.serving")}
        {ticket.calledAtUtc ? ` · ${time(ticket.calledAtUtc)}` : ""}
        {ticket.recallCount > 0 ? ` · ${t("room.recalls", { count: ticket.recallCount })}` : ""}
      </p>
      <p className="mt-1 font-mono text-6xl font-bold tracking-tight sm:text-7xl">{ticket.number}</p>
      {(ticket.visitorName || ticket.scheduledAtUtc) && (
        <p className="mt-2 text-base">
          {ticket.visitorName}
          {ticket.visitorPhone ? ` · ${ticket.visitorPhone}` : ""}
          {ticket.scheduledAtUtc ? ` · ${t("room.appointmentAt", { time: time(ticket.scheduledAtUtc) })}` : ""}
        </p>
      )}
    </div>
  );
}
