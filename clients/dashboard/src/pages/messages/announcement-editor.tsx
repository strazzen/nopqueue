import { useRef, useState } from "react";
import { useMutation, useQueryClient } from "@tanstack/react-query";
import { EditorContent, useEditor, type Editor } from "@tiptap/react";
import StarterKit from "@tiptap/starter-kit";
import Image from "@tiptap/extension-image";
import TextAlign from "@tiptap/extension-text-align";
import { Color, TextStyle } from "@tiptap/extension-text-style";
import Highlight from "@tiptap/extension-highlight";
import {
  AlignCenter,
  AlignLeft,
  AlignRight,
  Bold,
  Heading2,
  Heading3,
  Highlighter,
  ImagePlus,
  Italic,
  Link2,
  List,
  ListOrdered,
  Megaphone,
  Minus,
  Quote,
  Redo2,
  Save,
  Strikethrough,
  Trash2,
  Underline as UnderlineIcon,
  Undo2,
} from "lucide-react";
import { useTranslation } from "react-i18next";
import { toast } from "sonner";
import {
  ANNOUNCEMENT_FILES,
  createAnnouncement,
  publishAnnouncement,
  updateAnnouncement,
  type AnnouncementAudience,
  type AnnouncementDto,
  type AnnouncementInput,
} from "@/api/messaging";
import { Visibility, getFileMetadata } from "@/api/files";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Field } from "@/components/list";
import { useFileUpload } from "@/hooks/use-file-upload";
import { env } from "@/env";
import { assetUrl } from "@/lib/asset-url";
import { cn } from "@/lib/cn";
import { describe } from "@/lib/list-helpers";
import { selectClass } from "@/pages/courts/court-utils";

const IMAGE_EXTS = [".jpg", ".jpeg", ".png", ".webp", ".gif"];
const TEXT_COLORS = ["#111827", "#dc2626", "#ea580c", "#16a34a", "#2563eb", "#7c3aed"];
const HIGHLIGHTS = ["#fef08a", "#bbf7d0", "#bfdbfe", "#fbcfe8"];

/**
 * Images uploaded through the Files module come back as server-relative paths ("/tenants/…"): the editor
 * shows them against the API address, the server stores them relative (the app completes them itself).
 */
