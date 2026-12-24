/** Sharing a period's statistics as a picture (api/share.py): the window over the statistics to pick one of the six
 * designs, see the card and save or copy it, and the hidden page a picture is drawn from (electron/main.ts
 * cardPicture, ?card=…), the card three times larger as 1080 x 1920. Without Premium only the list design opens and
 * the app's name stays at the bottom. */

import { useContext, useEffect, useMemo, useState } from "react";
import { get } from "../api";
import Icon from "../components/Icon";
import { ShowPremiumContext } from "../components/Premium";
import ShareCard, { ShareData, ShareDesign } from "../components/ShareCard";
import { AppInfo, makeTexts, TextsContext, useTexts } from "../i18n";

/** The hidden page a card picture is drawn from: it tells the main process once the pictures are in */
export function ShareCardPage({ design, period, offset }: { design: ShareDesign; period: string; offset: number }) {
  const [info, setInfo] = useState<AppInfo | null>(null);
  const [data, setData] = useState<ShareData | null>(null);
  useEffect(() => {
    get<AppInfo>("/api/app").then(setInfo, () => window.tracker.storyReady());
    get<ShareData>("/api/share-card", { period, offset: String(offset) }).then(setData, () => window.tracker.storyReady());
  }, [period, offset]);
  useEffect(() => {
    if (!info || !data) return;
    const timer = window.setTimeout(async () => {
      await document.fonts.ready;
      await Promise.all(Array.from(document.images, (image) => image.complete ? null
        : new Promise((resolve) => { image.onload = image.onerror = resolve; })));
      requestAnimationFrame(() => requestAnimationFrame(() => window.tracker.storyReady()));
    }, 300);
    return () => window.clearTimeout(timer);
  }, [info, data]);
  const texts = useMemo(() => (info ? makeTexts(info) : null), [info]);
  if (!texts || !data) return null;
  return (
    <TextsContext.Provider value={texts}>
      <div className="share-shot"><ShareCard data={data} design={design} /></div>
    </TextsContext.Provider>
  );
}

/** The window over the statistics: the designs, the card as it will look, and saving or copying its picture */
export default function ShareDialog({ period, offset, onClose, start = "list" }: {
  period: string; offset: number; onClose: () => void; start?: ShareDesign;
}) {
  const { t } = useTexts();
  const showPremium = useContext(ShowPremiumContext);
  const [data, setData] = useState<ShareData | null>(null);
  const [design, setDesign] = useState<ShareDesign>(start);
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState("");
  useEffect(() => {
    get<ShareData>("/api/share-card", { period, offset: String(offset) }).then(setData, onClose);
  }, [period, offset, onClose]);
  useEffect(() => {
    const close = (event: KeyboardEvent) => event.key === "Escape" && onClose();
    window.addEventListener("keydown", close);
    return () => window.removeEventListener("keydown", close);
  }, [onClose]);

  const share = async (kind: "save" | "copy") => {
    if (!data) return;
    setBusy(true);
    setMessage(t("share.making"));
    try {
      const picture = await window.tracker.card(design, period, offset);
      if (kind === "copy") {
        const bytes = Uint8Array.from(atob(picture.split(",")[1]), (char) => char.charCodeAt(0));
        await navigator.clipboard.write([new ClipboardItem({ "image/png": new Blob([bytes], { type: "image/png" }) })]);
        setMessage(t("wrapped.share.copied"));
      } else {
        const saved = await window.tracker.saveImage(`songlog-${design}.png`, t("wrapped.share.filetype"), picture);
        setMessage(saved ? t("wrapped.share.saved") : "");
      }
    } finally {
      setBusy(false);
    }
  };

  return (
    <div className="share-dialog" role="dialog" aria-label={t("share.title")} onClick={onClose}>
      <div className="share-panel" onClick={(event) => event.stopPropagation()}>
        <div className="share-side">
          <h2>{t("share.title")}</h2>
          <div className="share-designs" role="radiogroup">
            {data?.designs.map((item) => (
              <button key={item.id} role="radio" aria-checked={design === item.id}
                      className={design === item.id ? "selected" : ""}
                      onClick={() => item.locked ? showPremium("share") : setDesign(item.id)}>
                <span>{item.name}</span>
                {item.locked && <Icon name="lock" />}
              </button>
            ))}
          </div>
          {data?.designs.some((item) => item.locked) && <p className="muted">{t("share.locked")}</p>}
          <div className="share-actions">
            <span className="muted">{message}</span>
            <button className="button primary" disabled={busy || !data?.songs.length} onClick={() => share("save")}>
              <Icon name="download" />{t("share.save")}
            </button>
            <button className="button" disabled={busy || !data?.songs.length} onClick={() => share("copy")}>
              <Icon name="share" />{t("share.copy")}
            </button>
            <button className="button" onClick={onClose}><Icon name="close" />{t("share.close")}</button>
          </div>
        </div>
        <div className="share-preview">
          {data && (data.songs.length ? <ShareCard data={data} design={design} />
            : <p className="empty">{t("share.empty")}</p>)}
        </div>
      </div>
    </div>
  );
}
