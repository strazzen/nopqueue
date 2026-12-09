import i18n from "@/i18n";
import { apiFetch, apiFetchBlob } from "@/lib/api-client";

// Club-staff side of the Documents module. Players upload their documents in the app;
// the club says which types it requires or accepts and checks them. The club only
// sees linked players' documents of the types it asks for.

export type DocumentType = "MedicalCertificate" | "CompetitiveMedicalCertificate" | "IdentityDocument" | "Other";
export type DocumentRequirementLevel = "NotRequested" | "Optional" | "Required";
export type DocumentReviewStatus = "Pending" | "Approved" | "Rejected";
export type DocumentComplianceState = "Missing" | "Expired" | "Rejected" | "Pending" | "Approved";

export type DocumentRequirementDto = { type: DocumentType; level: DocumentRequirementLevel };

export type ClubDocumentDto = {
  id: string;
  playerId: string;
  playerName: string;
  type: DocumentType;
  level: DocumentRequirementLevel;
  expiresOn?: string | null;
  isExpired: boolean;
  fileName: string;
  contentType: string;
  sizeBytes: number;
  uploadedAtUtc: string;
  status: DocumentReviewStatus;
  reason?: string | null;
  reviewedBy?: string | null;
  reviewedAtUtc?: string | null;
};

export type RequirementStatusDto = {
  type: DocumentType;
  level: DocumentRequirementLevel;
  state: DocumentComplianceState;
  documentId?: string | null;
  expiresOn?: string | null;
  reason?: string | null;
  blocks: boolean;
};

export type ClubPlayerDocumentsDto = {
  playerId: string;
  documents: ClubDocumentDto[];
  requirements: RequirementStatusDto[];
  isBlocked: boolean;
};

export const DOCUMENT_PERMISSIONS = {
  requirementsView: "Permissions.Documents.Requirements.View",
  requirementsManage: "Permissions.Documents.Requirements.Manage",
  playersView: "Permissions.Documents.Players.View",
  playersManage: "Permissions.Documents.Players.Manage",
} as const;

export const documentTypeLabel = (type: DocumentType): string => i18n.t(`documents.types.${type}`);
export const requirementLevelLabel = (level: DocumentRequirementLevel): string => i18n.t(`documents.levels.${level}`);
export const complianceLabel = (state: DocumentComplianceState): string => i18n.t(`documents.states.${state}`);

export function getDocumentRequirements(): Promise<DocumentRequirementDto[]> {
  return apiFetch<DocumentRequirementDto[]>("/api/v1/documents/requirements");
}

export async function setDocumentRequirements(requirements: DocumentRequirementDto[]): Promise<void> {
  await apiFetch<void>("/api/v1/documents/requirements", {
    method: "PUT",
    body: JSON.stringify({ requirements }),
  });
}

export function listDocumentsToReview(): Promise<ClubDocumentDto[]> {
  return apiFetch<ClubDocumentDto[]>("/api/v1/documents/to-review");
}

export function getPlayerDocuments(playerId: string): Promise<ClubPlayerDocumentsDto> {
  return apiFetch<ClubPlayerDocumentsDto>(`/api/v1/documents/players/${encodeURIComponent(playerId)}`);
}

export async function reviewDocument(documentId: string, approved: boolean, reason?: string): Promise<void> {
  await apiFetch<void>(`/api/v1/documents/${encodeURIComponent(documentId)}/review`, {
    method: "PUT",
    body: JSON.stringify({ approved, reason: reason?.trim() || null }),
  });
}

/** Opens the file in a new tab (PDF viewer or image); the endpoint needs the token, hence the Blob. */
export async function openDocumentFile(documentId: string): Promise<void> {
  // Opened before the download so the browser does not block it as a popup.
  const tab = window.open("", "_blank");
  try {
    const blob = await apiFetchBlob(`/api/v1/documents/${encodeURIComponent(documentId)}/file`);
    const url = URL.createObjectURL(blob);
    if (tab) tab.location.href = url;
    else window.location.assign(url);
    window.setTimeout(() => URL.revokeObjectURL(url), 60_000);
  } catch (err) {
    tab?.close();
    throw err;
  }
}
