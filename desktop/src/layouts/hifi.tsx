/** The Hi-Fi layout's own drawings (canvas "düzen temaları", Hi-Fi): an eighties stereo's front panel. Numbers on a
 * display glass with a faint 888 behind them, the number ones on VU meters whose red zone starts at the second's
 * plays, the lists' bars as LED ladders and the hours as an LED ring round a volume knob. The rest is its stylesheet
 * (hifi.css). The phone draws the same (layouts/hifi.dart). */

import { ReactNode, useId } from "react";
import { useTexts } from "../i18n";

/** A number on the display glass, its unlit segments (every digit an 8) faintly behind it */
export function HifiDisplay({ text, className = "", children }: { text: string; className?: string; children?: ReactNode }) {
  return (
    <span className={`hf-disp ${className}`}>
      <span className="hf-ghost" aria-hidden>{text.replace(/\d/g, "8")}</span>
      <span className="hf-lit">{text}</span>
      {children}
    </span>
  );
}

/** The meter's full scale for a number of plays: the smallest of 5, 10, 25, 50, 100, 250... it fits */
export function meterScale(plays: number): number {
  for (let size = 1; ; size *= 10) {
    for (const step of [5, 10, 25]) if (plays <= step * size) return step * size;
  }
}

const CX = 140;
const CY = 168;
const R = 118;

function point(r: number, degrees: number): [number, number] {
  const a = (degrees * Math.PI) / 180;
  return [CX + r * Math.sin(a), CY - r * Math.cos(a)];
}

function arc(r: number, from: number, to: number): string {
  const [x0, y0] = point(r, from);
  const [x1, y1] = point(r, to);
  return `M${x0.toFixed(1)} ${y0.toFixed(1)}A${r} ${r} 0 0 1 ${x1.toFixed(1)} ${y1.toFixed(1)}`;
}

/** A VU meter for a number one: the needle at its plays, the red zone from the second's plays to the end, so how far
 * the needle is into the red is how far ahead the number one is */
export function HifiMeter({ plays, second, label }: { plays: number; second: number; label: string }) {
  const { t, number } = useTexts();
  const scale = meterScale(plays);
  const step = scale / 5;
  const angle = (value: number) => -50 + (100 * Math.min(value, scale)) / scale;
  const ticks: ReactNode[] = [];
  for (let value = 0; value <= scale; value += step / 2) {
    const major = value % step === 0;
    const [x0, y0] = point(R, angle(value));
    const [x1, y1] = point(R + (major ? 9 : 5), angle(value));
    ticks.push(<line key={`t${value}`} className="tick" x1={x0} y1={y0} x2={x1} y2={y1} />);
    if (major) {
      const [tx, ty] = point(R - 13, angle(value));
      ticks.push(<text key={`n${value}`} className="num" x={tx} y={ty + 3}>{number(value)}</text>);
    }
  }
  const [zx, zy] = point(R + 16, angle(second));
  return (
    <svg className="hf-vu" viewBox="0 0 280 150" role="img"
         aria-label={`${label}: ${t("layout.hifi.meter", { plays: number(plays), second: number(second) })}`}>
      <rect className="face" width="280" height="150" rx="6" />
      {second > 0 && <path className="zone" d={arc(R + 4, angle(second), 50)} />}
      <path className="arc" d={arc(R, -50, 50)} />
      {ticks}
      {second > 0 && <text className="zl" x={zx} y={zy} textAnchor="middle">{t("layout.hifi.second")}</text>}
      <text className="lbl" x="140" y="117">{label}</text>
      <g className="needle" style={{ ["--a" as string]: `${angle(plays).toFixed(1)}deg` }}>
        <line x1={CX} y1={CY} x2={CX} y2={CY - R - 4} />
      </g>
      <rect className="base" y="124" width="280" height="26" />
      <text className="bl" x="140" y="141">{t("layout.hifi.plays")}</text>
    </svg>
  );
}

