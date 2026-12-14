import { useTexts } from "../i18n";
import { useCountUp } from "./motion";
import Sparkline, { TrendPoint } from "./Sparkline";
import { usePageLayout } from "../layouts";
import { PixelMeter, previousShare } from "../layouts/pixel";
import { HifiDisplay } from "../layouts/hifi";
import { TicketStub } from "../layouts/bilet";
import { CutWords, MarkerUnderline, seedOf } from "../layouts/fanzin";
import { Flaps } from "../layouts/pano";
import { ConsoleLights } from "../layouts/uzay";
import { hexOf } from "../layouts/siber";
import { KANJI } from "../layouts/ukiyo";

export interface TileData {
  name: string;
  label: string;
  value: number;
  text: string;
  /** Numbers and durations count up to new values; dates and names ("text") are shown as they are */
  kind: "number" | "duration" | "text";
  delta?: { text: string; kind: "up" | "down" | "same" } | null;
  /** The value per day (or month) of the period, drawn as a line under it */
  trend?: TrendPoint[];
}

export default function Tile({ tile }: { tile: TileData }) {
  const { number, duration } = useTexts();
  const shown = useCountUp(tile.kind === "text" ? 0 : tile.value);
  const layout = usePageLayout();
  const share = (layout === "pixel" || layout === "uzay") && tile.delta ? previousShare(tile.delta.text, tile.delta.kind) : null;
  const value = tile.kind === "text" ? tile.text
    : tile.kind === "duration" ? (tile.value ? duration(shown) : tile.text) : number(shown);
  const body = (
    <>
      {/* The Woodblock print layout's word for the tile in Japanese on a vermilion slip */}
      {layout === "ukiyo" && KANJI[tile.name] && <span className="uk-kanji" aria-hidden>{KANJI[tile.name]}</span>}
      <span className="tile-label">{layout === "fanzin" ? <CutWords text={tile.label} /> : tile.label}</span>
      {layout === "tele" ? (
        // The Teletext layout's numbers in double height
        <span className={`tile-value${tile.kind === "text" ? " text" : ""}`}><span className="tt-dh">{value}</span></span>
      ) : layout === "pano" ? (
        // The Board layout's numbers turn on flaps, a name on one module
        <span className={`tile-value${tile.kind === "text" ? " text" : ""}`}>
          {tile.kind === "text" ? <span className="fm">{value}</span> : <Flaps text={value} />}
        </span>
      ) : layout === "hifi" ? (
        // The Hi-Fi layout shows the number on a display glass
        <HifiDisplay text={value} className={`tile-value${tile.kind === "text" ? " text" : ""}`} />
      ) : (
        <span className={`tile-value${tile.kind === "text" ? " text" : ""}`} title={tile.kind === "text" ? tile.text : undefined}>
          {value}
        </span>
      )}
      {layout === "fanzin" && <MarkerUnderline seed={seedOf(tile.name)} />}
      {/* The Cyberpunk layout reads the number again in hexadecimal */}
      {layout === "siber" && tile.kind !== "text" && <span className="sb-hex">{hexOf(tile.value)}</span>}
      {share !== null && (layout === "uzay"
        // The Space opera layout's row of console lights
        ? <ConsoleLights share={share} label={tile.delta?.text ?? ""} />
        : <PixelMeter share={share} label={tile.delta?.text ?? ""} />)}
      {tile.delta !== undefined && (
        <span className={`tile-delta delta-${tile.delta?.kind ?? "none"}`}>{tile.delta?.text ?? " "}</span>
      )}
      {tile.trend && <Sparkline points={tile.trend} />}
    </>
  );
  // The Ticket layout's tile is a small ticket, its number as the serial on its stub
  if (layout === "bilet") {
    return (
      <section className="tile">
        <div className="b-main">{body}</div>
        <TicketStub serial={`No ${String(Math.round(tile.kind === "text" ? 0 : tile.value) % 10000).padStart(4, "0")}`} />
      </section>
    );
  }
  return <section className="tile">{body}</section>;
}
