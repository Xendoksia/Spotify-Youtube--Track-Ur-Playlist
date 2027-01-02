/** Friends (api/social.py, canvas "Sosyal · arkadaşlar", layout B chosen 2026-12-06). The first time it is the setup:
 * the name friends see, the username they find you by, checked as it is typed, and the switches of what they may see,
 * all on. The same form opens again from the section's toolbar and the account page, with the blocked people. Then
 * the best match, the friends over the cover of what they play now or last, finding and asking people, a friend's
 * page and the compare page. The phone's screens/friends_screen.dart shows the same. */

import { createContext, CSSProperties, ReactNode, useCallback, useContext, useEffect, useRef, useState } from "react";
import { get, post } from "../api";
import { useDialogs } from "../components/Dialog";
import Icon, { IconName } from "../components/Icon";
import Picture from "../components/Picture";
import { PremiumLock, ShowPremiumContext } from "../components/Premium";
import LayoutGround, { GroundToolbar } from "../components/LayoutGround";
import Promo from "../components/Promo";
import { useTexts } from "../i18n";
import { PreviewButton } from "./Discover";

export interface SocialProfile {
  username: string;
  display_name: string;
  share_now: boolean;
  share_recent: boolean;
  share_stats: boolean;
  share_board: boolean;
  discoverable: boolean;
}

type SwitchKey = "share_now" | "share_recent" | "share_stats" | "share_board" | "discoverable";

interface SocialData {
  logged_in: boolean;
  offline?: boolean;
  profile?: SocialProfile | null;
  switches?: { key: SwitchKey; title: string; detail: string }[];
  start?: { display_name: string; username: string };
  friends?: Friend[];
  friends_offline?: boolean;
  best?: Best | null;
  incoming?: (Person & { when: string })[];
  sent?: Person[];
  limit?: string;
  full?: boolean;
  last_week?: boolean;
  board?: { id: string; rank: number; me: boolean; display_name: string; initial: string; time: string; share: number }[];
  week_song?: { name: string; artist: string; cover: string; by: string } | null;
  week_artist?: { name: string; photo: string; by: string } | null;
  reactions?: {
    id: number; person: { id: string; initial: string; name: string }; text: string; kind: string; song: string;
    artist: string; cover: string; when: string;
  }[];
}

interface NameCheck {
  name: string;
  /** null when the server could not be asked */
  free: boolean | null;
  problem: string;
}

/** Opens the Friends section on its profile and privacy form, from the account page */
export const OpenFriendsSettingsContext = createContext<() => void>(() => {});
export const useOpenFriendsSettings = () => useContext(OpenFriendsSettingsContext);

// A username is asked about once typing pauses this long
const CHECK_DELAY = 400;

const ALL_ON: Pick<SocialProfile, SwitchKey> = {
  share_now: true, share_recent: true, share_stats: true, share_board: true, discoverable: true,
};

/** The username as it is typed, told free, taken or broken under the field */
function useNameCheck(name: string, own: string | undefined) {
  const [check, setCheck] = useState<NameCheck | null>(null);
  useEffect(() => {
    const cleaned = name.trim().replace(/^@/, "").toLowerCase();
    if (!cleaned) return setCheck(null);
    if (cleaned === own) return setCheck({ name: cleaned, free: true, problem: "" });
    setCheck(null);
    let current = true;
    const timer = window.setTimeout(() => {
      get<NameCheck>("/api/social/username", { name }).then((found) => current && setCheck(found), () => {});
    }, CHECK_DELAY);
    return () => {
      current = false;
      window.clearTimeout(timer);
    };
  }, [name, own]);
  return check;
}

/** The profile and what friends see: the setup the first time, the settings after */
function SocialForm({ data, first, onSaved, onCancel, children }: {
  data: SocialData; first: boolean; onSaved: (profile: SocialProfile) => void; onCancel?: () => void;
  /** Shown under the privacy switches, as the blocked people */
  children?: ReactNode;
}) {
  const { t } = useTexts();
  const saved = data.profile ?? null;
  const [shown, setShown] = useState(saved?.display_name ?? data.start?.display_name ?? "");
  const [name, setName] = useState(saved?.username ?? data.start?.username ?? "");
  const [switches, setSwitches] = useState<Pick<SocialProfile, SwitchKey>>(saved ?? ALL_ON);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const check = useNameCheck(name, saved?.username);
  const broken = check?.free === false;
  const status = !name.trim() ? t("social.username.rules")
    : !check ? t("social.username.checking")
    : check.problem || (check.free ? t(check.name === saved?.username ? "social.username.yours" : "social.username.free")
      : t("social.username.rules"));

  const submit = () => {
    setBusy(true);
    setError(null);
    post<{ profile?: SocialProfile; error?: string }>("/api/social/profile", { display_name: shown, username: name, ...switches })
      .then((answer) => (answer.profile ? onSaved(answer.profile) : setError(answer.error ?? null)), () => {})
      .finally(() => setBusy(false));
  };

  const initial = (shown.trim() || "?").charAt(0).toUpperCase();
  return (
    <form className={`social-form${first ? " first" : ""}`} onSubmit={(event) => { event.preventDefault(); submit(); }}>
      {first && (
        <div className="social-intro">
          <span className="social-faces" aria-hidden="true">
            <span className="social-face me">{initial}</span>
            <span className="social-face one" />
            <span className="social-face two" />
          </span>
          <h2>{t("social.intro.title")}</h2>
          <p className="muted">{t("social.intro.lead")}</p>
        </div>
      )}
      <div className="social-columns">
        <section className="card social-profile">
          <h3 className="social-heading">{t("social.profile.title")}</h3>
          {/* As friends see the user, changing as it is typed */}
          <div className="social-preview" aria-hidden="true">
            <span className="social-preview-face">{initial}</span>
            <span className="social-preview-text">
              <strong>{shown.trim() || t("social.display_name")}</strong>
              <span className="muted">@{name || "…"}</span>
            </span>
          </div>
          <p className="social-preview-note muted">{t("social.profile.preview")}</p>
          <label className="social-label" htmlFor="social-display">{t("social.display_name")}</label>
          <input id="social-display" className="field" maxLength={30} autoComplete="nickname" value={shown}
                 onChange={(event) => setShown(event.target.value)} />
          <label className="social-label" htmlFor="social-username">{t("social.username")}</label>
          <div className={`social-username field${check?.free ? " free" : ""}${broken ? " broken" : ""}`}>
            <span className="muted" aria-hidden="true">@</span>
            <input id="social-username" maxLength={21} autoComplete="username" spellCheck={false} value={name}
                   aria-describedby="social-username-status" aria-invalid={broken}
                   onChange={(event) => setName(event.target.value.replace(/\s/g, ""))} />
            {check?.free && <Icon name="check" />}
          </div>
          <span id="social-username-status" className={`social-status${check?.free ? " free" : broken ? " broken" : " muted"}`}
                aria-live="polite">{status}</span>
        </section>

        <section className="social-privacy">
          <div className="card social-switches">
            <h3 className="social-heading">{t("social.sees")}</h3>
            {data.switches?.map((item) => (
              <label key={item.key} className={`switch social-switch${switches[item.key] ? " on" : ""}`}>
                <span className="social-switch-icon"><Icon name={SWITCH_ICONS[item.key]} /></span>
                <span className="social-switch-text"><strong>{item.title}</strong><span className="muted">{item.detail}</span></span>
                <input type="checkbox" checked={switches[item.key]}
                       onChange={(event) => setSwitches({ ...switches, [item.key]: event.target.checked })} />
                <span className="switch-track"><span className="switch-thumb" /></span>
              </label>
            ))}
          </div>
          <p className="social-note"><Icon name="lock" /><span>{t("social.privacy_note")}</span></p>
          {children}
        </section>
      </div>
      {error && <p className="account-message error">{error}</p>}
      <div className="social-actions">
        {onCancel && <button type="button" className="button" onClick={onCancel}>{t("social.cancel")}</button>}
        <button type="submit" className="button primary"
                disabled={busy || !shown.trim() || !name.trim() || broken || check === null}>
          {t(first ? "social.start" : "social.save")}
        </button>
      </div>
    </form>
  );
}

