import { apiFetch } from "@/lib/api-client";
import type { TimeOfDay } from "@/api/courts";

// Club-staff side of the Bookings module (/api/v1/bookings). Dates are "YYYY-MM-DD" and times
// "HH:mm(:ss)" in the club's local time; an end of "00:00" means midnight.

export type BookingType = "Private" | "OpenMatch";
export type BookingStatus = "Confirmed" | "Cancelled";
export type CancelledBy = "Player" | "Staff" | "System";
export type SeatKind = "Empty" | "Player" | "Anonymous";
export type SeatPayment = "Due" | "Paid";
export type PaymentMethod = "Cash" | "Card";
/** Who may play: anyone, only men, only women, or two men and two women. The API enforces it. */
export type MatchCategory = "Any" | "Men" | "Women" | "Mixed";
export const MATCH_CATEGORIES: MatchCategory[] = ["Any", "Men", "Women", "Mixed"];
export type Gender = "Male" | "Female";
/** Side of the court a player plays on (padel). */
export type PlayingSide = "Unspecified" | "Right" | "Left" | "Both";
/** The side an open match looks for: a hint for who joins, not a rule. */
export type WantedSide = "Right" | "Left";

export const SEAT_COUNT = 4;

export type BookingSeatDto = {
  position: number;
  kind: SeatKind;
  playerId?: string | null;
  name?: string | null;
  isMember: boolean;
  amount: number;
  isPriceOverridden: boolean;
  payment: SeatPayment;
  paidAtUtc?: string | null;
  paymentId?: string | null;
  /** The occupant's sex (player's profile, or chosen for a guest). */
  gender?: Gender | null;
  side?: PlayingSide;
};

/** Money collected at the desk for some seats (their full amount). Voided payments stay on record. */
export type BookingPaymentDto = {
  id: string;
  method: PaymentMethod;
  amount: number;
  positions: number[];
  payerName?: string | null;
  paidAtUtc: string;
  operatorName: string;
  isVoided: boolean;
  voidedAtUtc?: string | null;
  voidedByName?: string | null;
};

export type BookingDto = {
  id: string;
  clubId: string;
  courtId: string;
  courtName: string;
  date: string;
  start: TimeOfDay;
  end: TimeOfDay;
  type: BookingType;
  status: BookingStatus;
  organizerPlayerId?: string | null;
  minLevel?: number | null;
  maxLevel?: number | null;
  currency: string;
  memberSeatPrice: number;
  nonMemberSeatPrice: number;
  total: number;
  paid: number;
  /** Still to collect: unpaid seats that are owed (not the empty seats of an open match). */
  due: number;
  seats: BookingSeatDto[];
  payments: BookingPaymentDto[];
  createdAtUtc: string;
  cancelledAtUtc?: string | null;
  cancelledBy?: CancelledBy | null;
  cancelReason?: string | null;
  result?: MatchResultDto | null;
  /** The staff may enter or correct the result now (the match is over and all seats are taken). */
  canEnterResult?: boolean;
  category?: MatchCategory;
  /** Open matches: the side the organizer looks for (null: any). */
  wantedSide?: WantedSide | null;
};

export type MatchTeam = "A" | "B";
export type MatchResultStatus = "Pending" | "Disputed" | "Confirmed";
export type MatchResultResolution = "Opponent" | "Deadline" | "Staff";
export type SetScore = { a: number; b: number };

/**
 * The score of a played match: pairs as seat positions (0–3), sets team A first. Pending until an
 * opponent confirms it or the deadline passes; Disputed when contested; the staff's confirmation is final.
 */
export type MatchResultDto = {
  teamA: number[];
  teamB: number[];
  sets: SetScore[];
  winner: MatchTeam;
  status: MatchResultStatus;
  submittedByName: string;
  submittedByStaff: boolean;
  submittedAtUtc: string;
  confirmDeadlineUtc: string;
  disputedByName?: string | null;
  disputedAtUtc?: string | null;
  disputeNote?: string | null;
  resolvedBy?: MatchResultResolution | null;
  resolvedByName?: string | null;
  resolvedAtUtc?: string | null;
};

