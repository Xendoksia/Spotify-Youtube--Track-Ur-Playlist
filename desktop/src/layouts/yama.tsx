/** The Patch layout's own drawings (canvas "düzen temaları", Yama): a rock fan's denim vest. The number one artist is
 * a round patch sewn on, the photo in its middle and the period embroidered round it, and the hours are slices
 * embroidered on a round patch. The rest is its stylesheet (yama.css). The phone draws the same (layouts/yama.dart). */

import { useId } from "react";
import { imageUrl } from "../api";
import { useTexts } from "../i18n";

/** The number one artist as a round patch: its colored edge, a stitched rim, the caption and period round it and
 * the photo in the middle */
export function RoundPatch({ image, ring, title }: { image: string; ring: string; title: string }) {
  const path = useId();
  const clip = useId();
  return (
    <svg className="ym-round" viewBox="0 0 200 200" role="img" aria-label={title}>
      <defs>
        <path id={path} d="M100,100 m-71,0 a71,71 0 1,1 142,0 a71,71 0 1,1 -142,0" />
        <clipPath id={clip}><circle cx="100" cy="100" r="50" /></clipPath>
      </defs>
      <circle className="edge" cx="100" cy="100" r="96" />
      <circle className="edge2" cx="100" cy="100" r="93" />
      <circle className="base" cx="100" cy="100" r="88" />
      <circle className="stitch" cx="100" cy="100" r="83" />
      <text className="ring"><textPath href={`#${path}`} textLength="440" lengthAdjust="spacing">{ring}</textPath></text>
      <image href={imageUrl(image)} x="50" y="50" width="100" height="100" clipPath={`url(#${clip})`}
             preserveAspectRatio="xMidYMid slice" />
      <circle className="stitch" cx="100" cy="100" r="54" />
    </svg>
  );
}

const MIDDLE = 130;

function slice(r0: number, r1: number, a0: number, a1: number): string {
  const at = (r: number, a: number) => `${(MIDDLE + r * Math.sin(a)).toFixed(2)},${(MIDDLE - r * Math.cos(a)).toFixed(2)}`;
  return `M${at(r1, a0)} A${r1},${r1} 0 0 1 ${at(r1, a1)} L${at(r0, a1)} A${r0},${r0} 0 0 0 ${at(r0, a0)} Z`;
}

/** The hours embroidered on a round patch: a slice of satin thread for each hour as far out as its plays, the
 * busiest strongest, its hour and plays in the middle */
export function PatchClock({ values }: { values: number[] }) {
  const { t, number } = useTexts();
  const satin = useId();
  const most = Math.max(...values, 1);
  const peak = values.indexOf(most);
  const step = (2 * Math.PI) / values.length;
  return (
    <svg className="ym-clock" viewBox="0 0 260 260" role="img" aria-label={`${String(peak).padStart(2, "0")}:00, ${number(most)}`}>
      <defs>
        <pattern id={satin} width="4" height="4" patternUnits="userSpaceOnUse" patternTransform="rotate(70)">
          <rect className="thread" width="4" height="4" />
          <rect className="thread-light" width="1.4" height="4" />
        </pattern>
      </defs>
      <circle className="base" cx={MIDDLE} cy={MIDDLE} r="124" />
      <circle className="stitch" cx={MIDDLE} cy={MIDDLE} r="118" />
      {values.map((value, hour) => (
        <path key={hour} fill={`url(#${satin})`} style={{ opacity: hour === peak ? 1 : 0.5 + (0.45 * value) / most }}
              d={slice(44, value ? 46 + (64 * value) / most : 47.5, hour * step + 0.035, (hour + 1) * step - 0.035)} />
      ))}
      <circle className="stitch" cx={MIDDLE} cy={MIDDLE} r="40" />
      {[0, 6, 12, 18].map((hour) => (
        <text key={hour} className="mk" x={MIDDLE + 102 * Math.sin(hour * step)} y={MIDDLE - 102 * Math.cos(hour * step)}>
          {String(hour).padStart(2, "0")}
        </text>
      ))}
      <text className="c1" x={MIDDLE} y={MIDDLE + 6}>{`${String(peak).padStart(2, "0")}:00`}</text>
      <text className="c2" x={MIDDLE} y={MIDDLE + 20}>{t("layout.bilet.stamp_plays", { count: number(most) }).toLocaleUpperCase()}</text>
    </svg>
  );
}