/** Each privacy switch's icon, what it shares at a glance */
const SWITCH_ICONS: Record<SwitchKey, IconName> = {
  share_now: "music", share_recent: "history", share_stats: "stats", share_board: "star", discoverable: "search",
};

interface Person {
  id: string;
  username: string;
  display_name: string;
  initial: string;
}

interface Friend extends Person {
  score: number | null;
  shared: number;
  top_shared: string[];
  live: boolean;
  song: { name: string; artist: string; album: string } | null;
  when: string;
  cover: string | null;
  played_at?: string | null;
}

interface Best extends Friend {
  reason: string;
  shared_text: string;
  photos: { name: string; photo: string }[];
  more: number;
}

interface Period {
  id: string;
  label: string;
  locked: boolean;
  selected: boolean;
}

const REACTIONS = [
  { kind: "fire", icon: "\u{1F525}" },
  { kind: "heart", icon: "\u2764\uFE0F" },
  { kind: "same", icon: "\u{1F3A7}" },
] as const;

/** The week's podium: the first three on steps, the second on the left, the rest below */
function Podium({ board }: { board: NonNullable<SocialData["board"]> }) {
  const steps = [board[1], board[0], board[2]].filter(Boolean);
  return (
    <section className="card friend-podium">
      <div className="friend-podium-steps">
        {steps.map((row) => (
          <div key={row.id} className={`friend-step rank-${row.rank}${row.me ? " me" : ""}`}>
            {row.rank === 1 && <span className="friend-crown" aria-hidden="true">{"\u{1F451}"}</span>}
            <span className="friend-face" style={{ background: row.me ? "var(--focus)" : faceColor(row.id) }}>{row.initial}</span>
            <strong>{row.display_name}</strong>
            <span className="muted">{row.time}</span>
            <span className="friend-step-block">{row.rank}</span>
          </div>
        ))}
      </div>
      {board.slice(3, 8).map((row) => (
        <div key={row.id} className={`friend-board-row${row.me ? " me" : ""}`}>
          <span>{row.rank} · {row.display_name}</span><span className="muted">{row.time}</span>
        </div>
      ))}
    </section>
  );
}

/** The song and the artist the friends played most this week, or last week while this one has hardly begun */
/** The last reactions friends sent to the user side by side, as the phone's ReactionStrip: each song's cover with a
 *  dark chip of the friend's face and the reaction on it, the song, who sent it and when under it. The strip scrolls
 *  sideways, its arrows and a fade showing only where more cards wait past an end, and a card opens its friend. */
function ReactionStrip({ data, open }: { data: SocialData; open: (view: View) => void }) {
  const { t } = useTexts();
  const strip = useRef<HTMLDivElement>(null);
  const [ends, setEnds] = useState({ first: true, last: true });
  const measure = useCallback(() => {
    const box = strip.current;
    if (!box) return;
    const first = box.scrollLeft <= 4;
    const last = box.scrollLeft + box.clientWidth >= box.scrollWidth - 4;
    setEnds((was) => (was.first === first && was.last === last ? was : { first, last }));
  }, []);
  const reactions = data.reactions ?? [];
  useEffect(() => {
    const box = strip.current;
    if (!box) return;
    measure();
    const observer = new ResizeObserver(measure);
    observer.observe(box);
    return () => observer.disconnect();
  }, [measure, reactions.length]);
  if (!reactions.length) return null;
  const friends = new Set((data.friends ?? []).map((friend) => friend.id));
  // Most of a strip's width at a time, so the card cut at the edge comes in whole
  const slide = (way: number) => strip.current?.scrollBy({ left: way * strip.current.clientWidth * 0.8, behavior: "smooth" });
  return (
    <>
      <h2 className="social-heading">{t("social.reactions.title")}</h2>
      <div className={`friend-reactions${ends.first ? "" : " more-before"}${ends.last ? "" : " more-after"}`}>
        <div className="friend-reactions-strip" ref={strip} onScroll={measure}>
          {reactions.map((reaction) => {
            const inside = (
              <>
                <span className="friend-reaction-cover">
                  <Picture src={reaction.cover} alt={reaction.song} />
                  <span className="friend-reaction-chip" aria-hidden="true">
                    <Face person={reaction.person} size={27} />
                    <span>{REACTIONS.find((item) => item.kind === reaction.kind)?.icon}</span>
                  </span>
                </span>
                <strong>{reaction.song}</strong>
                <span className="friend-reaction-who">{reaction.person.name}</span>
                {reaction.when && <span className="friend-reaction-when">{reaction.when}</span>}
              </>
            );
            const label = [reaction.text, reaction.when].filter(Boolean).join(", ");
            // A reaction from someone no longer a friend opens nothing
            return friends.has(reaction.person.id) ? (
              <button key={reaction.id} className="card friend-reaction" aria-label={label} title={label}
                      onClick={() => open({ kind: "friend", id: reaction.person.id })}>
                {inside}
              </button>
            ) : (
              <div key={reaction.id} className="card friend-reaction" aria-label={label} title={label}>{inside}</div>
            );
          })}
        </div>
        {!ends.first && (
          <button className="friend-reactions-arrow before" aria-label={t("social.reactions.newer")}
                  title={t("social.reactions.newer")} onClick={() => slide(-1)}>
            <Icon name="chevron_left" />
          </button>
        )}
        {!ends.last && (
          <button className="friend-reactions-arrow after" aria-label={t("social.reactions.older")}
                  title={t("social.reactions.older")} onClick={() => slide(1)}>
            <Icon name="chevron" />
          </button>
        )}
      </div>
    </>
  );
}

