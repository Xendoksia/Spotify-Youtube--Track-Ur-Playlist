/** Last week's moments (api/moments.py, chosen 2026-12-24): on Mondays on top of this week's statistics, at most
 * three things that really happened, the share window a click away in the moments design. Nothing when nothing
 * stood out. */

import { useCallback, useEffect, useState } from "react";
import { get } from "../api";
import Card from "../components/Card";
import { Moment } from "../components/ShareCard";
import { useTexts } from "../i18n";
import ShareDialog from "./Share";

export interface MomentsData {
  title: string;
  period: string;
  items: Moment[];
}

export function useLastWeekMoments(): MomentsData | null {
  const [data, setData] = useState<MomentsData | null>(null);
  const load = useCallback(() => {
    get<MomentsData>("/api/moments").then(setData, () => {});
  }, []);
  useEffect(load, [load]);
  useEffect(() => window.tracker.onEvent((message) => {
    if (message.event === "synced" || message.event === "plays") load();
  }), [load]);
  return data;
}

export function MomentRows({ items }: { items: Moment[] }) {
  return (
    <ul className="moments">
      {items.map((moment) => (
        <li key={moment.kind} className={`moment moment-${moment.kind}`}>
          <span className="moment-dot">{moment.badge}</span>
          <span className="moment-text">
            <span className="moment-label">{moment.label}</span>
            <strong>{moment.title}</strong>
            <span className="muted">{moment.detail}</span>
          </span>
        </li>
      ))}
    </ul>
  );
}

export default function MomentsCard() {
  const { t } = useTexts();
  const data = useLastWeekMoments();
  const [sharing, setSharing] = useState(false);
  const close = useCallback(() => setSharing(false), []);
  if (!data || data.items.length === 0 || new Date().getDay() !== 1) return null;
  const actions = <span className="muted">{data.period}</span>;
  return (
    <Card icon="star" title={data.title} className="moments-card" actions={actions}>
      <MomentRows items={data.items} />
      <div className="moments-actions">
        <button className="button primary" onClick={() => setSharing(true)}>{t("share.button")}</button>
      </div>
      {sharing && <ShareDialog period="week" offset={1} start="moments" onClose={close} />}
    </Card>
  );
}
