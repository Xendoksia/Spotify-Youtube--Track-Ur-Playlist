/** The Synthwave layout's own drawings (canvas "düzen temaları", Synthwave): an eighties sunset. The number ones stand
 * before a small striped sun and the hours are neon slices on a polar grid. The big sun and the grid to the horizon
 * at the page's top are its stylesheet's (synth.css). The phone draws the same (layouts/synth.dart). */

import { useTexts } from "../i18n";

const MIDDLE = 130;

function slice(r0: number, r1: number, a0: number, a1: number): string {
  const at = (r: number, a: number) => `${(MIDDLE + r * Math.sin(a)).toFixed(2)},${(MIDDLE - r * Math.cos(a)).toFixed(2)}`;
  return `M${at(r1, a0)} A${r1},${r1} 0 0 1 ${at(r1, a1)} L${at(r0, a1)} A${r0},${r0} 0 0 0 ${at(r0, a0)} Z`;
}

/** The hours as neon slices on a polar grid, the busiest in the second neon, its hour and plays in the middle */
export function SynthClock({ values }: { values: number[] }) {
  const { t, number } = useTexts();
  const most = Math.max(...values, 1);
  const peak = values.indexOf(most);
  const step = (2 * Math.PI) / values.length;
  return (
    <svg className="sw-clock" viewBox="0 0 260 260" role="img" aria-label={`${String(peak).padStart(2, "0")}:00, ${number(most)}`}>
      {[40, 66, 92, 116].map((r) => <circle key={r} className="grid" cx={MIDDLE} cy={MIDDLE} r={r} />)}
      {Array.from({ length: 12 }, (_, k) => {
        const a = (k * Math.PI) / 6;
        return <line key={k} className="grid" x1={MIDDLE + 40 * Math.sin(a)} y1={MIDDLE - 40 * Math.cos(a)}
                     x2={MIDDLE + 116 * Math.sin(a)} y2={MIDDLE - 116 * Math.cos(a)} />;
      })}
      {values.map((value, hour) => value ? (
        <path key={hour} className={`sl${hour === peak ? " pk" : ""}`}
              d={slice(42, 42 + (72 * value) / most, hour * step + 0.04, (hour + 1) * step - 0.04)} />
      ) : null)}
      {[0, 6, 12, 18].map((hour) => (
        <text key={hour} className="mk" x={MIDDLE + 128 * Math.sin(hour * step)} y={MIDDLE - 128 * Math.cos(hour * step)}>
          {String(hour).padStart(2, "0")}
        </text>
      ))}
      <text className="c1" x={MIDDLE} y={MIDDLE + 4}>{`${String(peak).padStart(2, "0")}:00`}</text>
      <text className="c2" x={MIDDLE} y={MIDDLE + 18}>{t("layout.bilet.stamp_plays", { count: number(most) }).toLocaleUpperCase()}</text>
    </svg>
  );
}
