import { DOCUMENT_PERMISSIONS } from "@/api/documents";
import { useAuth } from "@/auth/use-auth";

/** Whether the staff member sees players' documents and can approve or reject them. */
export function useCanReviewDocuments(): { canView: boolean; canReview: boolean } {
  const { user } = useAuth();
  const perms = user?.permissions ?? [];
  return {
    canView: perms.includes(DOCUMENT_PERMISSIONS.playersView),
    canReview: perms.includes(DOCUMENT_PERMISSIONS.playersManage),
  };
}
