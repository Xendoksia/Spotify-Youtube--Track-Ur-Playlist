/** The Space opera layout's own parts (canvas "destan temaları", Uzay operası): a space saga. The number one song
 * floats over a hologram projector, the artist is a ringed planet, the tiles
 * have a row of console lights and the hours are a radar scope locked on the busiest hour. Its panels, blades of
 * light and the days' targeting display are its stylesheet's (uzay.css). The phone draws the same
 * (layouts/uzay.dart). */

import { useTexts } from "../i18n";
import Picture from "../components/Picture";

/** A song's name without its edition note, for the High fantasy layout's map ("Sad But True - Remastered 2021" → "Sad But True") */
export function shortTitle(title: string): string {
  return title.replace(/\s+-\s+((\d{4}\s+)?Remaster(ed)?|Live|Mono|Radio Edit|Single Version)\b.*$/i, "");
}

/** Ten console lights, as many lit as the period reaches of the previous one, the last in yellow past it */
export function ConsoleLights({ share, label }: { share: number; label: string }) {
  const lit = Math.max(0, Math.min(10, Math.round(share * 10)));
  return (
    <span className="uz-bank" role="img" aria-label={label}>
      {Array.from({ length: 10 }, (_, k) => (
        <i key={k} className={k < lit ? (share > 1 && k === 9 ? "on over" : "on") : undefined} />
      ))}
    </span>
  );
}

/** The number one song over a hologram projector: its cover as it is, the cone of light under it */
export function Hologram({ image, title }: { image: string; title: string }) {
  return (
    <div className="uz-holo">
      <span className="uz-beam" />
      <span className="uz-emit" />
      <Picture src={image} alt={title} className="hero-picture" />
    </div>
  );
}

/** The ring round the planet: its back half behind the photo, its front half with a moon over it */
function Ring({ front }: { front: boolean }) {
  return (
    <svg className={`uz-ring${front ? " front" : ""}`} viewBox="-62 -58 124 116" aria-hidden>
      <g transform="rotate(-16)">
        <path d={front ? "M-58,0 A58,14 0 0 0 58,0" : "M-58,0 A58,14 0 0 1 58,0"} />
        {front && <circle className="moon" cx="35" cy="11.2" r="3.6" />}
      </g>
    </svg>
  );
}

/** The number one artist as a ringed planet */
export function Planet({ image, title }: { image: string; title: string }) {
  return (
    <div className="uz-planet">
      <Ring front={false} />
      <Picture src={image} alt={title} round className="hero-picture" />
      <Ring front />
    </div>
  );
}

const MIDDLE = 130;

function slice(r0: number, r1: number, a0: number, a1: number): string {
  const at = (r: number, a: number) => `${(MIDDLE + r * Math.sin(a)).toFixed(2)},${(MIDDLE - r * Math.cos(a)).toFixed(2)}`;
  return `M${at(r1, a0)} A${r1},${r1} 0 0 1 ${at(r1, a1)} L${at(r0, a1)} A${r0},${r0} 0 0 0 ${at(r0, a0)} Z`;
}

/** The hours on a radar scope: slices as long as their plays, the sweep arm locked on the busiest in yellow, its
 * hour and plays on the hub */
export function RadarClock({ values }: { values: number[] }) {
  const { t, number } = useTexts();
  const most = Math.max(...values, 1);
  const peak = values.indexOf(most);
  const step = (2 * Math.PI) / values.length;
  const at = (r: number, a: number) => [MIDDLE + r * Math.sin(a), MIDDLE - r * Math.cos(a)];
  const arm = (peak + 0.5) * step;
  const [ax, ay] = at(122, arm);
  return (
    <svg className="uz-radar" viewBox="-18 -18 296 296" role="img" aria-label={`${String(peak).padStart(2, "0")}:00, ${number(most)}`}>
      <circle className="scope" cx={MIDDLE} cy={MIDDLE} r="124" />
      {[46, 74, 100, 122].map((r) => <circle key={r} className="rg" cx={MIDDLE} cy={MIDDLE} r={r} />)}
      {[0, 1, 2, 3].map((k) => {
        const [x1, y1] = at(32, (k * Math.PI) / 2);
        const [x2, y2] = at(122, (k * Math.PI) / 2);
        return <line key={k} className="rg" x1={x1} y1={y1} x2={x2} y2={y2} />;
      })}
      {values.map((_, hour) => {
        const [x1, y1] = at(117, hour * step);
        const [x2, y2] = at(124, hour * step);
        return <line key={hour} className="tk" x1={x1} y1={y1} x2={x2} y2={y2} />;
      })}
      <g className="sweep">
        {Array.from({ length: 12 }, (_, k) => (
          <path key={k} className="tr" style={{ opacity: 0.24 * (1 - k / 12) }} d={slice(0, 122, arm - (k + 1) * 0.075, arm - k * 0.075)} />
        ))}
        <line className="arm" x1={MIDDLE} y1={MIDDLE} x2={ax} y2={ay} />
      </g>
      {values.map((value, hour) => value ? (
        <path key={hour} className={`sl${hour === peak ? " pk" : ""}`}
              d={slice(34, 34 + (84 * value) / most, hour * step + 0.035, (hour + 1) * step - 0.035)} />
      ) : null)}
      <circle className="hub" cx={MIDDLE} cy={MIDDLE} r="30" />
      <text className="c1" x={MIDDLE} y={MIDDLE + 2}>{`${String(peak).padStart(2, "0")}:00`}</text>
      <text className="c2" x={MIDDLE} y={MIDDLE + 15}>{t("layout.bilet.stamp_plays", { count: number(most) }).toLocaleUpperCase()}</text>
      {[0, 6, 12, 18].map((hour) => {
        const [x, y] = at(138, hour * step);
        return <text key={hour} className="mk" x={x} y={y}>{String(hour).padStart(2, "0")}</text>;
      })}
    </svg>
  );
}