function toEditorHtml(html: string): string {
  return html.replace(/(<img\b[^>]*\bsrc=")\/(?!\/)/g, `$1${env.apiBase}/`);
}

function toServerHtml(html: string): string {
  if (!env.apiBase) return html;
  const escaped = env.apiBase.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
  return html.replace(new RegExp(`(<img\\b[^>]*\\bsrc=")${escaped}/`, "g"), "$1/");
}

const isEmptyHtml = (html: string) => !/<img\b/i.test(html) && html.replace(/<[^>]*>/g, "").trim().length === 0;

/** Writes or changes an announcement: title, recipients, cover, formatted text, button, preview. */
export function AnnouncementEditor({
  announcement,
  clubName,
  onClose,
}: {
  announcement: AnnouncementDto | null;
  clubName: string;
  onClose: () => void;
}) {
  const { t } = useTranslation();
  const queryClient = useQueryClient();
  const [title, setTitle] = useState(announcement?.title ?? "");
  const [audience, setAudience] = useState<AnnouncementAudience>(announcement?.audience ?? "AllLinked");
  const [notifyAgain, setNotifyAgain] = useState(false);
  const [cover, setCover] = useState<{ fileId: string; url: string } | null>(
    announcement?.coverFileId && announcement.coverImageUrl
      ? { fileId: announcement.coverFileId, url: announcement.coverImageUrl }
      : null,
  );
  const [actionLabel, setActionLabel] = useState(announcement?.actionLabel ?? "");
  const [actionUrl, setActionUrl] = useState(announcement?.actionUrl ?? "");
  const [html, setHtml] = useState(() => toEditorHtml(announcement?.bodyHtml ?? textToHtml(announcement?.body ?? "")));
  const coverInput = useRef<HTMLInputElement>(null);
  const imageInput = useRef<HTMLInputElement>(null);

  const { upload, isUploading } = useFileUpload({
    ownerType: ANNOUNCEMENT_FILES,
    // Every linked player reads the announcement: the API accepts only public images.
    visibility: Visibility.Public,
    category: "Image",
    allowedExtensions: IMAGE_EXTS,
  });

  const editor = useEditor({
    extensions: [
      StarterKit.configure({ heading: { levels: [2, 3] }, code: false, codeBlock: false, link: { openOnClick: false } }),
      Image,
      TextStyle,
      Color,
      Highlight.configure({ multicolor: true }),
      TextAlign.configure({ types: ["heading", "paragraph"] }),
    ],
    content: html,
    editorProps: { attributes: { role: "textbox", "aria-multiline": "true", "aria-label": t("messaging.annBody") } },
    shouldRerenderOnTransaction: true,
    onUpdate: ({ editor: e }) => setHtml(e.getHTML()),
  });

  const isNew = announcement === null;
  const isDraft = isNew || !announcement.isPublished;
  const hasButton = actionLabel.trim().length > 0 || actionUrl.trim().length > 0;
  const buttonValid = !hasButton || (actionLabel.trim().length > 0 && /^https?:\/\/\S+$/i.test(actionUrl.trim()));
  const textEmpty = isEmptyHtml(html);

  const input = (): AnnouncementInput => ({
    title: title.trim(),
    audience,
    bodyHtml: textEmpty ? "" : toServerHtml(html),
    coverFileId: cover?.fileId ?? null,
    actionLabel: hasButton ? actionLabel.trim() : null,
    actionUrl: hasButton ? actionUrl.trim() : null,
  });

  const done = (message: string) => {
    toast.success(message);
    void queryClient.invalidateQueries({ queryKey: ["messaging", "announcements"] });
    onClose();
  };
  const onError = (err: unknown) => toast.error(t("messaging.failed"), { description: describe(err) });

  const save = useMutation({
    mutationFn: async ({ publish, data, notify = false }: { publish: boolean; data: AnnouncementInput; notify?: boolean }) => {
      if (isNew) {
        await createAnnouncement({ ...data, publish });
        return;
      }
      await updateAnnouncement(announcement.id, data, notify && announcement.isPublished);
      if (publish && !announcement.isPublished) await publishAnnouncement(announcement.id);
    },
    onSuccess: (_, { publish, notify }) =>
      done(
        publish && isDraft
          ? t("messaging.published")
          : isDraft
            ? t("messaging.editor.draftSaved")
            : notify
              ? t("messaging.editor.savedNotified")
              : t("messaging.editor.saved"),
      ),
    onError,
  });

  const uploadImage = async (file: File | undefined, target: "cover" | "inline") => {
    if (!file) return;
    try {
      const asset = await upload(file);
      // The finalize response may not carry the public address: the file's metadata does.
      const url = asset.publicUrl || (await getFileMetadata(asset.id)).publicUrl || "";
      if (!url) throw new Error(t("messaging.editor.notPublic"));
      if (target === "cover") setCover({ fileId: asset.id, url });
      else editor?.chain().focus().setImage({ src: assetUrl(url) ?? url, alt: file.name }).run();
    } catch (err) {
      onError(err);
    } finally {
      if (coverInput.current) coverInput.current.value = "";
      if (imageInput.current) imageInput.current.value = "";
    }
  };

  const busy = save.isPending || isUploading;
  const canSave = title.trim().length > 0 && buttonValid && !busy;
  const canPublish = canSave && !textEmpty;

  return (
    <div className="grid gap-4 xl:grid-cols-[minmax(0,1fr)_380px]">
      <section className="space-y-4 rounded-xl border border-[var(--color-border)] bg-[var(--color-card)] p-4">
        <div className="flex flex-wrap items-center gap-2">
          <h2 className="text-[15px] font-semibold">
            {isNew ? t("messaging.newAnnouncement") : isDraft ? t("messaging.editor.editDraft") : t("messaging.editor.editPublished")}
          </h2>
          {!isDraft && <span className="text-[12px] text-[var(--color-muted-foreground)]">{t("messaging.editor.noNewPush")}</span>}
        </div>

        <div className="grid gap-3 sm:grid-cols-[1fr_220px]">
          <Field id="ann-title" label={t("messaging.annTitle")} required>
            <Input id="ann-title" value={title} onChange={(e) => setTitle(e.target.value)} maxLength={120} />
          </Field>
          <Field id="ann-audience" label={t("messaging.annAudience")}>
            <select id="ann-audience" value={audience} onChange={(e) => setAudience(e.target.value as AnnouncementAudience)} className={selectClass}>
              <option value="AllLinked">{t("messaging.audience.AllLinked")}</option>
              <option value="Members">{t("messaging.audience.Members")}</option>
            </select>
          </Field>
        </div>

        <div className="space-y-1.5">
          <span className="text-[13px] font-medium">{t("messaging.editor.cover")}</span>
          {cover ? (
            <div className="relative overflow-hidden rounded-lg border border-[var(--color-border)]">
              <img src={assetUrl(cover.url)} alt="" className="aspect-[16/7] w-full object-cover" />
              <div className="absolute right-2 top-2 flex gap-1.5">
                <Button type="button" size="xs" variant="secondary" onClick={() => coverInput.current?.click()} disabled={busy}>
                  <ImagePlus /> {t("messaging.editor.replace")}
                </Button>
                <Button type="button" size="xs" variant="secondary" onClick={() => setCover(null)} disabled={busy}>
                  <Trash2 /> {t("messaging.editor.remove")}
                </Button>
              </div>
            </div>
          ) : (
            <button
              type="button"
              onClick={() => coverInput.current?.click()}
              disabled={busy}
              className="flex w-full cursor-pointer flex-col items-center justify-center gap-1 rounded-lg border border-dashed border-[var(--color-border)] py-6 text-[13px] text-[var(--color-muted-foreground)] hover:text-[var(--color-foreground)]"
            >
              <ImagePlus className="size-5" />
              {t("messaging.editor.addCover")}
            </button>
          )}
          <input
            ref={coverInput}
            type="file"
            accept={IMAGE_EXTS.join(",")}
            className="hidden"
            aria-label={t("messaging.editor.cover")}
            onChange={(e) => void uploadImage(e.target.files?.[0], "cover")}
          />
        </div>

        <div className="space-y-1.5">
          <span className="text-[13px] font-medium">{t("messaging.annBody")}</span>
          <div className="overflow-hidden rounded-lg border border-[var(--color-border)]">
            {editor && <Toolbar editor={editor} onImage={() => imageInput.current?.click()} disabled={busy} />}
            <EditorContent editor={editor} className="announcement-html announcement-editor" />
          </div>
          <input
            ref={imageInput}
            type="file"
            accept={IMAGE_EXTS.join(",")}
            className="hidden"
            aria-label={t("messaging.editor.image")}
            onChange={(e) => void uploadImage(e.target.files?.[0], "inline")}
          />
          {isUploading && <p className="text-[12px] text-[var(--color-muted-foreground)]">{t("messaging.editor.uploading")}</p>}
        </div>

        <div className="space-y-1.5">
          <span className="text-[13px] font-medium">{t("messaging.editor.button")}</span>
          <div className="grid gap-3 sm:grid-cols-[200px_1fr]">
            <Field id="ann-action-label" label={t("messaging.editor.buttonText")}>
              <Input
                id="ann-action-label"
                value={actionLabel}
                onChange={(e) => setActionLabel(e.target.value)}
                maxLength={40}
                placeholder={t("messaging.editor.buttonTextHint")}
              />
            </Field>
            <Field id="ann-action-url" label={t("messaging.editor.buttonLink")}>
              <Input id="ann-action-url" value={actionUrl} onChange={(e) => setActionUrl(e.target.value)} maxLength={1000} placeholder="https://" />
            </Field>
          </div>
          {!buttonValid && <p className="text-[12px] text-[var(--color-destructive)]">{t("messaging.editor.buttonInvalid")}</p>}
        </div>

        {!isDraft && (
          <label htmlFor="ann-notify" className="flex items-start gap-2 text-[13px]">
            <input
              id="ann-notify"
              type="checkbox"
              className="mt-0.5"
              checked={notifyAgain}
              onChange={(e) => setNotifyAgain(e.target.checked)}
            />
            <span>
              {t("messaging.editor.notifyAgain")}
              <span className="block text-[12px] text-[var(--color-muted-foreground)]">{t("messaging.editor.notifyAgainHint")}</span>
            </span>
          </label>
        )}

        <div className="flex flex-wrap gap-2 border-t border-[var(--color-border)] pt-3">
          {isDraft ? (
            <>
              <Button type="button" onClick={() => save.mutate({ publish: true, data: input() })} disabled={!canPublish}>
                <Megaphone /> {t("messaging.publish")}
              </Button>
              <Button type="button" variant="outline" onClick={() => save.mutate({ publish: false, data: input() })} disabled={!canSave}>
                <Save /> {t("messaging.editor.saveDraft")}
              </Button>
            </>
          ) : (
            <Button type="button" onClick={() => save.mutate({ publish: false, data: input(), notify: notifyAgain })} disabled={!canPublish}>
              {notifyAgain ? <Megaphone /> : <Save />} {t(notifyAgain ? "messaging.editor.saveAndNotify" : "messaging.editor.saveChanges")}
            </Button>
          )}
          <Button type="button" variant="ghost" onClick={onClose} disabled={save.isPending}>
            {t("messaging.editor.cancel")}
          </Button>
        </div>
      </section>

      <aside className="space-y-2">
        <h3 className="text-[13px] font-semibold text-[var(--color-muted-foreground)]">{t("messaging.editor.preview")}</h3>
        <AnnouncementPreview
          clubName={clubName}
          title={title}
          coverUrl={cover ? assetUrl(cover.url) : undefined}
          html={textEmpty ? "" : html}
          actionLabel={buttonValid && hasButton ? actionLabel.trim() : null}
        />
      </aside>
    </div>
  );
}

/** The announcement as the players app shows it (roughly: a phone-width card). */
export function AnnouncementPreview({
  clubName,
  title,
  coverUrl,
  html,
  actionLabel,
}: {
  clubName: string;
  title: string;
  coverUrl?: string;
  html: string;
  actionLabel: string | null;
}) {
  const { t } = useTranslation();
  return (
    <div className="mx-auto w-full max-w-[380px] overflow-hidden rounded-[28px] border-[6px] border-[var(--color-foreground)]/80 bg-[var(--color-background)] shadow-lg">
      <div className="max-h-[640px] overflow-y-auto">
        {coverUrl && <img src={coverUrl} alt="" className="aspect-[16/9] w-full object-cover" />}
        <div className="space-y-3 p-4">
          <div>
            <p className="text-[11.5px] font-semibold uppercase tracking-wide text-[var(--color-primary)]">{clubName}</p>
            <h4 className="text-[18px] font-bold leading-tight">{title.trim() || t("messaging.editor.previewTitle")}</h4>
          </div>
          {html ? (
            // HTML produced by the editor (TipTap only emits its own nodes) or cleaned by the server.
            <div className="announcement-html text-[14px]" dangerouslySetInnerHTML={{ __html: html }} />
          ) : (
            <p className="text-[13px] italic text-[var(--color-muted-foreground)]">{t("messaging.editor.previewEmpty")}</p>
          )}
          {actionLabel && (
            <div className="rounded-full bg-[var(--color-primary)] px-4 py-2.5 text-center text-[14px] font-semibold text-[var(--color-primary-foreground)]">
              {actionLabel}
            </div>
          )}
        </div>
      </div>
    </div>
  );
}

function textToHtml(text: string): string {
  if (!text.trim()) return "";
  const escape = (s: string) => s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
  return text
    .split("\n")
    .map((line) => `<p>${escape(line)}</p>`)
    .join("");
}

function Toolbar({ editor, onImage, disabled }: { editor: Editor; onImage: () => void; disabled: boolean }) {
  const { t } = useTranslation();
  const chain = () => editor.chain().focus();
  const setLink = () => {
    const previous = (editor.getAttributes("link").href as string | undefined) ?? "https://";
    const url = window.prompt(t("messaging.editor.linkPrompt"), previous);
    if (url === null) return;
    if (url.trim() === "" || url.trim() === "https://") chain().extendMarkRange("link").unsetLink().run();
    else chain().extendMarkRange("link").setLink({ href: url.trim() }).run();
  };

  return (
    <div className="flex flex-wrap items-center gap-0.5 border-b border-[var(--color-border)] bg-[var(--color-muted)] p-1">
      <Tool label={t("messaging.editor.h2")} active={editor.isActive("heading", { level: 2 })} onClick={() => chain().toggleHeading({ level: 2 }).run()}>
        <Heading2 />
      </Tool>
      <Tool label={t("messaging.editor.h3")} active={editor.isActive("heading", { level: 3 })} onClick={() => chain().toggleHeading({ level: 3 }).run()}>
        <Heading3 />
      </Tool>
      <Separator />
      <Tool label={t("messaging.editor.bold")} active={editor.isActive("bold")} onClick={() => chain().toggleBold().run()}>
        <Bold />
      </Tool>
      <Tool label={t("messaging.editor.italic")} active={editor.isActive("italic")} onClick={() => chain().toggleItalic().run()}>
        <Italic />
      </Tool>
      <Tool label={t("messaging.editor.underline")} active={editor.isActive("underline")} onClick={() => chain().toggleUnderline().run()}>
        <UnderlineIcon />
      </Tool>
      <Tool label={t("messaging.editor.strike")} active={editor.isActive("strike")} onClick={() => chain().toggleStrike().run()}>
        <Strikethrough />
      </Tool>
      <Separator />
      <div className="flex items-center gap-0.5 px-1" role="group" aria-label={t("messaging.editor.color")}>
        {TEXT_COLORS.map((color) => (
          <button
            key={color}
            type="button"
            title={t("messaging.editor.color")}
            aria-label={`${t("messaging.editor.color")} ${color}`}
            onClick={() => (color === TEXT_COLORS[0] ? chain().unsetColor().run() : chain().setColor(color).run())}
            className={cn(
              "size-5 cursor-pointer rounded-full border border-black/10",
              editor.isActive("textStyle", { color }) && "ring-2 ring-[var(--color-ring)] ring-offset-1",
            )}
            style={{ backgroundColor: color }}
          />
        ))}
      </div>
      <div className="flex items-center gap-0.5 px-1" role="group" aria-label={t("messaging.editor.highlight")}>
        <Highlighter className="size-3.5 text-[var(--color-muted-foreground)]" aria-hidden />
        {HIGHLIGHTS.map((color) => (
          <button
            key={color}
            type="button"
            title={t("messaging.editor.highlight")}
            aria-label={`${t("messaging.editor.highlight")} ${color}`}
            onClick={() =>
              editor.isActive("highlight", { color }) ? chain().unsetHighlight().run() : chain().setHighlight({ color }).run()
            }
            className={cn(
              "size-5 cursor-pointer rounded border border-black/10",
              editor.isActive("highlight", { color }) && "ring-2 ring-[var(--color-ring)] ring-offset-1",
            )}
            style={{ backgroundColor: color }}
          />
        ))}
      </div>
      <Separator />
      <Tool label={t("messaging.editor.alignLeft")} active={editor.isActive({ textAlign: "left" })} onClick={() => chain().setTextAlign("left").run()}>
        <AlignLeft />
      </Tool>
      <Tool label={t("messaging.editor.alignCenter")} active={editor.isActive({ textAlign: "center" })} onClick={() => chain().setTextAlign("center").run()}>
        <AlignCenter />
      </Tool>
      <Tool label={t("messaging.editor.alignRight")} active={editor.isActive({ textAlign: "right" })} onClick={() => chain().setTextAlign("right").run()}>
        <AlignRight />
      </Tool>
      <Separator />
      <Tool label={t("messaging.editor.bullets")} active={editor.isActive("bulletList")} onClick={() => chain().toggleBulletList().run()}>
        <List />
      </Tool>
      <Tool label={t("messaging.editor.numbers")} active={editor.isActive("orderedList")} onClick={() => chain().toggleOrderedList().run()}>
        <ListOrdered />
      </Tool>
      <Tool label={t("messaging.editor.quote")} active={editor.isActive("blockquote")} onClick={() => chain().toggleBlockquote().run()}>
        <Quote />
      </Tool>
      <Tool label={t("messaging.editor.rule")} onClick={() => chain().setHorizontalRule().run()}>
        <Minus />
      </Tool>
      <Separator />
      <Tool label={t("messaging.editor.link")} active={editor.isActive("link")} onClick={setLink}>
        <Link2 />
      </Tool>
      <Tool label={t("messaging.editor.image")} onClick={onImage} disabled={disabled}>
        <ImagePlus />
      </Tool>
      <Separator />
      <Tool label={t("messaging.editor.undo")} onClick={() => chain().undo().run()} disabled={!editor.can().undo()}>
        <Undo2 />
      </Tool>
      <Tool label={t("messaging.editor.redo")} onClick={() => chain().redo().run()} disabled={!editor.can().redo()}>
        <Redo2 />
      </Tool>
    </div>
  );
}

function Tool({
  label,
  active,
  disabled,
  onClick,
  children,
}: {
  label: string;
  active?: boolean;
  disabled?: boolean;
  onClick: () => void;
  children: React.ReactNode;
}) {
  return (
    <button
      type="button"
      title={label}
      aria-label={label}
      aria-pressed={active ?? undefined}
      disabled={disabled}
      onClick={onClick}
      className={cn(
        "flex size-8 cursor-pointer items-center justify-center rounded-md text-[var(--color-muted-foreground)] [&_svg]:size-4",
        "hover:bg-[var(--color-accent)] hover:text-[var(--color-foreground)] disabled:cursor-default disabled:opacity-40",
        active && "bg-[var(--color-card)] text-[var(--color-foreground)] shadow-sm",
      )}
    >
      {children}
    </button>
  );
}

const Separator = () => <span className="mx-0.5 h-5 w-px bg-[var(--color-border)]" aria-hidden />;
