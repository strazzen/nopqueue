import { useEffect, useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { FileCheck } from "lucide-react";
import { useTranslation } from "react-i18next";
import { toast } from "sonner";
import {
  DOCUMENT_PERMISSIONS,
  documentTypeLabel,
  getDocumentRequirements,
  listDocumentsToReview,
  setDocumentRequirements,
  type DocumentRequirementDto,
  type DocumentRequirementLevel,
} from "@/api/documents";
import { useAuth } from "@/auth/use-auth";
import { Button } from "@/components/ui/button";
import { EntityPageHeader } from "@/components/list";
import { describe } from "@/lib/list-helpers";
import { selectClass } from "@/pages/courts/court-utils";
import { SectionCard } from "@/pages/courts/shared";
import { DocumentActions, DocumentSummary } from "./document-widgets";

const LEVELS: DocumentRequirementLevel[] = ["NotRequested", "Optional", "Required"];

/** Players' documents: those still to check, and which documents the club asks for. */
export function DocumentsPage() {
  const { t } = useTranslation();
  const { user } = useAuth();
  const perms = user?.permissions ?? [];

  return (
    <div className="space-y-4 sm:space-y-6">
      <EntityPageHeader icon={FileCheck} title={t("documents.title")} description={t("documents.description")} />
      {perms.includes(DOCUMENT_PERMISSIONS.playersView) && <ToReview />}
      {perms.includes(DOCUMENT_PERMISSIONS.requirementsView) && (
        <Requirements canManage={perms.includes(DOCUMENT_PERMISSIONS.requirementsManage)} />
      )}
    </div>
  );
}

function ToReview() {
  const { t } = useTranslation();
  const query = useQuery({ queryKey: ["documents", "to-review"], queryFn: listDocumentsToReview });
  const items = query.data ?? [];

  return (
    <SectionCard title={t("documents.toReviewTitle")} description={t("documents.toReviewDescription")}>
      {query.isLoading && <p className="text-[13px] text-[var(--color-muted-foreground)]">{t("club.loading")}</p>}
      {query.isError && <p role="alert" className="text-[13px] text-[var(--color-destructive)]">{describe(query.error)}</p>}
      {query.isSuccess && items.length === 0 && (
        <p className="text-[13px] text-[var(--color-muted-foreground)]">{t("documents.toReviewEmpty")}</p>
      )}
      {items.length > 0 && (
        <ul className="divide-y divide-[var(--color-border)] rounded-lg border border-[var(--color-border)]">
          {items.map((d) => (
            <li key={d.id} className="flex flex-wrap items-start gap-3 px-3 py-2.5">
              <DocumentSummary document={d} showPlayer />
              <DocumentActions document={d} />
            </li>
          ))}
        </ul>
      )}
    </SectionCard>
  );
}

function Requirements({ canManage }: { canManage: boolean }) {
  const { t } = useTranslation();
  const queryClient = useQueryClient();
  const query = useQuery({ queryKey: ["documents", "requirements"], queryFn: getDocumentRequirements });
  const [form, setForm] = useState<DocumentRequirementDto[] | null>(null);

  useEffect(() => {
    if (query.data) setForm(query.data);
  }, [query.data]);

  const mutation = useMutation({
    mutationFn: (requirements: DocumentRequirementDto[]) => setDocumentRequirements(requirements),
    onSuccess: () => {
      toast.success(t("documents.toastRequirementsSaved"));
      void queryClient.invalidateQueries({ queryKey: ["documents"] });
    },
    onError: (err) => toast.error(t("club.saveFailed"), { description: describe(err) }),
  });

  const dirty = !!form && !!query.data && JSON.stringify(form) !== JSON.stringify(query.data);
  const setLevel = (index: number, level: DocumentRequirementLevel) =>
    setForm((f) => (f ? f.map((r, i) => (i === index ? { ...r, level } : r)) : f));

  return (
    <SectionCard title={t("documents.requirementsTitle")} description={t("documents.requirementsDescription")}>
      {!form ? (
        <p className="text-[13px] text-[var(--color-muted-foreground)]">{t("club.loading")}</p>
      ) : (
        <div className="space-y-4">
          <ul className="divide-y divide-[var(--color-border)] rounded-lg border border-[var(--color-border)]">
            {form.map((r, i) => (
              <li key={r.type} className="flex flex-wrap items-center gap-3 px-3 py-2.5">
                <label htmlFor={`req-${r.type}`} className="min-w-0 flex-1 text-[13px] font-medium">
                  {documentTypeLabel(r.type)}
                </label>
                <select
                  id={`req-${r.type}`}
                  className={`${selectClass} w-48`}
                  value={r.level}
                  disabled={!canManage || mutation.isPending}
                  onChange={(e) => setLevel(i, e.target.value as DocumentRequirementLevel)}
                >
                  {LEVELS.map((l) => (
                    <option key={l} value={l}>
                      {t(`documents.levels.${l}`)}
                    </option>
                  ))}
                </select>
              </li>
            ))}
          </ul>
          <p className="text-[12px] text-[var(--color-muted-foreground)]">{t("documents.requirementsHint")}</p>
          {canManage && (
            <div className="flex gap-2">
              <Button type="button" disabled={!dirty || mutation.isPending} onClick={() => form && mutation.mutate(form)}>
                {mutation.isPending ? t("common.saving") : t("common.saveChanges")}
              </Button>
              {dirty && (
                <Button type="button" variant="ghost" onClick={() => query.data && setForm(query.data)}>
                  {t("club.schedule.discard")}
                </Button>
              )}
            </div>
          )}
        </div>
      )}
      {query.isError && <p role="alert" className="mt-2 text-[13px] text-[var(--color-destructive)]">{describe(query.error)}</p>}
    </SectionCard>
  );
}
