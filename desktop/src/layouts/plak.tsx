/** The Record Shop layout's own drawings (canvas "düzen temaları", Plak dükkânı): a record shop's crates. The hours
 * are slices on a record's grooves. Its sleeves, dividers, price stickers and tabbed cards are its stylesheet's
 * (plak.css) round the parts the hero and lists give it. The phone draws the same (layouts/plak.dart). */

import { useTexts } from "../i18n";

const MIDDLE = 130;

function slice(r0: number, r1: number, a0: number, a1: number): string {
  const at = (r: number, a: number) => `${(MIDDLE + r * Math.sin(a)).toFixed(2)},${(MIDDLE - r * Math.cos(a)).toFixed(2)}`;
  return `M${at(r1, a0)} A${r1},${r1} 0 0 1 ${at(r1, a1)} L${at(r0, a1)} A${r0},${r0} 0 0 0 ${at(r0, a0)} Z`;
}

/** The hours as slices on a record's grooves, the busiest strongest, its hour and plays on the label */
export function VinylClock({ values }: { values: number[] }) {
  const { t, number } = useTexts();
  const most = Math.max(...values, 1);
  const peak = values.indexOf(most);
  const step = (2 * Math.PI) / values.length;
  return (
    <svg className="pd-vinyl" viewBox="0 0 260 260" role="img" aria-label={`${String(peak).padStart(2, "0")}:00, ${number(most)}`}>
      <circle className="disc" cx={MIDDLE} cy={MIDDLE} r="120" />
      {Array.from({ length: 16 }, (_, k) => <circle key={k} className="groove" cx={MIDDLE} cy={MIDDLE} r={44 + k * 4.6} />)}
      {values.map((value, hour) => value ? (
        <path key={hour} className="sl" style={{ opacity: hour === peak ? 0.95 : 0.35 + (0.45 * value) / most }}
              d={slice(42, 42 + (74 * value) / most, hour * step + 0.03, (hour + 1) * step - 0.03)} />
      ) : null)}
      <circle className="label" cx={MIDDLE} cy={MIDDLE} r="40" />
      <circle cx={MIDDLE} cy={MIDDLE} r="3" fill="#ddd" />
      <text className="c1" x={MIDDLE} y={MIDDLE - 8}>{`${String(peak).padStart(2, "0")}:00`}</text>
      <text className="c2" x={MIDDLE} y={MIDDLE + 16}>{t("layout.bilet.stamp_plays", { count: number(most) })}</text>
      {[0, 6, 12, 18].map((hour) => (
        <text key={hour} className="mk" x={MIDDLE + 129 * Math.sin(hour * step)} y={MIDDLE - 129 * Math.cos(hour * step)}>
          {String(hour).padStart(2, "0")}
        </text>
      ))}
    </svg>
  );
}
