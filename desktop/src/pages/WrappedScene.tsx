/** The summary's "stage" theme (api/wrapped_scene.py): the song of the month as a polaroid, the artist on a
 * ticket, the top songs on a setlist, the top artists on a festival poster, the new artists as a card collection,
 * the hours as a pulse, the music age as a receipt and the genres on a mixer. Drawn at the phone's size
 * (wrapped_scene.dart) and scaled up, so both apps show one layout. Each comes in its own way, once: the polaroid
 * develops, the ticket's stub tears off, the tally marks are drawn, the poster's names are stamped, the cards are
 * dealt, the pulse sweeps, the receipt is printed and the faders rise. */

import type { CSSProperties } from "react";

import Picture from "../components/Picture";

export type ScenePart =
  | { type: "polaroid"; src: string; caption: string; notes: string[] }
  | { type: "ticket"; photo: string; badge: string; tour: string; name: string; line: string;
      fields: { label: string; value: string }[] }
  | { type: "setlist"; title: string; period: string; note: string;
      rows: { title: string; artist: string; plays: number; tally: boolean }[] }
  | { type: "festival"; dates: string; name: string; stage: string; artists: string[]; more: string; line: string }
  | { type: "cards"; front: { name: string; src: string; lines: string[]; badge: string } | null;
      back: { name: string; src: string; line: string }[] }
  | { type: "pulse"; hours: number[]; peak: number }
  | { type: "receipt"; shop: string; head: string; lines: { label: string; value: string }[];
      totals: { label: string; value: string }[]; age_label: string; age: number; thanks: string }
  | { type: "mixer"; channels: { name: string; value: number; text: string }[] };

export const SCENE_PARTS = new Set(["polaroid", "ticket", "setlist", "festival", "cards", "pulse", "receipt", "mixer"]);

/** How long a row's tally marks take to draw, each stroke a little after the one before */
const STROKE_MS = 28;

/** Tally marks in groups of five, the fifth across the four, drawn one after another from start (ms) */
function Tally({ count, start }: { count: number; start: number }) {
  const groups = [];
  let stroke = 0;
  for (let left = count, g = 0; left > 0; left -= 5, g++) {
    const n = Math.min(5, left);
    const lines: [number, number, number, number][] = [];
    for (let i = 0; i < Math.min(4, n); i++) lines.push([2 + i * 4, 2, 2 + i * 4, 14]);
    if (n === 5) lines.push([0, 12, 16, 4]);
    groups.push(
      <svg key={g} width="17" height="16" viewBox="0 0 17 16" aria-hidden="true">
        {lines.map(([x1, y1, x2, y2], i) => (
          <line key={i} x1={x1} y1={y1} x2={x2} y2={y2} pathLength={1}
                style={{ animationDelay: `${start + (stroke++) * STROKE_MS}ms` }} />
        ))}
      </svg>,
    );
  }
  return <span className="setlist-tally">{groups}</span>;
}

/** When each setlist row's marks begin: one row after the other */
function tallyStarts(rows: { plays: number; tally: boolean }[]): number[] {
  let at = 500;
  return rows.map((row) => {
    const start = at;
    at += (row.tally ? row.plays + Math.floor(row.plays / 5) : 4) * STROKE_MS + 150;
    return start;
  });
}

const later = (ms: number): CSSProperties => ({ animationDelay: `${ms}ms` });

/** A barcode's bars, the same for the same text */
function Barcode({ text }: { text: string }) {
  const bars = Array.from({ length: 30 }, (_, i) => 1 + ((text.charCodeAt(i % text.length) * (i + 7)) % 4));
  return <span className="ticket-barcode" aria-hidden="true">{bars.map((w, i) => <span key={i} style={{ width: w }} />)}</span>;
}

