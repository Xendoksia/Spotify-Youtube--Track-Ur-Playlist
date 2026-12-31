/** The collages page the album collage's "More layouts" opens (on every plan): the period's most played albums laid out
 * in the layout picked, each cover opening its album. The phone draws the same layouts
 * (screens/listening/collages_screen.dart), from the same sizes: each was drawn on a 332 px square and is scaled. */

import { CSSProperties, ReactNode, useContext, useEffect, useRef, useState } from "react";
import { get } from "../api";
import Icon from "../components/Icon";
import Picture from "../components/Picture";
import { ShowPremiumContext, usePlan } from "../components/Premium";
import { useTexts } from "../i18n";
import { useOpenDetail } from "../navigation";
import { ListVisit } from "./TopList";

const PERIODS = ["week", "month", "year", "all"];
/** The side every layout was drawn on, in px, and the side it is shown at here */
const DRAWN = 332;
const SIDE = 560;
const k = SIDE / DRAWN;

interface CollageAlbum {
  key: string;
  title: string;
  artist: string;
  plays: number;
  plays_text: string;
  image: string;
}

interface CollageData {
  period_title: string;
  title: string;
  empty: string;
  first: string;
  layouts: { id: string; name: string; summary: string }[];
  albums: CollageAlbum[];
}

/** A collage's picture with the mark under it, as the collages page's: Songlog on the left, the note on the right,
 * drawn here for a collage whose card does not show the mark (the album collage card, pages/Sections.tsx). The
 * phone draws the same (collage_card.dart markedPicture). */
export async function markedPicture(picture: string, note: string, from: HTMLElement): Promise<string> {
  const image = new Image();
  image.src = picture;
  await image.decode();
  const scale = image.width / from.getBoundingClientRect().width;
  const style = getComputedStyle(from);
  const pad = 16 * scale, foot = 40 * scale;
  const canvas = document.createElement("canvas");
  canvas.width = Math.round(image.width + 2 * pad);
  canvas.height = Math.round(image.height + pad + foot);
  const draw = canvas.getContext("2d")!;
  draw.fillStyle = style.getPropertyValue("--surface") || "#1f2228";
  draw.fillRect(0, 0, canvas.width, canvas.height);
  draw.drawImage(image, pad, pad);
  const line = image.height + pad + foot / 2;
  draw.textBaseline = "middle";
  draw.fillStyle = style.color;
  draw.font = `700 ${14 * scale}px ${style.fontFamily}`;
  draw.fillText("Songlog", pad, line);
  draw.fillStyle = style.getPropertyValue("--muted") || "#9aa0aa";
  draw.font = `400 ${12 * scale}px ${style.fontFamily}`;
  draw.textAlign = "right";
  draw.fillText(note, canvas.width - pad, line, canvas.width - 2 * pad - 90 * scale);
  return canvas.toDataURL("image/png");
}

/** A part of the window as a picture, saved where the person chooses or copied to paste anywhere; the message to
 * show after, null when the save was cancelled */
export async function shareElement(box: HTMLElement, kind: "save" | "copy", name: string,
                                   t: (key: string) => string, note?: string): Promise<string | null> {
  box.scrollIntoView({ block: "center" });
  await new Promise((resolve) => requestAnimationFrame(() => requestAnimationFrame(resolve)));
  // A plain object: a DOMRect loses its values on the way to the main process
  const { x, y, width, height } = box.getBoundingClientRect();
  let picture = await window.tracker.capture({ x, y, width, height });
  if (note) picture = await markedPicture(picture, note, box);
  if (kind === "copy") {
    const bytes = Uint8Array.from(atob(picture.split(",")[1]), (char) => char.charCodeAt(0));
    await navigator.clipboard.write([new ClipboardItem({ "image/png": new Blob([bytes], { type: "image/png" }) })]);
    return t("wrapped.share.copied");
  }
  return (await window.tracker.saveImage(name, t("wrapped.share.filetype"), picture)) ? t("wrapped.share.saved") : null;
}

/** The layout picked last, kept while the window is open */
let lastLayout = "podium";

/** One cover: its album page on a click, its name and plays on hover */
function Cover({ album, style, className = "", children }: {
  album: CollageAlbum; style?: CSSProperties; className?: string; children?: ReactNode;
}) {
  const openDetail = useOpenDetail();
  return (
    <button className={`cl-cover ${className}`} style={style} title={`${album.title}\n${album.artist}\n${album.plays_text}`}
            onClick={openDetail ? () => openDetail("album", album.key) : undefined}>
      <Picture src={album.image} alt={album.title} className="cl-picture" />
      {children}
    </button>
  );
}

