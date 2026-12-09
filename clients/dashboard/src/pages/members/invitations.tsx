import { useState, type FormEvent } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { MailPlus, Send, X } from "lucide-react";
import { useTranslation } from "react-i18next";
import { toast } from "sonner";
import {
  cancelInvitation,
  invitePlayer,
  listClubInvitations,
  type ClubInvitationDto,
  type InvitationStatus,
} from "@/api/members";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { EntityEmpty, EntityFilterPill, EntityPageHeader, EntityStatusBadge, type EntityStatusTone } from "@/components/list";
import { describe, formatDate, formatRelative } from "@/lib/list-helpers";
import { SectionCard } from "@/pages/courts/shared";

type StatusFilter = "all" | InvitationStatus;

const STATUS_TONE: Record<InvitationStatus, EntityStatusTone> = {
  Pending: "info",
  Accepted: "success",
  Declined: "warning",
  Cancelled: "default",
};

export function InvitationsPage() {
  const { t } = useTranslation();
  const queryClient = useQueryClient();
  const [email, setEmail] = useState("");
  const [filter, setFilter] = useState<StatusFilter>("Pending");

  const query = useQuery({
    queryKey: ["members", "invitations", { filter }],
    queryFn: () => listClubInvitations(filter === "all" ? undefined : filter),
  });

  const inviteMutation = useMutation({
    mutationFn: (address: string) => invitePlayer(address),
    onSuccess: (_id, address) => {
      toast.success(t("members.invitations.toastSent"), { description: address });
      setEmail("");
      void queryClient.invalidateQueries({ queryKey: ["members", "invitations"] });
    },
    onError: (err) => toast.error(t("members.invitations.inviteFailed"), { description: describe(err) }),
  });

  const cancelMutation = useMutation({
    mutationFn: (invitationId: string) => cancelInvitation(invitationId),
    onSuccess: () => {
      toast.success(t("members.invitations.toastWithdrawn"));
      void queryClient.invalidateQueries({ queryKey: ["members", "invitations"] });
    },
    onError: (err) => toast.error(t("members.invitations.withdrawFailed"), { description: describe(err) }),
  });

  const trimmed = email.trim();
  const onInvite = (e: FormEvent<HTMLFormElement>) => {
    e.preventDefault();
    if (trimmed) inviteMutation.mutate(trimmed);
  };

  const invitations: ClubInvitationDto[] = query.data ?? [];

  return (
    <div className="space-y-4 sm:space-y-6">
      <EntityPageHeader
        icon={MailPlus}
        title={t("members.invitations.title")}
        description={t("members.invitations.description")}
      />

      <SectionCard title={t("members.invitations.inviteTitle")} description={t("members.invitations.inviteDescription")}>
        <form onSubmit={onInvite} className="flex flex-col gap-2 sm:flex-row">
          <Input
            type="email"
            aria-label={t("members.invitations.playerEmail")}
            placeholder={t("members.invitations.emailPlaceholder")}
            value={email}
            onChange={(e) => setEmail(e.target.value)}
            maxLength={256}
            className="sm:max-w-sm"
          />
          <Button type="submit" disabled={!trimmed || inviteMutation.isPending}>
            <Send />
            {inviteMutation.isPending ? t("members.invitations.sending") : t("members.invitations.send")}
          </Button>
        </form>
      </SectionCard>

      <SectionCard
        title={t("members.invitations.sentTitle")}
        actions={
          <EntityFilterPill<StatusFilter>
            label={t("members.invitations.status")}
            value={filter}
            onChange={setFilter}
            options={[
              { value: "Pending", label: t("members.invitations.statuses.Pending") },
              { value: "Accepted", label: t("members.invitations.statuses.Accepted") },
              { value: "all", label: t("common.all") },
            ]}
          />
        }
      >
        {query.isLoading ? (
          <p className="text-[13px] text-[var(--color-muted-foreground)]">{t("members.loading")}</p>
        ) : invitations.length === 0 ? (
          <EntityEmpty icon={MailPlus} title={t("members.invitations.emptyTitle")} body={t("members.invitations.emptyBody")} />
        ) : (
          <ul className="divide-y divide-[var(--color-border)]">
            {invitations.map((inv) => (
              <li key={inv.invitationId} className="flex items-center gap-3 py-2.5">
                <div className="min-w-0 flex-1">
                  <div className="flex flex-wrap items-center gap-2">
                    <span className="truncate text-[13.5px] font-medium">{inv.email}</span>
                    <EntityStatusBadge tone={STATUS_TONE[inv.status]}>{t(`members.invitations.statuses.${inv.status}`)}</EntityStatusBadge>
                  </div>
                  <div className="mt-0.5 text-[12px] text-[var(--color-muted-foreground)]">
                    {t("members.invitations.sentOn", { date: formatDate(inv.createdAtUtc), relative: formatRelative(inv.createdAtUtc) })}
                    {inv.respondedAtUtc && ` · ${t("members.invitations.answeredOn", { date: formatDate(inv.respondedAtUtc) })}`}
                  </div>
                </div>
                {inv.status === "Pending" && (
                  <button
                    type="button"
                    aria-label={t("members.invitations.withdrawAria", { email: inv.email })}
                    disabled={cancelMutation.isPending}
                    onClick={() => cancelMutation.mutate(inv.invitationId)}
                    className="grid size-7 cursor-pointer place-items-center rounded-md text-[var(--color-muted-foreground)] hover:bg-[var(--color-muted)] hover:text-[var(--color-destructive)]"
                  >
                    <X className="size-3.5" />
                  </button>
                )}
              </li>
            ))}
          </ul>
        )}
        {query.isError && (
          <p role="alert" className="mt-2 text-[13px] text-[var(--color-destructive)]">
            {describe(query.error)}
          </p>
        )}
      </SectionCard>
    </div>
  );
}
