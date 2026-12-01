/** The summary's "analog" theme (api/wrapped_analog.py): the song of the month on a cassette, the artist on a
 * magazine cover, the top songs on a jukebox, the top artists as record spines on a shelf, the new artists as
 * passport stamps, the hours on an equalizer, the music age on a radio dial and the genres as record crates. Drawn
 * at the phone's size (wrapped_analog.dart) and scaled up. Each comes in its own way: the reels turn and the counter
 * runs, the cover zooms out, the jukebox lights chase, the spines slide in, the stamps thump, the bars dance, the
 * needle tunes in and the records flip up. */

import { CSSProperties, useEffect, useState } from "react";
import { useCountUp } from "../components/motion";
import Picture from "../components/Picture";

export type AnalogPart =
  | { type: "cassette"; label: string; side: string; period: string; counter: number; counter_label: string }
  | { type: "magazine"; photo: string; masthead: string; issue: string; badge: string; name: string;
      lines: { big: string; text: string }[]; foot: string }
  | { type: "jukebox"; rows: { code: string; title: string; artist: string; plays: string; cover: string }[] }
  | { type: "shelf"; photo: string; spines: { name: string; plays: string; width: number }[] }
  | { type: "passport"; page: string; stamps: { name: string; date: string; shape: string; label: string }[] }
  | { type: "equalizer"; hours: number[]; peak: number; from: number }
  | { type: "radio"; brand: string; display: string; born: number; first: number; last: number;
      segments: { decade: number; value: number }[] }
  | { type: "crates"; crates: { name: string; share: string; value: number; covers: string[] }[] };

export const ANALOG_PARTS = new Set(["cassette", "magazine", "jukebox", "shelf", "passport", "equalizer", "radio", "crates"]);

const later = (ms: number): CSSProperties => ({ animationDelay: `${ms}ms` });

function Reel() {
  return (
    <svg className="cassette-reel" viewBox="-30 -30 60 60" aria-hidden="true">
      <circle r="30" className="reel-tape" />
      <circle r="22" className="reel-hub" />
      <g className="reel-spokes">
        {[0, 120, 240].map((a) => <line key={a} x1="0" y1="0" x2="0" y2="-15" transform={`rotate(${a})`} />)}
      </g>
      <circle r="6" className="reel-core" />
    </svg>
  );
}

/** The tape counter running up from 000 to the plays */
function Counter({ value }: { value: number }) {
  const [started, setStarted] = useState(false);
  useEffect(() => {
    const timer = window.setTimeout(() => setStarted(true), 400);
    return () => window.clearTimeout(timer);
  }, []);
  const shown = Math.round(useCountUp(started ? value : 0));
  return <span className="cassette-counter">{String(shown).padStart(3, "0")}</span>;
}

/** Where each passport stamp sits and how it is turned */
const STAMP_SPOTS: [number, number, number][] = [
  [18, 20, -8], [178, 28, 6], [24, 150, -4], [196, 150, 10], [30, 268, -12], [168, 278, 4], [70, 372, -5],
];