const px = (value: number) => `${Math.round(value * k)}px`;

/** 1 big, 2 and 3 middling, 4 to 9 small, on a six column grid */
function Podium({ albums }: { albums: CollageAlbum[] }) {
  const span = (index: number) => (index === 0 ? 4 : index < 3 ? 2 : 1);
  return (
    <div className="cl-grid" style={{ gridTemplateColumns: "repeat(6, 1fr)", gridAutoRows: px(53) }}>
      {albums.slice(0, 9).map((album, index) => (
        <Cover key={album.key} album={album} style={{ gridColumn: `span ${span(index)}`, gridRow: `span ${span(index)}` }}>
          {index < 3 && <span className={`cl-medal cl-place-${index + 1}`}>{index + 1}</span>}
        </Cover>
      ))}
    </div>
  );
}

/** Rectangles for the values in the box, each as big as its share, kept as square as can be */
function squarify(values: number[], width: number, height: number) {
  const rects: { x: number; y: number; w: number; h: number }[] = [];
  const scale = (width * height) / values.reduce((sum, v) => sum + v, 0);
  let x = 0, y = 0, w = width, h = height, i = 0;
  const worst = (row: number[], side: number) => {
    const s = row.reduce((sum, v) => sum + v, 0) * scale;
    const most = Math.max(...row) * scale, least = Math.min(...row) * scale;
    return Math.max((side * side * most) / (s * s), (s * s) / (side * side * least));
  };
  while (i < values.length) {
    const side = Math.min(w, h);
    const row = [values[i++]];
    while (i < values.length && worst([...row, values[i]], side) <= worst(row, side)) row.push(values[i++]);
    const s = row.reduce((sum, v) => sum + v, 0) * scale;
    if (w >= h) {
      const across = s / h;
      let at = y;
      for (const v of row) {
        rects.push({ x, y: at, w: across, h: (v * scale) / across });
        at += (v * scale) / across;
      }
      x += across;
      w -= across;
    } else {
      const down = s / w;
      let at = x;
      for (const v of row) {
        rects.push({ x: at, y, w: (v * scale) / down, h: down });
        at += (v * scale) / down;
      }
      y += down;
      h -= down;
    }
  }
  return rects;
}

/** Each cover as big as its plays */
function Treemap({ albums }: { albums: CollageAlbum[] }) {
  const shown = albums.slice(0, 10);
  const rects = squarify(shown.map((album) => album.plays), SIDE, SIDE);
  return (
    <div className="cl-stage" style={{ height: SIDE }}>
      {shown.map((album, index) => {
        const r = rects[index];
        return (
          <Cover key={album.key} album={album} className="cl-tile"
                 style={{ left: r.x + 2, top: r.y + 2, width: r.w - 4, height: r.h - 4 }}>
            <span className="cl-badge cl-plays">{album.plays_text}</span>
          </Cover>
        );
      })}
    </div>
  );
}

/** The records on three shelves, each half out of its sleeve, the cover as its label */
function Shelf({ albums }: { albums: CollageAlbum[] }) {
  const rows = [0, 1, 2].map((row) => albums.slice(row * 3, row * 3 + 3)).filter((row) => row.length);
  return (
    <div className="cl-shelves" style={{ gap: px(10) }}>
      {rows.map((row, r) => (
        <div key={r}>
          <div className="cl-shelf-row">
            {row.map((album, i) => (
              <div key={album.key} className="cl-record" style={{ width: px(104), height: px(88) }}>
                <span className="cl-disc" style={{ left: px(22), top: px(2), width: px(82), height: px(82) }}>
                  <Picture src={album.image} alt="" className="cl-label" />
                </span>
                <Cover album={album} className="cl-sleeve" style={{ top: px(2), width: px(82), height: px(82) }}>
                  <span className="cl-badge cl-rank">{r * 3 + i + 1}</span>
                </Cover>
              </div>
            ))}
          </div>
          <div className="cl-plank" style={{ height: px(8) }} />
        </div>
      ))}
    </div>
  );
}

/** Photos scattered on a table, drawn from the back: number one last, on top and bigger */
function Polaroids({ albums, first }: { albums: CollageAlbum[]; first: string }) {
  const spots = [[82, 60, 168, -2], [0, 0, 120, -8], [214, 4, 112, 6], [218, 188, 108, 8], [112, 202, 108, -4],
                 [4, 196, 108, 5]];
  const shown = albums.slice(0, spots.length).map((album, index) => ({ album, index, spot: spots[index] })).reverse();
  return (
    <div className="cl-stage" style={{ height: px(340) }}>
      {shown.map(({ album, index, spot: [x, y, w, rot] }) => (
        <Cover key={album.key} album={album} className="cl-polaroid"
               style={{ left: px(x), top: px(y), width: px(w), transform: `rotate(${rot}deg)` }}>
          <span className="cl-note" style={{ fontSize: px(index ? 15 : 18), height: px(28), lineHeight: px(28) }}>
            {index ? `#${index + 1} · ${album.plays}` : `${first} · ${album.plays_text}`}
          </span>
        </Cover>
      ))}
    </div>
  );
}

