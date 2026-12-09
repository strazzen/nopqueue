import { useEffect, useMemo, useRef, useState, type FormEvent } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { ArrowLeft, ArrowRight, ExternalLink, Film, ImagePlus, Link2, LocateFixed, MapPin, Pencil, Star, Store, Trash2, X } from "lucide-react";
import { useTranslation } from "react-i18next";
import { toast } from "sonner";
import {
  addClubMedia,
  findClubLocation,
  getClubProfile,
  removeClubMedia,
  reorderClubMedia,
  setClubMediaCover,
  updateClubMedia,
  updateClubProfile,
  type ClubMediaDto,
  type ClubProfileDto,
} from "@/api/club";
import { Visibility } from "@/api/files";
import { useAuth } from "@/auth/use-auth";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { EntityPageHeader, EntityStatusBadge, Field } from "@/components/list";
import { useFileUpload } from "@/hooks/use-file-upload";
import { assetUrl } from "@/lib/asset-url";
import { describe } from "@/lib/list-helpers";
import { countryOptions } from "@/lib/countries";
import { googleMapsUrl, parseCoordinates, youTubeId } from "@/lib/maps";
import { selectClass, textareaClass } from "@/pages/courts/court-utils";
import { SectionCard } from "@/pages/courts/shared";

const MANAGE_PERMISSION = "Permissions.Members.ClubProfile.Manage";
const IMAGE_EXTS = [".jpg", ".jpeg", ".png", ".webp"];
const VIDEO_EXTS = [".mp4", ".mov", ".webm"];

type FormState = {
  description: string;
  address: string;
  city: string;
  country: string;
  phone: string;
  website: string;
  latitude: string;
  longitude: string;
};

const toForm = (p: ClubProfileDto): FormState => ({
  description: p.description ?? "",
  address: p.address ?? "",
  city: p.city ?? "",
  // Italy unless the club chose otherwise.
  country: p.country ?? "IT",
  phone: p.phone ?? "",
  website: p.website ?? "",
  latitude: p.latitude == null ? "" : String(p.latitude),
  longitude: p.longitude == null ? "" : String(p.longitude),
});

const parseCoord = (v: string) => {
  const n = Number.parseFloat(v.replace(",", "."));
  return v.trim() === "" ? null : Number.isFinite(n) ? n : Number.NaN;
};

/** The club's public card: what players see in the app (description, position, gallery). */
export function ClubProfilePage() {
  const { t } = useTranslation();
  const { user } = useAuth();
  const canManage = (user?.permissions ?? []).includes(MANAGE_PERMISSION);
  const query = useQuery({ queryKey: ["club", "profile"], queryFn: getClubProfile });

  return (
    <div className="space-y-4 sm:space-y-6">
      <EntityPageHeader icon={Store} title={t("clubProfile.title")} description={t("clubProfile.description")} />
      {query.isError && (
        <p role="alert" className="text-[13px] text-[var(--color-destructive)]">{describe(query.error)}</p>
      )}
      {query.data && (
        <>
          <InfoCard profile={query.data} canManage={canManage} />
          <GalleryCard profile={query.data} canManage={canManage} />
        </>
      )}
    </div>
  );
}

