import { useQuery } from "@tanstack/react-query";
import { ArrowLeft, Printer } from "lucide-react";
import { useTranslation } from "react-i18next";
import { Link, useParams } from "react-router-dom";
import { listSites, qrPageUrl } from "@/api/queues";
import { Button, buttonVariants } from "@/components/ui/button";
import { cn } from "@/lib/cn";
import { QrImage } from "./qr-image";

/**
 * The poster of a site's QR code, laid out for an A4 sheet: no app shell, a toolbar that does not
 * print. Always black on white so it prints the same with any theme.
 */
export function QrPosterPage() {
  const { t } = useTranslation();
  const { siteId } = useParams();
  const sites = useQuery({ queryKey: ["queues", "sites"], queryFn: listSites });
  const site = sites.data?.find((s) => s.id === siteId);
  const url = site?.qrEnabled && site.qrCode ? qrPageUrl(site.qrCode) : null;

  return (
    <div className="min-h-screen bg-white text-black">
      <style>{"@page { size: A4 portrait; margin: 12mm; }"}</style>
      <div className="flex items-center justify-between gap-2 border-b border-neutral-200 p-3 print:hidden">
        <Link to="/queues/qr" className={cn(buttonVariants({ variant: "ghost", size: "sm" }), "gap-1.5")}>
          <ArrowLeft className="size-4" />
          {t("qr.posterBack")}
        </Link>
        <Button size="sm" className="gap-1.5" disabled={!url} onClick={() => window.print()}>
          <Printer className="size-4" />
          {t("qr.print")}
        </Button>
      </div>

      {sites.isPending ? null : !site || !url ? (
        <p className="p-8 text-center">{t("qr.page.inactive")}</p>
      ) : (
        <main className="mx-auto flex max-w-[180mm] flex-col items-center px-6 py-10 text-center print:py-0">
          <p className="text-2xl font-semibold">{site.name}</p>
          <h1 className="mt-6 text-5xl font-bold leading-tight">{t("qr.posterHeadline")}</h1>
          <QrImage value={url} label={`QR ${site.name}`} className="mt-10 w-[120mm] max-w-full" />
          <p className="mt-10 text-2xl leading-snug">{t("qr.posterSteps")}</p>
          <p className="mt-6 text-lg leading-snug text-neutral-600">{t("qr.posterNote")}</p>
          <p className="mt-8 break-all font-mono text-sm text-neutral-500">{url}</p>
        </main>
      )}
    </div>
  );
}
