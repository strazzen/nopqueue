import { useEffect, useRef } from "react";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { useLocation, useNavigate } from "react-router-dom";
import { useTranslation } from "react-i18next";
import { toast } from "sonner";
import { listInbox, MESSAGING_EVENT } from "@/api/messaging";
import { useAuth } from "@/auth/use-auth";
import { useRealtimeEvent } from "@/realtime/realtime-context";

const INBOX_VIEW = "Permissions.Messaging.Inbox.View";
const MESSAGES_PATH = "/club/messages";

/**
 * Unread messages of the players in the club's inbox, for the badge of the menu. Refreshed when a message
 * arrives (realtime) and every minute; a new message outside the messages page also shows a toast.
 */
export function useInboxUnread(): number {
  const { t } = useTranslation();
  const { user } = useAuth();
  const queryClient = useQueryClient();
  const location = useLocation();
  const navigate = useNavigate();
  const enabled = (user?.permissions ?? []).includes(INBOX_VIEW);

  const inbox = useQuery({
    queryKey: ["messaging", "inbox"],
    queryFn: listInbox,
    enabled,
    refetchInterval: 60_000,
  });
  useRealtimeEvent(MESSAGING_EVENT, () => void queryClient.invalidateQueries({ queryKey: ["messaging"] }));

  const unread = (inbox.data ?? []).reduce((sum, c) => sum + (c.unreadCount ?? 0), 0);

  // A toast when the count grows, unless the messages page is open (it shows them already).
  const previous = useRef<number | null>(null);
  useEffect(() => {
    if (!inbox.isSuccess) return;
    if (previous.current !== null && unread > previous.current && !location.pathname.startsWith(MESSAGES_PATH)) {
      toast.info(t("messaging.newFromPlayer"), {
        action: { label: t("messaging.open"), onClick: () => navigate(MESSAGES_PATH) },
      });
    }
    previous.current = unread;
  }, [unread, inbox.isSuccess, location.pathname, navigate, t]);

  return enabled ? unread : 0;
}
