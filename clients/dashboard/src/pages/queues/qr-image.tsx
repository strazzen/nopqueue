import { useEffect, useState } from "react";
import QRCode from "qrcode";
import { cn } from "@/lib/cn";

/**
 * The QR code of a link as inline SVG (sharp at any print size). Error correction "Q": a poster
 * scratched or partly covered still scans. Always black on white, whatever the theme.
 */
export function QrImage({ value, label, className }: { value: string; label: string; className?: string }) {
  const [svg, setSvg] = useState<string | null>(null);

  useEffect(() => {
    let cancelled = false;
    void QRCode.toString(value, { type: "svg", margin: 2, errorCorrectionLevel: "Q", color: { dark: "#000000", light: "#ffffff" } })
      .then((markup) => {
        if (!cancelled) setSvg(markup);
      });
    return () => {
      cancelled = true;
    };
  }, [value]);

  return (
    <div
      role="img"
      aria-label={label}
      className={cn("aspect-square bg-white [&>svg]:block [&>svg]:size-full", className)}
      // The markup comes from the qrcode library for a URL we build ourselves.
      dangerouslySetInnerHTML={svg ? { __html: svg } : undefined}
    />
  );
}