function WeekCards({ data }: { data: SocialData }) {
  const { t } = useTexts();
  if (!data.week_song && !data.week_artist) return null;
  return (
    <div className="friend-week">
      {data.week_song && (
        <div className="card friend-week-card">
          <span className="friend-best-label">{t(data.last_week ? "social.week.song_last" : "social.week.song")}</span>
          <Picture src={data.week_song.cover} alt={data.week_song.name} />
          <strong>{data.week_song.name}</strong>
          <span className="muted">{data.week_song.artist} · {data.week_song.by}</span>
        </div>
      )}
      {data.week_artist && (
        <div className="card friend-week-card">
          <span className="friend-best-label">{t(data.last_week ? "social.week.artist_last" : "social.week.artist")}</span>
          <Picture src={data.week_artist.photo} alt={data.week_artist.name} round />
          <strong>{data.week_artist.name}</strong>
          <span className="muted">{data.week_artist.by}</span>
        </div>
      )}
    </div>
  );
}

type View = { kind: "home" } | { kind: "add" } | { kind: "requests" } | { kind: "friend"; id: string }
  | { kind: "compare"; id: string; name: string };

// A face's color, the same for a person every time (the phone picks it the same way)
const FACES = ["#c0587e", "#4f8a5b", "#7a63c9", "#c78a3b", "#5a8fb8", "#b4637a", "#6a7bd1", "#3f9e93"];

function faceColor(id: string) {
  let sum = 0;
  for (const letter of id) sum = (sum * 31 + letter.charCodeAt(0)) >>> 0;
  return FACES[sum % FACES.length];
}

function Face({ person, size = 44, live = false }: { person: Pick<Person, "id" | "initial">; size?: number; live?: boolean }) {
  return (
    <span className={`friend-face${live ? " live" : ""}`}
          style={{ background: faceColor(person.id), width: size, height: size, fontSize: size * 0.4 } as CSSProperties}>
      {person.initial}
    </span>
  );
}

/** A score in a ring, filled as far as it goes */
function Ring({ score, size = 44 }: { score: number; size?: number }) {
  return (
    <span className="friend-ring" style={{ "--score": score, width: size, height: size } as CSSProperties}>
      <span>{score}</span>
    </span>
  );
}

/** The friends who play now first, then the one who played last, as the phone's side list orders them */
export function byLastPlayed<T extends Pick<Friend, "live" | "played_at">>(friends: T[]): T[] {
  const at = (friend: T) => (friend.played_at ? Date.parse(friend.played_at) : -Infinity);
  return [...friends].sort((a, b) => (a.live !== b.live ? (a.live ? -1 : 1) : at(b) - at(a)));
}

/** The friends list sliding in from the right of the Friends section, closed by a click beside it or Escape */
function FriendsPanel({ friends, open, close }: { friends: Friend[]; open: (id: string) => void; close: () => void }) {
  const { t } = useTexts();
  const [shown, setShown] = useState(false);
  useEffect(() => {
    // One frame later, so the panel slides in from its start
    const frame = requestAnimationFrame(() => setShown(true));
    const key = (event: KeyboardEvent) => event.key === "Escape" && close();
    window.addEventListener("keydown", key);
    return () => {
      cancelAnimationFrame(frame);
      window.removeEventListener("keydown", key);
    };
  }, [close]);
  return (
    <div className="friends-panel-layer" onClick={close}>
      <aside className={`friends-panel${shown ? " shown" : ""}`} role="dialog" aria-label={t("social.list")}
             onClick={(event) => event.stopPropagation()}>
        <header className="friends-panel-head">
          <h2>{t("social.friends_heading")} · {friends.length}</h2>
          <button className="icon-button" onClick={close} aria-label={t("share.close")} title={t("share.close")}>
            <Icon name="close" />
          </button>
        </header>
        <div className="friends-panel-rows">
          {byLastPlayed(friends).map((friend) => (
            <button key={friend.id} className="friends-panel-row" onClick={() => open(friend.id)}>
              <Face person={friend} size={40} live={friend.live} />
              <span className="friend-row-text">
                <strong>{friend.display_name}</strong>
                <span className="muted">{friend.song ? `${friend.song.name} · ${friend.song.artist}` : `@${friend.username}`}</span>
                {friend.when && <span className={`friends-panel-when${friend.live ? " live" : ""}`}>
                  {friend.live ? "● " : ""}{friend.when}</span>}
              </span>
              {friend.score !== null && <Ring score={friend.score} size={38} />}
            </button>
          ))}
        </div>
      </aside>
    </div>
  );
}

function BackBar({ title, onBack, children }: { title: string; onBack: () => void; children?: ReactNode }) {
  const { t } = useTexts();
  return (
    <GroundToolbar>
      <button className="icon-button" onClick={onBack} aria-label={t("offer.back")}><Icon name="back" /></button>
      <h1 className="period-title">{title}</h1>
      {children && <div className="toolbar-actions">{children}</div>}
    </GroundToolbar>
  );
}

