import { apiFetch } from "@/lib/api-client";
import type { PagedResponse } from "@/lib/api-types";

// Enums are serialized by name (JsonStringEnumConverter on the API).
export type Sport = "Padel" | "Tennis" | "Pickleball" | "Other";
export type CourtType = "Indoor" | "Outdoor" | "Covered";
export type CourtSurface = "ArtificialGrass" | "Carpet" | "Concrete" | "Clay" | "Hard" | "Other";
export type PlayerRate = "Member" | "NonMember";
export type DayOfWeek =
  | "Monday"
  | "Tuesday"
  | "Wednesday"
  | "Thursday"
  | "Friday"
  | "Saturday"
  | "Sunday";

/** Club local time. The API returns "HH:mm:ss" and accepts "HH:mm"; "00:00" as an end means midnight. */
export type TimeOfDay = string;

export type OpeningHoursDto = { day: DayOfWeek; opens: TimeOfDay; closes: TimeOfDay };

export type CourtDto = {
  id: string;
  name: string;
  description?: string | null;
  sport: Sport;
  type: CourtType;
  surface: CourtSurface;
  hasLighting: boolean;
  isActive: boolean;
  displayOrder: number;
  /** Every bookable slot lasts this long; the day is a grid of consecutive slots. */
  slotDurationMinutes: number;
  hasCustomOpeningHours: boolean;
  customOpeningHours: OpeningHoursDto[];
  createdAtUtc: string;
  updatedAtUtc?: string | null;
};

export type PriceRuleDto = {
  id: string;
  name: string;
  courtId?: string | null;
  days: DayOfWeek[];
  startTime: TimeOfDay;
  endTime: TimeOfDay;
  memberPricePerSlot: number;
  nonMemberPricePerSlot: number;
  currency: string;
};

export type ClosureDto = {
  id: string;
  courtId?: string | null;
  /** Club local wall-clock time, no offset ("2026-10-12T12:00:00"). */
  startsAt: string;
  endsAt: string;
  reason: string;
};

export type TimeWindowDto = { start: TimeOfDay; end: TimeOfDay };
export type CourtOpeningWindowsDto = { courtId: string; date: string; windows: TimeWindowDto[] };

export type CourtSlotDto = { start: TimeOfDay; end: TimeOfDay; isClosed: boolean };
export type CourtSlotsDto = { courtId: string; date: string; slotDurationMinutes: number; slots: CourtSlotDto[] };

export type PriceQuoteLineDto = {
  start: TimeOfDay;
  end: TimeOfDay;
  priceRuleId: string;
  priceRuleName: string;
  pricePerSlot: number;
  amount: number;
};

export type PriceQuoteDto = {
  courtId: string;
  date: string;
  start: TimeOfDay;
  durationMinutes: number;
  rate: PlayerRate;
  total: number;
  currency: string;
  lines: PriceQuoteLineDto[];
};

// ─── Courts ────────────────────────────────────────────────────────────

export type SearchCourtsParams = {
  search?: string;
  isActive?: boolean;
  pageNumber?: number;
  pageSize?: number;
  sortBy?: "displayOrder" | "name" | "createdAtUtc";
  sortDir?: "asc" | "desc";
};

export type CourtInput = {
  name: string;
  description?: string | null;
  sport: Sport;
  type: CourtType;
  surface: CourtSurface;
  hasLighting: boolean;
  displayOrder: number;
  slotDurationMinutes: number;
};

export type UpdateCourtInput = CourtInput & { courtId: string; isActive: boolean };

export function searchCourts(params: SearchCourtsParams = {}): Promise<PagedResponse<CourtDto>> {
  const query = new URLSearchParams();
  if (params.search) query.set("search", params.search);
  if (params.isActive !== undefined) query.set("isActive", String(params.isActive));
  query.set("pageNumber", String(params.pageNumber ?? 1));
  query.set("pageSize", String(params.pageSize ?? 20));
  if (params.sortBy) query.set("sortBy", params.sortBy);
  if (params.sortDir) query.set("sortDir", params.sortDir);
  return apiFetch<PagedResponse<CourtDto>>(`/api/v1/courts?${query.toString()}`);
}

export function getCourt(id: string): Promise<CourtDto> {
  return apiFetch<CourtDto>(`/api/v1/courts/${encodeURIComponent(id)}`);
}

export function createCourt(input: CourtInput): Promise<string> {
  return apiFetch<string>("/api/v1/courts", {
    method: "POST",
    body: JSON.stringify(input),
  });
}

export function updateCourt(input: UpdateCourtInput): Promise<string> {
  return apiFetch<string>(`/api/v1/courts/${encodeURIComponent(input.courtId)}`, {
    method: "PUT",
    body: JSON.stringify(input),
  });
}

