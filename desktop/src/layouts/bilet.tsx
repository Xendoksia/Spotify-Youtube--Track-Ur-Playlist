/** The Ticket layout's own drawings (canvas "düzen temaları", Bilet): concert tickets with stubs. The tiles are
 * small tickets with a serial number on their stub, a number one is a whole ticket with its fields, a punched hole
 * and a barcode made from its name, and the hours are a rubber stamp. The rest is its stylesheet (bilet.css). The
 * phone draws the same (layouts/bilet.dart). */

import { createContext, ReactNode, useContext, useId } from "react";
import { useTexts } from "../i18n";

/** The shown period's name, printed on the number ones' tickets */
export const PeriodTitleContext = createContext("");

export function usePeriodTitle(): string {
  return useContext(PeriodTitleContext);
}

/** A small number from a text, the same each time, for a barcode that belongs to its name */
function seeded(text: string): () => number {
  let state = 2166136261;
  for (const char of text) state = Math.imul(state ^ char.charCodeAt(0), 16777619);
  return () => {
    state = Math.imul(state ^ (state >>> 15), 2246822507);
    state = Math.imul(state ^ (state >>> 13), 3266489909);
    state ^= state >>> 16;
    return (state >>> 0) / 4294967296;
  };
}

/** The bars of a barcode made from a name: (top, height) pairs over 90 units */
export function barcodeBars(name: string): [number, number][] {
  const random = seeded(name);
  const bars: [number, number][] = [];
  for (let y = 0; y < 90;) {
    const width = 1 + Math.floor(random() * 3);
    bars.push([y, width]);
    y += width + 1 + Math.floor(random() * 2.4);
  }
  return bars;
}

/** A ticket's stub: a serial number down it */
export function TicketStub({ serial }: { serial: string }) {
  return <div className="b-stub"><span className="b-serial">{serial}</span></div>;
}

/** A number one as a whole ticket: the caption and the period across its top, the picture and names, the fields of
 * plays, time and rank, and on its stub a big 1, a punched hole and a barcode made from its name */
export function Ticket({ caption, title, subtitle, picture, plays, time, change }: {
  caption: string; title: string; subtitle: string; picture: ReactNode; plays: string; time: string; change: ReactNode;
}) {
  const { t } = useTexts();
  const period = usePeriodTitle();
  return (
    <>
      <div className="b-main ticket">
        <div className="b-top">
          <span className="hero-caption">{caption}</span>
          <span className="b-no">{period}</span>
        </div>
        <div className="b-body">
          {picture}
          <div className="hero-text">
            <span className="hero-title">{title}</span>
            <span className="hero-subtitle">{subtitle}</span>
          </div>
        </div>
        <div className="b-fields">
          <div><small>{t("layout.bilet.plays")}</small><b>{plays}</b></div>
          <div><small>{t("layout.bilet.time")}</small><b>{time || "–"}</b></div>
          <div><small>{t("layout.bilet.rank")}</small><b>{change ?? "–"}</b></div>
        </div>
      </div>
      <div className="b-stub">
        <span className="b-rank">1<small>{t("layout.bilet.rank")}</small></span>
        <span className="b-hole" />
        <svg className="b-code" viewBox="0 0 34 92" aria-hidden>
          {barcodeBars(title).map(([y, height]) => <rect key={y} x="0" y={y} width="34" height={height} />)}
        </svg>
      </div>
    </>
  );
}

const MIDDLE = 130;

function slice(r0: number, r1: number, a0: number, a1: number): string {
  const at = (r: number, a: number) => `${(MIDDLE + r * Math.sin(a)).toFixed(2)},${(MIDDLE - r * Math.cos(a)).toFixed(2)}`;
  return `M${at(r1, a0)} A${r1},${r1} 0 0 1 ${at(r1, a1)} L${at(r0, a1)} A${r0},${r0} 0 0 0 ${at(r0, a0)} Z`;
}

/** The hours as a rubber stamp: a slice for each hour as far out as its plays, the busiest darkest, its hour in the
 * middle and round the rim the busiest hour and its plays, all in worn ink */
export function TicketStamp({ values, peakLabel }: { values: number[]; peakLabel: string }) {
  const { t, number } = useTexts();
  const worn = useId();
  const ring = useId();
  const most = Math.max(...values, 1);
  const peak = values.indexOf(most);
  const step = (2 * Math.PI) / values.length;
  const hour = `${String(peak).padStart(2, "0")}:00`;
  const line = `${t("layout.bilet.stamp").toLocaleUpperCase()} • ${peakLabel.toLocaleUpperCase()} ${hour} • ${t("layout.bilet.stamp_plays", { count: number(most) }).toLocaleUpperCase()} • `;
  return (
    <svg className="b-stampsvg" viewBox="0 0 260 260" role="img" aria-label={`${peakLabel}: ${hour}, ${number(most)}`}>
      <defs>
        <filter id={worn}>
          <feTurbulence type="fractalNoise" baseFrequency="1.3" numOctaves="2" seed="4" />
          <feColorMatrix type="matrix" values="0 0 0 0 0  0 0 0 0 0  0 0 0 0 0  0 0 0 -3.2 2.35" />
          <feComposite in="SourceGraphic" operator="in" />
        </filter>
        <path id={ring} d="M130,30 a100,100 0 1,1 0,200 a100,100 0 1,1 0,-200" />
      </defs>
      <g filter={`url(#${worn})`} transform="rotate(-7 130 130)">
        <circle className="st" cx="130" cy="130" r="122" strokeWidth="3.2" />
        <circle className="st" cx="130" cy="130" r="112" strokeWidth="1.3" />
        <circle className="st" cx="130" cy="130" r="90" strokeWidth="1.3" />
        <text className="rt"><textPath href={`#${ring}`} textLength="620" lengthAdjust="spacing">{line}{line}</textPath></text>
        {values.map((value, index) => value ? (
          <path key={index} className="sl" style={{ opacity: index === peak ? 1 : 0.45 + (0.45 * value) / most }}
                d={slice(38, 40 + (46 * value) / most, index * step + 0.04, (index + 1) * step - 0.04)} />
        ) : null)}
        <text className="c1" x="130" y="140">{String(peak).padStart(2, "0")}</text>
        <text className="c2" x="130" y="156">{peakLabel.toLocaleUpperCase()}</text>
      </g>
    </svg>
  );
}
