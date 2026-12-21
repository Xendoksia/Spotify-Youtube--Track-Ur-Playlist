/** The New releases section (api/releases.py, chosen 2026-12-05): what the artists played put out in the last month
 * and what they will, as a feed or as a calendar. The feed leads with the most important release of the week over its
 * blurred cover, then the coming ones with the days left and the rest by week and month. The calendar puts the
 * covers on their days. Every release opens in the Spotify app and plays its first song's preview in the window. */

import { useOpenLabel } from "../openIn";
import { useCallback, useContext, useEffect, useMemo, useRef, useState } from "react";
import { get, imageUrl, post } from "../api";
import Card from "../components/Card";
import Icon from "../components/Icon";
import Picture from "../components/Picture";
import { PremiumLock, ShowPremiumContext, usePlan } from "../components/Premium";
import { DiscoverSkeleton } from "../components/Skeleton";
import { useTexts } from "../i18n";
import { stopPreview } from "../preview";
import { openSpotify } from "../spotify";
import { PreviewButton } from "./Discover";

interface Release {
  id: string;
  title: string;
  artist: string;
  artist_key: string;
  kind: "album" | "ep" | "single";
  kind_label: string;
  /** YYYY-MM-DD */
  date: string;
  date_label: string;
  /** "13 days ago", past yesterday */
  ago: string;
  cover: string;
  /** No cover yet: the artist's photo stands in */
  placeholder: boolean;
  heard: boolean;
  fresh: boolean;
  rank: string;
  singles: string;
  days_left: number | null;
  link: string;
  preview_title: string;
  /** A notification on its day was asked for */
  watched: boolean;
}

interface ReleasesData {
  loading: boolean;
  empty: string | null;
  hero: (Release & { caption: string }) | null;
  coming: Release[];
  coming_versions: string[];
  groups: { title: string; rows: Release[] }[];
  versions: string[];
  calendar: Release[];
  today: string;
  first: string;
  last: string;
  locked_artists: string | null;
  locked_ahead: string | null;
}

type View = "feed" | "calendar";
type Filter = "all" | "albums" | "singles" | "unheard";
const FILTERS: Filter[] = ["all", "albums", "singles", "unheard"];
// The view chosen last, kept for the next start (a per-window convenience)
const VIEW_KEY = "releases-view";

function storedView(): View {
  try {
    return localStorage.getItem(VIEW_KEY) === "calendar" ? "calendar" : "feed";
  } catch {
    return "feed";
  }
}

function shown(release: Release, filter: Filter) {
  if (filter === "albums") return release.kind !== "single";
  if (filter === "singles") return release.kind === "single";
  if (filter === "unheard") return !release.heard;
  return true;
}

function OpenButton({ release }: { release: Release }) {
  const openLabel = useOpenLabel();
  const { t } = useTexts();
  return (
    <a className="button accent open-in" href={release.link} target="_blank" rel="noreferrer"
       onClick={openSpotify(release.artist, release.title)}>
      <Icon name="play" />{openLabel}
    </a>
  );
}

function Hero({ release, openArtist }: { release: NonNullable<ReleasesData["hero"]>; openArtist: (key: string) => void }) {
  return (
    <section className="hero rel-hero">
      <div className="hero-backdrop" style={{ backgroundImage: `url("${imageUrl(release.cover)}")` }} />
      <div className="hero-body">
        <Picture src={release.cover} alt={release.title} className="rel-hero-cover" eager />
        <div className="hero-text">
          <span className="hero-caption rel-new">{release.caption}</span>
          <span className="hero-title">{release.title}</span>
          <span className="hero-detail">
            <button className="rel-artist" onClick={() => openArtist(release.artist_key)}>{release.artist}</button>
            {" · "}{release.rank}
          </span>
          {release.singles && <span className="muted">{release.singles}</span>}
          <div className="rel-actions">
            <OpenButton release={release} />
            <PreviewButton artist={release.artist} title={release.preview_title} />
          </div>
        </div>
      </div>
    </section>
  );
}

