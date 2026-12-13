/** The Cassette layout's own drawings (canvas "düzen temaları", Kaset): the number one song on a cassette's label
 * whose reels show how far the period has gone, the number one artist on an opened cassette inlay (front, spine and
 * flap), and the hours as slices round a tape reel. The rest is its stylesheet (kaset.css). The phone draws the
 * same (layouts/kaset.dart). */

import { createContext, ReactNode, useContext, useId } from "react";
import { imageUrl } from "../api";
import { useTexts } from "../i18n";

/** How far the shown period has gone: days passed of its days (a period over is full), null without days */
export interface PeriodProgress {
  passed: number;
  days: number;
}

export const PeriodProgressContext = createContext<PeriodProgress | null>(null);

/** The days of a week, month or year and how many have passed, the current one counted, for a period `offset`
 * periods back (0 is the current one) */
export function periodProgress(period: string, offset: number, today = new Date()): PeriodProgress | null {
  const days = period === "week" ? 7
    : period === "month" ? new Date(today.getFullYear(), today.getMonth() + 1, 0).getDate()
      : period === "year" ? (new Date(today.getFullYear(), 1, 29).getMonth() === 1 ? 366 : 365) : 0;
  if (!days) return null;
  if (offset > 0) {
    // A past month or year has its own number of days
    if (period === "month") {
      const month = new Date(today.getFullYear(), today.getMonth() - offset + 1, 0).getDate();
      return { passed: month, days: month };
    }
    if (period === "year") {
      const year = today.getFullYear() - offset;
      const length = new Date(year, 1, 29).getMonth() === 1 ? 366 : 365;
      return { passed: length, days: length };
    }
    return { passed: days, days };
  }
  const passed = period === "week" ? ((today.getDay() + 6) % 7) + 1
    : period === "month" ? today.getDate()
      : Math.floor((today.getTime() - new Date(today.getFullYear(), 0, 1).getTime()) / 86400000) + 1;
  return { passed, days };
}

function teeth(cx: number, cy: number, radius: number, size: number) {
  return Array.from({ length: 6 }, (_, k) => (
    <rect key={k} className="k-tooth" x={cx - size / 2} y={cy - radius} width={size} height={size * 1.5}
          transform={`rotate(${k * 60} ${cx} ${cy})`} />
  ));
}

/** The number one song on a cassette: its name and artist written on the label beside its cover, the label's
 * stripes in the page's colors and the reels as full as the period has gone */
export function Cassette({ title, artist, image }: { title: string; artist: string; image: string }) {
  const { t } = useTexts();
  const progress = useContext(PeriodProgressContext);
  const clip = useId();
  const share = progress ? progress.passed / progress.days : 0.5;
  const right = 13 + 27 * Math.sqrt(share);
  const left = 13 + 27 * Math.sqrt(1 - share);
  // A long name is squeezed into the label's line rather than running past it
  const squeeze = title.length * 7.7 > 178 ? { textLength: 178, lengthAdjust: "spacingAndGlyphs" as const } : {};
  return (
    <svg className="k-cass" viewBox="0 0 300 190" role="img"
         aria-label={progress ? t("layout.kaset.reels", { passed: progress.passed, days: progress.days }) : title}>
      <defs><clipPath id={clip}><rect x="76" y="78" width="148" height="36" rx="6" /></clipPath></defs>
      <rect className="k-shell" x="2" y="2" width="296" height="186" rx="14" />
      {[[13, 13], [287, 13], [13, 177], [287, 177], [150, 180]].map(([x, y]) => <circle key={`${x}${y}`} className="k-screw" cx={x} cy={y} r="3.2" />)}
      <rect className="k-label" x="16" y="13" width="268" height="118" rx="6" />
      <text className="k-side" x="26" y="45">A</text>
      <line className="k-rule" x1="50" y1="47" x2="232" y2="47" />
      <line className="k-rule" x1="50" y1="66" x2="232" y2="66" />
      <text className="k-ttl" x="52" y="43" {...squeeze}>{title}</text>
      <text className="k-art" x="52" y="62">{artist}</text>
      <rect className="k-sticker" x="240" y="19" width="38" height="38" rx="2" />
      <image href={imageUrl(image)} x="242" y="21" width="34" height="34" preserveAspectRatio="xMidYMid slice" />
      <rect className="k-s1" x="16" y="72" width="268" height="12" />
      <rect className="k-s2" x="16" y="84" width="268" height="12" />
      <rect className="k-s3" x="16" y="96" width="268" height="12" />
      <rect className="k-win" x="76" y="78" width="148" height="36" rx="6" />
      <g clipPath={`url(#${clip})`}>
        <circle className="k-tape" cx="104" cy="96" r={left} />
        <circle className="k-tape" cx="196" cy="96" r={right} />
      </g>
      <g className="k-reel"><circle className="k-hub" cx="104" cy="96" r="12" />{teeth(104, 96, 12, 3.2)}</g>
      <g className="k-reel"><circle className="k-hub" cx="196" cy="96" r="12" />{teeth(196, 96, 12, 3.2)}</g>
      {progress && <text className="k-small" x="26" y="124">C-{progress.days}</text>}
      {progress && (
        <text className="k-small" x="274" y="124" textAnchor="end">
          {t("layout.kaset.day", { passed: progress.passed, days: progress.days })}
        </text>
      )}
      <path className="k-head" d="M66 188 L82 146 H218 L234 188 Z" />
      <circle className="k-hole" cx="104" cy="170" r="5" />
      <circle className="k-hole" cx="196" cy="170" r="5" />
      <rect className="k-hole" x="140" y="158" width="20" height="8" rx="2" />
    </svg>
  );
}