export type BookingSummaryDto = {
  id: string;
  type: BookingType;
  occupiedSeats: number;
  organizerName?: string | null;
  minLevel?: number | null;
  maxLevel?: number | null;
  isMine: boolean;
  category?: MatchCategory;
  wantedSide?: WantedSide | null;
};

/** `isPast` comes from the API, in the club's time zone (staff can book a slot until it ends). */
export type DaySlotDto = { start: TimeOfDay; end: TimeOfDay; isClosed: boolean; booking?: BookingSummaryDto | null; isPast?: boolean };
export type DayCourtDto = { courtId: string; courtName: string; slotDurationMinutes: number; slots: DaySlotDto[] };
export type BookingDayDto = { date: string; courts: DayCourtDto[] };

export type BookingSettingsDto = {
  timeZoneId: string;
  cancellationDeadlineHours: number;
  advanceBookingDays: number;
  openMatchDeadlineHours: number;
  /** A result nobody contests is valid this many hours after it was entered. */
  resultConfirmationHours: number;
};

export type CreateBookingInput = {
  courtId: string;
  date: string;
  start: TimeOfDay;
  type: BookingType;
  /** A player linked to the club, or null for a person without an account. */
  organizerPlayerId: string | null;
  organizerName: string | null;
  minLevel: number | null;
  maxLevel: number | null;
  category: MatchCategory;
  /** Sex of an organizer without an account (needed for a men's, women's or mixed match). */
  organizerGender: Gender | null;
  /** Open matches only. */
  wantedSide: WantedSide | null;
};

/**
 * A linked player (playerId) or, without one, an anonymous person with an optional name and sex
 * (needed for a men's, women's or mixed match).
 */
export type SeatInput = { playerId: string | null; anonymousName: string | null; anonymousGender: Gender | null };

const base = "/api/v1/bookings";
const bookingUrl = (id: string) => `${base}/${encodeURIComponent(id)}`;
const seatUrl = (id: string, position: number) => `${bookingUrl(id)}/seats/${position}`;

export function getBookingDay(date: string): Promise<BookingDayDto> {
  return apiFetch<BookingDayDto>(`${base}/day?${new URLSearchParams({ date }).toString()}`);
}

export function getBooking(id: string): Promise<BookingDto> {
  return apiFetch<BookingDto>(bookingUrl(id));
}

export function createBooking(input: CreateBookingInput): Promise<string> {
  return apiFetch<string>(base, { method: "POST", body: JSON.stringify(input) });
}

export async function setBookingSeat(id: string, position: number, seat: SeatInput): Promise<void> {
  await apiFetch<void>(seatUrl(id, position), { method: "PUT", body: JSON.stringify(seat) });
}

export async function removeBookingSeat(id: string, position: number): Promise<void> {
  await apiFetch<void>(seatUrl(id, position), { method: "DELETE" });
}

/** Changes who may play; the API refuses it if the players already in do not fit. */
export async function setBookingCategory(id: string, category: MatchCategory): Promise<void> {
  await apiFetch<void>(`${bookingUrl(id)}/category`, { method: "PUT", body: JSON.stringify({ category }) });
}

/** Open matches: the side looked for (null: any). */
export async function setBookingWantedSide(id: string, wantedSide: WantedSide | null): Promise<void> {
  await apiFetch<void>(`${bookingUrl(id)}/wanted-side`, { method: "PUT", body: JSON.stringify({ wantedSide }) });
}

/** null goes back to the rate price. */
export async function setSeatPrice(id: string, position: number, amount: number | null): Promise<void> {
  await apiFetch<void>(`${seatUrl(id, position)}/price`, { method: "PUT", body: JSON.stringify({ amount }) });
}

/** Collects the full amount of `positions`; no positions settles every seat still due. */
export function createBookingPayment(
  id: string,
  input: { positions: number[] | null; method: PaymentMethod; payerName: string | null },
): Promise<string> {
  return apiFetch<string>(`${bookingUrl(id)}/payments`, { method: "POST", body: JSON.stringify(input) });
}