/** Ask for a notification on a coming release's day, or no longer; with Premium, else its offer */
function WatchButton({ release }: { release: Release }) {
  const { t } = useTexts();
  const plan = usePlan();
  const showPremium = useContext(ShowPremiumContext);
  const [watched, setWatched] = useState(release.watched);
  useEffect(() => setWatched(release.watched), [release.watched]);
  const locked = plan ? !plan.limits.release_alerts : false;
  const toggle = (event: React.MouseEvent) => {
    event.preventDefault();
    event.stopPropagation();
    if (locked) return showPremium("releases");
    setWatched(!watched);
    post<{ ok: boolean }>("/api/releases/watch", { id: release.id, title: release.title, artist: release.artist,
      date: release.date, watch: !watched }).catch(() => setWatched(watched));
  };
  return (
    <button className={`button rel-watch${watched ? " on" : ""}`} onClick={toggle}>
      <Icon name={locked ? "lock" : watched ? "check" : "bell"} />{t(watched ? "releases.watching" : "releases.watch")}
    </button>
  );
}

/** A coming release: the cover or, without one yet, the artist's photo dimmed under the days left */
function Coming({ release }: { release: Release }) {
  const { t, number } = useTexts();
  return (
    <a className="rel-coming" href={release.link} target="_blank" rel="noreferrer"
       onClick={openSpotify(release.artist, release.title)}>
      <span className="rel-coming-picture">
        <Picture src={release.cover} alt={release.title} className="rel-dim" />
        <span className="rel-count">
          {release.days_left === 1 ? t("releases.tomorrow") : <>{number(release.days_left ?? 0)}<small>{t("releases.days_short")}</small></>}
        </span>
      </span>
      <span className="rel-coming-text">
        <strong>{release.title}</strong>
        <span className="muted">{release.artist} · {release.kind_label}</span>
        <span className="muted">{release.date_label}</span>
        <WatchButton release={release} />
      </span>
    </a>
  );
}

function Tile({ release, openArtist }: { release: Release; openArtist: (key: string) => void }) {
  const openLabel = useOpenLabel();
  const { t } = useTexts();
  return (
    <article className="rel-tile">
      <div className="rel-tile-cover">
        <a href={release.link} target="_blank" rel="noreferrer" title={openLabel}
           onClick={openSpotify(release.artist, release.title)}>
          <Picture src={release.cover} alt={release.title} />
        </a>
        {release.fresh && <span className="rel-badge new">{t("releases.new")}</span>}
        {release.heard && <span className="rel-badge"><Icon name="check" />{t("releases.heard")}</span>}
        <PreviewButton artist={release.artist} title={release.preview_title} className="rel-tile-play" />
      </div>
      <div className="rel-tile-text">
        <span className="rel-tile-title" title={release.title}>{release.title}</span>
        <button className="rel-artist rel-tile-artist" title={release.artist} onClick={() => openArtist(release.artist_key)}>
          {release.artist}
        </button>
        <span className="rel-tile-when">
          <span className="rel-kind">{release.kind_label}</span>{release.date_label}
        </span>
        {release.ago && <span className="muted rel-tile-note">{release.ago}</span>}
        {release.singles && <span className="muted rel-tile-note">{release.singles}</span>}
      </div>
    </article>
  );
}

function Feed({ data, openArtist }: { data: ReleasesData; openArtist: (key: string) => void }) {
  const { t } = useTexts();
  const [filter, setFilter] = useState<Filter>("all");
  const groups = data.groups.map((group) => ({ ...group, rows: group.rows.filter((r) => shown(r, filter)) }))
    .filter((group) => group.rows.length);
  return (
    <>
      <div className={data.coming.length ? "rel-top" : ""}>
        {data.hero && <Hero release={data.hero} openArtist={openArtist} />}
        {data.coming.length > 0 && (
          <Card icon="calendar" title={t("releases.coming")} className="rel-coming-card">
            <div className="rel-coming-list">
              {data.coming.map((release) => <Coming key={release.id} release={release} />)}
            </div>
            {data.coming_versions.length > 0 && (
              <p className="muted rel-versions">{t("releases.versions_coming")}: {data.coming_versions.join(" · ")}</p>
            )}
          </Card>
        )}
      </div>
      {data.locked_ahead && <PremiumLock text={data.locked_ahead} feature="releases" />}
      {data.groups.length > 0 && (
        <div className="segmented rel-filter" role="radiogroup" aria-label={t("releases.filter.all")}>
          {FILTERS.map((name) => (
            <button key={name} role="radio" aria-checked={filter === name} className={filter === name ? "selected" : ""}
                    onClick={() => setFilter(name)}>{t(`releases.filter.${name}`)}</button>
          ))}
        </div>
      )}
      {data.groups.length > 0 && !groups.length && <p className="empty">{t("releases.filter_empty")}</p>}
      {groups.map((group) => (
        <Card key={group.title} icon="disc" title={group.title}>
          <div className="rel-grid">
            {group.rows.map((release) => <Tile key={release.id} release={release} openArtist={openArtist} />)}
          </div>
        </Card>
      ))}
      {data.versions.length > 0 && <p className="muted rel-versions">{t("releases.versions_out")}: {data.versions.join(" · ")}</p>}
      {data.locked_artists && <PremiumLock text={data.locked_artists} feature="releases" />}
    </>
  );
}