/** Three strips of four frames, each with its place and plays in the film's edge code */
function Film({ albums }: { albums: CollageAlbum[] }) {
  const strips = [-2, 1.5, -1].map((rot, s) => ({ rot, frames: albums.slice(s * 4, s * 4 + 4), from: s * 4 }))
    .filter((strip) => strip.frames.length);
  return (
    <div className="cl-strips" style={{ gap: px(8) }}>
      {strips.map((strip) => (
        <div key={strip.from} className="cl-strip" style={{ transform: `rotate(${strip.rot}deg)`, padding: `0 ${px(8)}` }}>
          <div className="cl-holes" style={{ height: px(14) }} />
          <div className="cl-frames" style={{ gap: px(6) }}>
            {strip.frames.map((album, i) => (
              <div key={album.key} className="cl-frame">
                <Cover album={album} style={{ width: px(74), height: px(74) }} />
                <span className="cl-code" style={{ fontSize: px(9) }}>
                  {String(strip.from + i + 1).padStart(2, "0")} ▸ {album.plays}x
                </span>
              </div>
            ))}
          </div>
          <div className="cl-holes" style={{ height: px(14) }} />
        </div>
      ))}
    </div>
  );
}

/** A hand of cards: the lower places at the ends, number one last, in the middle and bigger */
function Fan({ albums }: { albums: CollageAlbum[] }) {
  const spots: [number, number, number][] = [[6, -30, 112], [5, 30, 112], [4, -20, 116], [3, 20, 116], [2, -10, 120],
                                             [1, 10, 120], [0, 0, 132]];
  const top = albums[0];
  return (
    <div className="cl-fan">
      <div className="cl-stage" style={{ height: px(270) }}>
        {spots.filter(([index]) => albums[index]).map(([index, rot, size]) => (
          <Cover key={albums[index].key} album={albums[index]} className="cl-card"
                 style={{ left: px(166 - size / 2), top: px(74), width: px(size), height: px(size),
                          transform: `rotate(${rot}deg)` }} />
        ))}
      </div>
      {top && (
        <div className="cl-fan-caption">
          <strong>{top.title}</strong>
          <span className="muted">{top.artist} · {top.plays_text}</span>
        </div>
      )}
    </div>
  );
}

/** Number one in the middle, places 2 to 7 on the near ring, 8 to 17 on the far one */
function Orbit({ albums }: { albums: CollageAlbum[] }) {
  const ring = (count: number, radius: number, size: number, turn: number) => Array.from({ length: count }, (_, i) => {
    const angle = -Math.PI / 2 + turn + (2 * Math.PI * i) / count;
    return { x: 166 + radius * Math.cos(angle) - size / 2, y: 166 + radius * Math.sin(angle) - size / 2, size };
  });
  const spots = [{ x: 104, y: 104, size: 124 }, ...ring(6, 112, 62, 0), ...ring(10, 150, 32, Math.PI / 10)];
  return (
    <div className="cl-stage" style={{ height: SIDE }}>
      <span className="cl-ring" style={{ left: px(54), top: px(54), width: px(224), height: px(224) }} />
      <span className="cl-ring" style={{ left: px(16), top: px(16), width: px(300), height: px(300) }} />
      {albums.slice(0, spots.length).map((album, index) => (
        <Cover key={album.key} album={album} className={`cl-planet${index ? "" : " cl-sun"}`}
               style={{ left: px(spots[index].x), top: px(spots[index].y), width: px(spots[index].size),
                        height: px(spots[index].size) }} />
      ))}
    </div>
  );
}

/** Number one on a two by two square with its name, the next five around it */
function Spotlight({ albums }: { albums: CollageAlbum[] }) {
  const [top, ...rest] = albums.slice(0, 6);
  return (
    <div className="cl-grid" style={{ gridTemplateColumns: "repeat(3, 1fr)" }}>
      {top && (
        <Cover album={top} className="cl-square" style={{ gridColumn: "span 2", gridRow: "span 2" }}>
          <span className="cl-spot">
            <span className="cl-spot-place">1</span>
            <span className="cl-spot-text"><strong>{top.title}</strong><span>{top.artist} · {top.plays_text}</span></span>
          </span>
        </Cover>
      )}
      {rest.map((album, index) => (
        <Cover key={album.key} album={album} className="cl-square">
          <span className="cl-badge cl-rank">{index + 2}</span>
        </Cover>
      ))}
    </div>
  );
}

