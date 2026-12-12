import { useCallback, useContext, useEffect, useRef, useState } from "react";
import { get } from "../api";
import BarList, { BarRow } from "../components/BarList";
import Card from "../components/Card";
import ColumnChart, { Bucket, Comparison } from "../components/ColumnChart";
import Hero, { HeroData } from "../components/Hero";
import HourClock from "../components/HourClock";
import Icon from "../components/Icon";
import Inbox from "../components/Inbox";
import Tile, { TileData } from "../components/Tile";
import { OverviewSkeleton } from "../components/Skeleton";
import { useTexts } from "../i18n";
import { Mood, moodStyle } from "../mood";
import { useOpenDetail } from "../navigation";
import SearchBox from "../components/SearchBox";
import RangePicker from "../components/RangePicker";
import { ShowPremiumContext, usePlan } from "../components/Premium";
import ShareDialog from "./Share";
import { ListVisit } from "./TopList";
import {
  Collage, Discoveries, Diversity, Genres, GenresData, GenreShift, Milestones, MusicAge, SectionsData, Streak, YearAgo,
} from "./Sections";

type Period = "week" | "month" | "year" | "all";
const PERIODS: Period[] = ["week", "month", "year", "all"];
// New plays are recorded while the window is open, so the current period is counted again now and then
const REFRESH_MS = 60_000;

interface OverviewData {
  /** One of PERIODS, or a range of days picked by hand ("range:2026-11-04:2026-11-20") */
  period: string;
  offset: number;
  title: string;
  can_previous: boolean;
  can_next: boolean;
  tiles: TileData[];
  track_hero: HeroData | null;
  artist_hero: HeroData | null;
  top_tracks: BarRow[];
  top_artists: BarRow[];
  /** With the previous period's columns beside them, except for all time */
  timeline: { title: string; buckets: Bucket[] } & Partial<Comparison>;
  hours: { title: string; buckets: Bucket[] };
  /** The number one's color as OKLCH hue and chroma; the page sets the lightness for the theme */
  mood: Mood | null;
}

/** The route's answer for the period; an answer for a period clicked past meanwhile is dropped. */
function usePeriodData<T>(route: string, period: string, offset: number): [T | null, string | null, () => void] {
  const [data, setData] = useState<T | null>(null);
  const [error, setError] = useState<string | null>(null);
  const latest = useRef(0);
  const load = useCallback(() => {
    const request = ++latest.current;
    get<T>(route, { period, offset }).then(
      (result) => {
        if (request === latest.current) {
          setData(result);
          setError(null);
        }
      },
      (reason) => request === latest.current && setError(String(reason)),
    );
  }, [route, period, offset]);
  useEffect(load, [load]);
  return [data, error, load];
}

/** The toolbar stays at the top while the page scrolls under it: it is told how far down the page it is
 * (--wash-y), so it shows the very part of the page's color wash under it instead of a band of the wash's top.
 * Only the toolbar repaints on a scroll. */
function useWashUnder() {
  const toolbar = useRef<HTMLElement>(null);
  useEffect(() => {
    const bar = toolbar.current;
    const page = bar?.parentElement;
    const scroller = bar?.closest(".content");
    if (!bar || !page || !scroller) return;
    let frame = 0;
    const place = () => {
      frame = 0;
      // The page reaches up behind the tabs over it (styles.css), so its backdrop starts at the top
      const tabs = page.parentElement?.querySelector<HTMLElement>(":scope > .tabs");
      if (tabs?.offsetHeight) page.style.setProperty("--tabs-h", `${tabs.offsetHeight}px`);
      bar.style.setProperty("--wash-y", `${bar.getBoundingClientRect().top - page.getBoundingClientRect().top}px`);
    };
    const scrolled = () => {
      frame ||= requestAnimationFrame(place);
    };
    scroller.addEventListener("scroll", scrolled, { passive: true });
    window.addEventListener("resize", scrolled);
    place();
    return () => {
      scroller.removeEventListener("scroll", scrolled);
      window.removeEventListener("resize", scrolled);
      cancelAnimationFrame(frame);
    };
  }, []);
  return toolbar;
}

