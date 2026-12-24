/** The page of one track, artist or album (api/detail.py), with back / forward between the pages visited
 * and a close button back to the statistics. */

import { useOpenLabel } from "../openIn";
import { useCallback, useContext, useEffect, useRef, useState } from "react";
import { get } from "../api";
import { BarRow } from "../components/BarList";
import Card from "../components/Card";
import ColumnChart, { Bucket } from "../components/ColumnChart";
import DayCurve from "../components/DayCurve";
import Hero, { ArtistLink, HeroData } from "../components/Hero";
import Icon, { IconName } from "../components/Icon";
import Picture from "../components/Picture";
import { ShowPremiumContext } from "../components/Premium";
import Tile, { TileData } from "../components/Tile";
import RankJourney, { Journey } from "../components/RankJourney";
import TimelineCurve, { Trend } from "../components/TimelineCurve";
import Vinyl, { VinylData } from "../components/Vinyl";
import TrackGrid from "../components/TrackGrid";
import { DetailSkeleton } from "../components/Skeleton";
import { useTexts } from "../i18n";
import { useWashUnder } from "../wash";
import { curveStyle, Mood } from "../mood";
import { Column, useOpenDetail } from "../navigation";
import { openSpotify } from "../spotify";

export interface Visit {
  column: Column;
  key: string;
}

interface Alike {
  kind: "track" | "artist";
  title: string;
  summary: string;
  /** The mark of one played */
  played: string;
  rows: {
    title: string;
    subtitle: string;
    image: string;
    /** The artist's photo, for a song without a cover */
    fallback: string;
    column: Column;
    /** The page of one played, else null */
    key: string | null;
    artist: string;
    song: string;
  }[];
  /** Without Premium how many show, the rest blurred under a lock, else null */
  open: number | null;
  unlock: string;
}

/** What the suggestion models find most alike: the played ones open their page, the others Spotify. Without
 * Premium the first few show and the rest stay blurred under a lock that leads to the Premium card */
function AlikeCard({ data }: { data: Alike }) {
  const openLabel = useOpenLabel();
  const { t } = useTexts();
  const open = useOpenDetail()!;
  const showPremium = useContext(ShowPremiumContext);
  const round = data.kind === "artist";
  const locked = (index: number) => data.open !== null && index >= data.open;
  return (
    <Card icon={round ? "artists" : "tracks"} title={data.title} summary={data.summary}>
      <div className={`alike-grid${round ? " people" : ""}${data.open !== null ? " has-locked" : ""}`}>
        {data.rows.map((row, index) => (
          <button key={`${row.artist}|${row.song}`}
                  className={`alike-item${row.key ? " played" : ""}${locked(index) ? " locked" : ""}`}
                  title={row.key ? "" : openLabel} aria-hidden={locked(index) || undefined}
                  inert={locked(index)}
                  onClick={() => row.key ? open(row.column, row.key) : openSpotify(row.artist, row.song)()}>
            <Picture src={row.image} fallback={row.fallback || undefined} alt={row.title} round={round}
                     className="alike-picture" />
            <span className="alike-title">{row.title}</span>
            {row.subtitle && <span className="alike-subtitle muted">{row.subtitle}</span>}
            {row.key && <span className="alike-played">{data.played}</span>}
          </button>
        ))}
        {data.open !== null && (
          <button className="alike-unlock" onClick={() => showPremium("alike")}>
            <Icon name="lock" />{data.unlock}
          </button>
        )}
      </div>
    </Card>
  );
}

interface DetailData {
  alike?: Alike | null;
  kind: "track" | "artist" | "album";
  title: string;
  hero: HeroData & { artists: ArtistLink[] };
  tiles: TileData[];
  timeline: { title: string; buckets: Bucket[]; peak?: number | null; peak_text?: string };
  trend?: Trend | null;
  journey?: Journey;
  vinyl?: VinylData;
  tracks?: { title: string; rows: BarRow[]; pictures: boolean };
  albums?: { title: string; rows: BarRow[] };
  progress?: { share: number; text: string };
  hours?: { title: string; buckets: Bucket[]; peak: number | null; peak_text: string; summary: string };
  highlights?: { title: string; items: { icon: IconName; label: string; value: string }[] };
  weekdays?: { title: string; summary: string; peak: number; buckets: Bucket[] };
  album?: { caption: string; key: string; title: string; image: string; heard: string; open: string } | null;
  versions?: Versions | null;
  mood: Mood | null;
  palette: Mood | null;
}

