/** The Zine layout's own drawings (canvas "düzen temaları", Fanzin): a nineties photocopied zine. Titles are words cut
 * out and pasted, the numbers underlined in marker, the number ones circled, the lists' bars highlighter strokes behind
 * the names and the hours drawn by hand with an arrow and a note at the busiest. The pictures stay as they are. The
 * rest is its stylesheet (fanzin.css). The phone draws the same (layouts/fanzin.dart). */

import { ReactNode } from "react";
import { useTexts } from "../i18n";

/** Numbers from a seed, the same each time, so a drawing's wobble does not change between visits */
export function wobble(seed: number): () => number {
  let state = seed >>> 0;
  return () => {
    state = (state + 0x6d2b79f5) >>> 0;
    let t = state;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

/** A text's seed */
export function seedOf(text: string): number {
  let hash = 0;
  for (const char of text) hash = (Math.imul(hash, 31) + char.charCodeAt(0)) | 0;
  return hash;
}

/** A title as words cut out of different pages and pasted side by side */
export function CutWords({ text }: { text: string }) {
  return (
    <span className="cutw">
      {text.split(" ").filter(Boolean).map((word, index) => <span key={index} className={`c${index % 3}`}>{word}</span>)}
    </span>
  );
}

/** A marker line under a number */
export function MarkerUnderline({ seed }: { seed: number }) {
  const r = wobble(seed);
  return (
    <svg className="fz-under" viewBox="0 0 100 10" preserveAspectRatio="none" aria-hidden>
      <path d={`M2,${5 + r() * 2} C30,${3 + r() * 3} 60,${6 + r() * 2} 98,${3 + r() * 3}`} />
    </svg>
  );
}

/** "#1" circled in marker in a number one's corner */
export function CircledOne() {
  return (
    <span className="fz-one" aria-hidden>
      #1
      <svg viewBox="0 0 60 50"><path d="M30,4 C50,2 60,18 55,32 C50,46 18,50 7,38 C-2,27 8,6 34,5 C40,5 44,6 46,8" /></svg>
    </span>
  );
}

/** A highlighter stroke as long as a share, behind a row's name */
export function Highlighter({ seed, share, children }: { seed: number; share: number; children: ReactNode }) {
  const r = wobble(seed);
  return (
    <div className="fz-mark">
      <svg className="fz-swipe" viewBox="0 0 100 20" preserveAspectRatio="none" aria-hidden
           style={{ width: `calc(${Math.max(8, share * 100).toFixed(1)}% + 4px)` }}>
        <path d={`M${1 + r() * 2},${4 + r() * 3} C30,${2 + r() * 3} 70,${3 + r() * 3} ${99 - r() * 2},${2 + r() * 3} L${98 - r() * 3},${16 + r() * 3} C70,${17 + r() * 2} 30,${15 + r() * 3} ${2 + r() * 2},${17 + r() * 2} Z`} />
      </svg>
      {children}
    </div>
  );
}

/** The hours drawn by hand: a wobbly rim, a wedge for each hour as far out as its plays, the busiest inked, and an
 * arrow to it from a note under the rim */
export function ZineClock({ values }: { values: number[] }) {
  const { t, number } = useTexts();
  const c = 130;
  const most = Math.max(...values, 1);
  const peak = values.indexOf(most);
  const step = (2 * Math.PI) / values.length;
  const r = wobble(7);
  const at = (radius: number, angle: number) =>
    `${(c + radius * Math.sin(angle) + (r() - 0.5) * 2.2).toFixed(1)},${(c - radius * Math.cos(angle) + (r() - 0.5) * 2.2).toFixed(1)}`;
  const wedges = values.map((value, hour) => {
    if (!value) return null;
    const reach = 34 + (76 * value) / most;
    const a0 = hour * step + 0.03;
    const a1 = (hour + 1) * step - 0.03;
    return <path key={hour} className={`w${hour === peak ? " pk" : ""}`}
                 d={`M${at(32, a0)} L${at(reach, a0)} L${at(reach + 1, (a0 + a1) / 2)} L${at(reach, a1)} L${at(32, a1)} Z`} />;
  });
  let rim = "";
  for (let k = 0; k <= 48; k++) rim += (k ? "L" : "M") + at(116, (k / 48) * 2 * Math.PI);
  const pointer = (peak + 0.5) * step;
  const tip = [c + 116 * Math.sin(pointer), c - 116 * Math.cos(pointer)];
  const hour = `${String(peak).padStart(2, "0")}:00`;
  return (
    <svg className="fz-clock" viewBox="-16 -16 292 320" role="img" aria-label={`${hour}, ${number(most)}`}>
      <path className="rim" d={rim} />
      {wedges}
      {/* No 12 at the foot, where the note is written */}
      {[0, 6, 18].map((mark) => (
        <text key={mark} className="mk" x={c + 132 * Math.sin(mark * step)} y={c - 132 * Math.cos(mark * step)}>
          {String(mark).padStart(2, "0")}
        </text>
      ))}
      <path className="arrow" d={`M30,276 C14,214 ${tip[0] - 30},${tip[1] + 50} ${tip[0].toFixed(1)},${(tip[1] + 6).toFixed(1)} M${(tip[0] - 7).toFixed(1)},${(tip[1] + 3).toFixed(1)} L${tip[0].toFixed(1)},${(tip[1] + 6).toFixed(1)} L${(tip[0] - 1).toFixed(1)},${(tip[1] + 13).toFixed(1)}`} />
      <text className="note" x="4" y="296">{t("layout.fanzin.note", { hour, count: number(most) })}</text>
    </svg>
  );
}