export default function ScenePartView({ part }: { part: ScenePart }) {
  switch (part.type) {
    case "polaroid":
      return (
        <div className="scene scene-polaroid">
          <div className="polaroid">
            <span className="polaroid-pin" />
            <Picture src={part.src} alt="" className="polaroid-photo" />
            <span className="polaroid-caption hand">{part.caption}</span>
          </div>
          <div className="polaroid-notes hand">
            {part.notes.map((note, i) => <span key={i} className={`polaroid-note note-${i}`} style={later(1900 + i * 450)}>{note}</span>)}
          </div>
        </div>
      );
    case "ticket":
      return (
        <div className="scene scene-ticket">
          {/* The ticket and its stub are two pieces, so nothing is left behind where the stub tears off */}
          <div className="ticket-body">
            <div className="ticket-photo">
              <Picture src={part.photo} alt="" />
              <span className="ticket-badge">{part.badge}</span>
            </div>
            <div className="ticket-head"><span className="ticket-tour">{part.tour}</span><span className="ticket-name">{part.name}</span></div>
            <div className="ticket-fields">
              {part.fields.map((field) => (
                <span key={field.label}><span className="ticket-label">{field.label}</span><span className="ticket-value">{field.value}</span></span>
              ))}
            </div>
            {part.line && <div className="ticket-line">{part.line}</div>}
          </div>
          <div className="ticket-stub">
            <Barcode text={part.name} />
          </div>
        </div>
      );
    case "setlist": {
      const starts = tallyStarts(part.rows);
      const done = starts.length ? starts[starts.length - 1] + 900 : 500;
      return (
        <div className="scene scene-setlist">
          <span className="setlist-tape left" /><span className="setlist-tape right" />
          <div className="setlist-head"><span className="setlist-title">{part.title}</span><span>{part.period}</span></div>
          <ol className="setlist-rows">
            {part.rows.map((row, i) => (
              <li key={i}>
                <span className="setlist-row-title"><span className="setlist-rank">{i + 1}</span>
                  <span className={`setlist-song size-${Math.min(i, 3)}`}>{row.title}</span></span>
                <span className="setlist-row-meta"><span>{row.artist}</span>
                  {row.tally ? <Tally count={row.plays} start={starts[i]} />
                    : <span className="setlist-count" style={later(starts[i])}>×{row.plays}</span>}</span>
              </li>
            ))}
          </ol>
          {part.note && <p className="setlist-note hand" style={later(done)}>{part.note}</p>}
        </div>
      );
    }
    case "festival":
      return (
        <div className="scene scene-festival">
          <span className="festival-dates">{part.dates}</span>
          <span className="festival-name">{part.name}</span>
          <span className="festival-rule" />
          {part.artists.length > 0 && <span className="festival-act act-0 stamp" style={later(1700)}>{part.artists[0]}</span>}
          {part.artists.length > 0 && <span className="festival-stage stamp" style={later(1900)}>{part.stage}</span>}
          {part.artists.slice(1, 3).map((name, i) => (
            <span key={i} className={`festival-act act-${i + 1} stamp`} style={later(1250 - i * 350)}>{name}</span>
          ))}
          {part.artists.length > 3 && (
            <span className="festival-act act-3 stamp" style={later(500)}>{part.artists.slice(3).join("  ·  ")}</span>
          )}
          <span className="festival-rule" />
          {part.more && <span className="festival-more">{part.more}</span>}
          {part.line && <span className="festival-line">{part.line}</span>}
        </div>
      );
    case "cards":
      return (
        <div className="scene scene-cards">
          {part.back.map((card, i) => (
            <div key={i} className={`collect-card back-${i} dealt`} style={later(300 + i * 150)}>
              <Picture src={card.src} alt="" className="collect-photo" />
              <span className="collect-name">{card.name}</span>
              <span className="collect-line">{card.line}</span>
            </div>
          ))}
          {part.front && (
            <div className="collect-card front flipped" style={later(1100)}>
              <span className="collect-badge">{part.front.badge}</span>
              <Picture src={part.front.src} alt="" className="collect-photo" />
              <span className="collect-name">{part.front.name}</span>
              {part.front.lines.map((line, i) => <span key={i} className="collect-line">{line}</span>)}
            </div>
          )}
        </div>
      );
    case "pulse": {
      const most = Math.max(1, ...part.hours);
      const points = part.hours.flatMap((n, h) => {
        const x = 10 + h * 14.5;
        const amp = (n / most) * 120;
        return [`${x},150`, `${x + 4},${150 - amp}`, `${x + 7},${150 + amp * 0.35}`, `${x + 10},150`];
      }).join(" ");
      return (
        <div className="scene scene-pulse">
          <svg viewBox="0 0 358 230" role="img" aria-label="">
            <polyline points={points} pathLength={1} className="pulse-line" />
            {[0, 6, 12, 18].map((h) => <text key={h} x={10 + h * 14.5} y={222}>{String(h).padStart(2, "0")}</text>)}
            <circle cx={14 + part.peak * 14.5} cy={30} r={5} className="pulse-peak" />
          </svg>
        </div>
      );
    }
    case "receipt":
      return (
        <div className="scene receipt-printer">
        <span className="receipt-slot" />
        <div className="scene-receipt">
          <span className="receipt-shop">{part.shop}</span>
          <span className="receipt-head">{part.head}</span>
          <span className="receipt-rule" />
          {part.lines.map((line) => (
            <span key={line.label} className="receipt-line"><span>{line.label}</span><span className="receipt-dots" /><span>{line.value}</span></span>
          ))}
          <span className="receipt-rule" />
          {part.totals.map((line) => (
            <span key={line.label} className="receipt-line"><span>{line.label}</span><span className="receipt-dots" /><span>{line.value}</span></span>
          ))}
          <span className="receipt-line total"><span>{part.age_label}</span><span>{part.age}</span></span>
          <span className="receipt-rule" />
          <span className="receipt-thanks">{part.thanks}</span>
        </div>
        </div>
      );
    case "mixer": {
      const loudest = Math.max(1, ...part.channels.map((c) => c.value));
      return (
        <div className="scene scene-mixer">
          {part.channels.map((channel, i) => {
            const lit = Math.round((channel.value / loudest) * 12);
            return (
              <div key={channel.name} className="mixer-channel">
                <span className="mixer-knob"><span style={{ rotate: `${-120 + (channel.value / loudest) * 240}deg`, ...later(300 + i * 120) }} /></span>
                <div className="mixer-strip">
                  <span className="mixer-leds">
                    {Array.from({ length: 12 }, (_, k) => (
                      <span key={k} className={k < lit ? (k >= 10 ? "red" : k >= 7 ? "amber" : "green") : ""}
                            style={k < lit ? later(500 + i * 120 + k * 70) : undefined} />
                    ))}
                  </span>
                  <span className="mixer-slot">
                    <span className="mixer-cap" style={{ bottom: 8 + (channel.value / loudest) * 170, ...later(300 + i * 120),
                                                         "--rise": `${(channel.value / loudest) * 170}px` } as CSSProperties} />
                  </span>
                </div>
                <span className="mixer-value">{channel.text}</span>
                <span className={`mixer-tape hand tilt-${i % 2}`}>{channel.name.replace(/^Alternative /i, "Alt ")}</span>
              </div>
            );
          })}
        </div>
      );
    }
  }
}