export function DetailToolbar({ title, canForward, onBack, onForward, onClose }: {
  title: string; canForward: boolean; onBack: () => void; onForward: () => void; onClose: () => void;
}) {
  const toolbar = useWashUnder();
  return (
    <header className="toolbar" ref={toolbar}>
      <button className="icon-button" onClick={onBack}><Icon name="back" /></button>
      <button className="icon-button" disabled={!canForward} onClick={onForward}><Icon name="forward" /></button>
      <h1 className="period-title">{title}</h1>
      <span className="spacer" />
      <button className="icon-button" onClick={onClose}><Icon name="close" /></button>
    </header>
  );
}

function AlbumProgress({ progress }: { progress: NonNullable<DetailData["progress"]> }) {
  // Starts empty and fills to the share, like the Tk window's Animation
  const [share, setShare] = useState(0);
  useEffect(() => {
    const frame = requestAnimationFrame(() => setShare(progress.share));
    return () => cancelAnimationFrame(frame);
  }, [progress.share]);
  return (
    <section className="tile progress">
      <span className="progress-text">{progress.text}</span>
      <div className="progress-track">
        <div className="progress-fill" style={{ width: `${share * 100}%` }} />
      </div>
    </section>
  );
}

/** A track's place among all, its best day and its most days in a row (api/detail.py highlights) */
function Highlights({ data }: { data: NonNullable<DetailData["highlights"]> }) {
  return (
    <Card icon="star" title={data.title}>
      <ul className="highlights">
        {data.items.map((item) => (
          <li key={item.label}>
            <span className="highlight-icon"><Icon name={item.icon} /></span>
            <span className="highlight-text">
              <span className="muted">{item.label}</span>
              <strong>{item.value}</strong>
            </span>
          </li>
        ))}
      </ul>
    </Card>
  );
}

interface Versions {
  title: string;
  rows: { title: string; album: string; value: number; value_text: string; share: number }[];
}

/** The names the song was played under, a remaster beside its first release (api/detail.py versions) */
function VersionsCard({ data }: { data: Versions }) {
  return (
    <Card icon="disc" title={data.title}>
      <ul className="versions">
        {data.rows.map((row) => (
          <li key={row.title + row.album}>
            <span className="version-head"><span>{row.title}</span><span className="muted">{row.value_text}</span></span>
            <span className="version-track"><span className="version-fill" style={{ width: `${row.share * 100}%` }} /></span>
            {row.album && <span className="muted version-album">{row.album}</span>}
          </li>
        ))}
      </ul>
    </Card>
  );
}

/** Plays per day of the week, the day played most on standing out in the page's color */
function Weekdays({ data }: { data: NonNullable<DetailData["weekdays"]> }) {
  const most = Math.max(...data.buckets.map((bucket) => bucket.value), 1);
  return (
    <Card icon="calendar" title={data.title} summary={data.summary}>
      <div className="weekdays">
        {data.buckets.map((bucket, day) => (
          <div key={day} className={`weekday${day === data.peak ? " peak" : ""}`} title={bucket.tooltip}>
            <span className="weekday-value">{bucket.value || ""}</span>
            <div className="weekday-space">
              <div className="weekday-fill" style={{ height: `${(bucket.value * 100) / most}%` }} />
            </div>
            <span className="weekday-label">{bucket.label}</span>
          </div>
        ))}
      </div>
    </Card>
  );
}

