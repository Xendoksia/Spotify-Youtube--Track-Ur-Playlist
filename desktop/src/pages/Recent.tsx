/** The Recently played tab: recording on or off, the song Spotify plays now, and the last plays grouped by day,
 * each opening its song's page (api/listening.py). The list has no covers, as in the Tk window. */

import { useCallback, useEffect, useRef, useState } from "react";
import { get, post } from "../api";
import { useDialogs } from "../components/Dialog";
import Icon from "../components/Icon";
import Picture from "../components/Picture";
import { ListSkeleton } from "../components/Skeleton";
import { useTexts } from "../i18n";
import { useOpenDetail } from "../navigation";
import { useNowPlaying } from "../nowPlaying";

interface RecentData {
  info: string;
  empty: string;
  days: {
    date: string;
    title: string;
    summary: string;
    plays: Play[];
  }[];
}

interface Play {
  id: number;
  uid: string;
  key: string;
  artist_key: string;
  artist: string;
  /** False when its artist or song is on the list not counted (api/trust.py) */
  counted: boolean;
  time: string;
  title: string;
  subtitle: string;
  length: string;
}

/** What can be done with a play: delete it, or leave its song or artist out of the statistics (or count it again) */
function PlayMenu({ play, ignoredTracks, ignoredArtists, onClose }: {
  play: Play; ignoredTracks: Set<string>; ignoredArtists: Set<string>; onClose: () => void;
}) {
  const { t } = useTexts();
  const dialogs = useDialogs();
  const menu = useRef<HTMLDivElement>(null);
  useEffect(() => {
    const away = (event: MouseEvent) => !menu.current?.contains(event.target as Node) && onClose();
    const key = (event: KeyboardEvent) => event.key === "Escape" && onClose();
    window.addEventListener("mousedown", away);
    window.addEventListener("keydown", key);
    return () => {
      window.removeEventListener("mousedown", away);
      window.removeEventListener("keydown", key);
    };
  }, [onClose]);
  const trackOff = ignoredTracks.has(play.key);
  const artistOff = ignoredArtists.has(play.artist_key);
  const ignore = (kind: "track" | "artist", key: string, name: string, on: boolean) => {
    onClose();
    post("/api/ignored", { kind, key, name, on }).catch(() => {});
  };
  const remove = async () => {
    onClose();
    if (await dialogs.confirm(t("trust.confirm_title"), t("trust.confirm_text", { title: play.title }))) {
      post("/api/plays/delete", { uid: play.uid }).catch(() => {});
    }
  };
  return (
    <div className="play-menu" role="menu" ref={menu} onClick={(event) => event.stopPropagation()}>
      <button role="menuitem" onClick={() => ignore("track", play.key, `${play.artist} – ${play.title}`, !trackOff)}>
        <Icon name="hide" />{t(trackOff ? "trust.count_track" : "trust.ignore_track")}
      </button>
      <button role="menuitem" onClick={() => ignore("artist", play.artist_key, play.artist, !artistOff)}>
        <Icon name="artists" />{t(artistOff ? "trust.count_artist" : "trust.ignore_artist")}
      </button>
      <button role="menuitem" className="danger" onClick={remove}>
        <Icon name="delete" />{t("trust.delete_play")}
      </button>
    </div>
  );
}

function NowCard() {
  const { t } = useTexts();
  const open = useOpenDetail()!;
  const now = useNowPlaying();
  if (!now) return null;
  const play = now.play;
  if (!play) {
    const message = !now.available || now.state === "off" ? t("listening.now.off")
      : now.error ? t("listening.now.error", { error: now.error }) : t("listening.now.idle");
    return <section className={`card now-card${now.error ? " error" : ""}`}>{message}</section>;
  }
  const playing = now.state === "playing";
  let state = t(playing ? "listening.card.playing" : "listening.card.paused", { listened: play.listened });
  if (play.recorded) state += t("listening.now.recorded");
  return (
    <section className={`card now-card${play.recorded ? " clickable" : ""}`}
             onClick={play.recorded ? () => open("track_key", play.key) : undefined}>
      <Picture src={play.image} alt={play.name} className="now-cover" />
      <div className="now-text">
        <span className="now-title">{play.name}</span>
        <span className="muted">{[play.artist, play.album].filter(Boolean).join("  ·  ")}</span>
        <span className={playing ? "now-state playing" : "now-state"}>{state}</span>
      </div>
    </section>
  );
}