export async function voidBookingPayment(id: string, paymentId: string): Promise<void> {
  await apiFetch<void>(`${bookingUrl(id)}/payments/${encodeURIComponent(paymentId)}/void`, { method: "POST" });
}

export function listOutstandingBookings(from: string, to: string): Promise<BookingDto[]> {
  return apiFetch<BookingDto[]>(`${base}/outstanding?${new URLSearchParams({ from, to }).toString()}`);
}

export type CashTotalDto = { method: PaymentMethod; count: number; amount: number };
export type CashOperatorDto = { operatorName: string; cash: number; card: number; total: number };
export type CashPaymentDto = {
  paymentId: string;
  bookingId: string;
  courtName: string;
  bookingDate: string;
  bookingStart: TimeOfDay;
  payerName?: string | null;
  method: PaymentMethod;
  amount: number;
  paidAtUtc: string;
  operatorName: string;
  isVoided: boolean;
};
export type CashReportDto = {
  date: string;
  currency: string;
  total: number;
  totals: CashTotalDto[];
  operators: CashOperatorDto[];
  payments: CashPaymentDto[];
};

export function getCashReport(date: string): Promise<CashReportDto> {
  return apiFetch<CashReportDto>(`${base}/cash-report?${new URLSearchParams({ date }).toString()}`);
}

export async function cancelBooking(id: string, reason: string | null): Promise<void> {
  await apiFetch<void>(`${bookingUrl(id)}/cancel`, { method: "POST", body: JSON.stringify({ reason }) });
}

// ─── Match results ──────────────────────────────────────────────────────

export async function setMatchResult(id: string, input: { teamA: number[]; teamB: number[]; sets: SetScore[] }): Promise<void> {
  await apiFetch<void>(`${bookingUrl(id)}/result`, { method: "PUT", body: JSON.stringify(input) });
}

/** Confirms the result as it is: final. */
export async function confirmMatchResult(id: string): Promise<void> {
  await apiFetch<void>(`${bookingUrl(id)}/result/confirm`, { method: "POST" });
}

export async function removeMatchResult(id: string): Promise<void> {
  await apiFetch<void>(`${bookingUrl(id)}/result`, { method: "DELETE" });
}

/** Matches whose result a player contested, most recent first. */
export function listDisputedMatchResults(): Promise<BookingDto[]> {
  return apiFetch<BookingDto[]>(`${base}/results/disputed`);
}

export function getBookingSettings(): Promise<BookingSettingsDto> {
  return apiFetch<BookingSettingsDto>(`${base}/settings`);
}

export async function updateBookingSettings(settings: BookingSettingsDto): Promise<void> {
  await apiFetch<void>(`${base}/settings`, { method: "PUT", body: JSON.stringify(settings) });
}

// ─── Home page numbers ──────────────────────────────────────────────────

/** Activity of a period, no money: matches, slots, occupancy, players per match. */
export type ClubActivityDto = {
  from: string;
  to: string;
  matches: number;
  privateMatches: number;
  openMatches: number;
  cancelledMatches: number;
  openSlots: number;
  bookedSlots: number;
  occupancyPercent?: number | null;
  averagePlayers?: number | null;
  distinctPlayers: number;
  /** Matches whose result is confirmed. */
  matchesWithResult: number;
};

export type ClubOverviewDto = {
  activity: ClubActivityDto;
  linkedPlayers: number;
  members: number;
  newLinks: number;
  upcomingOpenMatches: number;
  /** Contested results to settle (any date). */
  disputedResults: number;
};

/** Cash desk only (Bookings.Payments.View). */
export type ClubCashSummaryDto = {
  from: string;
  to: string;
  currency: string;
  collected: number;
  cash: number;
  card: number;
  payments: number;
  outstanding: number;
};

export function getClubOverview(from: string, to: string): Promise<ClubOverviewDto> {
  return apiFetch<ClubOverviewDto>(`${base}/overview?${new URLSearchParams({ from, to }).toString()}`);
}

export function getClubCashSummary(from: string, to: string): Promise<ClubCashSummaryDto> {
  return apiFetch<ClubCashSummaryDto>(`${base}/overview/cash?${new URLSearchParams({ from, to }).toString()}`);
}