const monthOf = (day: string) => day.slice(0, 7);

function shiftMonth(month: string, by: number) {
  const [year, number] = month.split("-").map(Number);
  const moved = new Date(year, number - 1 + by, 1);
  return `${moved.getFullYear()}-${String(moved.getMonth() + 1).padStart(2, "0")}`;
}

/** The month's days from its first Monday on, five or six weeks, with the days of the months around it */
function days(month: string) {
  const [year, number] = month.split("-").map(Number);
  const first = new Date(year, number - 1, 1);
  const start = new Date(year, number - 1, 1 - ((first.getDay() + 6) % 7));
  const cells = Array.from({ length: 42 }, (_, index) => {
    const day = new Date(start.getFullYear(), start.getMonth(), start.getDate() + index);
    const iso = `${day.getFullYear()}-${String(day.getMonth() + 1).padStart(2, "0")}-${String(day.getDate()).padStart(2, "0")}`;
    return { iso, day: day.getDate(), inMonth: day.getMonth() === number - 1 };
  });
  // A last week wholly in the next month is left out
  return cells.slice(35).some((cell) => cell.inMonth) ? cells : cells.slice(0, 35);
}

function Calendar({ data }: { data: ReleasesData }) {
  const { t, number } = useTexts();
  const [month, setMonth] = useState(monthOf(data.today));
  const byDay = useMemo(() => {
    const found = new Map<string, Release[]>();
    for (const release of data.calendar) found.set(release.date, [...(found.get(release.date) ?? []), release]);
    return found;
  }, [data.calendar]);
  const inMonth = data.calendar.filter((r) => monthOf(r.date) === month).sort((a, b) => a.date.localeCompare(b.date));
  // The day shown at first: today when something came out, else the month's last release
  const [picked, setPicked] = useState<string | null>(null);
  const day = picked && monthOf(picked) === month ? picked
    : byDay.has(data.today) && monthOf(data.today) === month ? data.today : inMonth[inMonth.length - 1]?.date ?? null;
  const months = t("stats.months").split(",");
  const [year, monthNumber] = month.split("-").map(Number);
  const heard = inMonth.filter((r) => r.heard).length;
  const chosen = day ? byDay.get(day) ?? [] : [];
  const dayTitle = day ? `${Number(day.slice(8))} ${months[Number(day.slice(5, 7)) - 1]}` : "";
  return (
    <div className="rel-calendar">
      <Card icon="calendar" title={`${months[monthNumber - 1]} ${year}`}
            summary={t("releases.calendar.summary", { count: number(inMonth.length), heard: number(heard) })}
            actions={
              <span className="rel-month-buttons">
                <button className="icon-button" aria-label={t("releases.calendar.previous")} title={t("releases.calendar.previous")}
                        disabled={month <= monthOf(data.first)} onClick={() => setMonth(shiftMonth(month, -1))}>
                  <Icon name="back" />
                </button>
                <button className="icon-button" aria-label={t("releases.calendar.next")} title={t("releases.calendar.next")}
                        disabled={month >= monthOf(data.last)} onClick={() => setMonth(shiftMonth(month, 1))}>
                  <Icon name="forward" />
                </button>
              </span>
            }>
        <div className="rel-weekdays" aria-hidden>
          {t("stats.weekdays").split(",").map((name) => <span key={name}>{name}</span>)}
        </div>
        <div className="rel-days">
          {days(month).map((cell) => {
            const found = cell.inMonth ? byDay.get(cell.iso) ?? [] : [];
            return (
              <button key={cell.iso} className={`rel-day${cell.inMonth ? "" : " outside"}${found.length ? " has" : ""}${
                cell.iso === day ? " picked" : ""}${cell.iso === data.today ? " today" : ""}${
                found[0]?.days_left ? " coming" : ""}`} disabled={!found.length} onClick={() => setPicked(cell.iso)}
                      aria-label={found.length ? `${cell.day}: ${found.map((r) => r.title).join(", ")}` : String(cell.day)}>
                {found[0] && <Picture src={found[0].cover} alt="" />}
                <span className="rel-day-number">{cell.day}</span>
                {found.length > 1 && <span className="rel-day-more">+{found.length - 1}</span>}
              </button>
            );
          })}
        </div>
      </Card>
      <div className="rel-side">
        <Card icon="disc" title={dayTitle || t("releases.calendar.month")}>
          {!chosen.length && <p className="muted">{t("releases.calendar.day_empty")}</p>}
          {chosen.map((release) => (
            <div key={release.id} className="rel-day-release">
              <Picture src={release.cover} alt={release.title} className={`rel-day-cover${release.days_left !== null ? " rel-dim" : ""}`} />
              <div className="rel-day-text">
                <span className="hero-caption">{release.kind_label}</span>
                <strong>{release.title}</strong>
                <span className="muted">{release.artist}</span>
                {release.days_left !== null && (
                  <span className="rel-new">
                    {release.days_left === 1 ? t("releases.tomorrow") : t("releases.days_left", { count: number(release.days_left) })}
                  </span>
                )}
                <div className="rel-actions">
                  <OpenButton release={release} />
                  {release.days_left === null && <PreviewButton artist={release.artist} title={release.preview_title} />}
                </div>
                {release.days_left !== null && <WatchButton release={release} />}
              </div>
            </div>
          ))}
        </Card>
        {inMonth.length > 0 && (
          <Card icon="list" title={t("releases.calendar.month")}>
            <ol className="rel-month-list">
              {inMonth.map((release) => (
                <li key={release.id}>
                  <button className={release.date === day ? "picked" : ""} onClick={() => setPicked(release.date)}>
                    <span className="rel-month-day">{Number(release.date.slice(8))}</span>
                    <Picture src={release.cover} alt="" className="rel-month-cover" />
                    <span className="rel-month-text">
                      <span className="rel-tile-title">{release.title}</span>
                      <span className="muted rel-tile-meta">{release.artist} · {release.kind_label}</span>
                    </span>
                    {release.heard && <Icon name="check" />}
                  </button>
                </li>
              ))}
            </ol>
          </Card>
        )}
        {data.locked_ahead && <PremiumLock text={data.locked_ahead} feature="releases" />}
      </div>
    </div>
  );
}

