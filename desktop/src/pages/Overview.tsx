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
import Promo from "../components/Promo";
import Recent from "./Recent";
import ShareDialog from "./Share";
import TimeMachine from "./TimeMachine";
import MemoryCard from "./Memories";
import MomentsCard from "./Moments";
import { refreshTitleColor } from "../titleColor";
import { useWashUnder } from "../wash";
import { ListVisit } from "./TopList";
import { PeriodProgressContext, periodProgress } from "../layouts/kaset";
import { PeriodTitleContext } from "../layouts/bilet";
import { CatalogContext, catalogOf } from "../layouts/caz";
import { shortTitle } from "../layouts/uzay";
import { MapGround } from "../layouts/fantazi";
import { CityGround } from "../layouts/siber";
import { HallGround } from "../layouts/buyu";
import { LinesGround } from "../layouts/manga";
import { EbruGround } from "../layouts/cini";
import { PrintGround } from "../layouts/ukiyo";
import { usePageLayout } from "../layouts";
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

// The last answer for each period shown lately, so going back to one shows it and its color at once while it is asked
// for again (the backend takes a moment, and the page stayed in the previous period's color meanwhile)
const periodAnswers = new Map<string, unknown>();
const KEPT_ANSWERS = 30;

function keepAnswer(key: string, answer: unknown) {
  periodAnswers.delete(key);
  periodAnswers.set(key, answer);
  if (periodAnswers.size > KEPT_ANSWERS) periodAnswers.delete(periodAnswers.keys().next().value!);
}

/** The route's answer for the period, the one kept from before at once; an answer for a period clicked past meanwhile
 * is dropped. */
function usePeriodData<T>(route: string, period: string, offset: number): [T | null, string | null, () => void] {
  const [data, setData] = useState<T | null>(null);
  const [error, setError] = useState<string | null>(null);
  const latest = useRef(0);
  const load = useCallback(() => {
    const request = ++latest.current;
    const key = `${route}|${period}|${offset}`;
    const kept = periodAnswers.get(key) as T | undefined;
    if (kept) setData(kept);
    get<T>(route, { period, offset }).then(
      (result) => {
        keepAnswer(key, result);
        if (request === latest.current) {
          setData(result);
          setError(null);
        }
        // The period before is asked for quietly too, so the back arrow shows it at once
        const before = `${route}|${period}|${offset + 1}`;
        if (route === "/api/overview" && period !== "all" && !periodAnswers.has(before)) {
          get<T>(route, { period, offset: offset + 1 }).then((answer) => keepAnswer(before, answer), () => {});
        }
      },
      (reason) => request === latest.current && setError(String(reason)),
    );
  }, [route, period, offset]);
  useEffect(load, [load]);
  return [data, error, load];
}


