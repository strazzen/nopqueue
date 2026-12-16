import { useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { Copy, KeyRound, Plus, RadioTower, Trash2 } from "lucide-react";
import { useTranslation } from "react-i18next";
import { toast } from "sonner";
import {
  buttonUrl,
  createCounterButton,
  deleteCounterButton,
  listCounterButtons,
  listCounters,
  listSites,
  renewCounterButtonToken,
  type CounterButtonDto,
  type CounterButtonSecretDto,
} from "@/api/queues";
import { useAuth } from "@/auth/use-auth";
import { EntityPageHeader } from "@/components/list";
import { Button } from "@/components/ui/button";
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
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Skeleton } from "@/components/ui/skeleton";

const DEVICES_MANAGE = "Permissions.Queues.Devices.Manage";
const KEY = ["queues", "buttons"];

function errorText(error: unknown): string {
  return error instanceof Error ? error.message : String(error);
}

const when = (iso?: string | null) =>
  iso ? new Date(iso).toLocaleString([], { dateStyle: "short", timeStyle: "short" }) : null;

export function CallButtonsPage() {
  const { t } = useTranslation();
  const { user } = useAuth();
  const canManage = (user?.permissions ?? []).includes(DEVICES_MANAGE);
  const queryClient = useQueryClient();
  const buttons = useQuery({ queryKey: KEY, queryFn: listCounterButtons });
  const [creating, setCreating] = useState(false);
  const [secret, setSecret] = useState<CounterButtonSecretDto | null>(null);
  const [toDelete, setToDelete] = useState<CounterButtonDto | null>(null);
  const [toRenew, setToRenew] = useState<CounterButtonDto | null>(null);

  const refresh = () => queryClient.invalidateQueries({ queryKey: KEY });

  const renew = useMutation({
    mutationFn: (id: string) => renewCounterButtonToken(id),
    onSuccess: (result) => {
      setToRenew(null);
      setSecret(result);
    },
    onError: (error) => toast.error(errorText(error)),
    onSettled: refresh,
  });

  const remove = useMutation({
    mutationFn: (id: string) => deleteCounterButton(id),
    onSuccess: () => {
      setToDelete(null);
      toast.success(t("buttons.deleted"));
    },
    onError: (error) => toast.error(errorText(error)),
    onSettled: refresh,
  });

  return (
    <div className="space-y-4 sm:space-y-6">
      <EntityPageHeader
        icon={RadioTower}
        title={t("buttons.title")}
        total={buttons.data?.length ?? null}
        unitKey="buttons.unit"
        description={t("buttons.description")}
      >
        {canManage && (
          <Button onClick={() => setCreating(true)}>
            <Plus className="mr-1.5 h-4 w-4" />
            {t("buttons.add")}
          </Button>
        )}
      </EntityPageHeader>

      {buttons.isPending ? (
        <Skeleton className="h-40 w-full rounded-xl" />
      ) : buttons.isError ? (
        <p className="text-sm text-[var(--color-destructive)]">{errorText(buttons.error)}</p>
      ) : buttons.data.length === 0 ? (
        <Card className="p-6 text-sm text-[var(--color-muted-foreground)]">{t("buttons.empty")}</Card>
      ) : (
        <Card className="divide-y divide-[var(--color-border)]">
          {buttons.data.map((b) => (
            <div key={b.id} className="flex flex-wrap items-center gap-3 p-4" data-testid="call-button-row">
              <div className="min-w-0 flex-1">
                <p className="font-medium">{b.name}</p>
                <p className="text-sm text-[var(--color-muted-foreground)]">
                  {b.siteName} · {b.counterName}
                </p>
              </div>
              <p className="text-xs text-[var(--color-muted-foreground)]">
                {b.lastPressedAtUtc ? t("buttons.lastPressed", { when: when(b.lastPressedAtUtc) }) : t("buttons.neverPressed")}
              </p>
              {canManage && (
                <div className="flex gap-2">
                  <Button variant="outline" size="sm" onClick={() => setToRenew(b)}>
                    <KeyRound className="mr-1.5 h-4 w-4" />
                    {t("buttons.newLink")}
                  </Button>
                  <Button variant="ghost" size="sm" aria-label={t("buttons.delete")} onClick={() => setToDelete(b)}>
                    <Trash2 className="h-4 w-4" />
                  </Button>
                </div>
              )}
            </div>
          ))}
        </Card>
      )}

      <Card className="space-y-2 p-4 text-sm text-[var(--color-muted-foreground)]">
        <p className="font-medium text-[var(--color-foreground)]">{t("buttons.howTitle")}</p>
        <p>{t("buttons.how1")}</p>
        <p>{t("buttons.how2")}</p>
        <p>{t("buttons.how3")}</p>
      </Card>

      {creating && (
        <CreateButtonDialog
          onClose={() => setCreating(false)}
          onCreated={(result) => {
            setCreating(false);
            setSecret(result);
            void refresh();
          }}
        />
      )}

      <SecretDialog secret={secret} onClose={() => setSecret(null)} />

      <Dialog open={!!toRenew} onOpenChange={(open) => !open && setToRenew(null)}>
        <DialogContent>
          <DialogHeader>
            <DialogTitle>{t("buttons.newLinkTitle")}</DialogTitle>
            <DialogDescription>{toRenew?.name}</DialogDescription>
          </DialogHeader>
          <DialogBody>
            <p className="text-sm">{t("buttons.newLinkText")}</p>
          </DialogBody>
          <DialogFooter>
            <DialogClose asChild>
              <Button variant="outline">{t("buttons.cancel")}</Button>
            </DialogClose>
            <Button variant="destructive" disabled={renew.isPending} onClick={() => toRenew && renew.mutate(toRenew.id)}>
              {t("buttons.newLinkConfirm")}
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>

      <Dialog open={!!toDelete} onOpenChange={(open) => !open && setToDelete(null)}>
        <DialogContent>
          <DialogHeader>
            <DialogTitle>{t("buttons.deleteTitle")}</DialogTitle>
            <DialogDescription>{toDelete?.name}</DialogDescription>
          </DialogHeader>
          <DialogBody>
            <p className="text-sm">{t("buttons.deleteText")}</p>
          </DialogBody>
          <DialogFooter>
            <DialogClose asChild>
              <Button variant="outline">{t("buttons.cancel")}</Button>
            </DialogClose>
            <Button variant="destructive" disabled={remove.isPending} onClick={() => toDelete && remove.mutate(toDelete.id)}>
              {t("buttons.delete")}
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>
    </div>
  );
}