export default function Releases({ hidden, openArtist }: { hidden: boolean; openArtist: (key: string) => void }) {
  const { t } = useTexts();
  const [data, setData] = useState<ReleasesData | null>(null);
  const [failed, setFailed] = useState(false);
  const [view, setViewState] = useState<View>(storedView);
  const setView = (next: View) => {
    setViewState(next);
    try {
      localStorage.setItem(VIEW_KEY, next);
    } catch {
      // Opens on the feed next time
    }
  };
  // New plays change what was heard: asked again when the section is shown next
  const stale = useRef(true);
  const load = useCallback(() => {
    stale.current = false;
    get<ReleasesData>("/api/releases").then((found) => {
      setData(found);
      setFailed(false);
    }, () => setFailed(true));
  }, []);
  useEffect(() => {
    if (!hidden && stale.current) load();
    if (hidden) stopPreview();
  }, [hidden, load]);
  useEffect(() => window.tracker.onEvent((message) => {
    // The releases still being looked up arrived
    if (message.event === "releases") load();
    if (message.event === "plays" || message.event === "synced") stale.current = true;
  }), [load]);

  return (
    <div className="page releases layout-page" hidden={hidden}>
      <header className="discover-head">
        <div>
          <h1>{t("nav.releases")}</h1>
          <p className="muted">{t("releases.intro")}</p>
        </div>
        <div className="discover-head-side">
          {data?.loading && <span className="discover-loading"><span className="discover-pulse" />{t("releases.loading")}</span>}
          <div className="segmented rel-view" role="radiogroup" aria-label={t("releases.view.feed")}>
            {(["feed", "calendar"] as View[]).map((name) => (
              <button key={name} role="radio" aria-checked={view === name} className={view === name ? "selected" : ""}
                      onClick={() => setView(name)}>
                <Icon name={name === "feed" ? "list" : "calendar"} />{t(`releases.view.${name}`)}
              </button>
            ))}
          </div>
        </div>
      </header>
      {(!data || data.loading) && !failed && <DiscoverSkeleton />}
      {failed && !data && <p className="empty error">{t("discover.failed")}</p>}
      {data && !data.loading && data.empty && <p className="empty">{data.empty}</p>}
      {data && !data.loading && !data.empty && (
        <div className="overview">
          {view === "feed" ? <Feed data={data} openArtist={openArtist} /> : <Calendar data={data} />}
        </div>
      )}
    </div>
  );
}
