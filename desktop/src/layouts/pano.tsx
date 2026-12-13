/** The Board layout's own drawings (canvas "düzen temaları", Pano): an airport's departure board. Numbers turn on
 * flaps of their own, names on wide modules, the number ones are the board's first line with their fields, and the
 * hours a grid of 24 cells lit by their plays. The rest is its stylesheet (pano.css). The phone draws the same
 * (layouts/pano.dart). */

import { useTexts } from "../i18n";

/** A number with each character on a flap of its own, turning in when it changes */
export function Flaps({ text }: { text: string }) {
  return (
    <span className="cells" key={text}>
      {[...text].map((char, index) =>
        char === " " ? <span key={index} className="fl-gap" />
          : <span key={index} className="fl" style={{ ["--i" as string]: index }}>{char}</span>)}
    </span>
  );
}

/** A name on one wide module */
export function Module({ text, sub = false, className = "" }: { text: string; sub?: boolean; className?: string }) {
  return <span className={`fm${sub ? " sub" : ""} ${className}`} key={text}>{text}</span>;
}

/** A name broken into up to two lines of about [width] letters */
export function boardLines(text: string, width: number): string[] {
  const lines = [""];
  for (const word of text.toLocaleUpperCase().split(" ")) {
    const last = lines[lines.length - 1];
    if (`${last} ${word}`.trim().length > width && last) lines.push(word);
    else lines[lines.length - 1] = `${last} ${word}`.trim();
  }
  return lines.slice(0, 2);
}

/** The hours as a grid of 24 cells lit by their plays, the busiest framed, and its hour and plays under it */
export function BoardHours({ values, peakLabel }: { values: number[]; peakLabel: string }) {
  const { t, number } = useTexts();
  const most = Math.max(...values, 1);
  const peak = values.indexOf(most);
  return (
    <>
      <div className="pn-hours" role="img" aria-label={`${peakLabel}: ${String(peak).padStart(2, "0")}:00, ${number(most)}`}>
        {values.map((value, hour) => {
          const lit = value / most;
          return (
            <div key={hour} className={`pn-cell${lit > 0.55 ? " hot" : ""}${hour === peak ? " pk" : ""}`}
                 style={{ ["--v" as string]: lit.toFixed(2) }}>
              <small>{String(hour).padStart(2, "0")}</small>
              <b>{number(value)}</b>
            </div>
          );
        })}
      </div>
      <div className="pn-sum">
        <span className="pn-h">{peakLabel}</span>
        <Flaps text={`${String(peak).padStart(2, "0")}:00`} />
        <Module text={t("layout.bilet.stamp_plays", { count: number(most) })} sub />
      </div>
    </>
  );
}