/** The periods a friend is compared on, the locked ones opening the offer page */
function Periods({ periods, onChoose }: { periods: Period[]; onChoose: (id: string) => void }) {
  const showPremium = useContext(ShowPremiumContext);
  return (
    <div className="segmented friend-periods" role="tablist">
      {periods.map((period) => (
        <button key={period.id} role="tab" aria-selected={period.selected} className={period.selected ? "selected" : ""}
                onClick={() => (period.locked ? showPremium("friends") : onChoose(period.id))}>
          {period.label}{period.locked && <Icon name="lock" />}
        </button>
      ))}
    </div>
  );
}

/** The tab (layout B): the best match, the friends over the cover of what they play, and the limit */
function Home({ data, open, add }: { data: SocialData; open: (view: View) => void; add: () => void }) {
  const { t } = useTexts();
  const profile = data.profile!;
  const friends = data.friends ?? [];
  if (data.friends_offline) {
    return <div className="friends-message"><p className="muted">{t("social.offline")}</p></div>;
  }
  if (!friends.length) {
    return (
      <div className="empty-state friends-empty">
        <span className="social-faces" aria-hidden="true">
          <span className="social-face me">{profile.display_name.charAt(0).toUpperCase()}</span>
          <span className="social-face one" />
          <span className="social-face two" />
        </span>
        <h2>{t("social.empty.title")}</h2>
        <p>{t("social.empty.lead", { username: profile.username })}</p>
        <button className="button primary" onClick={add}><Icon name="add_friend" />{t("social.add")}</button>
      </div>
    );
  }
  const best = data.best;
  return (
    <div className="friends-home">
      {best && (
        <button className="card friend-best" onClick={() => open({ kind: "friend", id: best.id })}>
          <span className="friend-best-label">{t("social.best.title")}</span>
          <span className="friend-best-head">
            <span className="friend-best-faces">
              <span className="friend-face" style={{ background: "var(--focus)" }}>
                {profile.display_name.charAt(0).toUpperCase()}
              </span>
              <Face person={best} size={56} />
            </span>
            <span className="friend-best-score"><strong>{best.score}</strong><small>/100</small></span>
            <span className="friend-best-names">{t("social.compare.title", { name: best.display_name })}</span>
          </span>
          {best.reason && <span className="friend-best-reason">{best.reason}, {best.shared_text}</span>}
          {best.photos.length > 0 && (
            <span className="friend-best-photos">
              {best.photos.map((photo) => <Picture key={photo.name} src={photo.photo} alt={photo.name} round />)}
              {best.more > 0 && <span className="friend-best-more">+{best.more}</span>}
            </span>
          )}
        </button>
      )}
      <h2 className="social-heading">{t("social.friends_heading")}</h2>
      <div className="friend-grid">
        {friends.map((friend) => (
          <button key={friend.id} className={`card friend-tile${friend.live ? " live" : ""}`}
                  onClick={() => open({ kind: "friend", id: friend.id })}>
            {friend.cover && <Picture src={friend.cover} alt={friend.song?.name ?? ""} className="friend-tile-cover" />}
            <span className="friend-tile-shade" />
            <Face person={friend} size={36} />
            {friend.score !== null && <span className="friend-tile-score">{friend.score}</span>}
            <span className="friend-tile-text">
              <strong>{friend.display_name}</strong>
              {friend.when && <span className={`friend-tile-when${friend.live ? " live" : ""}`}>
                {friend.live ? "● " : ""}{friend.when}</span>}
              {friend.song && <span className="friend-tile-song">{friend.song.name} · {friend.song.artist}</span>}
            </span>
          </button>
        ))}
      </div>
      {data.limit && <p className="muted friends-limit">{data.limit}</p>}
      {/* The free plan's ad place, under the friends */}
      <Promo slot="friends" />
      {(data.board?.length ?? 0) > 1 && (
        <>
          <h2 className="social-heading">{t(data.last_week ? "social.board.last_week" : "social.board.title")}</h2>
          <Podium board={data.board!} />
        </>
      )}
      <WeekCards data={data} />
      <ReactionStrip data={data} open={open} />
    </div>
  );
}

interface Found extends Person {
  state: "none" | "friend" | "sent" | "received";
}

