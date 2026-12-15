import { useCallback, useEffect, useRef, useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { BellRing, Loader2, MapPin, Volume2, WifiOff } from "lucide-react";
import { useTranslation } from "react-i18next";
import { useParams } from "react-router-dom";
import type { HubConnection } from "@microsoft/signalr";
import {
  getWebSite,
  getWebTicket,
  isOpenStatus,
  issueWebTicket,
  webErrorCode,
  webTicketHubUrl,
  type WebSiteDto,
} from "@/api/queues";
import { ApiRequestError } from "@/lib/api-client";
import { cn } from "@/lib/cn";

// The page behind the QR code posted at a site: people without the app take a number here and
// follow it. No account: the secret key of the number stays in this browser (localStorage), so
// scanning the poster again shows the same number instead of taking another one.

const storageKey = (code: string) => `nopqueue.qr.ticket.${code.toUpperCase()}`;
const ALERTED_KEY = "nopqueue.qr.alerted";

function readKey(code: string): string | null {
  try {
    return window.localStorage.getItem(storageKey(code));
  } catch {
    return null;
  }
}

function writeKey(code: string, key: string | null) {
  try {
    if (key) window.localStorage.setItem(storageKey(code), key);
    else window.localStorage.removeItem(storageKey(code));
  } catch {
    /* private mode: the number is still shown while the page stays open */
  }
}

// ─── Sound: browsers play audio only after a tap, so the context is made in a click ───

let audio: AudioContext | null = null;

function unlockAudio(): boolean {
  try {
    audio ??= new AudioContext();
    if (audio.state === "suspended") void audio.resume();
    return true;
  } catch {
    return false;
  }
}

function playChime() {
  if (!audio || audio.state !== "running") return;
  const start = audio.currentTime + 0.05;
  [0, 1].forEach((round) =>
    [660, 880, 1100].forEach((frequency, i) => {
      const at = start + round * 1.2 + i * 0.22;
      const osc = audio!.createOscillator();
      const gain = audio!.createGain();
      osc.type = "sine";
      osc.frequency.value = frequency;
      gain.gain.setValueAtTime(0.0001, at);
      gain.gain.exponentialRampToValueAtTime(0.5, at + 0.02);
      gain.gain.exponentialRampToValueAtTime(0.0001, at + 0.5);
      osc.connect(gain).connect(audio!.destination);
      osc.start(at);
      osc.stop(at + 0.55);
    }),
  );
}

function alertCall(id: string) {
  try {
    if (window.localStorage.getItem(ALERTED_KEY) === id) return;
    window.localStorage.setItem(ALERTED_KEY, id);
  } catch {
    /* alert anyway */
  }
  playChime();
  navigator.vibrate?.([500, 200, 500, 200, 900]);
}

// ─── Position ────────────────────────────────────────────────────────────

class LocationError extends Error {
  readonly denied: boolean;

  constructor(denied: boolean) {
    super(denied ? "denied" : "unavailable");
    this.denied = denied;
  }
}

function currentPosition(): Promise<GeolocationPosition> {
  return new Promise((resolve, reject) => {
    if (!("geolocation" in navigator)) {
      reject(new LocationError(false));
      return;
    }
    navigator.geolocation.getCurrentPosition(resolve, (e) => reject(new LocationError(e.code === e.PERMISSION_DENIED)), {
      enableHighAccuracy: true,
      timeout: 20_000,
      maximumAge: 60_000,
    });
  });
}

// ─── Page ────────────────────────────────────────────────────────────────

export function WebTicketPage() {
  const { t } = useTranslation();
  const { code = "" } = useParams();
  const [key, setKey] = useState<string | null>(() => readKey(code));

  const site = useQuery({
    queryKey: ["web-site", code],
    queryFn: () => getWebSite(code),
    retry: (count, error) => !(error instanceof ApiRequestError && error.status === 404) && count < 3,
  });

  const forget = useCallback(() => {
    writeKey(code, null);
    setKey(null);
  }, [code]);

  return (
    <div className="min-h-dvh bg-[var(--color-background)] text-[var(--color-foreground)]">
      <main className="mx-auto flex min-h-dvh w-full max-w-md flex-col px-5 py-6">
        {site.data && (
          <header className="mb-6 text-center">
            <p className="text-sm text-[var(--color-muted-foreground)]">{site.data.companyName}</p>
            <p className="text-lg font-semibold">{site.data.siteName}</p>
          </header>
        )}
        {key ? (
          <TicketView ticketKey={key} onForget={forget} />
        ) : site.isPending ? (
          <Centered>
            <Loader2 className="size-8 animate-spin" aria-label={t("qr.page.loading")} />
          </Centered>
        ) : site.isError ? (
          <Centered>
            <p className="text-xl font-semibold">{t("qr.page.inactive")}</p>
            <p className="mt-2 text-[var(--color-muted-foreground)]">{t("qr.page.inactiveHint")}</p>
          </Centered>
        ) : (
          <TakeNumber
            code={code}
            site={site.data}
            onTaken={(newKey) => {
              writeKey(code, newKey);
              setKey(newKey);
            }}
          />
        )}
      </main>
    </div>
  );
}

function Centered({ children }: { children: React.ReactNode }) {
  return <div className="flex flex-1 flex-col items-center justify-center text-center">{children}</div>;
}

// ─── Take a number ───────────────────────────────────────────────────────

function TakeNumber({ code, site, onTaken }: { code: string; site: WebSiteDto; onTaken: (key: string) => void }) {
  const { t } = useTranslation();
  const queryClient = useQueryClient();
  const firstOpen = site.services.find((s) => s.openNow)?.id ?? null;
  const [serviceId, setServiceId] = useState<string | null>(firstOpen);
  const [priority, setPriority] = useState<"Normal" | "Priority">("Normal");

  const take = useMutation({
    mutationFn: async (request: { serviceId: string; priority: "Normal" | "Priority" }) => {
      const position = await currentPosition();
      return issueWebTicket(code, {
        ...request,
        latitude: position.coords.latitude,
        longitude: position.coords.longitude,
        accuracyMeters: position.coords.accuracy,
      });
    },
    onSuccess: (issued) => {
      queryClient.setQueryData(["web-ticket", issued.key], issued.ticket);
      onTaken(issued.key);
    },
    onError: () => void queryClient.invalidateQueries({ queryKey: ["web-site", code] }),
  });

  const message = (() => {
    const error = take.error;
    if (!error) return null;
    if (error instanceof LocationError) return error.denied ? t("qr.page.locationDenied") : t("qr.page.locationUnavailable");
    switch (webErrorCode(error)) {
      case "queues.qr.distance":
        return t("qr.page.tooFar");
      case "queues.service.closed":
        return t("qr.page.closed");
      case "queues.qr.disabled":
        return t("qr.page.notAllowed");
      default:
        return t("qr.page.genericError");
    }
  })();

  if (site.services.length === 0 || firstOpen === null) {
    return (
      <Centered>
        <p className="text-lg">{t("qr.page.noServices")}</p>
        <p className="mt-2 text-[var(--color-muted-foreground)]">{t("qr.page.inactiveHint")}</p>
      </Centered>
    );
  }

  return (
    <form
      className="flex flex-1 flex-col gap-6"
      onSubmit={(e) => {
        e.preventDefault();
        if (!serviceId) return;
        unlockAudio();
        take.mutate({ serviceId, priority });
      }}
    >
      <fieldset className="space-y-2">
        <legend className="mb-2 text-base font-semibold">{t("qr.page.choose")}</legend>
        {site.services.map((service) => (
          <label
            key={service.id}
            className={cn(
              "flex cursor-pointer items-center gap-3 rounded-xl border-2 p-4 transition-colors",
              serviceId === service.id ? "border-[var(--color-primary)] bg-[var(--color-primary-soft)]" : "border-[var(--color-border)]",
              !service.openNow && "cursor-not-allowed opacity-50",
            )}
          >
            <input
              type="radio"
              name="service"
              className="size-5 accent-[var(--color-primary)]"
              checked={serviceId === service.id}
              disabled={!service.openNow}
              onChange={() => setServiceId(service.id)}
            />
            <span className="min-w-0 flex-1">
              <span className="block text-base font-medium">{service.name}</span>
              {service.description && <span className="block text-sm text-[var(--color-muted-foreground)]">{service.description}</span>}
              {!service.openNow && <span className="block text-sm">{t("qr.page.closedNow")}</span>}
            </span>
          </label>
        ))}
      </fieldset>

      <fieldset>
        <legend className="mb-2 text-base font-semibold">{t("qr.page.priorityTitle")}</legend>
        <div className="grid grid-cols-2 gap-2">
          {(["Normal", "Priority"] as const).map((value) => (
            <label
              key={value}
              className={cn(
                "flex cursor-pointer items-center justify-center gap-2 rounded-xl border-2 p-3 text-center",
                priority === value ? "border-[var(--color-primary)] bg-[var(--color-primary-soft)]" : "border-[var(--color-border)]",
              )}
            >
              <input
                type="radio"
                name="priority"
                className="sr-only"
                checked={priority === value}
                onChange={() => setPriority(value)}
              />
              {value === "Normal" ? t("qr.page.normal") : t("qr.page.priority")}
            </label>
          ))}
        </div>
        <p className="mt-2 text-sm text-[var(--color-muted-foreground)]">{t("qr.page.priorityHint")}</p>
      </fieldset>

      {message && (
        <p role="alert" className="rounded-xl bg-[var(--color-destructive)]/10 p-3 text-sm text-[var(--color-destructive)]">
          {message}
        </p>
      )}

      <div className="mt-auto space-y-2">
        <button
          type="submit"
          disabled={!serviceId || take.isPending}
          className="flex h-14 w-full items-center justify-center gap-2 rounded-xl bg-[var(--color-primary)] text-lg font-semibold text-[var(--color-primary-foreground)] disabled:opacity-60"
        >
          {take.isPending ? <Loader2 className="size-5 animate-spin" /> : <MapPin className="size-5" />}
          {take.isPending ? t("qr.page.taking") : t("qr.page.take")}
        </button>
        <p className="text-center text-xs text-[var(--color-muted-foreground)]">{t("qr.page.locationWhy")}</p>
      </div>
    </form>
  );
}

// ─── Follow the number ───────────────────────────────────────────────────

function useLiveTicket(ticketKey: string) {
  const queryClient = useQueryClient();
  const ticket = useQuery({
    queryKey: ["web-ticket", ticketKey],
    queryFn: () => getWebTicket(ticketKey),
    // Fallback to the hub: also catches up after the phone slept.
    refetchInterval: (query) => (query.state.data && !isOpenStatus(query.state.data.status) ? false : 30_000),
    refetchOnWindowFocus: true,
    retry: (count, error) => !(error instanceof ApiRequestError && error.status === 404) && count < 5,
  });
  const open = ticket.data ? isOpenStatus(ticket.data.status) : true;

  // Board hub: every event of the site reloads the number (events carry no personal data).
  useEffect(() => {
    if (!open) return;
    let connection: HubConnection | null = null;
    let stopped = false;
    let retry: number | undefined;
    let debounce: number | undefined;
    const reload = () => {
      window.clearTimeout(debounce);
      debounce = window.setTimeout(() => void queryClient.invalidateQueries({ queryKey: ["web-ticket", ticketKey] }), 300);
    };
    const start = async () => {
      const signalR = await import("@microsoft/signalr");
      if (stopped) return;
      connection = new signalR.HubConnectionBuilder()
        .withUrl(webTicketHubUrl(ticketKey))
        .withAutomaticReconnect({ nextRetryDelayInMilliseconds: (c) => [2_000, 5_000, 10_000, 30_000][c.previousRetryCount] ?? 60_000 })
        .configureLogging(signalR.LogLevel.None)
        .build();
      connection.on("TicketCalled", reload);
      connection.on("QueueChanged", reload);
      connection.onreconnected(reload);
      connection.onclose(() => {
        if (!stopped) retry = window.setTimeout(() => void connect(), 30_000);
      });
      await connect();
    };
    const connect = async () => {
      try {
        await connection?.start();
        reload();
      } catch {
        if (!stopped) retry = window.setTimeout(() => void connect(), 15_000);
      }
    };
    void start();
    return () => {
      stopped = true;
      window.clearTimeout(retry);
      window.clearTimeout(debounce);
      void connection?.stop();
    };
  }, [ticketKey, open, queryClient]);

  // Keep the screen on while waiting, where the browser allows it.
  useEffect(() => {
    if (!open || !("wakeLock" in navigator)) return;
    let lock: WakeLockSentinel | null = null;
    const acquire = async () => {
      try {
        if (document.visibilityState === "visible") lock = await navigator.wakeLock.request("screen");
      } catch {
        lock = null;
      }
    };
    const onVisible = () => void acquire();
    void acquire();
    document.addEventListener("visibilitychange", onVisible);
    return () => {
      document.removeEventListener("visibilitychange", onVisible);
      void lock?.release();
    };
  }, [open]);

  return ticket;
}

function TicketView({ ticketKey, onForget }: { ticketKey: string; onForget: () => void }) {
  const { t } = useTranslation();
  const ticket = useLiveTicket(ticketKey);
  const [soundOn, setSoundOn] = useState(() => audio?.state === "running");
  const lastCall = useRef<string | null>(null);
  const data = ticket.data;

  // The context made by the tap may start a moment later.
  useEffect(() => {
    if (!audio) return;
    const ctx = audio;
    const update = () => setSoundOn(ctx.state === "running");
    ctx.addEventListener("statechange", update);
    update();
    return () => ctx.removeEventListener("statechange", update);
  }, [soundOn]);

  // A key the server no longer knows (number deleted after the retention period): start over.
  useEffect(() => {
    if (ticket.error instanceof ApiRequestError && ticket.error.status === 404) onForget();
  }, [ticket.error, onForget]);

  useEffect(() => {
    if (data?.status !== "Called") return;
    const id = `${ticketKey}:${data.calledAtUtc ?? ""}:${data.recallCount}`;
    if (lastCall.current === id) return;
    lastCall.current = id;
    alertCall(id);
  }, [data, ticketKey]);

  if (!data) {
    return (
      <Centered>
        <Loader2 className="size-8 animate-spin" aria-label={t("qr.page.loading")} />
      </Centered>
    );
  }

  const open = isOpenStatus(data.status);
  const called = data.status === "Called";

  return (
    <div className="flex flex-1 flex-col gap-5">
      {ticket.isError && (
        <p className="flex items-center gap-2 rounded-xl bg-[var(--color-muted)] p-3 text-sm">
          <WifiOff className="size-4 shrink-0" />
          {t("qr.page.offline")}
        </p>
      )}

      <section
        aria-live="assertive"
        className={cn(
          "rounded-3xl p-6 text-center transition-colors",
          called ? "animate-pulse bg-[var(--color-primary)] text-[var(--color-primary-foreground)]" : "bg-[var(--color-card)] shadow-sm",
        )}
      >
        <p className={cn("text-sm", !called && "text-[var(--color-muted-foreground)]")}>{t("qr.page.yourNumber")}</p>
        <p className="my-2 font-mono text-7xl font-bold tracking-wider" data-testid="web-ticket-number">
          {data.number}
        </p>
        <p className="text-base">{data.serviceName}</p>
      </section>

      <section className="text-center" data-testid="web-ticket-status">
        {called ? (
          <>
            <p className="flex items-center justify-center gap-2 text-3xl font-bold">
              <BellRing className="size-7" />
              {t("qr.page.called")}
            </p>
            <p className="mt-2 text-2xl font-semibold">
              {data.counterName ? t("qr.page.calledAt", { counter: data.counterName }) : t("qr.page.calledNoCounter")}
            </p>
          </>
        ) : data.status === "Waiting" ? (
          <>
            <p className="text-2xl font-semibold">{t("qr.page.waiting")}</p>
            <p className="mt-2 text-[var(--color-muted-foreground)]">{t("qr.page.waitingHint")}</p>
          </>
        ) : data.status === "Serving" ? (
          <p className="text-2xl font-semibold">{t("qr.page.serving")}</p>
        ) : (
          <p className="text-xl font-semibold">
            {data.status === "Done" ? t("qr.page.done") : data.status === "NoShow" ? t("qr.page.noShow") : t("qr.page.cancelled")}
          </p>
        )}
      </section>

      {open && !soundOn && (
        <button
          type="button"
          onClick={() => setSoundOn(unlockAudio())}
          className="flex items-center justify-center gap-2 rounded-xl border-2 border-dashed border-[var(--color-primary)] p-4 text-[var(--color-primary)]"
        >
          <Volume2 className="size-5" />
          {t("qr.page.soundOff")}
        </button>
      )}

      {open ? (
        <p className="mt-auto text-center text-xs text-[var(--color-muted-foreground)]">{t("qr.page.keepOpen")}</p>
      ) : (
        <button
          type="button"
          onClick={onForget}
          className="mt-auto h-14 w-full rounded-xl bg-[var(--color-primary)] text-lg font-semibold text-[var(--color-primary-foreground)]"
        >
          {t("qr.page.another")}
        </button>
      )}
    </div>
  );
}
