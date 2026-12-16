import {
  Activity,
  CalendarClock,
  CalendarDays,
  CreditCard,
  Euro,
  FileCheck,
  FolderOpen,
  HeartPulse,
  LandPlot,
  LayoutDashboard,
  MailPlus,
  MessageCircle,
  MessagesSquare,
  QrCode,
  RadioTower,
  Stethoscope,
  Receipt,
  ScrollText,
  Settings,
  ShieldCheck,
  SlidersHorizontal,
  Store,
  Ticket,
  Trash2,
  Users,
  UsersRound,
  Wallet,
  Wifi,
} from "lucide-react";
import { ALL_TRASH_PERMISSIONS } from "@/lib/trash-permissions";

export type NavSpec = {
  to: string;
  /** i18n key resolved at render time — see src/i18n/locales. */
  labelKey: string;
  icon: React.ComponentType<{ className?: string }>;
  /**
   * Permission required to see this item. Items without a `perm` are visible to
   * every authenticated tenant user; gated items are hidden when the current
   * user (or impersonated user) lacks the permission, so they never land on a
   * page the API will reject with 403.
   */
  perm?: string;
  /**
   * Visible only if the user holds *at least one* of these permissions. Use for
   * an item that fronts several independently-gated sub-views (e.g. Trash, whose
   * tabs each require a different permission) — the entry should show as long as
   * the user can reach any one of them. Combined with `perm` via AND.
   */
  anyPerm?: readonly string[];
  /** Match the path exactly (NavLink `end`), for an item whose path prefixes its siblings'. */
  end?: boolean;
};

export type NavSection = {
  id: string;
  /** i18n key resolved at render time — see src/i18n/locales. */
  captionKey: string;
  /** Section-level icon used as a fallback when the sidebar is
   *  collapsed and the section is rendered as a stack of item icons. */
  icon: React.ComponentType<{ className?: string }>;
  items: NavSpec[];
};

// Top-level items live OUTSIDE any section. Overview opens the app;
// Settings is account-scoped and lives at the very bottom.
export const topNavTop: NavSpec[] = [
  { to: "/", labelKey: "nav.overview", icon: LayoutDashboard },
  // Each gate mirrors the permission the page's primary list endpoint enforces
  // server-side (Chat → channels list, Files → /files/mine). Same convention
  // as trash-permissions.ts: if the endpoint's permission changes, mirror it.
  { to: "/chat", labelKey: "nav.chat", icon: MessageCircle, perm: "Permissions.Chat.Channels.View" },
  { to: "/files", labelKey: "nav.myFiles", icon: FolderOpen, perm: "Permissions.Files.Upload" },
];

export const topNavBottom: NavSpec[] = [
  { to: "/settings", labelKey: "nav.settings", icon: Settings },
];