/** A share as a ladder of 24 LEDs in the row's colors, the last lit one a little brighter */
export function HifiLadder({ share, label }: { share: number; label: string }) {
  const lit = Math.max(1, Math.round(24 * share));
  return (
    <span className="hf-ladder" role="img" aria-label={label}>
      {Array.from({ length: 24 }, (_, k) => (
        <i key={k} className={k < lit - 1 ? "on" : k === lit - 1 ? "pk" : ""} style={{ ["--k" as string]: k }} />
      ))}
    </span>
  );
}

const SIZE = 260;
const MIDDLE = SIZE / 2;

function slice(r0: number, r1: number, a0: number, a1: number): string {
  const at = (r: number, a: number) => `${(MIDDLE + r * Math.sin(a)).toFixed(2)},${(MIDDLE - r * Math.cos(a)).toFixed(2)}`;
  return `M${at(r1, a0)} A${r1},${r1} 0 0 1 ${at(r1, a1)} L${at(r0, a1)} A${r0},${r0} 0 0 0 ${at(r0, a0)} Z`;
}

/** The hours as an LED ring round a volume knob: six LEDs an hour lit as far as its plays, the knob's pointer on the
 * busiest hour, which the display under it names */
export function HifiKnob({ values, peakLabel }: { values: number[]; peakLabel: string }) {
  const { number, t } = useTexts();
  const metal = useId();
  const most = Math.max(...values, 1);
  const peak = values.indexOf(most);
  const step = (2 * Math.PI) / values.length;
  const pointer = (peak + 0.5) * step;
  return (
    <div className="hf-knobbox">
      <svg className="hf-knob" viewBox="0 0 260 260" role="img" aria-label={`${peakLabel}: ${String(peak).padStart(2, "0")}:00, ${number(most)}`}>
        <defs>
          <radialGradient id={metal} cx="40%" cy="35%" r="70%">
            <stop offset="0" stopColor="#f4f5f7" />
            <stop offset="0.55" stopColor="#a9afb8" />
            <stop offset="1" stopColor="#5d636c" />
          </radialGradient>
        </defs>
        {values.map((value, hour) => {
          const middle = (hour + 0.5) * step;
          const lit = value ? Math.max(1, Math.ceil((6 * value) / most)) : 0;
          return Array.from({ length: 6 }, (_, k) => {
            const r0 = 62 + k * 8.4;
            return (
              <path key={`${hour}-${k}`} className={k < lit ? `seg-on${hour === peak ? " pk" : ""}` : "seg-off"}
                    d={slice(r0, r0 + 6, middle - step * 0.34, middle + step * 0.34)} />
            );
          });
        })}
        {[0, 6, 12, 18].map((hour) => (
          <text key={hour} className="mk" x={MIDDLE + 124 * Math.sin(hour * step)} y={MIDDLE - 124 * Math.cos(hour * step)}>
            {String(hour).padStart(2, "0")}
          </text>
        ))}
        <circle cx={MIDDLE} cy={MIDDLE} r="50" fill={`url(#${metal})`} />
        {Array.from({ length: 60 }, (_, k) => {
          const a = (k / 60) * 2 * Math.PI;
          return <line key={k} className="knurl" x1={MIDDLE + 44 * Math.sin(a)} y1={MIDDLE - 44 * Math.cos(a)}
                       x2={MIDDLE + 49 * Math.sin(a)} y2={MIDDLE - 49 * Math.cos(a)} />;
        })}
        <circle cx={MIDDLE} cy={MIDDLE} r="38" fill={`url(#${metal})`} opacity="0.7" />
        <line className="ptr" x1={MIDDLE + 14 * Math.sin(pointer)} y1={MIDDLE - 14 * Math.cos(pointer)}
              x2={MIDDLE + 36 * Math.sin(pointer)} y2={MIDDLE - 36 * Math.cos(pointer)} />
      </svg>
      <div className="hf-peak">
        <HifiDisplay text={`${String(peak).padStart(2, "0")}:00 · ${number(most)}`} />
        <span className="hf-peak-label">{peakLabel} · {t("layout.hifi.plays")}</span>
      </div>
    </div>
  );
}
