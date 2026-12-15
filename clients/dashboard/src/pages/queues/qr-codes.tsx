import { useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { Copy, MapPinOff, Printer, QrCode, RefreshCw } from "lucide-react";
import { useTranslation } from "react-i18next";
import { Link } from "react-router-dom";
import { toast } from "sonner";
import {
  issueSiteQrCode,
  listServices,
  listSites,
  qrPageUrl,
  setServiceAllowQr,
  setSiteQr,
  type QueueServiceDto,
  type SiteDto,
} from "@/api/queues";
import { useAuth } from "@/auth/use-auth";
import { EntityPageHeader } from "@/components/list";
import { Button, buttonVariants } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import {
  Dialog,
  DialogBody,
  DialogClose,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import { Skeleton } from "@/components/ui/skeleton";
import { Switch } from "@/components/ui/switch";
import { cn } from "@/lib/cn";
import { QrImage } from "./qr-image";

const QUEUES_SETUP_MANAGE = "Permissions.Queues.Setup.Manage";

function errorText(error: unknown): string {
  return error instanceof Error ? error.message : String(error);
}

export function QrCodesPage() {
  const { t } = useTranslation();
  const sites = useQuery({ queryKey: ["queues", "sites"], queryFn: listSites });

  return (
    <div className="space-y-4 sm:space-y-6">
      <EntityPageHeader icon={QrCode} title={t("qr.title")} total={null} description={t("qr.description")} />
      {sites.isPending ? (
        <Skeleton className="h-64 w-full rounded-xl" />
      ) : sites.isError ? (
        <p className="text-sm text-[var(--color-destructive)]">{errorText(sites.error)}</p>
      ) : sites.data.length === 0 ? (
        <p className="text-sm text-[var(--color-muted-foreground)]">{t("qr.noSites")}</p>
      ) : (
        sites.data.map((site) => <SiteQrCard key={site.id} site={site} />)
      )}
    </div>
  );
}

function SiteQrCard({ site }: { site: SiteDto }) {
  const { t } = useTranslation();
  const { user } = useAuth();
  const canManage = (user?.permissions ?? []).includes(QUEUES_SETUP_MANAGE);
  const queryClient = useQueryClient();
  const [confirmNewCode, setConfirmNewCode] = useState(false);
  const hasLocation = site.latitude != null && site.longitude != null;

  const services = useQuery({ queryKey: ["queues", "services", site.id], queryFn: () => listServices(site.id) });

  const updateSite = (updated: SiteDto) =>
    queryClient.setQueryData<SiteDto[]>(["queues", "sites"], (list) => list?.map((s) => (s.id === updated.id ? updated : s)));

  const toggle = useMutation({
    mutationFn: (enabled: boolean) => setSiteQr(site.id, enabled),
    onSuccess: (updated) => updateSite(updated),
    onError: (error) => toast.error(errorText(error)),
  });

  const newCode = useMutation({
    mutationFn: () => issueSiteQrCode(site.id),
    onSuccess: (updated) => {
      updateSite(updated);
      setConfirmNewCode(false);
      toast.success(t("qr.newCodeDone"));
    },
    onError: (error) => toast.error(errorText(error)),
  });

  const allowQr = useMutation({
    mutationFn: ({ service, allow }: { service: QueueServiceDto; allow: boolean }) => setServiceAllowQr(service, allow),
    onSuccess: () => void queryClient.invalidateQueries({ queryKey: ["queues", "services", site.id] }),
    onError: (error) => toast.error(errorText(error)),
  });

  const url = site.qrCode ? qrPageUrl(site.qrCode) : null;
  const anyQrService = services.data?.some((s) => s.isActive && s.allowQr) ?? false;

  const copy = async () => {
    if (!url) return;
    await navigator.clipboard.writeText(url);
    toast.success(t("qr.copied"));
  };

  return (
    <Card className="p-4 sm:p-6">
      <div className="flex flex-col gap-6 md:flex-row">
        <div className="flex w-full shrink-0 flex-col items-center gap-3 md:w-56">
          {url && site.qrEnabled ? (
            <QrImage value={url} label={`QR ${site.name}`} className="w-48 rounded-lg border border-[var(--color-border)]" />
          ) : (
            <div className="flex aspect-square w-48 items-center justify-center rounded-lg border border-dashed border-[var(--color-border)] text-[var(--color-muted-foreground)]">
              <QrCode className="size-12 opacity-40" />
            </div>
          )}
          {url && site.qrEnabled && (
            <div className="flex w-full flex-col gap-2">
              <Link
                to={`/queues/qr/${site.id}/print`}
                className={cn(buttonVariants({ size: "sm" }), "w-full gap-1.5")}
              >
                <Printer className="size-4" />
                {t("qr.print")}
              </Link>
              <Button variant="outline" size="sm" className="w-full gap-1.5" onClick={() => void copy()}>
                <Copy className="size-4" />
                {t("qr.copy")}
              </Button>
            </div>
          )}
        </div>

        <div className="min-w-0 flex-1 space-y-4">
          <div className="flex flex-wrap items-start justify-between gap-3">
            <div className="min-w-0">
              <h2 className="text-lg font-semibold">{site.name}</h2>
              {(site.address || site.city) && (
                <p className="text-sm text-[var(--color-muted-foreground)]">
                  {[site.address, site.city].filter(Boolean).join(", ")}
                </p>
              )}
            </div>
            <label className="flex items-center gap-2 text-sm font-medium">
              <Switch
                checked={site.qrEnabled}
                disabled={!canManage || toggle.isPending || (!hasLocation && !site.qrEnabled)}
                onCheckedChange={(enabled) => toggle.mutate(enabled)}
                aria-label={site.qrEnabled ? t("qr.enabled") : t("qr.disabled")}
              />
              {site.qrEnabled ? t("qr.enabled") : t("qr.disabled")}
            </label>
          </div>

          {!hasLocation && (
            <p className="flex items-center gap-2 text-sm text-[var(--color-muted-foreground)]">
              <MapPinOff className="size-4 shrink-0" />
              {t("qr.needsLocation")}
            </p>
          )}

          {url && site.qrEnabled && (
            <p className="break-all rounded-md bg-[var(--color-muted)] px-3 py-2 font-mono text-xs" data-testid="qr-url">
              {url}
            </p>
          )}

          <div>
            <h3 className="mb-2 text-sm font-semibold">{t("qr.services")}</h3>
            {services.isPending ? (
              <Skeleton className="h-16 w-full" />
            ) : services.isError ? (
              <p className="text-sm text-[var(--color-destructive)]">{errorText(services.error)}</p>
            ) : services.data.length === 0 ? (
              <p className="text-sm text-[var(--color-muted-foreground)]">{t("qr.noServices")}</p>
            ) : (
              <ul className="divide-y divide-[var(--color-border)] rounded-lg border border-[var(--color-border)]">
                {services.data.map((service) => (
                  <li key={service.id} className="flex items-center justify-between gap-3 px-3 py-2">
                    <span className={cn("min-w-0 truncate text-sm", !service.isActive && "opacity-50")}>
                      <span className="mr-2 font-mono font-semibold">{service.code}</span>
                      {service.name}
                    </span>
                    <Switch
                      checked={service.allowQr}
                      disabled={!canManage || !service.isActive || allowQr.isPending}
                      onCheckedChange={(allow) => allowQr.mutate({ service, allow })}
                      aria-label={`${t("qr.services")}: ${service.name}`}
                    />
                  </li>
                ))}
              </ul>
            )}
            {site.qrEnabled && services.data && !anyQrService && (
              <p className="mt-2 text-sm text-[var(--color-saffron)]">{t("qr.noQrServices")}</p>
            )}
          </div>

          {canManage && site.qrCode && (
            <Button variant="ghost" size="sm" className="gap-1.5" onClick={() => setConfirmNewCode(true)}>
              <RefreshCw className="size-4" />
              {t("qr.newCode")}
            </Button>
          )}
        </div>
      </div>

      <Dialog open={confirmNewCode} onOpenChange={setConfirmNewCode}>
        <DialogContent>
          <DialogHeader>
            <DialogTitle>{t("qr.newCodeTitle")}</DialogTitle>
            <DialogDescription>{site.name}</DialogDescription>
          </DialogHeader>
          <DialogBody>
            <p className="text-sm">{t("qr.newCodeText")}</p>
          </DialogBody>
          <DialogFooter>
            <DialogClose asChild>
              <Button variant="outline">{t("qr.cancel")}</Button>
            </DialogClose>
            <Button variant="destructive" disabled={newCode.isPending} onClick={() => newCode.mutate()}>
              {t("qr.newCodeConfirm")}
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>
    </Card>
  );
}
