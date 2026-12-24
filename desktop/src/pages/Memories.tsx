/** The memory card at the top of the statistics (api/memories.py): closed to a strip until opened, then one memory at
 * a time with arrows between them, its day's page or its artist's page a click away, and hidden for the day on
 * asking. The phone draws the same (screens/listening/memory_card.dart). */

import { useCallback, useEffect, useState } from "react";
import { get } from "../api";
import Card from "../components/Card";
import Icon from "../components/Icon";
import Picture from "../components/Picture";
import { useOpenDetail } from "../navigation";

interface Memory {
  kind: "day" | "artist"; months: number; label: string; strip: string; date: string; title: string; text: string;
  action: string; covers: string[]; day?: string; key?: string;
}

interface MemoriesData {
  today: string; items: Memory[]; strip: string; look: string; close: string; hide: string; hidden: string;
  undo: string; previous: string; next: string;
}

// The day the memories were hidden on, kept in this window only: hidden for the day, back the next
const HIDDEN = "songlog-memories-hidden";

function hiddenOn(): string | null {
  try {
    return localStorage.getItem(HIDDEN);
  } catch {
    return null;
  }
}

function hideOn(day: string | null) {
  try {
    if (day) localStorage.setItem(HIDDEN, day);
    else localStorage.removeItem(HIDDEN);
  } catch {
    // Without storage it stays hidden until the window reloads
  }
}

function Covers({ memory, big }: { memory: Memory; big: boolean }) {
  if (memory.kind === "artist") {
    return <Picture src={memory.covers[0]} alt={memory.title} round className={`memory-photo${big ? " big" : ""}`} />;
  }
  // The day's three most played covers fanned out, the first in front
  return (
    <span className={`memory-covers${big ? " big" : ""}`} aria-hidden>
      {[...memory.covers].reverse().map((cover, index) => (
        <Picture key={index} src={cover} alt="" className="memory-cover" />
      ))}
    </span>
  );
}

export default function MemoryCard({ openDay }: { openDay: (day: string, months: number) => void }) {
  const [data, setData] = useState<MemoriesData | null>(null);
  const [open, setOpen] = useState(false);
  const [index, setIndex] = useState(0);
  const [hidden, setHidden] = useState<string | null>(hiddenOn);
  const openDetail = useOpenDetail();

  const load = useCallback(() => {
    get<MemoriesData>("/api/memories").then(setData, () => {});
  }, []);
  useEffect(load, [load]);
  useEffect(() => window.tracker.onEvent((message) => {
    if (message.event === "synced" || message.event === "plays") load();
  }), [load]);

  if (!data || data.items.length === 0) return null;
  const items = data.items;
  const at = Math.min(index, items.length - 1);
  const memory = items[at];
  if (hidden === data.today) {
    return (
      <div className="memory-hidden tm-rise" role="status">
        <span className="muted">{data.hidden}</span>
        <button className="link-button" onClick={() => { hideOn(null); setHidden(null); setOpen(false); }}>{data.undo}</button>
      </div>
    );
  }
  if (!open) {
    return (
      <button className="memory-strip" aria-expanded={false} onClick={() => setOpen(true)}>
        <Covers memory={items[0]} big={false} />
        <span className="memory-strip-text">
          <span className="muted">{data.strip}</span>
          <strong>{items[0].strip}</strong>
        </span>
        <span className="memory-look">{data.look}<Icon name="chevron" className="memory-chevron down" /></span>
      </button>
    );
  }
  const actions = (
    <>
      {items.length > 1 && <span className="muted memory-position">{at + 1} / {items.length}</span>}
      <button className="icon-button memory-close" aria-expanded aria-label={data.close} title={data.close}
              onClick={() => setOpen(false)}>
        <Icon name="chevron" className="memory-chevron up" />
      </button>
    </>
  );
  return (
    <Card icon="calendar" title={memory.label} className="memory-card" actions={actions}>
      <div className="memory-body tm-rise" key={at}>
        <div className="memory-main">
          <Covers memory={memory} big />
          <span className="memory-titles">
            <span className="muted">{memory.date}</span>
            <strong className="memory-title">{memory.title}</strong>
          </span>
        </div>
        <p className="memory-text">{memory.text}</p>
        <div className="memory-actions">
          <button className="button primary" onClick={() => memory.kind === "day"
            ? openDay(memory.day!, memory.months) : openDetail?.("artist_key", memory.key!)}>
            {memory.action}
          </button>
          <button className="link-button memory-hide" onClick={() => { hideOn(data.today); setHidden(data.today); }}>
            {data.hide}
          </button>
          {/* A single memory needs no count and no arrows */}
          {items.length > 1 && <>
            <span className="spacer" />
            <button className="icon-button" aria-label={data.previous} title={data.previous} disabled={at === 0}
                    onClick={() => setIndex(at - 1)}><Icon name="back" /></button>
            <button className="icon-button" aria-label={data.next} title={data.next} disabled={at === items.length - 1}
                    onClick={() => setIndex(at + 1)}><Icon name="forward" /></button>
          </>}
        </div>
      </div>
    </Card>
  );
}