/** Finding people by username and the user's own username, or with [requests] the requests to and from the user */
function AddView({ data, reload, back, requests }: { data: SocialData; reload: () => void; back: () => void; requests: boolean }) {
  const { t } = useTexts();
  const dialogs = useDialogs();
  const [query, setQuery] = useState("");
  const [found, setFound] = useState<Found[] | null>(null);
  const [message, setMessage] = useState<{ text: string; good: boolean } | null>(null);
  const [copied, setCopied] = useState(false);
  const search = (text: string) => get<{ people: Found[] }>("/api/social/search", { q: text }).then((answer) => setFound(answer.people), () => {});
  useEffect(() => {
    if (query.trim().replace(/^@/, "").length < 2) return setFound(null);
    const timer = window.setTimeout(() => search(query), 300);
    return () => window.clearTimeout(timer);
  }, [query]);
  const after = (answer: { state: string; message: string }) => {
    setMessage({ text: answer.message, good: answer.state === "sent" || answer.state === "accepted" });
    reload();
    if (query.trim()) search(query);
  };
  const ask = (person: Found) => post<{ state: string; message: string }>("/api/social/request", { name: person.username }).then(after, () => {});
  const accept = (person: Person, yes: boolean) =>
    post<{ state: string; message: string }>("/api/social/answer", { id: person.id, accept: yes }).then(after, () => {});
  const block = async (person: Person) => {
    if (!await dialogs.confirm(t("social.block"), t("social.block.confirm", { name: person.display_name }))) return;
    await post("/api/social/block", { id: person.id });
    reload();
  };
  const takeBack = (person: Person) => post("/api/social/remove", { id: person.id }).then(reload, () => {});
  const username = data.profile!.username;
  return (
    <div className="page friends layout-page ground-page">
      <LayoutGround />
      <BackBar title={t(requests ? "social.requests" : "social.add")} onBack={back} />
      <div className="friends-add">
        {requests && !data.incoming?.length && !data.sent?.length && (
          <p className="muted friends-message">{t("social.requests.none")}</p>
        )}
        {!requests && <>
        <label className="social-label" htmlFor="friend-search">{t("social.search.label")}</label>
        <div className="social-username field friend-search">
          <Icon name="search" />
          <span className="muted" aria-hidden="true">@</span>
          <input id="friend-search" autoFocus spellCheck={false} autoComplete="off" value={query}
                 onChange={(event) => setQuery(event.target.value)} />
        </div>
        {message && <p className={message.good ? "event-added" : "account-message error"} role="status">{message.text}</p>}
        {found && (
          <div className="card friend-rows">
            {found.length === 0 && <p className="muted">{t("social.search.none")}</p>}
            {found.map((person) => (
              <div key={person.id} className="friend-row">
                <Face person={person} />
                <span className="friend-row-text"><strong>{person.display_name}</strong>
                  <span className="muted">@{person.username}</span></span>
                {person.state === "none" && (
                  <button className="button primary" disabled={data.full} onClick={() => ask(person)}>
                    <Icon name="add" />{t("social.action.add")}
                  </button>
                )}
                {person.state === "received" && (
                  <button className="button primary" onClick={() => accept(person, true)}>{t("social.accept")}</button>
                )}
                {person.state === "sent" && <span className="friend-state">{t("social.state.sent")}</span>}
                {person.state === "friend" && <span className="friend-state"><Icon name="check" />{t("social.state.friend")}</span>}
              </div>
            ))}
          </div>
        )}
        <p className="muted friend-hint">{t("social.search.hint")}</p>
        {data.full && <PremiumLock text={t("social.full")} feature="friends" />}
        </>}

        {requests && (data.incoming?.length ?? 0) > 0 && (
          <>
            <h2 className="social-heading">{t("social.incoming")} · {data.incoming!.length}</h2>
            <div className="card friend-rows">
              {data.incoming!.map((person) => (
                <div key={person.id} className="friend-row request">
                  <Face person={person} />
                  <span className="friend-row-text"><strong>{person.display_name}</strong>
                    <span className="muted">@{person.username} · {person.when}</span></span>
                  <button className="button primary" onClick={() => accept(person, true)}>{t("social.accept")}</button>
                  <button className="button" onClick={() => accept(person, false)}>{t("social.decline")}</button>
                  <button className="icon-button" title={t("social.block")} aria-label={t("social.block")}
                          onClick={() => block(person)}><Icon name="hide" /></button>
                </div>
              ))}
            </div>
          </>
        )}

        {requests && (data.sent?.length ?? 0) > 0 && (
          <>
            <h2 className="social-heading">{t("social.outgoing")} · {data.sent!.length}</h2>
            <div className="card friend-rows">
              {data.sent!.map((person) => (
                <div key={person.id} className="friend-row">
                  <Face person={person} size={40} />
                  <span className="friend-row-text"><strong>{person.display_name}</strong>
                    <span className="muted">{t("social.waiting")}</span></span>
                  <button className="button" onClick={() => takeBack(person)}>{t("social.take_back")}</button>
                </div>
              ))}
            </div>
          </>
        )}

        {!requests && <div className="card friend-own">
          <span className="friend-own-text">
            <span className="muted">{t("social.your_name")}</span>
            <strong>@{username}</strong>
            <span className="muted">{t("social.your_name.hint")}</span>
          </span>
          <button className="icon-button" title={t("social.copy")} aria-label={t("social.copy")} onClick={() => {
            navigator.clipboard.writeText(`@${username}`).then(() => setCopied(true), () => {});
          }}><Icon name={copied ? "check" : "layers"} /></button>
        </div>}
      </div>
    </div>
  );
}

interface FriendPage {
  gone?: boolean;
  error?: string;
  id: string;
  username: string;
  display_name: string;
  initial: string;
  since: string;
  now: { name: string; artist: string; album: string; cover: string } | null;
  match: { score: number; title: string; text: string } | null;
  periods: Period[];
  stats_hidden: boolean;
  numbers: { value: string; label: string }[];
  artists: { key: string; name: string; photo: string; shared: boolean }[];
  tracks: { rank: number; name: string; artist: string; cover: string; plays: string; shared: boolean }[];
  recent: { name: string; artist: string; cover: string; when: string }[];
  discover: { name: string; artist: string; cover: string; plays: string }[];
  discover_title: string;
  discover_locked: boolean;
  discover_covers: string[];
  react_to: { key: string; name: string; artist: string; sent: string[] } | null;
}

/** Ready made reactions to a friend's song, each sent once and taken back with a second click */
function Reactions({ id, target }: { id: string; target: NonNullable<FriendPage["react_to"]> }) {
  const { t } = useTexts();
  const [sent, setSent] = useState<string[]>(target.sent);
  const [busy, setBusy] = useState(false);
  // Lit at once and set by the answer, clicks while it is on its way are let go so one is not undone by the next
  const toggle = (kind: string) => {
    if (busy) return;
    const before = sent;
    setBusy(true);
    setSent(before.includes(kind) ? before.filter((item) => item !== kind) : [...before, kind]);
    post<{ sent?: string[] }>("/api/social/react", { id, kind, key: target.key, name: target.name, artist: target.artist })
      .then((answer) => setSent(answer.sent ?? before), () => setSent(before))
      .finally(() => setBusy(false));
  };
  return (
    <div className="friend-react">
      <span className="muted">{t("social.react")} · {target.name}</span>
      {REACTIONS.map((reaction) => (
        <button key={reaction.kind} className={`friend-react-button${sent.includes(reaction.kind) ? " sent" : ""}`}
                aria-pressed={sent.includes(reaction.kind)} title={t(`social.react.${reaction.kind}`)}
                aria-label={t(`social.react.${reaction.kind}`)} onClick={() => toggle(reaction.kind)}>
          <span aria-hidden="true">{reaction.icon}</span>
        </button>
      ))}
    </div>
  );
}

/** A friend: what they play now, the match with them, their numbers and lists of a period, and what to find
 * through them */