export async function deleteCourt(id: string): Promise<void> {
  await apiFetch<void>(`/api/v1/courts/${encodeURIComponent(id)}`, { method: "DELETE" });
}

/** Empty list = the court goes back to the club's opening hours. */
export async function setCourtOpeningHours(courtId: string, hours: OpeningHoursDto[]): Promise<void> {
  await apiFetch<void>(`/api/v1/courts/${encodeURIComponent(courtId)}/opening-hours`, {
    method: "PUT",
    body: JSON.stringify({ courtId, hours }),
  });
}

export function getCourtOpeningWindows(courtId: string, date: string): Promise<CourtOpeningWindowsDto> {
  const query = new URLSearchParams({ date });
  return apiFetch<CourtOpeningWindowsDto>(
    `/api/v1/courts/${encodeURIComponent(courtId)}/opening-windows?${query.toString()}`,
  );
}

/** The court's slot grid on a date; slots touching a closure come back with isClosed. */
export function getCourtSlots(courtId: string, date: string): Promise<CourtSlotsDto> {
  const query = new URLSearchParams({ date });
  return apiFetch<CourtSlotsDto>(`/api/v1/courts/${encodeURIComponent(courtId)}/slots?${query.toString()}`);
}

/** Prices one slot of the court (its slotDurationMinutes) starting at `start`. */
export function getCourtPriceQuote(params: {
  courtId: string;
  date: string;
  start: TimeOfDay;
  rate: PlayerRate;
}): Promise<PriceQuoteDto> {
  const query = new URLSearchParams({
    date: params.date,
    start: params.start,
    rate: params.rate,
  });
  return apiFetch<PriceQuoteDto>(
    `/api/v1/courts/${encodeURIComponent(params.courtId)}/quote?${query.toString()}`,
  );
}

// ─── Club opening hours ────────────────────────────────────────────────

export function getClubOpeningHours(): Promise<OpeningHoursDto[]> {
  return apiFetch<OpeningHoursDto[]>("/api/v1/courts/opening-hours");
}

export async function setClubOpeningHours(hours: OpeningHoursDto[]): Promise<void> {
  await apiFetch<void>("/api/v1/courts/opening-hours", {
    method: "PUT",
    body: JSON.stringify({ hours }),
  });
}

// ─── Price rules ───────────────────────────────────────────────────────

export type PriceRuleInput = {
  name: string;
  courtId: string | null;
  days: DayOfWeek[];
  startTime: TimeOfDay;
  endTime: TimeOfDay;
  memberPricePerSlot: number;
  nonMemberPricePerSlot: number;
  currency: string;
};

export function listPriceRules(courtId?: string): Promise<PriceRuleDto[]> {
  const query = new URLSearchParams();
  if (courtId) query.set("courtId", courtId);
  const qs = query.toString();
  return apiFetch<PriceRuleDto[]>(`/api/v1/courts/price-rules${qs ? `?${qs}` : ""}`);
}

export function createPriceRule(input: PriceRuleInput): Promise<string> {
  return apiFetch<string>("/api/v1/courts/price-rules", {
    method: "POST",
    body: JSON.stringify(input),
  });
}

export function updatePriceRule(input: PriceRuleInput & { priceRuleId: string }): Promise<string> {
  return apiFetch<string>(`/api/v1/courts/price-rules/${encodeURIComponent(input.priceRuleId)}`, {
    method: "PUT",
    body: JSON.stringify(input),
  });
}

export async function deletePriceRule(id: string): Promise<void> {
  await apiFetch<void>(`/api/v1/courts/price-rules/${encodeURIComponent(id)}`, { method: "DELETE" });
}

// ─── Closures ──────────────────────────────────────────────────────────

export type ClosureInput = {
  courtId: string | null;
  startsAt: string;
  endsAt: string;
  reason: string;
};

export function listClosures(params: { from?: string; to?: string; courtId?: string } = {}): Promise<ClosureDto[]> {
  const query = new URLSearchParams();
  if (params.from) query.set("from", params.from);
  if (params.to) query.set("to", params.to);
  if (params.courtId) query.set("courtId", params.courtId);
  const qs = query.toString();
  return apiFetch<ClosureDto[]>(`/api/v1/courts/closures${qs ? `?${qs}` : ""}`);
}

export function createClosure(input: ClosureInput): Promise<string> {
  return apiFetch<string>("/api/v1/courts/closures", {
    method: "POST",
    body: JSON.stringify(input),
  });
}

export async function deleteClosure(id: string): Promise<void> {
  await apiFetch<void>(`/api/v1/courts/closures/${encodeURIComponent(id)}`, { method: "DELETE" });
}
