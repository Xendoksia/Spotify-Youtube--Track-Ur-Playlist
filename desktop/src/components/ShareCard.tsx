/** A period's share card (api/share.py, chosen 2026-12-05): 360 x 640 in one of six designs, made into a 1080 x 1920
 * picture three times larger (electron/main.ts cardPicture). The list design is the free plan's, the others come
 * with Premium. The app's name sits at the bottom unless the plan leaves it out (wrapped_mark). */

import { useTexts } from "../i18n";
import Picture from "./Picture";

export type ShareDesign = "list" | "receipt" | "grid" | "poster" | "cassette" | "polaroid" | "moments";

/** One of a period's moments in words (api/moments.py items) */
export interface Moment {
  kind: "milestone" | "discovery" | "device";
  label: string;
  title: string;
  detail: string;
  badge: string;
}

export interface ShareData {
  designs: { id: ShareDesign; name: string; locked: boolean }[];
  mark: boolean;
  caption: string;
  period: string;
  time: string;
  hours: string;
  plays: string;
  tracks: string;
  artists: string;
  more_artists: number;
  fest: string;
  songs: { title: string; artist: string; plays: number; image: string }[];
  top_artists: { name: string; plays: number; image: string }[];
  /** The credit of the list design's artist photos (api/credits.py), "" without one */
  credit: string;
  moments_title: string;
  moments: Moment[];
  moments_empty: string;
}

function Mark({ className = "" }: { className?: string }) {
  return <div className={`sc-mark ${className}`}><strong>Songlog</strong></div>;
}

function List({ data }: { data: ShareData }) {
  const { t, number } = useTexts();
  const first = data.songs[0];
  return (
    <div className="sc-card sc-list">
      {first && <Picture src={first.image} alt="" className="sc-list-backdrop" eager />}
      <div className="sc-list-veil" />
      <div className="sc-list-body">
        <span className="sc-caption">{data.caption} · {data.period}</span>
        <div className="sc-list-stats">
          <div><strong>{data.time}</strong><span>{t("share.listened")}</span></div>
          <div><strong>{data.plays}</strong><span>{t("share.played")}</span></div>
        </div>
        <span className="sc-label">{t("share.top_songs")}</span>
        <ol className="sc-list-songs">
          {data.songs.slice(0, 4).map((song, index) => (
            <li key={song.title + song.artist}>
              <span className="sc-rank">{index + 1}</span>
              <Picture src={song.image} alt="" eager />
              <span><strong>{song.title}</strong><small>{song.artist} · {t("share.times", { count: number(song.plays) })}</small></span>
            </li>
          ))}
        </ol>
        <span className="sc-label">{t("share.my_artists")}</span>
        <div className="sc-list-artists">
          {data.top_artists.slice(0, 5).map((artist) => (
            <div key={artist.name}><Picture src={artist.image} alt="" round eager /><span>{artist.name}</span></div>
          ))}
        </div>
        {data.credit && <p className="sc-credit">{data.credit}</p>}
        {data.mark && <Mark />}
      </div>
    </div>
  );
}

function Receipt({ data }: { data: ShareData }) {
  const { t, number } = useTexts();
  const top = data.top_artists[0];
  return (
    <div className="sc-card sc-receipt-back">
      <div className="sc-receipt">
        <div className="sc-receipt-head">SONGLOG</div>
        <div className="sc-receipt-sub">{t("share.receipt")} · {data.period}</div>
        <hr />
        <div className="sc-receipt-row bold"><span>{t("share.receipt.song")}</span><span>{t("share.receipt.count")}</span></div>
        {data.songs.slice(0, 5).map((song, index) => (
          <div key={song.title + song.artist}>
            <div className="sc-receipt-row"><span>{String(index + 1).padStart(2, "0")} {song.title.toLocaleUpperCase()}</span><span>{number(song.plays)}</span></div>
            <div className="sc-receipt-artist">{song.artist.toLocaleUpperCase()}</div>
          </div>
        ))}
        <hr />
        <div className="sc-receipt-row"><span>{t("share.receipt.plays")}</span><span>{data.plays}</span></div>
        <div className="sc-receipt-row"><span>{t("share.receipt.tracks")}</span><span>{data.tracks}</span></div>
        <div className="sc-receipt-row"><span>{t("share.receipt.artists")}</span><span>{data.artists}</span></div>
        <div className="sc-receipt-row total"><span>{t("share.receipt.total")}</span><span>{data.time.toLocaleUpperCase()}</span></div>
        <hr />
        {top && <div className="sc-receipt-center">{t("share.receipt.most", { name: top.name.toLocaleUpperCase(), count: number(top.plays) })}</div>}
        <div className="sc-barcode" aria-hidden>
          {[2, 1, 3, 1, 2, 1, 4, 1, 2, 1, 3, 2, 1, 2].map((width, index) => (
            <span key={index} style={{ flexGrow: width, background: index % 2 ? "transparent" : undefined }} />
          ))}
        </div>
        {data.mark && <div className="sc-receipt-center">songlog</div>}
      </div>
    </div>
  );
}

function Grid({ data }: { data: ShareData }) {
  const { t } = useTexts();
  const [first, ...rest] = data.songs;
  return (
    <div className="sc-card sc-grid">
      <span className="sc-caption">{data.caption} · {data.period}</span>
      {first && (
        <div className="sc-grid-first">
          <Picture src={first.image} alt="" eager />
          <span>1 · {first.title} · {first.artist}</span>
        </div>
      )}
      <div className="sc-grid-two">
        {rest.slice(0, 2).map((song, index) => (
          <div key={song.title + song.artist}><Picture src={song.image} alt="" eager /><span>{index + 2} · {song.title}</span></div>
        ))}
      </div>
      <div className="sc-grid-stats">
        <div><strong>{data.plays}</strong><span>{t("share.stat.plays")}</span></div>
        <div><strong>{data.hours}</strong><span>{t("share.stat.time")}</span></div>
        <div><strong>{data.artists}</strong><span>{t("share.stat.artists")}</span></div>
      </div>
      <div className="sc-grid-artists">{t("share.my_artists")}: {data.top_artists.slice(0, 5).map((a) => a.name).join(", ")}</div>
      {data.mark && <Mark />}
    </div>
  );
}

