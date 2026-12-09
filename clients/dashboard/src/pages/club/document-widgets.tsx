import { useState, type FormEvent } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { Check, FileText, X } from "lucide-react";
import { useTranslation } from "react-i18next";
import { toast } from "sonner";
import {
  complianceLabel,
  documentTypeLabel,
  getPlayerDocuments,
  openDocumentFile,
  reviewDocument,
  type ClubDocumentDto,
  type DocumentComplianceState,
} from "@/api/documents";
import { useCanReviewDocuments } from "@/hooks/use-document-permissions";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import {
  Dialog,
  DialogBody,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import { Input } from "@/components/ui/input";
import { describe, formatDate } from "@/lib/list-helpers";

const stateVariant: Record<DocumentComplianceState, "success" | "warning" | "danger" | "info"> = {
  Approved: "success",
  Pending: "info",
  Missing: "danger",
  Expired: "danger",
  Rejected: "danger",
};

export function ComplianceBadge({ state, optional }: { state: DocumentComplianceState; optional?: boolean }) {
  // A missing optional document is only information, not a problem.
  const variant = optional && state === "Missing" ? "outline" : stateVariant[state];
  return <Badge variant={variant}>{complianceLabel(state)}</Badge>;
}

/** Open, approve and reject one document; rejecting asks for an optional reason the player sees. */
export function DocumentActions({ document, onReviewed }: { document: ClubDocumentDto; onReviewed?: () => void }) {
  const { t } = useTranslation();
  const { canReview } = useCanReviewDocuments();
  const queryClient = useQueryClient();
  const [rejecting, setRejecting] = useState(false);
  const [reason, setReason] = useState("");

  const mutation = useMutation({
    mutationFn: (arg: { approved: boolean; reason?: string }) => reviewDocument(document.id, arg.approved, arg.reason),
    onSuccess: (_, arg) => {
      toast.success(arg.approved ? t("documents.toastApproved") : t("documents.toastRejected"));
      setRejecting(false);
      setReason("");
      void queryClient.invalidateQueries({ queryKey: ["documents"] });
      onReviewed?.();
    },
    onError: (err) => toast.error(t("club.saveFailed"), { description: describe(err) }),
  });

  const open = () => openDocumentFile(document.id).catch((err) => toast.error(t("documents.openFailed"), { description: describe(err) }));
  const submitReject = (e: FormEvent<HTMLFormElement>) => {
    e.preventDefault();
    mutation.mutate({ approved: false, reason });
  };

  return (
    <div className="flex flex-wrap items-center gap-1.5">
      <Button type="button" size="sm" variant="outline" onClick={() => void open()}>
        <FileText className="size-3.5" /> {t("documents.open")}
      </Button>
      {canReview && document.status !== "Approved" && (
        <Button type="button" size="sm" disabled={mutation.isPending} onClick={() => mutation.mutate({ approved: true })}>
          <Check className="size-3.5" /> {t("documents.approve")}
        </Button>
      )}
      {canReview && document.status !== "Rejected" && (
        <Button type="button" size="sm" variant="ghost" disabled={mutation.isPending} onClick={() => setRejecting(true)}>
          <X className="size-3.5" /> {t("documents.reject")}
        </Button>
      )}

      <Dialog open={rejecting} onOpenChange={(o) => !o && setRejecting(false)}>
        <DialogContent className="!max-w-md">
          <form onSubmit={submitReject}>
            <DialogHeader>
              <DialogTitle>{t("documents.rejectTitle")}</DialogTitle>
              <DialogDescription>
                {document.playerName} · {documentTypeLabel(document.type)}
              </DialogDescription>
            </DialogHeader>
            <DialogBody>
              <Input
                aria-label={t("documents.rejectReason")}
                placeholder={t("documents.rejectReason")}
                value={reason}
                maxLength={300}
                onChange={(e) => setReason(e.target.value)}
                autoFocus
              />
            </DialogBody>
            <DialogFooter>
              <Button type="button" variant="outline" onClick={() => setRejecting(false)}>
                {t("common.cancel")}
              </Button>
              <Button type="submit" variant="destructive" disabled={mutation.isPending}>
                {t("documents.reject")}
              </Button>
            </DialogFooter>
          </form>
        </DialogContent>
      </Dialog>
    </div>
  );
}

/** Type, expiry, file and the club's decision of a document, on one line. */
export function DocumentSummary({ document, showPlayer, compact }: { document: ClubDocumentDto; showPlayer?: boolean; compact?: boolean }) {
  const { t } = useTranslation();
  return (
    <div className="min-w-0 flex-1 space-y-0.5 text-[12.5px]">
      {/* compact: under a requirement line, which already shows type, level and state */}
      {!compact && <div className="flex flex-wrap items-center gap-2">
        {showPlayer && <span className="font-semibold">{document.playerName}</span>}
        <span className={showPlayer ? "text-[var(--color-muted-foreground)]" : "font-medium"}>{documentTypeLabel(document.type)}</span>
        {document.level === "Required" && <Badge variant="brand">{t("documents.levels.Required")}</Badge>}
        {document.status === "Approved" && <Badge variant="success">{t("documents.reviewStatus.Approved")}</Badge>}
        {document.status === "Rejected" && <Badge variant="danger">{t("documents.reviewStatus.Rejected")}</Badge>}
        {document.isExpired && <Badge variant="danger">{t("documents.states.Expired")}</Badge>}
      </div>}
      <p className="text-[var(--color-muted-foreground)]">
        {document.expiresOn ? t("documents.expiresOn", { date: formatDate(document.expiresOn) }) : t("documents.noExpiry")}
        {" · "}
        {document.fileName}
        {" · "}
        {t("documents.uploadedOn", { date: formatDate(document.uploadedAtUtc) })}
      </p>
      {document.status === "Rejected" && document.reason && (
        <p className="text-[var(--color-destructive)]">{t("documents.reasonShown", { reason: document.reason })}</p>
      )}
      {document.reviewedBy && document.reviewedAtUtc && (
        <p className="text-[11px] text-[var(--color-muted-foreground)]">
          {t("documents.reviewedBy", { name: document.reviewedBy, date: formatDate(document.reviewedAtUtc) })}
        </p>
      )}
    </div>
  );
}

/** In the player's card: where they stand with each document the club asks for, and the documents themselves. */
export function PlayerDocumentsSection({ playerId }: { playerId: string }) {
  const { t } = useTranslation();
  const query = useQuery({
    queryKey: ["documents", "players", playerId],
    queryFn: () => getPlayerDocuments(playerId),
  });
  const data = query.data;
  if (data && data.requirements.length === 0) return null; // the club asks for no documents

  return (
    <section className="space-y-1.5">
      <h3 className="text-[12px] font-semibold uppercase tracking-wider text-[var(--color-muted-foreground)]">
        {t("documents.playerSection")}
      </h3>
      {query.isError && <p role="alert" className="text-[12.5px] text-[var(--color-destructive)]">{describe(query.error)}</p>}
      {data && (
        <>
          {data.isBlocked && (
            <p className="text-[12.5px] text-[var(--color-destructive)]">{t("documents.playerBlocked")}</p>
          )}
          <ul className="divide-y divide-[var(--color-border)] rounded-lg border border-[var(--color-border)]">
            {data.requirements.map((r) => {
              const document = data.documents.find((d) => d.id === r.documentId);
              return (
                <li key={r.type} className="space-y-2 px-3 py-2">
                  <div className="flex items-center gap-2 text-[12.5px]">
                    <span className="min-w-0 flex-1 font-medium">{documentTypeLabel(r.type)}</span>
                    <span className="text-[11px] text-[var(--color-muted-foreground)]">{t(`documents.levels.${r.level}`)}</span>
                    <ComplianceBadge state={r.state} optional={r.level === "Optional"} />
                  </div>
                  {document && (
                    <div className="flex flex-wrap items-start gap-2">
                      <DocumentSummary document={document} compact />
                      <DocumentActions document={document} />
                    </div>
                  )}
                </li>
              );
            })}
          </ul>
        </>
      )}
    </section>
  );
}
