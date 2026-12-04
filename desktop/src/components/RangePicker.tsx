/** The statistics of days picked by hand, with Premium: a calendar button beside the periods opening two dates.
 * Without Premium the button shows a lock and leads to Premium. The period it gives is
 * "range:2026-11-04:2026-11-20", both days in it (core: listening.picked_range). The phone has the same
 * (screens/listening/period_bar.dart). */

import { useContext, useEffect, useRef, useState } from "react";
import { useTexts } from "../i18n";
import Icon from "./Icon";
import { ShowPremiumContext, usePlan } from "./Premium";

const RANGE = "range:";

/** A day as the date fields write it, in local time */
function day(moment: Date): string {
  const pad = (value: number) => String(value).padStart(2, "0");
  return `${moment.getFullYear()}-${pad(moment.getMonth() + 1)}-${pad(moment.getDate())}`;
}

export const isRange = (period: string) => period.startsWith(RANGE);

export default function RangePicker({ period, onPick }: { period: string; onPick: (period: string) => void }) {
  const { t } = useTexts();
  const plan = usePlan();
  const showPremium = useContext(ShowPremiumContext);
  const locked = plan !== null && !plan.limits.custom_range;
  const [open, setOpen] = useState(false);
  const today = day(new Date());
  // The range on display, else the last seven days
  const [from, setFrom] = useState(() => isRange(period) ? period.split(":")[1] : day(new Date(Date.now() - 6 * 86_400_000)));
  const [to, setTo] = useState(() => isRange(period) ? period.split(":")[2] : today);
  const box = useRef<HTMLDivElement>(null);

  // A click elsewhere or Esc closes it
  useEffect(() => {
    if (!open) return;
    const away = (event: MouseEvent) => {
      if (!box.current?.contains(event.target as Node)) setOpen(false);
    };
    const key = (event: KeyboardEvent) => {
      if (event.key === "Escape") setOpen(false);
    };
    document.addEventListener("mousedown", away);
    window.addEventListener("keydown", key);
    return () => {
      document.removeEventListener("mousedown", away);
      window.removeEventListener("keydown", key);
    };
  }, [open]);

  const valid = Boolean(from && to && from <= to && to <= today);
  return (
    <div className="range-picker" ref={box}>
      <button className={`icon-button${isRange(period) ? " selected" : ""}${locked ? " locked" : ""}`}
              title={t("stats.range")} aria-label={t("stats.range")} aria-expanded={open}
              onClick={() => (locked ? showPremium("range") : setOpen(!open))}>
        <Icon name={locked ? "lock" : "calendar"} />
      </button>
      {open && (
        <div className="range-popover" role="dialog" aria-label={t("stats.range")}>
          <strong>{t("stats.range")}</strong>
          <label>
            <span className="muted">{t("stats.range.from")}</span>
            <input className="field" type="date" value={from} max={to || today} onChange={(event) => setFrom(event.target.value)} />
          </label>
          <label>
            <span className="muted">{t("stats.range.to")}</span>
            <input className="field" type="date" value={to} min={from} max={today} onChange={(event) => setTo(event.target.value)} />
          </label>
          <button className="button primary" disabled={!valid}
                  onClick={() => {
                    onPick(`${RANGE}${from}:${to}`);
                    setOpen(false);
                  }}>
            {t("stats.range.show")}
          </button>
        </div>
      )}
    </div>
  );
}
