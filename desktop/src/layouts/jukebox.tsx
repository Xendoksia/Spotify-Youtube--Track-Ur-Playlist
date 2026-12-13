/** The Jukebox layout's own drawings (canvas "düzen temaları", Jukebox): a fifties jukebox. The number one song
 * spins as a 45 in an arched window with its cover as the label, the number one artist sits in a chrome porthole, the
 * lists' rows are title strips and the hours a sunburst round a chrome hub. The rest is its stylesheet
 * (jukebox.css). The phone draws the same (layouts/jukebox.dart). */

import { useId } from "react";
import { imageUrl } from "../api";
import { useTexts } from "../i18n";

/** The number one's picture: the song as a spinning 45 in an arch of colored rings, the artist in a chrome porthole */
export function JukeboxPicture({ image, round }: { image: string; round: boolean }) {
  if (round) return <div className="jb-port"><img src={imageUrl(image)} alt="" /></div>;
  return (
    <div className="jb-arch">
      <div className="jb-disc"><img src={imageUrl(image)} alt="" /></div>
    </div>
  );
}

/** A list's row as a title strip: the title, a band in the row's colors with its artist, and a line of its plays */
export function TitleStrip({ title, subtitle, share }: { title: string; subtitle: string; share: number }) {
  return (
    <div className="jb-paper">
      <span className="jb-title">{title}</span>
      <span className="jb-band">{subtitle || " "}</span>
      <span className="jb-meter"><i style={{ width: `${(share * 100).toFixed(1)}%` }} /></span>
    </div>
  );
}

const MIDDLE = 130;

function slice(r0: number, r1: number, a0: number, a1: number): string {
  const at = (r: number, a: number) => `${(MIDDLE + r * Math.sin(a)).toFixed(2)},${(MIDDLE - r * Math.cos(a)).toFixed(2)}`;
  return `M${at(r1, a0)} A${r1},${r1} 0 0 1 ${at(r1, a1)} L${at(r0, a1)} A${r0},${r0} 0 0 0 ${at(r0, a0)} Z`;
}

/** The hours as a sunburst: faint rays behind, a slice for each hour as far out as its plays, the busiest strongest,
 * and on the chrome hub the busiest hour and its plays */
export function JukeboxSun({ values, peakLabel }: { values: number[]; peakLabel: string }) {
  const { t, number } = useTexts();
  const chrome = useId();
  const most = Math.max(...values, 1);
  const peak = values.indexOf(most);
  const step = (2 * Math.PI) / values.length;
  return (
    <svg className="jb-sun" viewBox="0 0 260 260" role="img"
         aria-label={`${peakLabel}: ${String(peak).padStart(2, "0")}:00, ${number(most)}`}>
      <defs>
        <linearGradient id={chrome} x1="0" y1="0" x2="0" y2="1">
          <stop offset="0" stopColor="#ffffff" />
          <stop offset="0.45" stopColor="#cfd4db" />
          <stop offset="0.5" stopColor="#8a919c" />
          <stop offset="0.65" stopColor="#dfe3e8" />
          <stop offset="1" stopColor="#f4f5f7" />
        </linearGradient>
      </defs>
      {values.map((_, hour) => hour % 2 ? null : <path key={`r${hour}`} className="ray" d={slice(34, 120, hour * step, (hour + 1) * step)} />)}
      {values.map((value, hour) => (
        <path key={hour} className="sl" style={{ opacity: hour === peak ? 1 : 0.4 + (0.5 * value) / most }}
              d={slice(38, value ? 40 + (72 * value) / most : 41.5, hour * step + 0.035, (hour + 1) * step - 0.035)} />
      ))}
      {[0, 6, 12, 18].map((hour) => (
        <text key={hour} className="mk" x={MIDDLE + 128 * Math.sin(hour * step)} y={MIDDLE - 128 * Math.cos(hour * step)}>
          {String(hour).padStart(2, "0")}
        </text>
      ))}
      <circle cx={MIDDLE} cy={MIDDLE} r="34" fill={`url(#${chrome})`} stroke="#8a919c" />
      <text className="c1" x={MIDDLE} y={MIDDLE + 3}>{`${String(peak).padStart(2, "0")}:00`}</text>
      <text className="c2" x={MIDDLE} y={MIDDLE + 16}>{t("layout.bilet.stamp_plays", { count: number(most) }).toLocaleUpperCase()}</text>
    </svg>
  );
}
