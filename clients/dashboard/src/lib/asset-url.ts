import { env } from "@/env";

/**
 * Files served by the API (local storage in development: "/tenants/…") come back as server-relative
 * paths; make them absolute against the API origin. Absolute URLs (S3, YouTube) pass through.
 */
export function assetUrl(url: string | null | undefined): string | undefined {
  if (!url) return undefined;
  return url.startsWith("/") ? `${env.apiBase}${url}` : url;
}

/**
 * Local storage (no S3) presigns uploads as "local://upload/{token}": the API receives them on
 * /local-upload/{token}. S3 URLs pass through.
 */
export function uploadUrl(url: string): string {
  return url.startsWith("local://upload/") ? `${env.apiBase}/local-upload/${url.slice("local://upload/".length)}` : url;
}