// The plays shown at first, and how many more each press of "Show more" adds, as the phone's Recently played card
const RECENT_FIRST = 30;
const RECENT_STEP = 30;

/** Recently played, at the end of the statistics as on the phone: the recording switch, what plays now and the
 * last plays by day, a few at first and more on each press */
export default function Recent() {
  const { t } = useTexts();
  const [shown, setShown] = useState(RECENT_FIRST);
  const open = useOpenDetail()!;
  const now = useNowPlaying();
  const [data, setData] = useState<RecentData | null>(null);
  const [menu, setMenu] = useState<number | null>(null);
  const [ignored, setIgnored] = useState<{ kind: string; key: string }[]>([]);
  // Set at once on a click, before the next ask for what plays tells the backend's answer
  const [recording, setRecording] = useState<boolean | null>(null);

  const load = useCallback(() => {
    get<RecentData>("/api/recent").then(setData, () => {});
    get<{ items: { kind: string; key: string }[] }>("/api/ignored").then((answer) => setIgnored(answer.items), () => {});
  }, []);
  const ignoredTracks = new Set(ignored.filter((item) => item.kind === "track").map((item) => item.key));
  const ignoredArtists = new Set(ignored.filter((item) => item.kind === "artist").map((item) => item.key));
  useEffect(load, [load]);
  useEffect(() => window.tracker.onEvent((message) => {
    if (message.event === "plays" || message.event === "synced") load();
    if (message.event === "recording") setRecording(null);
  }), [load]);

  const enabled = recording ?? now?.enabled ?? false;
  const toggle = async () => {
    setRecording(!enabled);
    try {
      await post("/api/recording", { enabled: !enabled });
    } finally {
      setRecording(null);
    }
  };

  // The days cut to the plays shown
  let left = shown;
  const days = (data?.days ?? []).map((day) => {
    const plays = day.plays.slice(0, Math.max(left, 0));
    left -= day.plays.length;
    return { ...day, plays };
  }).filter((day) => day.plays.length);
  const more = left < 0;

  return (
    <section className="card recent-card">
      <h2 className="card-title"><Icon name="history" />{t("listening.recent_tab")}</h2>
      <div className="recent-body">
        <div className="recent-toolbar">
          <label className={`switch${now?.available ? "" : " disabled"}`}>
            <input type="checkbox" checked={enabled} disabled={!now?.available} onChange={toggle} />
            <span className="switch-track"><span className="switch-thumb" /></span>
            {t("listening.track_toggle")}
          </label>
          <span className="spacer" />
          <span className="muted">{data?.info}</span>
        </div>
        <NowCard />
        {!data && <ListSkeleton />}
        {data && data.days.length === 0 && <p className="empty">{data.empty}</p>}
        {days.map((day) => (
          <section key={day.date} className="recent-day">
            <header className="recent-day-header">
              <h2>{day.title}</h2>
              <span className="muted">{day.summary}</span>
            </header>
            <ol className="recent-list">
              {day.plays.map((play) => (
                <li key={play.id} className={`recent-row clickable${play.counted ? "" : " not-counted"}`}
                    title={`${play.title}\n${play.subtitle}`} onClick={() => open("track_key", play.key)}>
                  <span className="recent-time">{play.time}</span>
                  <div className="recent-text">
                    <span className="recent-title">{play.title}</span>
                    <span className="muted">{play.subtitle}</span>
                  </div>
                  {play.counted ? <span /> : <span className="recent-tag">{t("trust.not_counted")}</span>}
                  <span className="recent-length">{play.length}</span>
                  <button className={`icon-button recent-more${menu === play.id ? " open" : ""}`}
                          aria-label={t("trust.menu")} title={t("trust.menu")}
                          onClick={(event) => { event.stopPropagation(); setMenu(menu === play.id ? null : play.id); }}>
                    <Icon name="more" />
                  </button>
                  {menu === play.id && (
                    <PlayMenu play={play} ignoredTracks={ignoredTracks} ignoredArtists={ignoredArtists}
                              onClose={() => setMenu(null)} />
                  )}
                </li>
              ))}
            </ol>
          </section>
        ))}
        {more && (
          <button className="button recent-more-plays" onClick={() => setShown(shown + RECENT_STEP)}>
            {t("listening.recent_more")}
          </button>
        )}
      </div>
    </section>
  );
}