function Poster({ data }: { data: ShareData }) {
  const { t } = useTexts();
  const names = data.top_artists.map((a) => a.name.toLocaleUpperCase());
  return (
    <div className="sc-card sc-poster">
      {[[40, 70], [300, 50], [250, 120], [90, 150], [325, 175]].map(([x, y]) => (
        <span key={`${x}-${y}`} className="sc-star" style={{ left: x, top: y }} />
      ))}
      <div className="sc-sun" />
      <div className="sc-hills far" />
      <div className="sc-hills near" />
      <div className="sc-poster-body">
        <span className="sc-poster-dates">{data.caption} · {data.period}</span>
        <span className="sc-poster-title">{data.fest}</span>
        <span className="sc-poster-small">{t("share.headliner")}</span>
        {names[0] && <span className="sc-poster-head">{names[0]}</span>}
        {names.length > 1 && <span className="sc-poster-second">{names.slice(1, 3).join("  ✦  ")}</span>}
        {names.length > 3 && <span className="sc-poster-third">{names.slice(3, 5).join("  ✦  ")}</span>}
        {names.length > 5 && <span className="sc-poster-rest">{names.slice(5).join(" ✦ ")}</span>}
        {data.more_artists > 0 && <span className="sc-poster-small">{t("share.more_artists", { count: String(data.more_artists) })}</span>}
      </div>
      <div className="sc-ticket">
        <div className="sc-ticket-main">
          <span className="sc-ticket-label">{t("share.ticket")}</span>
          <strong>{data.time.toLocaleUpperCase()} · {data.plays}</strong>
          <span>{t("share.ticket_line", { artists: data.artists, tracks: data.tracks })}</span>
        </div>
        <div className="sc-ticket-stub">{data.mark ? "Songlog" : "✦"}</div>
      </div>
    </div>
  );
}

function Cassette({ data }: { data: ShareData }) {
  const { t } = useTexts();
  const songs = data.songs.slice(0, 4);
  const line = (song: ShareData["songs"][number], index: number) => (
    <span key={song.title + song.artist}>{index + 1}. {song.title} · {song.artist}</span>
  );
  return (
    <div className="sc-card sc-cassette">
      <div className="sc-tape">
        <div className="sc-tape-label">{data.caption.toLocaleLowerCase()} · {data.period}</div>
        <div className="sc-tape-window"><span className="sc-reel" /><span className="sc-tape-gap" /><span className="sc-reel" /></div>
      </div>
      <div className="sc-hand">
        <strong>{t("share.side_a")}</strong>
        {songs.slice(0, 2).map(line)}
        {songs.length > 2 && <strong className="sc-side-b">{t("share.side_b")}</strong>}
        {songs.slice(2).map((song, index) => line(song, index + 2))}
      </div>
      <div className="sc-cassette-total">{t("share.total", { time: data.time, plays: data.plays })}</div>
      {data.mark && <Mark className="dark" />}
    </div>
  );
}

function Polaroid({ data }: { data: ShareData }) {
  const { t } = useTexts();
  const places = [
    { left: 34, top: 70, size: 170, turn: -6 },
    { left: 150, top: 240, size: 152, turn: 5 },
    { left: 40, top: 400, size: 142, turn: -3 },
  ];
  return (
    <div className="sc-card sc-polaroids">
      <span className="sc-caption light">{t("share.three")}</span>
      {data.songs.slice(0, 3).map((song, index) => {
        const place = places[index];
        return (
          <div key={song.title + song.artist} className="sc-polaroid"
               style={{ left: place.left, top: place.top, width: place.size + 20, transform: `rotate(${place.turn}deg)` }}>
            <Picture src={song.image} alt="" eager />
            <span>{index + 1} · {song.title}</span>
          </div>
        );
      })}
      <div className="sc-polaroid-foot">
        {data.mark ? <strong>Songlog</strong> : <span />}
        <span>{data.caption.toLocaleLowerCase()} · {data.time}</span>
      </div>
    </div>
  );
}

/** The period's moments as a story card, the same on the free plan with the app's name at the bottom */
function Moments({ data }: { data: ShareData }) {
  return (
    <div className="sc-card sc-moments">
      <span className="sc-caption">{data.caption} · {data.period}</span>
      <strong className="sc-moments-title">{data.moments_title}</strong>
      <div className="sc-moments-list">
        {data.moments.length === 0 && <span className="sc-moments-empty">{data.moments_empty}</span>}
        {data.moments.map((moment) => (
          <div key={moment.kind} className={`sc-moment sc-moment-${moment.kind}`}>
            <span className="sc-moment-label">{moment.label}</span>
            <strong>{moment.title}</strong>
            <span className="sc-moment-detail">{moment.detail}</span>
          </div>
        ))}
      </div>
      {data.mark && <Mark />}
    </div>
  );
}

export default function ShareCard({ data, design }: { data: ShareData; design: ShareDesign }) {
  switch (design) {
    case "moments": return <Moments data={data} />;
    case "receipt": return <Receipt data={data} />;
    case "grid": return <Grid data={data} />;
    case "poster": return <Poster data={data} />;
    case "cassette": return <Cassette data={data} />;
    case "polaroid": return <Polaroid data={data} />;
    default: return <List data={data} />;
  }
}