export default function Overview({ hidden, openSummary, inboxVersion, openList }: {
  hidden: boolean; openSummary: (id: string) => void; inboxVersion: number; openList: (visit: ListVisit) => void;
}) {
  const { t } = useTexts();
  const [period, setPeriod] = useState<string>("week");
  const [offset, setOffset] = useState(0);
  // The share card window, over the period shown
  const [sharing, setSharing] = useState(false);
  const closeShare = useCallback(() => setSharing(false), []);
  const [data, error, loadOverview] = usePeriodData<OverviewData>("/api/overview", period, offset);
  const [sections, , loadSections] = usePeriodData<SectionsData>("/api/sections", period, offset);
  const [genres, , loadGenres] = usePeriodData<GenresData>("/api/genres", period, offset);
  const openDetail = useOpenDetail()!;
  // Without Premium the statistics reach the last 12 months: all time shows a lock and leads to Premium
  const plan = usePlan();
  const locked = plan?.limits.history_days != null;
  // The collages page's layouts open with Premium: without it its button shows a lock and leads to Premium
  const collageLocked = plan?.limits.collage_layouts === false;
  const showPremium = useContext(ShowPremiumContext);

  useEffect(() => {
    const loadAll = () => {
      loadOverview();
      loadSections();
      loadGenres();
    };
    // Genres are looked up in the background, and the backend tells when some arrived
    const stop = window.tracker.onEvent((message) => {
      if (message.event === "synced" || message.event === "plays") loadAll();
      else if (message.event === "genres") loadGenres();
    });
    const timer = offset === 0 ? window.setInterval(loadAll, REFRESH_MS) : 0;
    return () => {
      stop();
      window.clearInterval(timer);
    };
  }, [loadOverview, loadSections, loadGenres, offset]);

  const empty = t("stats.empty");
  const mood = data?.mood;
  const toolbar = useWashUnder();
  return (
    // Kept while a detail page is open, so the statistics come back as they were left
    <div
      className={`page stats-page${mood ? " has-mood" : ""}`}
      style={moodStyle(mood)}
      hidden={hidden}
    >
      <header className="toolbar" ref={toolbar}>
        <div className="segmented" role="tablist">
          {PERIODS.map((name) => (
            <button
              key={name}
              role="tab"
              aria-selected={period === name}
              className={`${period === name ? "selected" : ""}${name === "all" && locked ? " locked" : ""}`}
              onClick={() => {
                if (name === "all" && locked) return showPremium("history");
                setPeriod(name);
                setOffset(0);
              }}
            >
              {t(`stats.period.${name}`)}{name === "all" && locked && <Icon name="lock" />}
            </button>
          ))}
        </div>
        <RangePicker period={period} onPick={(picked) => {
          setPeriod(picked);
          setOffset(0);
        }} />
        <button className="icon-button" disabled={!data?.can_previous} onClick={() => setOffset(offset + 1)}>
          <Icon name="back" />
        </button>
        <button className="icon-button" disabled={!data?.can_next} onClick={() => setOffset(Math.max(0, offset - 1))}>
          <Icon name="forward" />
        </button>
        <h1 className="period-title">{data?.title}</h1>
        <span className="spacer" />
        <button className="button share-open" disabled={!data} onClick={() => setSharing(true)}>
          <Icon name="share" />{t("share.button")}
        </button>
        <SearchBox />
        <Inbox openSummary={openSummary} version={inboxVersion} />
      </header>

      {sharing && <ShareDialog period={period} offset={offset} onClose={closeShare} />}
      {error && <p className="error">{error}</p>}
      {!data && !error && <OverviewSkeleton />}
      {data && (
        <div className="overview">
          <div className="tiles">
            {data.tiles.map((tile) => <Tile key={tile.name} tile={tile} />)}
          </div>
          <div className="pair">
            <Hero data={data.track_hero} caption={t("stats.hero.track")} empty={empty} round={false}
                  onClick={data.track_hero ? () => openDetail("track_key", data.track_hero!.key!) : undefined} />
            <Hero data={data.artist_hero} caption={t("stats.hero.artist")} empty={empty} round
                  onClick={data.artist_hero ? () => openDetail("artist_key", data.artist_hero!.key!) : undefined} />
          </div>
          <div className="pair">
            <Card icon="tracks" title={t("stats.top_tracks")}>
              <BarList rows={data.top_tracks} empty={empty} column="track_key" />
              {data.track_hero && (
                <button className="list-more" onClick={() => openList({ kind: "tracks", period, offset })}>
                  {t("list.open")}<Icon name="forward" />
                </button>
              )}
            </Card>
            <Card icon="artists" title={t("stats.top_artists")}>
              <BarList rows={data.top_artists} empty={empty} round column="artist_key" />
              {data.artist_hero && (
                <button className="list-more" onClick={() => openList({ kind: "artists", period, offset })}>
                  {t("list.open")}<Icon name="forward" />
                </button>
              )}
            </Card>
          </div>
          <div className="pair charts">
            <Card icon="calendar" title={data.timeline.title}>
              <ColumnChart buckets={data.timeline.buckets} empty={empty} values
                           comparison={data.timeline.previous && data.timeline.legend
                             ? { previous: data.timeline.previous, legend: data.timeline.legend } : null} />
            </Card>
            <Card icon="clock" title={data.hours.title}>
              <HourClock buckets={data.hours.buckets} empty={empty} />
            </Card>
          </div>
          {sections && (
            <>
              <Discoveries data={sections} />
              <div className="pair">
                <Diversity data={sections.diversity} />
                <GenreShift data={genres?.shift ?? null} />
              </div>
              <Streak data={sections.streak} />
              <YearAgo data={sections.year_ago} />
              <Milestones data={sections.milestones} />
              <div className="pair">
                <Genres data={genres?.genres ?? null} />
                <Collage data={sections.collage} locked={collageLocked} periodTitle={data.title}
                         onMore={() => (collageLocked ? showPremium("collage") : openList({ kind: "collage", period, offset }))} />
              </div>
              <MusicAge data={genres?.age ?? null} />
            </>
          )}
        </div>
      )}
    </div>
  );
}
