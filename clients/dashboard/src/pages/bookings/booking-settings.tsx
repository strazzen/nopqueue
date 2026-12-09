import { useEffect, useState, type FormEvent } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { SlidersHorizontal } from "lucide-react";
import { useTranslation } from "react-i18next";
import { toast } from "sonner";
import { getBookingSettings, updateBookingSettings, type BookingSettingsDto } from "@/api/bookings";
import { useAuth } from "@/auth/use-auth";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { EntityPageHeader, Field } from "@/components/list";
import { describe } from "@/lib/list-helpers";
import { SectionCard } from "@/pages/courts/shared";

const MANAGE_PERMISSION = "Permissions.Bookings.Settings.Manage";

type FormState = { timeZoneId: string; cancellation: string; advance: string; openMatch: string; resultConfirmation: string };

const toForm = (s: BookingSettingsDto): FormState => ({
  timeZoneId: s.timeZoneId,
  cancellation: String(s.cancellationDeadlineHours),
  advance: String(s.advanceBookingDays),
  openMatch: String(s.openMatchDeadlineHours),
  resultConfirmation: String(s.resultConfirmationHours),
});

/** The club's booking rules: deadlines, advance window and the club's time zone. */
export function BookingSettingsPage() {
  const { t } = useTranslation();
  const { user } = useAuth();
  const canManage = (user?.permissions ?? []).includes(MANAGE_PERMISSION);
  const queryClient = useQueryClient();

  const query = useQuery({ queryKey: ["bookings", "settings"], queryFn: getBookingSettings });
  const [form, setForm] = useState<FormState | null>(null);

  useEffect(() => {
    if (query.data) setForm(toForm(query.data));
  }, [query.data]);

  const mutation = useMutation({
    mutationFn: (settings: BookingSettingsDto) => updateBookingSettings(settings),
    onSuccess: () => {
      toast.success(t("bookings.settings.toastSaved"));
      void queryClient.invalidateQueries({ queryKey: ["bookings"] });
    },
    onError: (err) => toast.error(t("club.saveFailed"), { description: describe(err) }),
  });

  const asInt = (v: string) => (/^\d+$/.test(v.trim()) ? Number.parseInt(v, 10) : Number.NaN);
  const values = form && {
    timeZoneId: form.timeZoneId.trim(),
    cancellationDeadlineHours: asInt(form.cancellation),
    advanceBookingDays: asInt(form.advance),
    openMatchDeadlineHours: asInt(form.openMatch),
    resultConfirmationHours: asInt(form.resultConfirmation),
  };
  const valid =
    !!values &&
    values.timeZoneId.length > 0 &&
    values.cancellationDeadlineHours >= 0 && values.cancellationDeadlineHours <= 168 &&
    values.advanceBookingDays >= 0 && values.advanceBookingDays <= 365 &&
    values.openMatchDeadlineHours >= 0 && values.openMatchDeadlineHours <= 168 &&
    values.resultConfirmationHours >= 1 && values.resultConfirmationHours <= 168;
  const dirty = !!form && !!query.data && JSON.stringify(form) !== JSON.stringify(toForm(query.data));

  const onSubmit = (e: FormEvent<HTMLFormElement>) => {
    e.preventDefault();
    if (values && valid) mutation.mutate(values);
  };

  const set = (key: keyof FormState) => (e: React.ChangeEvent<HTMLInputElement>) =>
    setForm((f) => (f ? { ...f, [key]: e.target.value } : f));

  return (
    <div className="space-y-4 sm:space-y-6">
      <EntityPageHeader
        icon={SlidersHorizontal}
        title={t("bookings.settings.title")}
        description={t("bookings.settings.description")}
      />

      <SectionCard title={t("bookings.settings.rulesTitle")} description={t("bookings.settings.rulesDescription")}>
        {query.isLoading || !form ? (
          <p className="text-[13px] text-[var(--color-muted-foreground)]">{t("club.loading")}</p>
        ) : (
          <form onSubmit={onSubmit} className="space-y-4">
            <div className="grid gap-4 sm:grid-cols-2">
              <Field id="bs-cancel" label={t("bookings.settings.cancellation")} hint={t("bookings.settings.cancellationHint")}>
                <Input id="bs-cancel" inputMode="numeric" value={form.cancellation} onChange={set("cancellation")} disabled={!canManage} />
              </Field>
              <Field id="bs-advance" label={t("bookings.settings.advance")} hint={t("bookings.settings.advanceHint")}>
                <Input id="bs-advance" inputMode="numeric" value={form.advance} onChange={set("advance")} disabled={!canManage} />
              </Field>
              <Field id="bs-open" label={t("bookings.settings.openMatch")} hint={t("bookings.settings.openMatchHint")}>
                <Input id="bs-open" inputMode="numeric" value={form.openMatch} onChange={set("openMatch")} disabled={!canManage} />
              </Field>
              <Field id="bs-result" label={t("bookings.settings.resultConfirmation")} hint={t("bookings.settings.resultConfirmationHint")}>
                <Input id="bs-result" inputMode="numeric" value={form.resultConfirmation} onChange={set("resultConfirmation")} disabled={!canManage} />
              </Field>
              <Field id="bs-tz" label={t("bookings.settings.timeZone")} hint={t("bookings.settings.timeZoneHint")}>
                <Input id="bs-tz" value={form.timeZoneId} onChange={set("timeZoneId")} maxLength={64} disabled={!canManage} />
              </Field>
            </div>
            {!valid && <p className="text-[12px] text-[var(--color-destructive)]">{t("bookings.settings.invalid")}</p>}
            {canManage && (
              <div className="flex gap-2">
                <Button type="submit" disabled={!dirty || !valid || mutation.isPending}>
                  {mutation.isPending ? t("common.saving") : t("common.saveChanges")}
                </Button>
                {dirty && (
                  <Button type="button" variant="ghost" onClick={() => query.data && setForm(toForm(query.data))}>
                    {t("club.schedule.discard")}
                  </Button>
                )}
              </div>
            )}
          </form>
        )}
        {query.isError && (
          <p role="alert" className="mt-2 text-[13px] text-[var(--color-destructive)]">{describe(query.error)}</p>
        )}
      </SectionCard>
    </div>
  );
}