export default function AnalogPartView({ part }: { part: AnalogPart }) {
  switch (part.type) {
    case "cassette":
      return (
        <div className="scene scene-cassette">
          <div className="cassette-label">
            <div className="cassette-label-head"><span>{part.side}</span><span>{part.period}</span></div>
            <span className="cassette-title hand">{part.label}</span>
            <div className="cassette-window"><Reel /><Reel /></div>
          </div>
          <span className="cassette-counter-label">{part.counter_label}</span>
          <Counter value={part.counter} />
        </div>
      );
    case "magazine":
      return (
        <div className="scene scene-magazine">
          <Picture src={part.photo} alt="" className="magazine-photo" />
          <div className="magazine-shade" />
          <div className="magazine-top"><span className="magazine-masthead">{part.masthead}</span><span>{part.issue}</span></div>
          <div className="magazine-lines">
            {part.lines.map((line, i) => (
              <span key={i} className="magazine-line" style={later(700 + i * 250)}>
                {line.big && <span className="magazine-big">{line.big}</span>}{line.text}
              </span>
            ))}
          </div>
          <div className="magazine-foot" style={later(1200)}>
            <span className="magazine-badge">{part.badge}</span>
            <span className="magazine-name">{part.name}</span>
            {part.foot && <span className="magazine-text">{part.foot}</span>}
          </div>
        </div>
      );
    case "jukebox":
      return (
        <div className="scene scene-jukebox">
          <span className="jukebox-lights" />
          <div className="jukebox-rows">
            {part.rows.map((row, i) => (
              <div key={row.code} className={`jukebox-row${i === 0 ? " lit" : ""}`} style={later(300 + i * 160)}>
                <span className="jukebox-code">{row.code}</span>
                <span className="jukebox-text"><span className="jukebox-title">{row.title}</span><span className="jukebox-artist">{row.artist}</span></span>
                <span className="jukebox-plays">{row.plays}</span>
              </div>
            ))}
          </div>
        </div>
      );
    case "shelf":
      return (
        <div className="scene scene-shelf">
          <Picture src={part.photo} alt="" className="shelf-photo" />
          <div className="shelf-spines">
            {part.spines.map((spine, i) => (
              <div key={i} className={`shelf-spine tone-${i}${i === 0 ? " first" : ""}`}
                   style={{ width: 20 + spine.width * 44, height: i === 0 ? 360 : 330 - i * 6, ...later(200 + i * 140) }}>
                <span className="spine-rank">{i + 1}</span>
                <span className="spine-name">{spine.name}</span>
                <span className="spine-plays">{spine.plays}</span>
              </div>
            ))}
          </div>
          <div className="shelf-board" />
        </div>
      );
    case "passport":
      return (
        <div className="scene scene-passport">
          {part.stamps.map((stamp, i) => {
            const [x, y, rot] = STAMP_SPOTS[i % STAMP_SPOTS.length];
            return (
              <div key={i} className={`stamp-mark ${stamp.shape} ink-${i % 4}`}
                   style={{ left: x, top: y, "--turn": `${rot}deg`, ...later(300 + i * 220) } as CSSProperties}>
                <span className="stamp-label">{stamp.label}</span>
                <span className="stamp-name">{stamp.name}</span>
                <span className="stamp-date">{stamp.date}</span>
              </div>
            );
          })}
          <span className="passport-page">{part.page}</span>
        </div>
      );
    case "equalizer": {
      const most = Math.max(1, ...part.hours);
      return (
        <div className="scene scene-equalizer">
          <div className="eq-bars">
            {part.hours.map((n, h) => (
              <span key={h} className={`eq-bar${h === part.peak ? " peak" : h >= part.from && h < part.from + 6 ? " busy" : ""}`}
                    style={{ height: 4 + (n / most) * 150, ...later(h * 40), "--dance": `${(h % 5) * -0.3}s` } as CSSProperties} />
            ))}
          </div>
          <div className="eq-axis">{["00", "06", "12", "18", "23"].map((label) => <span key={label}>{label}</span>)}</div>
        </div>
      );
    }
    case "radio": {
      const x = (year: number) => 24 + ((year - part.first) / (part.last - part.first)) * 290;
      const ticks = [];
      for (let y = part.first; y <= part.last; y++) {
        ticks.push(<line key={y} x1={x(y)} y1={y % 10 === 0 ? 30 : 38} x2={x(y)} y2={52} className={y % 10 === 0 ? "major" : ""} />);
      }
      return (
        <div className="scene scene-radio">
          <div className="radio-top"><span className="radio-brand">{part.brand}</span><span className="radio-display">{part.display}</span></div>
          <div className="radio-dial">
            <svg viewBox="0 0 338 110" role="img" aria-label={part.display}>
              {Array.from({ length: Math.floor((part.last - part.first) / 10) + 1 }, (_, i) => Math.ceil(part.first / 10) * 10 + i * 10)
                .filter((y) => y <= part.last)
                .map((y) => <text key={y} x={x(y)} y={22}>{y}</text>)}
              {ticks}
              {part.segments.map((s) => {
                const bars = 1 + Math.round(s.value * 100 / 8);
                return Array.from({ length: bars }, (_, k) => (
                  <rect key={`${s.decade}-${k}`} x={x(s.decade + 5) - 12 + k * 5} y={80 - k * 5} width={3.5} height={6 + k * 5} className="radio-signal" />
                ));
              })}
              <line x1={x(part.born)} y1={0} x2={x(part.born)} y2={110} className="radio-needle"
                    style={{ "--from": `${x(part.first) - x(part.born)}px` } as CSSProperties} />
            </svg>
          </div>
          <div className="radio-bottom"><span className="radio-grille" /><span className="radio-knobs"><span /><span /></span></div>
        </div>
      );
    }
    case "crates":
      return (
        <div className="scene scene-crates">
          {part.crates.map((crate, i) => (
            <div key={crate.name} className="crate" style={{ scale: `${1 - i * 0.03}` }}>
              <span className="crate-tab">{crate.name} {crate.share}</span>
              <span className="crate-records">
                {crate.covers.map((cover, j) => (
                  <span key={j} className="crate-record"
                        style={{ width: 64 - i * 6, height: 64 - i * 6, rotate: `${(j - 1) * 6}deg`, ...later(300 + i * 200 + j * 90) }}>
                    <Picture src={cover} alt="" />
                  </span>
                ))}
              </span>
              {/* As long as its share against the biggest genre's, which a month of one genre fills */}
              <span className="crate-bar" style={{ width: (crate.value / Math.max(1, part.crates[0].value)) * 120 }} />
            </div>
          ))}
        </div>
      );
  }
}