export default function Overview({ hidden, openSummary, inboxVersion, openList, openDay }: {
  hidden: boolean; openSummary: (id: string) => void; inboxVersion: number; openList: (visit: ListVisit) => void;
  /** Opens a day's page from the memory card */
  openDay: (day: string, months: number) => void;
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
  const layout = usePageLayout();
  const toolbar = useWashUnder();
  useEffect(refreshTitleColor, [mood, hidden]);
  // The number one cover, for the record backdrop's middle (styles.css H)
  const cover = data?.track_hero?.image;
  const coverStyle = cover ? { backgroundImage: `url("${cover}")` } : undefined;
  return (
    // Kept while a detail page is open, so the statistics come back as they were left
    <div
      className={`page stats-page${mood ? " has-mood" : ""}`}
      style={moodStyle(mood)}
      hidden={hidden}
    >
      <div className="backdrop-vinyl" aria-hidden><div className="label" style={coverStyle} /></div>
      {/* The Synthwave layout's striped sun and its grid to the horizon, shown only there (synth.css) */}
      <div className="sw-deco" aria-hidden><div className="sw-bigsun" /><div className="sw-floor" /><div className="sw-horizon" /></div>
      {/* The High fantasy layout's map, held behind the page while it scrolls (fantazi.css) */}
      {layout === "fantazi" && (
        <div className="fz-ground" aria-hidden>
          <MapGround mood={mood ? `${mood.hue} ${mood.chroma}` : ""}
                     places={[data?.track_hero ? shortTitle(data.track_hero.title) : "", data?.artist_hero?.title ?? "",
                       ...(data?.top_artists ?? []).slice(0, 3).map((row) => row.title)]} />
        </div>
      )}
      {/* The Cyberpunk layout's rainy neon city behind the page's top (siber.css) */}
      {layout === "siber" && <div className="sb-ground" aria-hidden><CityGround mood={mood ? `${mood.hue} ${mood.chroma}` : ""} /></div>}
      {/* The Wizard school layout's starry ceiling, the Manga layout's focus lines (buyu.css, manga.css) */}
      {layout === "buyu" && <div className="bu-ground" aria-hidden><HallGround /></div>}
      {layout === "manga" && <div className="mg-ground" aria-hidden><LinesGround /></div>}
      {/* The Tiles and marbling layout's ebru, the Woodblock print layout's sky, mountain and cherry branches */}
      {layout === "cini" && <div className="ci-ground" aria-hidden><EbruGround mood={mood ? `${mood.hue} ${mood.chroma}` : ""} /></div>}
      {layout === "ukiyo" && <div className="uk-ground" aria-hidden><PrintGround mood={mood ? `${mood.hue} ${mood.chroma}` : ""} /></div>}
      <header className="toolbar" ref={toolbar}>
        {/* The record again, shown in the stuck toolbar where the page's own is under it */}
        <div className="backdrop-clip" aria-hidden>
          <div className="backdrop-vinyl"><div className="label" style={coverStyle} /></div>
        </div>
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
        <Inbox openSummary={openSummary} version={inboxVersion} openDay={openDay} />
      </header>

      {sharing && <ShareDialog period={period} offset={offset} onClose={closeShare} />}
      {error && <p className="error">{error}</p>}
      {!data && !error && <OverviewSkeleton />}
      {data && (
        <PeriodProgressContext.Provider value={periodProgress(period, offset)}>
        <PeriodTitleContext.Provider value={data.title}>
        <CatalogContext.Provider value={catalogOf(period, offset)}>
        <div className="overview">
          {/* A day or an artist come back today, only on the page the statistics open on: this week */}
          {period === "week" && offset === 0 && <MomentsCard />}
          {period === "week" && offset === 0 && <MemoryCard openDay={openDay} />}
          <div className="tiles">
            {data.tiles.map((tile) => <Tile key={tile.name} tile={tile} />)}
          </div>
          {/* All time's years (or months) side by side, right under the tiles */}
          {period === "all" && <TimeMachine />}
          <div className="pair">
            <Hero data={data.track_hero} caption={t("stats.hero.track")} empty={empty} round={false}
                  onClick={data.track_hero ? () => openDetail("track_key", data.track_hero!.key!) : undefined} />
            <Hero data={data.artist_hero} caption={t("stats.hero.artist")} empty={empty} round
                  onClick={data.artist_hero ? () => openDetail("artist_key", data.artist_hero!.key!) : undefined} />
          </div>
          <div className="pair">
            <Card icon="tracks" title={t("stats.top_tracks")} side={t("layout.kaset.side_a")}
                  meta={data.top_tracks.length ? `No 2–${data.top_tracks.length + 1}` : undefined}>
              <BarList rows={data.top_tracks} empty={empty} column="track_key" />
              {data.track_hero && (
                <button className="list-more" onClick={() => openList({ kind: "tracks", period, offset })}>
                  {t("list.open")}<Icon name="forward" />
                </button>
              )}
            </Card>
            <Card icon="artists" title={t("stats.top_artists")} side={t("layout.kaset.side_b")}
                  meta={data.top_artists.length ? `No 2–${data.top_artists.length + 1}` : undefined}>
              <BarList rows={data.top_artists} empty={empty} round column="artist_key" />
              {data.artist_hero && (
                <button className="list-more" onClick={() => openList({ kind: "artists", period, offset })}>
                  {t("list.open")}<Icon name="forward" />
                </button>
              )}
            </Card>
          </div>
          {/* The free plan's first ad place, after the top lists */}
          <Promo slot="stats" />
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
              {/* And the second, after the discoveries */}
              <Promo slot="stats_lower" />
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
          <Recent />
        </div>
        </CatalogContext.Provider>
        </PeriodTitleContext.Provider>
        </PeriodProgressContext.Provider>
      )}
    </div>
  );
}