function InfoCard({ profile, canManage }: { profile: ClubProfileDto; canManage: boolean }) {
  const { t, i18n } = useTranslation();
  const queryClient = useQueryClient();
  const [form, setForm] = useState<FormState>(() => toForm(profile));
  const [mapsLink, setMapsLink] = useState("");
  const [foundPlace, setFoundPlace] = useState<string | null>(null);
  const countries = useMemo(() => countryOptions(i18n.language), [i18n.language]);

  const locate = useMutation({
    mutationFn: (input: { address: string | null; city: string | null; country: string | null }) => findClubLocation(input),
    onSuccess: (found) => {
      if (!found) {
        setFoundPlace(null);
        toast.error(t("clubProfile.locateNotFound"));
        return;
      }
      setForm((f) => ({ ...f, latitude: String(found.latitude), longitude: String(found.longitude) }));
      setFoundPlace(found.placeName);
    },
    onError: (err) => toast.error(t("clubProfile.locateFailed"), { description: describe(err) }),
  });

  useEffect(() => setForm(toForm(profile)), [profile]);

  const mutation = useMutation({
    mutationFn: (input: Parameters<typeof updateClubProfile>[0]) => updateClubProfile(input),
    onSuccess: () => {
      toast.success(t("clubProfile.toastSaved"));
      void queryClient.invalidateQueries({ queryKey: ["club", "profile"] });
    },
    onError: (err) => toast.error(t("club.saveFailed"), { description: describe(err) }),
  });

  const lat = parseCoord(form.latitude);
  const lng = parseCoord(form.longitude);
  const coordsValid =
    (lat === null && lng === null) ||
    (lat !== null && lng !== null && Math.abs(lat) <= 90 && Math.abs(lng) <= 180);
  const dirty = JSON.stringify(form) !== JSON.stringify(toForm(profile));

  const set = (key: keyof FormState) => (e: React.ChangeEvent<HTMLInputElement | HTMLTextAreaElement | HTMLSelectElement>) =>
    setForm((f) => ({ ...f, [key]: e.target.value }));

  const onPasteLink = (text: string) => {
    setMapsLink(text);
    const point = parseCoordinates(text);
    if (point) {
      setForm((f) => ({ ...f, latitude: String(point.latitude), longitude: String(point.longitude) }));
      toast.success(t("clubProfile.coordsFound"));
    }
  };

  const onSubmit = (e: FormEvent<HTMLFormElement>) => {
    e.preventDefault();
    if (!coordsValid) return;
    const text = (v: string) => (v.trim() === "" ? null : v.trim());
    mutation.mutate({
      description: text(form.description),
      address: text(form.address),
      city: text(form.city),
      country: text(form.country),
      phone: text(form.phone),
      website: text(form.website),
      latitude: lat,
      longitude: lng,
    });
  };

  return (
    <SectionCard title={t("clubProfile.infoTitle")} description={t("clubProfile.infoDescription")}>
      <form onSubmit={onSubmit} className="space-y-4">
        <Field id="club-description" label={t("clubProfile.fields.description")}>
          <textarea
            id="club-description"
            value={form.description}
            onChange={set("description")}
            maxLength={2000}
            rows={4}
            disabled={!canManage}
            className={textareaClass}
          />
        </Field>
        <div className="grid gap-3 sm:grid-cols-2">
          <Field id="club-address" label={t("clubProfile.fields.address")}>
            <Input id="club-address" value={form.address} onChange={set("address")} maxLength={256} disabled={!canManage} />
          </Field>
          <Field id="club-city" label={t("clubProfile.fields.city")}>
            <Input id="club-city" value={form.city} onChange={set("city")} maxLength={128} disabled={!canManage} />
          </Field>
          <Field id="club-country" label={t("clubProfile.fields.country")}>
            <select id="club-country" value={form.country} onChange={set("country")} disabled={!canManage} className={selectClass}>
              <option value="">—</option>
              {countries.map((c) => (
                <option key={c.code} value={c.code}>{c.name}</option>
              ))}
            </select>
          </Field>
          <Field id="club-phone" label={t("clubProfile.fields.phone")}>
            <Input id="club-phone" value={form.phone} onChange={set("phone")} maxLength={32} disabled={!canManage} />
          </Field>
          <Field id="club-website" label={t("clubProfile.fields.website")}>
            <Input
              id="club-website"
              type="url"
              placeholder="https://"
              value={form.website}
              onChange={set("website")}
              maxLength={256}
              disabled={!canManage}
            />
          </Field>
        </div>

        <div className="space-y-2 rounded-lg border border-[var(--color-border)] p-3">
          <div className="flex flex-wrap items-center gap-2 text-[13px] font-medium">
            <MapPin className="size-4" /> {t("clubProfile.position")}
            {canManage && (
              <Button
                type="button"
                size="xs"
                variant="outline"
                className="ml-auto"
                disabled={locate.isPending || (form.address.trim() === "" && form.city.trim() === "")}
                onClick={() =>
                  locate.mutate({
                    address: form.address.trim() || null,
                    city: form.city.trim() || null,
                    country: form.country || null,
                  })
                }
              >
                <LocateFixed /> {locate.isPending ? t("clubProfile.locating") : t("clubProfile.locate")}
              </Button>
            )}
          </div>
          {foundPlace && (
            <p className="text-[12px] text-[var(--color-muted-foreground)]">{t("clubProfile.locateFound", { place: foundPlace })}</p>
          )}
          {canManage && (
            <Field id="club-maps-link" label={t("clubProfile.fields.mapsLink")} hint={t("clubProfile.mapsLinkHint")}>
              <Input
                id="club-maps-link"
                value={mapsLink}
                onChange={(e) => onPasteLink(e.target.value)}
                placeholder="https://www.google.com/maps/…/@41.49,13.83,17z"
              />
            </Field>
          )}
          <div className="grid gap-3 sm:grid-cols-2">
            <Field id="club-lat" label={t("clubProfile.fields.latitude")}>
              <Input id="club-lat" inputMode="decimal" value={form.latitude} onChange={set("latitude")} disabled={!canManage} />
            </Field>
            <Field id="club-lng" label={t("clubProfile.fields.longitude")}>
              <Input id="club-lng" inputMode="decimal" value={form.longitude} onChange={set("longitude")} disabled={!canManage} />
            </Field>
          </div>
          {!coordsValid && (
            <p role="alert" className="text-[12px] text-[var(--color-destructive)]">{t("clubProfile.coordsInvalid")}</p>
          )}
          {canManage && coordsValid && lat === null && (
            <p className="text-[12px] text-[var(--color-muted-foreground)]">{t("clubProfile.locateOnSave")}</p>
          )}
          {coordsValid && lat !== null && lng !== null && (
            <a
              href={googleMapsUrl(lat, lng)}
              target="_blank"
              rel="noreferrer"
              className="inline-flex items-center gap-1 text-[12.5px] font-medium text-[var(--color-primary)] hover:underline"
            >
              <ExternalLink className="size-3.5" /> {t("clubProfile.openInMaps")}
            </a>
          )}
        </div>

        {canManage && (
          <Button type="submit" disabled={!dirty || !coordsValid || mutation.isPending}>
            {mutation.isPending ? t("common.saving") : t("common.save")}
          </Button>
        )}
      </form>
    </SectionCard>
  );
}