function FriendView({ id, back, compare, reload }: {
  id: string; back: () => void; compare: (name: string) => void; reload: () => void;
}) {
  const { t } = useTexts();
  const dialogs = useDialogs();
  const [period, setPeriod] = useState("week");
  const [page, setPage] = useState<FriendPage | null>(null);
  useEffect(() => {
    get<FriendPage>("/api/social/friend", { id, period }).then(setPage, () => {});
  }, [id, period]);
  if (!page) return <div className="page friends layout-page ground-page"><LayoutGround /><BackBar title="" onBack={back} /></div>;
  if (page.gone || page.error) {
    return (
      <div className="page friends layout-page ground-page">
      <LayoutGround />
        <BackBar title="" onBack={back} />
        <p className="muted friends-message">{page.error ?? t("social.answer.not_found")}</p>
      </div>
    );
  }
  const leave = async (block: boolean) => {
    const ask = block ? t("social.block.confirm", { name: page.display_name }) : t("social.remove.confirm", { name: page.display_name });
    if (!await dialogs.confirm(t(block ? "social.block" : "social.remove"), ask)) return;
    await post(block ? "/api/social/block" : "/api/social/remove", { id });
    reload();
    back();
  };
  return (
    <div className="page friends layout-page ground-page">
      <LayoutGround />
      <BackBar title={page.display_name} onBack={back} />
      <div className="friend-page">
        <div className="friend-hero">
          <Face person={page} size={88} />
          <h2>{page.display_name}</h2>
          <span className="muted">@{page.username}{page.since ? ` · ${page.since}` : ""}</span>
        </div>
        {page.now && (
          <div className="card friend-now">
            <Picture src={page.now.cover} alt={page.now.name} />
            <span className="friend-row-text">
              <span className="friend-live">● {t("social.now")}</span>
              <strong>{page.now.name}</strong><span className="muted">{page.now.artist}</span>
            </span>
          </div>
        )}
        {page.react_to && <Reactions key={page.react_to.key} id={id} target={page.react_to} />}
        {page.match && (
          <button className="card friend-match" onClick={() => compare(page.display_name)}>
            <Ring score={page.match.score} size={72} />
            <span className="friend-row-text">
              <strong>{page.match.title}</strong>
              <span className="muted">{page.match.text}</span>
              <span className="friend-match-link">{t("social.compare")} ›</span>
            </span>
          </button>
        )}
        <Periods periods={page.periods} onChoose={setPeriod} />
        {page.stats_hidden ? <p className="muted">{t("social.stats_hidden", { name: page.display_name })}</p> : (
          <>
            {page.numbers.length > 0 && (
              <div className="friend-numbers">
                {page.numbers.map((item) => (
                  <div key={item.label} className="card"><strong>{item.value}</strong><span className="muted">{item.label}</span></div>
                ))}
              </div>
            )}
            {page.artists.length > 0 && (
              <section>
                <h3 className="social-heading">{t("social.top_artists")}</h3>
                <div className="friend-artists">
                  {page.artists.map((artist) => (
                    <div key={artist.key} className="friend-artist">
                      <span className="friend-artist-photo">
                        <Picture src={artist.photo} alt={artist.name} round />
                        {artist.shared && <span className="friend-shared" title={t("social.shared_mark")}><Icon name="check" /></span>}
                      </span>
                      <span>{artist.name}</span>
                    </div>
                  ))}
                </div>
              </section>
            )}
            {page.tracks.length > 0 && (
              <section>
                <h3 className="social-heading">{t("social.top_tracks")}</h3>
                <div className="card friend-rows">
                  {page.tracks.map((track) => (
                    <div key={track.rank} className="friend-row">
                      <span className="friend-rank">{track.rank}</span>
                      <Picture src={track.cover} alt={track.name} />
                      <span className="friend-row-text"><strong>{track.name}</strong>
                        <span className="muted">{track.artist} · {track.plays}</span></span>
                      {track.shared && <span className="friend-shared-text">{t("social.shared_mark")}</span>}
                    </div>
                  ))}
                </div>
              </section>
            )}
          </>
        )}
        {page.recent.length > 0 && (
          <section>
            <h3 className="social-heading">{t("social.recent")}</h3>
            <div className="card friend-rows">
              {page.recent.map((play, index) => (
                <div key={index} className="friend-row">
                  <Picture src={play.cover} alt={play.name} />
                  <span className="friend-row-text"><strong>{play.name}</strong><span className="muted">{play.artist}</span></span>
                  <span className="muted">{play.when}</span>
                </div>
              ))}
            </div>
          </section>
        )}
        {(page.discover.length > 0 || page.discover_locked) && (
          <section className="card friend-discover">
            <span className="friend-discover-label">{t("social.discover")}</span>
            <strong>{page.discover_title}</strong>
            {page.discover_locked ? (
              <>
                <div className="friend-discover-covers" aria-hidden="true">
                  {page.discover_covers.map((cover) => <Picture key={cover} src={cover} alt="" />)}
                </div>
                <PremiumLock text={t("social.discover.locked")} feature="friends" />
              </>
            ) : (
              <div className="friend-rows">
                {page.discover.map((song) => (
                  <div key={`${song.artist}|${song.name}`} className="friend-row">
                    <Picture src={song.cover} alt={song.name} />
                    <span className="friend-row-text"><strong>{song.name}</strong>
                      <span className="muted">{song.artist} · {song.plays}</span></span>
                    <PreviewButton artist={song.artist} title={song.name} />
                  </div>
                ))}
              </div>
            )}
          </section>
        )}
        <div className="friend-leave">
          <button className="button" onClick={() => leave(false)}>{t("social.remove")}</button>
          <button className="button danger" onClick={() => leave(true)}>{t("social.block")}</button>
        </div>
      </div>
    </div>
  );
}

interface ComparePage {
  locked?: boolean;
  error?: string;
  empty?: string;
  periods: Period[];
  score?: number | null;
  line?: (number | null)[];
  change?: string;
  rising?: boolean;
  venn?: { shared: number; only_me: number; only_them: number };
  hidden?: boolean;
  side?: { label: string; me: string; them: string; me_share: number; them_share: number }[];
  artists?: { name: string; photo: string; me: number; them: number; me_share: number; them_share: number }[];
  tracks?: { name: string; artist: string; cover: string; plays: string }[];
  only_me?: string[];
  only_them?: string[];
  only_me_more?: string;
  only_them_more?: string;
}