function CreateButtonDialog({ onClose, onCreated }: { onClose: () => void; onCreated: (r: CounterButtonSecretDto) => void }) {
  const { t } = useTranslation();
  const [siteId, setSiteId] = useState("");
  const [counterId, setCounterId] = useState("");
  const [name, setName] = useState("");
  const sites = useQuery({ queryKey: ["queues", "sites"], queryFn: listSites });
  const counters = useQuery({ queryKey: ["queues", "counters", siteId], queryFn: () => listCounters(siteId), enabled: !!siteId });

  const create = useMutation({
    mutationFn: (args: { counterId: string; name: string }) => createCounterButton(args.counterId, args.name),
    onSuccess: onCreated,
    onError: (error) => toast.error(errorText(error)),
  });

  const selectClass =
    "h-9 w-full rounded-md border border-[var(--color-border)] bg-[var(--color-background)] px-2 text-sm focus:outline-none focus:ring-2 focus:ring-[var(--color-ring)]";

  return (
    <Dialog open onOpenChange={(open) => !open && onClose()}>
      <DialogContent>
        <DialogHeader>
          <DialogTitle>{t("buttons.addTitle")}</DialogTitle>
          <DialogDescription>{t("buttons.addText")}</DialogDescription>
        </DialogHeader>
        <DialogBody className="space-y-3">
          <div className="space-y-1">
            <Label htmlFor="button-site">{t("room.site")}</Label>
            <select
              id="button-site"
              className={selectClass}
              value={siteId}
              onChange={(e) => {
                setSiteId(e.target.value);
                setCounterId("");
              }}
            >
              <option value="">{t("room.chooseSite")}</option>
              {(sites.data ?? []).map((s) => (
                <option key={s.id} value={s.id}>
                  {s.name}
                </option>
              ))}
            </select>
          </div>
          <div className="space-y-1">
            <Label htmlFor="button-counter">{t("room.counter")}</Label>
            <select
              id="button-counter"
              className={selectClass}
              value={counterId}
              disabled={!siteId}
              onChange={(e) => setCounterId(e.target.value)}
            >
              <option value="">{t("room.chooseCounter")}</option>
              {(counters.data ?? [])
                .filter((c) => c.isActive)
                .map((c) => (
                  <option key={c.id} value={c.id}>
                    {c.name}
                  </option>
                ))}
            </select>
          </div>
          <div className="space-y-1">
            <Label htmlFor="button-name">{t("buttons.name")}</Label>
            <Input
              id="button-name"
              value={name}
              maxLength={60}
              placeholder={t("buttons.namePlaceholder")}
              onChange={(e) => setName(e.target.value)}
            />
          </div>
        </DialogBody>
        <DialogFooter>
          <DialogClose asChild>
            <Button variant="outline">{t("buttons.cancel")}</Button>
          </DialogClose>
          <Button
            disabled={!counterId || !name.trim() || create.isPending}
            onClick={() => create.mutate({ counterId, name: name.trim() })}
          >
            {t("buttons.create")}
          </Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}

function SecretDialog({ secret, onClose }: { secret: CounterButtonSecretDto | null; onClose: () => void }) {
  const { t } = useTranslation();
  const copy = async (url: string) => {
    await navigator.clipboard.writeText(url);
    toast.success(t("buttons.copied"));
  };
  const rows = secret
    ? [
        { label: t("buttons.single"), url: buttonUrl(secret.token, "next") },
        { label: t("buttons.double"), url: buttonUrl(secret.token, "recall") },
      ]
    : [];
  return (
    <Dialog open={!!secret} onOpenChange={(open) => !open && onClose()}>
      <DialogContent className="sm:max-w-2xl">
        <DialogHeader>
          <DialogTitle>{t("buttons.linksTitle")}</DialogTitle>
          <DialogDescription>
            {secret?.button.name} · {secret?.button.counterName}
          </DialogDescription>
        </DialogHeader>
        <DialogBody className="space-y-4">
          {rows.map((row) => (
            <div key={row.label} className="space-y-1">
              <p className="text-sm font-medium">{row.label}</p>
              <div className="flex gap-2">
                <code className="min-w-0 flex-1 break-all rounded-md bg-[var(--color-muted)] px-2 py-1.5 text-xs" data-testid="button-url">
                  {row.url}
                </code>
                <Button variant="outline" size="sm" aria-label={t("buttons.copy")} onClick={() => void copy(row.url)}>
                  <Copy className="h-4 w-4" />
                </Button>
              </div>
            </div>
          ))}
          <p className="text-sm text-[var(--color-warning)]">{t("buttons.onceWarning")}</p>
        </DialogBody>
        <DialogFooter>
          <DialogClose asChild>
            <Button>{t("buttons.done")}</Button>
          </DialogClose>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}
