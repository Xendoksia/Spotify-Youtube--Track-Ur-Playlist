/** The Jazz layout's own drawings (canvas "düzen temaları", Caz): a sixties jazz record's sleeve. The number ones sit
 * on blocks of the page's color with the month's catalog number, and the hours are black slices on a disc of the
 * second color. The pictures stay as they are. The rest is its stylesheet (caz.css). The phone draws the same
 * (layouts/caz.dart). */

import { createContext, useContext } from "react";
import { useTexts } from "../i18n";

/** The shown period's catalog number, as a record's: "SNG-1226" for December 2026 */
export const CatalogContext = createContext("");

export function useCatalog(): string {
  return useContext(CatalogContext);
}

/** The catalog number of a week, month or year [offset] periods back, by the month it starts in */
export function catalogOf(period: string, offset: number, today = new Date()): string {
  const start = period === "week" ? new Date(today.getFullYear(), today.getMonth(), today.getDate() - 7 * offset)
    : period === "month" ? new Date(today.getFullYear(), today.getMonth() - offset, 1)
      : period === "year" ? new Date(today.getFullYear() - offset, 0, 1) : null;
  if (!start) return "SNG-0000";
  const year = String(start.getFullYear() % 100).padStart(2, "0");
  return period === "year" ? `SNG-00${year}` : `SNG-${String(start.getMonth() + 1).padStart(2, "0")}${year}`;
}

const MIDDLE = 130;

function slice(r0: number, r1: number, a0: number, a1: number): string {
  const at = (r: number, a: number) => `${(MIDDLE + r * Math.sin(a)).toFixed(2)},${(MIDDLE - r * Math.cos(a)).toFixed(2)}`;
  return `M${at(r1, a0)} A${r1},${r1} 0 0 1 ${at(r1, a1)} L${at(r0, a1)} A${r0},${r0} 0 0 0 ${at(r0, a0)} Z`;
}

/** The hours as black slices on a disc of the second color, the busiest in the page's color, its hour in the hole */
export function JazzClock({ values, peakLabel }: { values: number[]; peakLabel: string }) {
  const { number } = useTexts();
  const most = Math.max(...values, 1);
  const peak = values.indexOf(most);
  const step = (2 * Math.PI) / values.length;
  return (
    <svg className="cz-clock" viewBox="0 0 260 260" role="img" aria-label={`${peakLabel}: ${String(peak).padStart(2, "0")}:00, ${number(most)}`}>
      <circle className="disc" cx={MIDDLE} cy={MIDDLE} r="114" />
      {values.map((value, hour) => value ? (
        <path key={hour} className={`sl${hour === peak ? " pk" : ""}`}
              d={slice(40, 40 + (74 * value) / most, hour * step + 0.02, (hour + 1) * step - 0.02)} />
      ) : null)}
      <circle className="hole" cx={MIDDLE} cy={MIDDLE} r="36" />
      <text className="c1" x={MIDDLE} y={MIDDLE + 8}>{String(peak).padStart(2, "0")}</text>
      <text className="c2" x={MIDDLE} y={MIDDLE + 22}>{peakLabel.toLocaleUpperCase()}</text>
      {[0, 6, 12, 18].map((hour) => (
        <text key={hour} className="mk" x={MIDDLE + 124 * Math.sin(hour * step)} y={MIDDLE - 124 * Math.cos(hour * step)}>
          {String(hour).padStart(2, "0")}
        </text>
      ))}
    </svg>
  );
}