/** The score of the last 8 weeks as a line, the weeks either has no summary for left out */
function ScoreLine({ line }: { line: (number | null)[] }) {
  const { t } = useTexts();
  const points = line.map((score, index) => (score === null ? null : [6 + index * (288 / Math.max(1, line.length - 1)), 48 - score * 0.42]))
    .filter((point): point is number[] => point !== null);
  if (points.length < 2) return null;
  const last = points[points.length - 1];
  return (
    <svg className="friend-line" viewBox="0 0 300 64" role="img" aria-label={t("social.compare.score")}>
      <polyline points={points.map((point) => point.join(",")).join(" ")} fill="none" />
      <circle cx={last[0]} cy={last[1]} r="4" />
      <text x="6" y="62">{t("social.compare.weeks_ago")}</text>
      <text x="294" y="62" textAnchor="end">{t("social.compare.this_week")}</text>
    </svg>
  );
}

function CompareView({ id, name, back }: { id: string; name: string; back: () => void }) {
  const { t } = useTexts();
  const [period, setPeriod] = useState("week");
  const [page, setPage] = useState<ComparePage | null>(null);
  useEffect(() => {
    get<ComparePage>("/api/social/compare", { id, period }).then(setPage, () => {});
  }, [id, period]);
  return (
    <div className="page friends layout-page ground-page">
      <LayoutGround />
      <BackBar title={t("social.compare.title", { name })} onBack={back} />
      <div className="friend-page">
        {page && <Periods periods={page.periods} onChoose={setPeriod} />}
        {page?.locked && <PremiumLock text={t("social.compare.locked")} feature="friends" />}
        {page?.error && <p className="account-message error">{page.error}</p>}
        {page?.empty && <p className="muted friends-message">{page.empty}</p>}
        {page?.venn && (
          <section className="card friend-venn">
            <svg viewBox="0 0 300 170" role="img"
                 aria-label={`${page.venn.only_me} ${t("social.compare.only_me_short")}, ${page.venn.shared} ${t("social.compare.shared_short")}, ${page.venn.only_them} ${t("social.compare.only_them_short")}`}>
              <circle className="venn-me" cx="112" cy="85" r="78" />
              <circle className="venn-them" cx="188" cy="85" r="78" />
              <text x="66" y="82" className="venn-number">{page.venn.only_me}</text>
              <text x="66" y="102" className="venn-label">{t("social.compare.only_me_short")}</text>
              <text x="150" y="84" className="venn-number big">{page.venn.shared}</text>
              <text x="150" y="104" className="venn-label strong">{t("social.compare.shared_short")}</text>
              <text x="234" y="82" className="venn-number">{page.venn.only_them}</text>
              <text x="234" y="102" className="venn-label">{t("social.compare.only_them_short")}</text>
            </svg>
            {page.score !== null && page.score !== undefined && (
              <div className="friend-venn-score">
                <span className="muted">{t("social.compare.score")}</span>
                <strong>{page.score}</strong>
                {page.change && <span className={`friend-change${page.rising ? " up" : ""}`}>{page.change}</span>}
              </div>
            )}
            {page.line && <ScoreLine line={page.line} />}
          </section>
        )}
        {page?.hidden && <p className="muted">{t("social.compare.hidden")}</p>}
        {page?.side && !page.hidden && (
          <section>
            <h3 className="social-heading">{t("social.compare.side")}</h3>
            <div className="card friend-side">
              {page.side.map((row) => (
                <div key={row.label} className="friend-side-row">
                  <div className="friend-side-text"><strong>{row.me}</strong><span className="muted">{row.label}</span><strong>{row.them}</strong></div>
                  <div className="friend-side-bars">
                    <span className="me"><span style={{ width: `${row.me_share * 100}%` }} /></span>
                    <span className="them"><span style={{ width: `${row.them_share * 100}%` }} /></span>
                  </div>
                </div>
              ))}
            </div>
          </section>
        )}
        {(page?.artists?.length ?? 0) > 0 && (
          <section>
            <h3 className="social-heading">{t("social.compare.shared_artists")}</h3>
            <div className="card friend-mirror">
              {page!.artists!.map((artist) => (
                <div key={artist.name} className="friend-mirror-row">
                  <strong className="me">{artist.me}</strong>
                  <span className="bar me"><span style={{ width: `${artist.me_share * 100}%` }} /></span>
                  <span className="friend-mirror-artist">
                    <Picture src={artist.photo} alt={artist.name} round /><span>{artist.name}</span>
                  </span>
                  <span className="bar them"><span style={{ width: `${artist.them_share * 100}%` }} /></span>
                  <strong className="them">{artist.them}</strong>
                </div>
              ))}
            </div>
          </section>
        )}
        {(page?.tracks?.length ?? 0) > 0 && (
          <section>
            <h3 className="social-heading">{t("social.compare.shared_tracks")}</h3>
            <div className="friend-shared-songs">
              {page!.tracks!.map((track) => (
                <div key={`${track.artist}|${track.name}`} className="friend-shared-song">
                  <Picture src={track.cover} alt={track.name} />
                  <strong>{track.name}</strong>
                  <span className="muted">{track.plays}</span>
                </div>
              ))}
            </div>
          </section>
        )}
        {((page?.only_me?.length ?? 0) > 0 || (page?.only_them?.length ?? 0) > 0) && (
          <section className="friend-only">
            <div className="card">
              <span className="friend-only-label me">{t("social.compare.only_me")}</span>
              {page!.only_me!.length === 0 && <span className="muted">—</span>}
              {page!.only_me!.map((artist) => <span key={artist}>{artist}</span>)}
              {page!.only_me_more && <span className="muted">{page!.only_me_more}</span>}
            </div>
            <div className="card">
              <span className="friend-only-label them">{t("social.compare.only_them")}</span>
              {page!.only_them!.length === 0 && <span className="muted">—</span>}
              {page!.only_them!.map((artist) => <span key={artist}>{artist}</span>)}
              {page!.only_them_more && <span className="muted">{page!.only_them_more}</span>}
            </div>
          </section>
        )}
        {page?.venn && <p className="muted friend-how">{t("social.compare.how")}</p>}
      </div>
    </div>
  );
}