/** The number one artist on an opened cassette inlay: the photo on its front, the name down its spine and the
 * numbers on its flap */
export function CassetteCard({ title, spine, image, children }: {
  title: string; spine: string; image: string; children: ReactNode;
}) {
  return (
    <div className="k-jcard">
      <div className="k-front">
        <img src={imageUrl(image)} alt="" />
        <span className="k-band" />
        <span className="k-name">{title}</span>
      </div>
      <div className="k-spine"><span>{spine}</span></div>
      <div className="k-flap">{children}</div>
    </div>
  );
}

/** The three printed stripes of a cassette's maker, in the page's colors */
export function CassetteMark() {
  return <span className="k-mark" aria-hidden><i /><i /><i /></span>;
}

const SIZE = 260;
const MIDDLE = SIZE / 2;

function slice(r0: number, r1: number, a0: number, a1: number): string {
  const point = (r: number, a: number) => `${(MIDDLE + r * Math.sin(a)).toFixed(2)},${(MIDDLE - r * Math.cos(a)).toFixed(2)}`;
  return `M${point(r1, a0)} A${r1},${r1} 0 0 1 ${point(r1, a1)} L${point(r0, a1)} A${r0},${r0} 0 0 0 ${point(r0, a0)} Z`;
}

/** The hours as tape wound round a reel: a slice for each hour as far out as its plays, hatched in the page's color,
 * the busiest hour on the hub */
export function CassetteReel({ values, peakLabel }: { values: number[]; peakLabel: string }) {
  const { number } = useTexts();
  const hatch = useId();
  const most = Math.max(...values, 1);
  const peak = values.indexOf(most);
  const step = (2 * Math.PI) / values.length;
  const inner = 44;
  const outer = 110;
  // The turning teeth are a drawing of their own over the reel, so the hatched slices are not drawn again on every
  // frame of their turn
  return (
    <div className="k-reelbox">
    <svg className="k-reelsvg" viewBox="-14 -14 288 288" role="img"
         aria-label={`${peakLabel}: ${String(peak).padStart(2, "0")}:00, ${number(most)}`}>
      <defs>
        <pattern id={hatch} width="5" height="5" patternUnits="userSpaceOnUse" patternTransform="rotate(45)">
          <rect className="k-hatch-ground" width="5" height="5" />
          <rect className="k-hatch-line" width="2" height="5" />
        </pattern>
      </defs>
      <circle className="k-flange" cx={MIDDLE} cy={MIDDLE} r="120" />
      <circle className="k-pack" cx={MIDDLE} cy={MIDDLE} r={(inner + outer) / 2} />
      {values.map((value, hour) => {
        const reach = value ? inner + 3 + ((outer - inner - 3) * value) / most : inner + 1.5;
        return <path key={hour} className="k-slice" fill={`url(#${hatch})`} d={slice(inner, reach, hour * step + 0.03, (hour + 1) * step - 0.03)} />;
      })}
      <circle className="k-hubbig" cx={MIDDLE} cy={MIDDLE} r="38" />
      <text className="k-c1" x={MIDDLE} y={MIDDLE + 4}>{`${String(peak).padStart(2, "0")}:00`}</text>
      <text className="k-c2" x={MIDDLE} y={MIDDLE + 20}>{peakLabel}</text>
      {[0, 6, 12, 18].map((hour) => (
        <text key={hour} className="k-mk" x={MIDDLE + 133 * Math.sin(hour * step)} y={MIDDLE - 133 * Math.cos(hour * step)}>
          {String(hour).padStart(2, "0")}
        </text>
      ))}
    </svg>
    <svg className="k-reelsvg k-teeth" viewBox="-14 -14 288 288" aria-hidden>
      <g className="k-reel"><circle cx={MIDDLE} cy={MIDDLE} r="38" fill="none" />{teeth(MIDDLE, MIDDLE, 36, 4)}</g>
    </svg>
    </div>
  );
}