function GalleryCard({ profile, canManage }: { profile: ClubProfileDto; canManage: boolean }) {
  const { t } = useTranslation();
  const queryClient = useQueryClient();
  const inputRef = useRef<HTMLInputElement>(null);
  const [link, setLink] = useState("");
  const { upload, progress, isUploading } = useFileUpload({
    ownerType: "ClubGallery",
    // Every player sees the gallery: the API accepts only public files in it.
    visibility: Visibility.Public,
    category: (file) => (file.type.startsWith("video/") ? "Video" : "Image"),
    allowedExtensions: [...IMAGE_EXTS, ...VIDEO_EXTS],
  });

  const refresh = () => queryClient.invalidateQueries({ queryKey: ["club", "profile"] });
  const onError = (err: unknown) => toast.error(t("club.saveFailed"), { description: describe(err) });

  const addMutation = useMutation({
    mutationFn: (input: Parameters<typeof addClubMedia>[0]) => addClubMedia(input),
    onSuccess: () => {
      toast.success(t("clubProfile.toastAdded"));
      setLink("");
      void refresh();
    },
    onError,
  });
  const coverMutation = useMutation({ mutationFn: (id: string) => setClubMediaCover(id), onSuccess: refresh, onError });
  const orderMutation = useMutation({ mutationFn: (ids: string[]) => reorderClubMedia(ids), onSuccess: refresh, onError });
  const removeMutation = useMutation({
    mutationFn: (id: string) => removeClubMedia(id),
    onSuccess: () => {
      toast.success(t("clubProfile.toastRemoved"));
      void refresh();
    },
    onError,
  });

  const onFiles = async (files: FileList | null) => {
    for (const file of Array.from(files ?? [])) {
      try {
        const asset = await upload(file);
        await addClubMedia({ fileId: asset.id, videoUrl: null, caption: null });
      } catch (err) {
        onError(err);
      }
    }
    if (inputRef.current) inputRef.current.value = "";
    void refresh();
  };

  // The gallery as the staff orders it (the API puts the cover first).
  const ordered = [...profile.media].sort((a, b) => a.sortOrder - b.sortOrder);
  const move = (index: number, delta: number) => {
    const ids = ordered.map((m) => m.id);
    const [moved] = ids.splice(index, 1);
    ids.splice(index + delta, 0, moved);
    orderMutation.mutate(ids);
  };
  const busy = addMutation.isPending || coverMutation.isPending || orderMutation.isPending || removeMutation.isPending;

  return (
    <SectionCard title={t("clubProfile.galleryTitle")} description={t("clubProfile.galleryDescription")}>
      {canManage && (
        <div className="mb-4 flex flex-wrap items-end gap-3">
          <input
            ref={inputRef}
            type="file"
            multiple
            accept={[...IMAGE_EXTS, ...VIDEO_EXTS].join(",")}
            className="hidden"
            aria-label={t("clubProfile.upload")}
            onChange={(e) => void onFiles(e.target.files)}
          />
          <Button type="button" disabled={isUploading} onClick={() => inputRef.current?.click()}>
            <ImagePlus /> {isUploading && progress ? `${progress.fileName} · ${progress.percent}%` : t("clubProfile.upload")}
          </Button>
          <form
            className="flex min-w-[280px] flex-1 gap-2"
            onSubmit={(e) => {
              e.preventDefault();
              if (link.trim()) addMutation.mutate({ fileId: null, videoUrl: link.trim(), caption: null });
            }}
          >
            <Input
              aria-label={t("clubProfile.videoLink")}
              placeholder={t("clubProfile.videoLinkPlaceholder")}
              value={link}
              onChange={(e) => setLink(e.target.value)}
            />
            <Button type="submit" variant="outline" disabled={!link.trim() || busy}>
              <Link2 /> {t("clubProfile.addLink")}
            </Button>
          </form>
          <p className="w-full text-[11.5px] text-[var(--color-muted-foreground)]">{t("clubProfile.uploadHint")}</p>
        </div>
      )}

      {ordered.length === 0 ? (
        <p className="text-[13px] text-[var(--color-muted-foreground)]">{t("clubProfile.emptyGallery")}</p>
      ) : (
        <ul className="grid gap-3 sm:grid-cols-2 lg:grid-cols-3">
          {ordered.map((m, i) => (
            <MediaTile
              key={m.id}
              media={m}
              canManage={canManage}
              busy={busy}
              first={i === 0}
              last={i === ordered.length - 1}
              onMove={(delta) => move(i, delta)}
              onCover={() => coverMutation.mutate(m.id)}
              onRemove={() => removeMutation.mutate(m.id)}
              onChanged={refresh}
            />
          ))}
        </ul>
      )}
    </SectionCard>
  );
}

