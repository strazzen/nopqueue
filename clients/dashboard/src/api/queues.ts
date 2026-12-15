import { apiFetch, ApiRequestError, type ApiError } from "@/lib/api-client";
import { env } from "@/env";

// Enums travel by name (JsonStringEnumConverter on the API).
export type TicketStatus = "Waiting" | "Called" | "Serving" | "Done" | "NoShow" | "Cancelled";
export type TicketPriority = "Normal" | "Priority" | "Urgent";
export type CounterKind = "Desk" | "Room";

export type SiteDto = {
  id: string;
  name: string;
  address?: string | null;
  city?: string | null;
  latitude?: number | null;
  longitude?: number | null;
  timeZoneId: string;
  remoteRadiusKm?: number | null;
  isActive: boolean;
  /** The printed QR code gives numbers from the web page. */
  qrEnabled: boolean;
  /** Secret code printed in the QR; kept when the QR is switched off. */
  qrCode?: string | null;
};

export type ServiceHoursDto = { day: string; start: string; end: string };

export type QueueServiceDto = {
  id: string;
  siteId: string;
  code: string;
  name: string;
  description?: string | null;
  averageMinutes: number;
  allowRemote: boolean;
  isActive: boolean;
  sortOrder: number;
  hours: ServiceHoursDto[];
  allowQr: boolean;
};

const BASE = "/api/v1/queues";

// ─── Staff ─────────────────────────────────────────────────────────────

export const listSites = () => apiFetch<SiteDto[]>(`${BASE}/sites`);

export const listServices = (siteId: string) => apiFetch<QueueServiceDto[]>(`${BASE}/sites/${siteId}/services`);

/** The update replaces every field: send the service as listed with the changed flag. */
export const setServiceAllowQr = (service: QueueServiceDto, allowQr: boolean) =>
  apiFetch<void>(`${BASE}/services/${service.id}`, {
    method: "PUT",
    body: JSON.stringify({
      serviceId: service.id,
      code: service.code,
      name: service.name,
      description: service.description ?? null,
      averageMinutes: service.averageMinutes,
      allowRemote: service.allowRemote,
      sortOrder: service.sortOrder,
      isActive: service.isActive,
      allowQr,
    }),
  });

export const setSiteQr = (siteId: string, enabled: boolean) =>
  apiFetch<SiteDto>(`${BASE}/sites/${siteId}/qr`, {
    method: "PUT",
    body: JSON.stringify({ siteId, enabled }),
  });

export const issueSiteQrCode = (siteId: string) =>
  apiFetch<SiteDto>(`${BASE}/sites/${siteId}/qr/new-code`, { method: "POST" });

/** What the printed QR opens: the public page of this dashboard. */
export const qrPageUrl = (code: string) => `${window.location.origin}/q/${code}`;

// ─── QR page (anonymous: no token, no tenant) ──────────────────────────

export type WebServiceDto = { id: string; code: string; name: string; description?: string | null; openNow: boolean };

export type WebSiteDto = {
  companyName: string;
  siteName: string;
  address?: string | null;
  city?: string | null;
  services: WebServiceDto[];
};

export type WebTicketDto = {
  number: string;
  siteName: string;
  serviceName: string;
  status: TicketStatus;
  priority: TicketPriority;
  issuedAtUtc: string;
  calledAtUtc?: string | null;
  counterName?: string | null;
  counterKind?: CounterKind | null;
  /** Grows on every recall: the page alerts again. */
  recallCount: number;
};

export type WebTicketIssuedDto = { key: string; ticket: WebTicketDto };

export type WebTicketRequest = {
  serviceId: string;
  priority: "Normal" | "Priority";
  latitude: number;
  longitude: number;
  accuracyMeters?: number | null;
};

async function publicFetch<T>(path: string, init: RequestInit = {}): Promise<T> {
  const headers = new Headers(init.headers);
  if (init.body) headers.set("Content-Type", "application/json");
  const response = await fetch(`${env.apiBase}${BASE}${path}`, {
    ...init,
    headers,
    signal: AbortSignal.timeout(20_000),
  });
  if (!response.ok) {
    let problem: ApiError | undefined;
    try {
      problem = (await response.json()) as ApiError;
    } catch {
      problem = undefined;
    }
    throw new ApiRequestError(response.status, problem?.detail ?? problem?.title ?? response.statusText, problem);
  }
  return (await response.json()) as T;
}

export const getWebSite = (code: string) => publicFetch<WebSiteDto>(`/web/sites/${encodeURIComponent(code)}`);

export const issueWebTicket = (code: string, request: WebTicketRequest) =>
  publicFetch<WebTicketIssuedDto>(`/web/sites/${encodeURIComponent(code)}/tickets`, {
    method: "POST",
    body: JSON.stringify(request),
  });

export const getWebTicket = (key: string) => publicFetch<WebTicketDto>("/web/ticket", { headers: { "X-Ticket-Key": key } });

/** Hub of boards and QR pages: the page joins its site with the ticket key and reloads on every event. */
export const webTicketHubUrl = (key: string) => `${env.apiBase}${BASE}/devices/hub?ticket=${encodeURIComponent(key)}`;

/** Stable 409 codes of the QR page (ProblemDetails `errors`). */
export function webErrorCode(error: unknown): string | null {
  if (!(error instanceof ApiRequestError)) return null;
  const errors = error.problem?.errors as unknown;
  if (Array.isArray(errors)) {
    const code = errors.find((e) => typeof e === "string" && e.startsWith("queues."));
    return typeof code === "string" ? code : null;
  }
  if (errors && typeof errors === "object") {
    for (const value of Object.values(errors as Record<string, unknown>)) {
      const list = Array.isArray(value) ? value : [value];
      const code = list.find((e) => typeof e === "string" && e.startsWith("queues."));
      if (typeof code === "string") return code;
    }
  }
  return null;
}

export const isOpenStatus = (status: TicketStatus) => status === "Waiting" || status === "Called" || status === "Serving";