/** Blocked people, unblocked from the profile form */
function Blocked() {
  const { t } = useTexts();
  const [people, setPeople] = useState<Person[] | null>(null);
  const load = () => get<{ people: Person[] }>("/api/social/blocked").then((answer) => setPeople(answer.people), () => {});
  useEffect(() => {
    load();
  }, []);
  if (!people) return null;
  return (
    <section className="card social-blocked">
      <h3 className="social-heading">{t("social.blocked")}</h3>
      {people.length === 0 && <p className="muted">{t("social.blocked.none")}</p>}
      {people.map((person) => (
        <div key={person.id} className="friend-row">
          <Face person={person} size={36} />
          <span className="friend-row-text"><strong>{person.display_name}</strong>
            {person.username && <span className="muted">@{person.username}</span>}</span>
          {/* Inside the profile form: a plain button, not one that sends the form */}
          <button type="button" className="button"
                  onClick={() => post("/api/social/unblock", { id: person.id }).then(load, () => {})}>
            {t("social.unblock")}
          </button>
        </div>
      ))}
    </section>
  );
}

export default function Friends({ hidden, editRequest, backToAccount }: {
  hidden: boolean; editRequest: number; backToAccount: () => void;
}) {
  const { t } = useTexts();
  const [data, setData] = useState<SocialData | null>(null);
  const [editing, setEditing] = useState(false);
  // The form was opened from the account page's link, so leaving it goes back there
  const [fromAccount, setFromAccount] = useState(false);
  const [listOpen, setListOpen] = useState(false);
  const closeList = useCallback(() => setListOpen(false), []);
  const [saved, setSaved] = useState(false);
  const [view, setView] = useState<View>({ kind: "home" });
  const [stack, setStack] = useState<View[]>([]);
  const load = useCallback(() => get<SocialData>("/api/social").then(setData, () => {}), []);
  // Read again each time the section is shown, as the profile and the friends change elsewhere
  useEffect(() => {
    if (!hidden) load();
  }, [hidden, load]);
  // The account page's link opens the form
  useEffect(() => {
    if (editRequest) {
      setEditing(true);
      setFromAccount(true);
      setView({ kind: "home" });
    }
  }, [editRequest]);
  // Left for another section: the form opened from the account page is not waiting here next time
  useEffect(() => {
    if (hidden && fromAccount) {
      setEditing(false);
      setFromAccount(false);
    }
  }, [hidden, fromAccount]);
  // What friends play changes while the section is open
  useEffect(() => {
    if (hidden) return;
    const timer = window.setInterval(load, 60_000);
    return () => window.clearInterval(timer);
  }, [hidden, load]);

  if (hidden || !data) return null;
  const open = (next: View) => {
    setStack([...stack, view]);
    setView(next);
  };
  const back = () => {
    setView(stack[stack.length - 1] ?? { kind: "home" });
    setStack(stack.slice(0, -1));
  };
  if ((view.kind === "add" || view.kind === "requests") && data.profile) {
    return <AddView data={data} reload={load} back={back} requests={view.kind === "requests"} />;
  }
  if (view.kind === "friend") {
    return <FriendView key={view.id} id={view.id} back={back} reload={load}
                       compare={(name) => open({ kind: "compare", id: view.id, name })} />;
  }
  if (view.kind === "compare") return <CompareView id={view.id} name={view.name} back={back} />;

  const profile = data.profile;
  const requests = data.incoming?.length ?? 0;
  const closeForm = () => {
    setEditing(false);
    if (fromAccount) {
      setFromAccount(false);
      backToAccount();
    }
  };
  return (
    <div className="page friends layout-page ground-page">
      <LayoutGround />
      <GroundToolbar>
        {profile && editing && (
          <button className="icon-button" onClick={closeForm} aria-label={t("offer.back")}>
            <Icon name="back" />
          </button>
        )}
        <h1 className="period-title">{t(profile && editing ? "social.profile.page" : "social.title")}</h1>
        {profile && !editing && (
          <div className="toolbar-actions">
            {(data.friends?.length ?? 0) > 0 && (
              <button className="icon-button" title={t("social.list")} aria-label={t("social.list")}
                      aria-expanded={listOpen} onClick={() => setListOpen(true)}>
                <Icon name="list" />
              </button>
            )}
            <button className="icon-button friend-badge-button" title={t("social.requests")}
                    aria-label={requests ? t("social.requests.count", { count: requests }) : t("social.requests")}
                    onClick={() => open({ kind: "requests" })}>
              <Icon name="bell" />
              {requests > 0 && <span className="friend-badge">{requests}</span>}
            </button>
            <button className="icon-button" title={t("social.add")} aria-label={t("social.add")} onClick={() => open({ kind: "add" })}>
              <Icon name="add_friend" />
            </button>
            <button className="icon-button" title={t("social.edit")} aria-label={t("social.edit")}
                    onClick={() => { setSaved(false); setEditing(true); }}>
              <Icon name="settings" />
            </button>
          </div>
        )}
      </GroundToolbar>
      <div className="friends-body">
        {!data.logged_in && <p className="muted friends-message">{t("social.login_needed")}</p>}
        {data.logged_in && data.offline && (
          <div className="friends-message">
            <p className="muted">{t("social.offline")}</p>
            <button className="button" onClick={load}>{t("social.retry")}</button>
          </div>
        )}
        {data.logged_in && !data.offline && (!profile || editing) && (
          <>
            <SocialForm key={profile ? "edit" : "first"} data={data} first={!profile}
                        onCancel={profile ? closeForm : undefined}
                        onSaved={(next) => {
                          setData({ ...data, profile: next });
                          setSaved(Boolean(profile) && !fromAccount);
                          closeForm();
                          load();
                        }}>
              {profile && <Blocked />}
            </SocialForm>
          </>
        )}
        {profile && !editing && (
          <>
            {saved && <p className="event-added" role="status">{t("social.saved")}</p>}
            <Home data={data} open={open} add={() => open({ kind: "add" })} />
          </>
        )}
      </div>
      {listOpen && data.friends && (
        <FriendsPanel friends={data.friends} close={closeList} open={(id) => {
          setListOpen(false);
          open({ kind: "friend", id });
        }} />
      )}
    </div>
  );
}
