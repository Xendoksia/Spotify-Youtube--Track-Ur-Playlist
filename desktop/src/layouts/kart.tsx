/** The Card game layout's own parts (canvas "dört tema", Kart oyunu): a collectible card game's table. The number
 * ones are trading cards with a rarity frame, the days stacks of cards and the hours a wheel of 24 gems. Its felt,
 * card frames, rank gems and deck list are its stylesheet's (kart.css). The phone draws the same
 * (layouts/kart.dart). */

import { useLayoutEffect, useRef, useState } from "react";
import { useTexts } from "../i18n";
import Picture from "../components/Picture";
import type { Bucket } from "../components/ColumnChart";

/** A number one as a trading card: its name on a plate, its picture in the art window, a type line, its plays in the
 * corner, framed in its rarity (the song legendary, the artist epic) */
export function TradingCard({ image, title, round, time, plays }: {
  image: string; title: string; round: boolean; time: string; plays?: number;
}) {
  const { t, number } = useTexts();
  return (
    <div className={`kt-card${round ? " epic" : " legend"}`}>
      <span className="nm">{title}</span>
      <span className={`art${round ? " round" : ""}`}><Picture src={image} alt={title} round={round} className="hero-picture" /></span>
      <span className="box"><span>{t(round ? "layout.kart.artist" : "layout.kart.track")}</span><span>{time}</span></span>
      {plays !== undefined && <span className="pw">{number(plays)}</span>}
    </div>
  );
}

/** The rarity line under a number one's names */
export function Rarity({ round }: { round: boolean }) {
  const { t } = useTexts();
  return <span className={`kt-rar${round ? " epic" : " legend"}`}>{t(round ? "layout.kart.epic" : "layout.kart.legend")}</span>;
}

/** The days as stacks of cards, as many as the day's plays allow, the top one face down; the highest starred with its
 * day and plays, the empty days at the end left bare */
export function CardStacks({ buckets }: { buckets: Bucket[] }) {
  const { number } = useTexts();
  const box = useRef<HTMLDivElement>(null);
  const [width, setWidth] = useState(0);
  useLayoutEffect(() => {
    const element = box.current!;
    const measure = () => setWidth(element.clientWidth);
    measure();
    const watch = new ResizeObserver(measure);
    watch.observe(element);
    return () => watch.disconnect();
  }, []);
  const values = buckets.map((bucket) => bucket.value);
  const most = Math.max(...values, 1);
  const peak = values.indexOf(Math.max(...values));
  let last = values.length - 1;
  while (last >= 0 && !values[last]) last--;
  const W = width || 480;
  const H = 150;
  const base = 128;
  const top = 26;
  const cw = W / values.length;
  const every = buckets.length > 16 ? Math.ceil(buckets.length / 12) : 1;
  return (
    <div className="kt-stack-box" ref={box}>
      {width > 0 && (
        <svg className="kt-stack" width={W} height={H + 6} viewBox={`0 -6 ${W} ${H + 6}`} role="img"
             aria-label={buckets[peak] ? (buckets[peak].peak ?? `${buckets[peak].label} · ${number(values[peak])}`) : undefined}>
          {values.map((value, index) => {
            const x0 = index * cw + 1.2, w = cw - 2.4;
            if (index > last || !value) {
              return <rect key={index} className="zero" x={x0} y={base - 2} width={w} height={2} />;
            }
            const cards = Math.max(1, Math.round(((base - top) * value) / most / 4));
            const y = base - 4 * cards;
            const right = x0 + w / 2 < W * 0.62;
            return (
              <g key={index}>
                <title>{buckets[index].tooltip}</title>
                {Array.from({ length: cards }, (_, k) => (
                  <rect key={k} className={`cd${k === cards - 1 ? " back" : ""}`} x={x0 + (k % 2) * 0.6} y={base - 4 * (k + 1)} width={w}
                        height={k === cards - 1 ? 5 : 3.4} rx={1} />
                ))}
                {index === peak && (
                  <>
                    <path className="star" transform={`translate(${x0 + w / 2} ${y - 13})`}
                          d="M0,0 l2.4,4.8 5.3,.8 -3.8,3.7 .9,5.2 -4.8,-2.5 -4.8,2.5 .9,-5.2 -3.8,-3.7 5.3,-.8z" />
                    <text className="tag" x={x0 + w / 2 + (right ? 11 : -11)} y={y - 4} textAnchor={right ? "start" : "end"}>
                      {(buckets[index].peak ?? `${buckets[index].label} · ${number(value)}`)}
                    </text>
                  </>
                )}
              </g>
            );
          })}
          <line className="gd" x1="0" y1={base} x2={W} y2={base} />
          {buckets.map((bucket, index) => index % every === 0 ? (
            <text key={`l${index}`} className="day" x={(index + 0.5) * cw} y={base + 17}>{bucket.label}</text>
          ) : null)}
        </svg>
      )}
    </div>
  );
}

/** The hours as a wheel of 24 gems, each as large as its hour's plays, the busiest in gold, its hour in the middle */
export function GemWheel({ values }: { values: number[] }) {
  const { t, number } = useTexts();
  const c = 130;
  const most = Math.max(...values, 1);
  const peak = values.indexOf(most);
  const step = (2 * Math.PI) / values.length;
  const at = (r: number, a: number) => [c + r * Math.sin(a), c - r * Math.cos(a)];
  return (
    <svg className="kt-wheel" viewBox="-14 -14 288 288" role="img" aria-label={`${String(peak).padStart(2, "0")}:00, ${number(most)}`}>
      <circle className="rim" cx={c} cy={c} r="112" />
      <circle className="rim" cx={c} cy={c} r="80" />
      {values.map((value, hour) => {
        const [x, y] = at(96, (hour + 0.5) * step);
        const s = value ? 4 + (9 * value) / most : 3;
        return <rect key={hour} className={`gem${value ? "" : " off"}${hour === peak ? " pk" : ""}`} x={x - s} y={y - s}
                     width={2 * s} height={2 * s} rx="2" transform={`rotate(45 ${x} ${y})`} />;
      })}
      <text className="c1" x={c} y={c + 4}>{`${String(peak).padStart(2, "0")}:00`}</text>
      <text className="c2" x={c} y={c + 22}>{t("layout.bilet.stamp_plays", { count: number(most) })}</text>
      {[0, 6, 12, 18].map((hour) => {
        const [x, y] = at(128, hour * step);
        return <text key={hour} className="mk" x={x} y={y}>{String(hour).padStart(2, "0")}</text>;
      })}
    </svg>
  );
}