/** onLoaded tells the page around it the title for its toolbar and the color of its picture. */
export default function Detail({ visit, onLoaded }: {
  visit: Visit; onLoaded: (title: string, mood: Mood | null) => void;
}) {
  const { t } = useTexts();
  const open = useOpenDetail()!;
  const [data, setData] = useState<DetailData | null>(null);
  const [missing, setMissing] = useState(false);
  const latest = useRef(0);

  const load = useCallback(() => {
    const request = ++latest.current;
    get<{ page: DetailData | null }>("/api/detail", { column: visit.column, key: visit.key }).then((result) => {
      if (request !== latest.current) return;
      setData(result.page);
      setMissing(result.page === null);
      onLoaded(result.page?.title ?? "", result.page?.mood ?? null);
    }, () => request === latest.current && setMissing(true));
  }, [visit.column, visit.key, onLoaded]);

  useEffect(load, [load]);
  // Artist facts and album track lists are looked up in the background; the backend tells when they arrived
  useEffect(() => window.tracker.onEvent((message) => {
    if (message.event === "detail" || message.event === "synced" || message.event === "plays") load();
  }), [load]);

  const empty = t("stats.empty");
  if (missing) return <p className="empty">{empty}</p>;
  if (!data) return <DetailSkeleton />;
  const tracks = data.tracks && (
    <Card icon="tracks" title={data.tracks.title}>
      <TrackGrid rows={data.tracks.rows} empty={empty} />
    </Card>
  );
  const timeline = (
    <Card icon="calendar" title={data.timeline.title}>
      <ColumnChart buckets={data.timeline.buckets} empty={empty} />
    </Card>
  );

  return (
    <div className="overview" style={curveStyle(data.palette)}>
      <Hero data={data.hero} caption={data.hero.caption} empty={empty} round={data.kind === "artist"}
            large artists={data.hero.artists} onArtist={(key) => open("artist_key", key)} />
      <div className="tiles">
        {data.tiles.map((tile) => <Tile key={tile.name} tile={tile} />)}
      </div>
      {data.kind === "album" && (
        <>
          {data.progress && <AlbumProgress progress={data.progress} />}
          {data.vinyl && data.tracks ? (
            <Card icon="disc" title={data.vinyl.title}>
              <Vinyl rows={data.tracks.rows} data={data.vinyl}
                     onOpen={(row) => row.column && open(row.column, row.key)} />
            </Card>
          ) : timeline}
          {tracks}
        </>
      )}
      {data.kind === "track" && (
        <>
          <div className="pair track-row">
            {data.album && (
              <section className="card album-card clickable" onClick={() => open("album", data.album!.key)}>
                <span className="hero-caption">{data.album.caption}</span>
                <div className="album-card-body">
                  <Picture src={data.album.image} alt={data.album.title} className="album-card-picture" />
                  <div className="album-card-text">
                    <span className="album-card-title">{data.album.title}</span>
                    <span className="muted">{data.album.heard}</span>
                    <span className="album-card-open">{data.album.open}</span>
                  </div>
                </div>
              </section>
            )}
            {data.hours && (
              <Card icon="clock" title={data.hours.title} summary={data.hours.summary}>
                <DayCurve buckets={data.hours.buckets} peak={data.hours.peak} peakText={data.hours.peak_text}
                          empty={empty} />
              </Card>
            )}
          </div>
          {data.highlights && data.weekdays && (
            <div className="pair">
              <Highlights data={data.highlights} />
              <Weekdays data={data.weekdays} />
            </div>
          )}
          {data.journey ? (
            <Card icon="area" title={data.journey.title} summary={data.journey.summary}>
              <RankJourney journey={data.journey} empty={empty} />
            </Card>
          ) : timeline}
          {data.versions && <VersionsCard data={data.versions} />}
          {data.alike && <AlikeCard data={data.alike} />}
        </>
      )}
      {data.kind === "artist" && (
        <>
          <Card icon="calendar" title={data.timeline.title}>
            <TimelineCurve buckets={data.timeline.buckets} peak={data.timeline.peak ?? null}
                           peakText={data.timeline.peak_text ?? ""} trend={data.trend ?? null} empty={empty} />
          </Card>
          {tracks}
          {data.albums && data.albums.rows.length > 0 && (
            <Card icon="disc" title={data.albums.title}>
              <TrackGrid rows={data.albums.rows} empty={empty} />
            </Card>
          )}
          {data.alike && <AlikeCard data={data.alike} />}
        </>
      )}
    </div>
  );
}