// Section accordion. Single-select — only one section open at a time.
export const sections: NavSection[] = [
  {
    // NopQueue: queues of the company's sites.
    id: "queues",
    captionKey: "qr.navCaption",
    icon: QrCode,
    items: [
      { to: "/queues/room", labelKey: "room.nav", icon: Stethoscope, perm: "Permissions.Queues.Desk.View" },
      { to: "/queues/buttons", labelKey: "buttons.nav", icon: RadioTower, perm: "Permissions.Queues.Devices.View" },
      { to: "/queues/qr", labelKey: "qr.navQr", icon: QrCode, perm: "Permissions.Queues.Setup.View" },
    ],
  },
  {
    // NopQueue: the club's sports facilities (Courts module).
    id: "club",
    captionKey: "nav.sections.club.caption",
    icon: LandPlot,
    items: [
      { to: "/club/profile", labelKey: "nav.sections.club.profile", icon: Store, perm: "Permissions.Members.ClubProfile.View" },
      { to: "/bookings", labelKey: "nav.sections.club.bookings", icon: CalendarDays, end: true, perm: "Permissions.Bookings.Bookings.View" },
      { to: "/bookings/cash", labelKey: "nav.sections.club.cash", icon: Wallet, perm: "Permissions.Bookings.Payments.View" },
      { to: "/courts", labelKey: "nav.sections.club.courts", icon: LandPlot, end: true, perm: "Permissions.Courts.Courts.View" },
      { to: "/courts/schedule", labelKey: "nav.sections.club.schedule", icon: CalendarClock, perm: "Permissions.Courts.Schedule.View" },
      { to: "/courts/pricing", labelKey: "nav.sections.club.pricing", icon: Euro, perm: "Permissions.Courts.Pricing.View" },
      { to: "/members", labelKey: "nav.sections.club.players", icon: UsersRound, end: true, perm: "Permissions.Members.Players.View" },
      { to: "/members/invitations", labelKey: "nav.sections.club.invitations", icon: MailPlus, perm: "Permissions.Members.Invitations.View" },
      { to: "/club/documents", labelKey: "nav.sections.club.documents", icon: FileCheck, anyPerm: ["Permissions.Documents.Players.View", "Permissions.Documents.Requirements.View"] },
      { to: "/club/messages", labelKey: "nav.sections.club.messages", icon: MessagesSquare, perm: "Permissions.Messaging.Inbox.View" },
      { to: "/bookings/settings", labelKey: "nav.sections.club.bookingSettings", icon: SlidersHorizontal, perm: "Permissions.Bookings.Settings.View" },
    ],
  },
  {
    id: "operations",
    captionKey: "nav.sections.operations.caption",
    icon: Activity,
    items: [
      // Live activity is SSE-backed; the stream is auth-only (no permission), so no gate.
      { to: "/activity", labelKey: "nav.sections.operations.liveActivity", icon: Activity },
      { to: "/subscription", labelKey: "nav.sections.operations.subscription", icon: CreditCard, perm: "Permissions.Billing.View" },
      { to: "/invoices", labelKey: "nav.sections.operations.invoices", icon: Receipt, perm: "Permissions.Billing.View" },
    ],
  },
  {
    id: "helpdesk",
    captionKey: "nav.sections.helpdesk.caption",
    icon: Ticket,
    items: [
      { to: "/tickets", labelKey: "nav.sections.helpdesk.tickets", icon: Ticket, perm: "Permissions.Tickets.View" },
    ],
  },
  {
    id: "identity",
    captionKey: "nav.sections.identity.caption",
    icon: Users,
    items: [
      // Gate the identity-management pages on a manage permission (not View): View Users/Roles/Groups
      // are IsBasic so every member holds them (the chat/user picker relies on Users.View), but only
      // managers should see these admin pages. Basic lacks the *.Update perms, so the items hide for them.
      { to: "/identity/users", labelKey: "nav.sections.identity.users", icon: Users, perm: "Permissions.Users.Update" },
      { to: "/identity/roles", labelKey: "nav.sections.identity.roles", icon: ShieldCheck, perm: "Permissions.Roles.Update" },
      { to: "/identity/groups", labelKey: "nav.sections.identity.groups", icon: UsersRound, perm: "Permissions.Groups.Update" },
    ],
  },
  {
    id: "system",
    captionKey: "nav.sections.system.caption",
    icon: HeartPulse,
    items: [
      // Health hits the anonymous /health/ready probe — visible to everyone.
      { to: "/system/health", labelKey: "nav.sections.system.health", icon: HeartPulse },
      { to: "/system/audits", labelKey: "nav.sections.system.auditTrail", icon: ScrollText, perm: "Permissions.AuditTrails.View" },
      { to: "/system/sessions", labelKey: "nav.sections.system.sessions", icon: Wifi, perm: "Permissions.Sessions.ViewAll" },
      // Trash fronts five tabs, each gated on a different resource's restore /
      // view-trash permission. Show the entry if the user can reach any tab; the
      // page hides the individual tabs they can't (see trash-permissions.ts).
      { to: "/system/trash", labelKey: "nav.sections.system.trash", icon: Trash2, anyPerm: ALL_TRASH_PERMISSIONS },
    ],
  },
];

/** True when the user satisfies the item's gates: the single `perm` (if any)
 *  AND at least one of `anyPerm` (if any). Ungated items are always visible. */
function isNavItemVisible(item: NavSpec, permissions: readonly string[]): boolean {
  if (item.perm && !permissions.includes(item.perm)) return false;
  if (item.anyPerm && !item.anyPerm.some((p) => permissions.includes(p))) return false;
  return true;
}

/** Drop items the user can't access, then drop any section left empty. */
export function visibleSections(permissions: readonly string[]): NavSection[] {
  return sections
    .map((s) => ({ ...s, items: s.items.filter((i) => isNavItemVisible(i, permissions)) }))
    .filter((s) => s.items.length > 0);
}

/** Filter a flat nav list (top/bottom) by permission. */
export function visibleItems(items: NavSpec[], permissions: readonly string[]): NavSpec[] {
  return items.filter((i) => isNavItemVisible(i, permissions));
}

/** Find the section whose items contain the given path (best prefix match). */
export function findSectionForPath(pathname: string): string | null {
  let bestId: string | null = null;
  let bestLen = 0;
  for (const s of sections) {
    for (const item of s.items) {
      if (
        (item.to === "/" && pathname === "/") ||
        (item.to !== "/" && pathname.startsWith(item.to))
      ) {
        if (item.to.length > bestLen) {
          bestLen = item.to.length;
          bestId = s.id;
        }
      }
    }
  }
  return bestId;
}