function Layout({ id, data }: { id: string; data: CollageData }) {
  const albums = data.albums;
  switch (id) {
    case "treemap": return <Treemap albums={albums} />;
    case "shelf": return <Shelf albums={albums} />;
    case "polaroid": return <Polaroids albums={albums} first={data.first} />;
    case "film": return <Film albums={albums} />;
    case "fan": return <Fan albums={albums} />;
    case "orbit": return <Orbit albums={albums} />;
    case "spotlight": return <Spotlight albums={albums} />;
    default: return <Podium albums={albums} />;
  }
}

export default function Collages({ visit, onClose }: { visit: ListVisit; onClose: () => void }) {
  const { t } = useTexts();
  const [period, setPeriod] = useState<string>(visit.period);
  const [offset, setOffset] = useState(visit.offset);
  const [layout, setLayout] = useState(lastLayout);
  const [data, setData] = useState<CollageData | null>(null);
  const [error, setError] = useState<string | null>(null);
  const latest = useRef(0);
  const showPremium = useContext(ShowPremiumContext);
  const locked = usePlan()?.limits.history_days != null;

  useEffect(() => {
    const request = ++latest.current;
    get<CollageData>("/api/collage", { period, offset }).then(
      (result) => {
        if (request === latest.current) {
          setData(result);
          setError(null);
        }
      },
      (reason) => request === latest.current && setError(String(reason)),
    );
  }, [period, offset]);

  const pick = (id: string) => {
    lastLayout = id;
    setLayout(id);
  };
  // The collage with its mark under it, as a picture: saved where the person chooses or copied to paste anywhere
  const shot = useRef<HTMLDivElement>(null);
  const [shared, setShared] = useState<string | null>(null);
  const share = async (kind: "save" | "copy") => {
    if (!shot.current) return;
    const message = await shareElement(shot.current, kind, `songlog-${layout}.png`, t);
    if (!message) return;
    setShared(message);
    window.setTimeout(() => setShared(null), 2000);
  };
  const chosen = data?.layouts.find((item) => item.id === layout);
  return (
    <div className="page stats-page collages-page">
      <header className="toolbar">
        <button className="icon-button" onClick={onClose}><Icon name="back" /></button>
        <h1 className="period-title">{data?.title ?? t("collage.title")}</h1>
        <span className="muted top-list-period">{data?.period_title}</span>
        <span className="spacer" />
      </header>

      <div className="top-list-bar">
        <nav className="tabs top-list-kinds collage-layouts">
          {data?.layouts.map((item) => (
            <button key={item.id} className={layout === item.id ? "selected" : ""} onClick={() => pick(item.id)}>
              {item.name}
            </button>
          ))}
        </nav>
        <div className="segmented" role="tablist">
          {PERIODS.map((name) => (
            <button key={name} role="tab" aria-selected={period === name}
                    className={`${period === name ? "selected" : ""}${name === "all" && locked ? " locked" : ""}`}
                    onClick={() => {
                      if (name === "all" && locked) return showPremium("history");
                      setPeriod(name);
                      setOffset(0);
                    }}>
              {t(`stats.period.${name}`)}{name === "all" && locked && <Icon name="lock" />}
            </button>
          ))}
        </div>
      </div>

      {error && <p className="error">{error}</p>}
      {data && (
        <section className="card collage-card">
          <div className="collage-head">
            {chosen && <p className="muted collage-summary">{chosen.summary}</p>}
            {data.albums.length > 0 && (
              <div className="collage-share">
                {shared && <span className="muted">{shared}</span>}
                <button className="button" onClick={() => share("save")}><Icon name="download" />{t("wrapped.share.save")}</button>
                <button className="button" onClick={() => share("copy")}><Icon name="layers" />{t("wrapped.share.copy")}</button>
              </div>
            )}
          </div>
          {data.albums.length === 0 ? <p className="empty">{data.empty}</p> : (
            <div className="collage-shot" ref={shot}>
              <div className="collage-stage" style={{ width: SIDE }}>
                <Layout id={layout} data={data} />
              </div>
              <div className="collage-mark">
                <strong>Songlog</strong>
                <span className="muted">{chosen?.name} · {data.period_title}</span>
              </div>
            </div>
          )}
        </section>
      )}
    </div>
  );
}