function MediaPreview({ media }: { media: ClubMediaDto }) {
  const url = assetUrl(media.url);
  if (media.kind === "Photo") {
    return <img src={url} alt={media.caption ?? ""} className="h-full w-full object-cover" loading="lazy" />;
  }
  if (media.kind === "Video") {
    return (
      <video src={url} controls preload="metadata" className="h-full w-full bg-black object-contain">
        <track kind="captions" />
      </video>
    );
  }
  const yt = youTubeId(media.url);
  return (
    <a href={media.url} target="_blank" rel="noreferrer" className="relative block h-full w-full bg-black">
      {yt && <img src={`https://img.youtube.com/vi/${yt}/hqdefault.jpg`} alt="" className="h-full w-full object-cover opacity-80" />}
      <span className="absolute inset-0 flex items-center justify-center text-white">
        <Film className="size-8" />
      </span>
    </a>
  );
}

function MediaTile({
  media,
  canManage,
  busy,
  first,
  last,
  onMove,
  onCover,
  onRemove,
  onChanged,
}: {
  media: ClubMediaDto;
  canManage: boolean;
  busy: boolean;
  first: boolean;
  last: boolean;
  onMove: (delta: number) => void;
  onCover: () => void;
  onRemove: () => void;
  onChanged: () => void;
}) {
  const { t } = useTranslation();
  const [editing, setEditing] = useState(false);
  const [caption, setCaption] = useState(media.caption ?? "");
  const [confirming, setConfirming] = useState(false);

  const captionMutation = useMutation({
    mutationFn: (input: { id: string; caption: string | null }) => updateClubMedia(input.id, input.caption),
    onSuccess: () => {
      setEditing(false);
      onChanged();
    },
    onError: (err) => toast.error(t("club.saveFailed"), { description: describe(err) }),
  });

  return (
    <li className="overflow-hidden rounded-lg border border-[var(--color-border)] bg-[var(--color-card)]">
      <div className="aspect-video overflow-hidden bg-[var(--color-muted)]">
        <MediaPreview media={media} />
      </div>
      <div className="space-y-2 p-2.5">
        <div className="flex flex-wrap items-center gap-1.5">
          <EntityStatusBadge tone={media.kind === "Photo" ? "default" : "info"}>{t(`clubProfile.kinds.${media.kind}`)}</EntityStatusBadge>
          {media.isCover && (
            <EntityStatusBadge tone="success">
              <Star className="size-3" /> {t("clubProfile.cover")}
            </EntityStatusBadge>
          )}
        </div>
        {editing ? (
          <div className="flex gap-1">
            <Input
              aria-label={t("clubProfile.caption")}
              value={caption}
              onChange={(e) => setCaption(e.target.value)}
              maxLength={200}
              autoFocus
            />
            <Button
              size="sm"
              disabled={captionMutation.isPending}
              onClick={() => captionMutation.mutate({ id: media.id, caption: caption.trim() || null })}
            >
              {t("common.save")}
            </Button>
            <Button size="sm" variant="ghost" aria-label={t("common.cancel")} onClick={() => setEditing(false)}>
              <X />
            </Button>
          </div>
        ) : (
          <p className="min-h-[18px] text-[12.5px]">
            {media.caption ?? <span className="text-[var(--color-muted-foreground)]">{t("clubProfile.noCaption")}</span>}
          </p>
        )}
        {canManage && !editing && (
          <div className="flex flex-wrap gap-1">
            <Button size="xs" variant="ghost" aria-label={t("clubProfile.moveLeft")} disabled={busy || first} onClick={() => onMove(-1)}>
              <ArrowLeft />
            </Button>
            <Button size="xs" variant="ghost" aria-label={t("clubProfile.moveRight")} disabled={busy || last} onClick={() => onMove(1)}>
              <ArrowRight />
            </Button>
            <Button size="xs" variant="ghost" onClick={() => setEditing(true)}>
              <Pencil /> {t("clubProfile.caption")}
            </Button>
            {media.kind === "Photo" && !media.isCover && (
              <Button size="xs" variant="ghost" disabled={busy} onClick={onCover}>
                <Star /> {t("clubProfile.makeCover")}
              </Button>
            )}
            {confirming ? (
              <>
                <Button size="xs" variant="destructive" disabled={busy} onClick={onRemove}>
                  {t("clubProfile.confirmRemove")}
                </Button>
                <Button size="xs" variant="ghost" onClick={() => setConfirming(false)}>
                  {t("common.cancel")}
                </Button>
              </>
            ) : (
              <Button size="xs" variant="ghost" className="text-[var(--color-destructive)]" onClick={() => setConfirming(true)}>
                <Trash2 /> {t("clubProfile.remove")}
              </Button>
            )}
          </div>
        )}
      </div>
    </li>
  );
}
