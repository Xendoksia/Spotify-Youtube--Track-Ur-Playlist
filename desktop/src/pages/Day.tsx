/** One day's page, opened from the memory card (api/memories.py day_page): its four numbers, its hours, its artists
 * and its songs in the order they played. The phone draws the same (screens/listening/day_screen.dart). */

import { useEffect, useState } from "react";
import { get } from "../api";
import BarList, { BarRow } from "../components/BarList";
import Card from "../components/Card";
import ColumnChart, { Bucket } from "../components/ColumnChart";
import Icon from "../components/Icon";
import Picture from "../components/Picture";
import { useOpenDetail } from "../navigation";

export interface DayVisit {
  day: string;
  months: number;
}

interface DayData {
  title: string; subtitle: string; empty: string;
  figures: { label: string; text: string }[];
  hours: { title: string; buckets: Bucket[]; text: string };
  artists: { title: string; rows: BarRow[] };
  order: {
    title: string; shown: number; more: string;
    rows: { time: string; key: string; title: string; artist: string; image: string; times: string | null }[];
  };
}

export default function Day({ visit, onClose }: { visit: DayVisit; onClose: () => void }) {
  const [data, setData] = useState<DayData | null>(null);
  const [all, setAll] = useState(false);
  const openDetail = useOpenDetail();

  useEffect(() => {
    get<DayData>("/api/day", { day: visit.day, months: visit.months }).then(setData, () => {});
  }, [visit.day, visit.months]);

  const rows = data ? (all ? data.order.rows : data.order.rows.slice(0, data.order.shown)) : [];
  return (
    <div className="page stats-page day-page">
      <header className="toolbar">
        <button className="icon-button" onClick={onClose}><Icon name="back" /></button>
        <h1 className="period-title">{data?.title}</h1>
        <span className="muted top-list-period">{data?.subtitle}</span>
        <span className="spacer" />
      </header>
      {data && (
        <div className="overview">
          <div className="figures tm-figures day-figures">
            {data.figures.map((figure) => (
              <div key={figure.label} className="figure">
                <span className="figure-value">{figure.text}</span>
                <span className="figure-label">{figure.label}</span>
              </div>
            ))}
          </div>
          <div className="pair">
            <Card icon="clock" title={data.hours.title} summary={data.hours.text}>
              <ColumnChart buckets={data.hours.buckets} empty={data.empty} />
            </Card>
            <Card icon="artists" title={data.artists.title}>
              <BarList rows={data.artists.rows} empty={data.empty} round column="artist_key" />
            </Card>
          </div>
          <Card icon="list" title={data.order.title}>
            {rows.length === 0 ? <p className="empty">{data.empty}</p> : (
              <ol className="day-order">
                {rows.map((row, index) => (
                  <li key={index} className="day-play clickable" onClick={() => openDetail?.("track_key", row.key)}>
                    <span className="muted day-time">{row.time}</span>
                    <Picture src={row.image} alt={row.title} className="day-picture" />
                    <span className="day-names">
                      <strong>{row.title}</strong>
                      <span className="muted">{row.artist}</span>
                    </span>
                    {row.times && <span className="day-times">{row.times}</span>}
                  </li>
                ))}
              </ol>
            )}
            {!all && data.order.rows.length > data.order.shown && (
              <button className="list-more" onClick={() => setAll(true)}>{data.order.more}<Icon name="forward" /></button>
            )}
          </Card>
        </div>
      )}
    </div>
  );
}
