/** The Teletext layout's own drawings (canvas "düzen temaları", Teletekst): an eighties television's teletext page.
 * Teletext cannot draw a circle, so the hours are 24 columns of blocks with the busiest in the page's teletext color.
 * The pictures stay as they are. The rest is its stylesheet (tele.css). The phone draws the same
 * (layouts/tele.dart). */

import { useTexts } from "../i18n";

/** The hours as 24 columns of separated blocks, a few hours named under them and the busiest written out */
export function TeleHours({ values, peakLabel }: { values: number[]; peakLabel: string }) {
  const { t, number } = useTexts();
  const most = Math.max(...values, 1);
  const peak = values.indexOf(most);
  return (
    <>
      <div className="tt-hours" role="img" aria-label={`${peakLabel}: ${String(peak).padStart(2, "0")}:00, ${number(most)}`}>
        {values.map((value, hour) => (
          <span key={hour} className={hour === peak ? "pk" : value ? "" : "zero"}
                style={{ height: value ? `${Math.max(7, Math.round(((value / most) * 140) / 7) * 7)}px` : "5px" }} />
        ))}
      </div>
      <div className="tt-axis">
        {[0, 6, 12, 18, 23].map((hour) => (
          <span key={hour} style={{ left: `${(((hour + 0.5) / 24) * 100).toFixed(2)}%` }}>{String(hour).padStart(2, "0")}</span>
        ))}
      </div>
      <div className="tt-sum">
        {peakLabel} <b>{`${String(peak).padStart(2, "0")}:00`}</b> {t("layout.bilet.stamp_plays", { count: number(most) })}
      </div>
    </>
  );
}
