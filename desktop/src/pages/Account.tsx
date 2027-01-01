/** The account (api/account.py): a login card while logged out, and once logged in the profile page (api/profile.py):
 * who listens and how much, the membership with its days left and its stops, the devices with their share of the
 * plays and syncing, and the account's links. Also the login screen covering the window when it opens without a
 * remembered session. */

import { createContext, CSSProperties, Fragment, ReactNode, useCallback, useContext, useEffect, useRef, useState } from "react";
import { get, imageUrl, post } from "../api";
import Icon from "../components/Icon";
import AccountDataPanel from "../components/AccountData";
import { ConsentChecks } from "../components/Legal";
import Logo from "../components/Logo";
import { PlanCard, PlanCardData, ShowPremiumContext } from "../components/Premium";
import { useTexts } from "../i18n";
import { useOpenFriendsSettings } from "./Friends";
import { useOpenSettings } from "./Settings";
import LayoutGround, { GroundToolbar } from "../components/LayoutGround";

export interface AccountData {
  configured: boolean;
  needs_login: boolean;
  remembered: boolean;
  busy: boolean;
  profile: {
    id: string;
    name: string;
    first_name: string;
    email: string;
    detail: string;
    avatar: string | null;
    details: { label: string; value: string }[];
    premium: boolean;
  } | null;
  plan?: PlanCardData;
  page?: ProfilePage;
  sync?: {
    state: "done" | "failed" | "waiting";
    text: string;
    when: string;
    counts: string;
    device: string;
    plays: string;
    waiting: string;
    all_sent: boolean;
    last_ok: string;
    stale: string;
    check: { lines: string[]; same: boolean; same_text?: string; at: string };
  };
}

interface Membership {
  title: string;
  kind: string;
  left: string;
  left_label: string;
  /** The part of the membership still to come, drawn green in the ring */
  share: number;
  note: string;
  stops: { label: string; date: string; done: boolean }[];
}

/** Opens where the subscription is managed: Paddle's portal for one bought on the computer, Google Play's page else */
function manage() {
  post<{ url: string }>("/api/premium/manage", {}).then(({ url }) => window.open(url), () => {});
}

interface ProfilePage {
  since: string;
  stats: { numbers: { value: string; label: string }[]; top_artists: { key: string; name: string }[] };
  devices: { name: string; detail: string; phone: boolean; here: boolean; plays: string; share: number;
    week: number[]; week_label: string; quiet: string }[];
  membership: Membership | null;
  appearance: string;
}

interface AccountState {
  data: AccountData | null;
  reload: () => void;
  /** What an action is doing or why it failed, under its buttons */
  message: { text: string; error: boolean } | null;
}

export const AccountContext = createContext<AccountState>({ data: null, reload: () => {}, message: null });

/** The account, asked again after every action and sync, shared by the sidebar, the page and the login screen */
export function useAccountState(): AccountState {
  const [data, setData] = useState<AccountData | null>(null);
  const [message, setMessage] = useState<AccountState["message"]>(null);
  // The avatar is asked for again once a new one is saved
  const [avatar, setAvatar] = useState(0);
  const reload = useCallback(() => {
    get<AccountData>("/api/account").then(setData, () => {});
  }, []);
  useEffect(reload, [reload]);
  useEffect(() => window.tracker.onEvent((event) => {
    if (event.event === "account") {
      if (event.state === "busy") setMessage({ text: String(event.message), error: false });
      else if (event.state === "error") setMessage({ text: String(event.message), error: true });
      else if (event.state === "done") setMessage(event.message ? { text: String(event.message), error: false } : null);
      if (event.state === "avatar") setAvatar((count) => count + 1);
      reload();
    }
    if (event.event === "synced" || event.event === "plays") reload();
  }), [reload]);
  const withAvatar = data?.profile?.avatar
    ? { ...data, profile: { ...data.profile, avatar: `${data.profile.avatar}?v=${avatar}` } } : data;
  return { data: withAvatar, reload, message };
}

export const useAccount = () => useContext(AccountContext);

function Message() {
  const { message } = useAccount();
  if (!message?.text) return null;
  return <p className={message.error ? "account-message error" : "account-message muted"}>{message.text}</p>;
}

// Supabase sends one code a minute to an address
const RESEND_SECONDS = 60;

// The e-mailed code is left off the login until the project has a mail sender of its own (Supabase's built in one
// sends only a few mails an hour): Google only for now, the phone's emailLoginShown the same
const EMAIL_LOGIN_SHOWN = false;

/** Logging in with a code e-mailed to the address (api/account.py send_code, verify_code): first the address, then
 * the code. An address with no account gets one, the same account as a Google login with that address. */
function EmailLogin({ remember, enabled }: { remember?: boolean; enabled: boolean }) {
  const { t } = useTexts();
  const { data } = useAccount();
  const [email, setEmail] = useState("");
  const [sentTo, setSentTo] = useState<string | null>(null);
  const [code, setCode] = useState("");
  const [error, setError] = useState<string | null>(null);
  const [sending, setSending] = useState(false);
  const [wait, setWait] = useState(0);
  useEffect(() => {
    if (wait <= 0) return;
    const timer = window.setTimeout(() => setWait(wait - 1), 1000);
    return () => window.clearTimeout(timer);
  }, [wait]);

  const send = (address: string) => {
    setSending(true);
    setError(null);
    post<{ sent?: boolean; error?: string }>("/api/account/send-code", { email: address, remember })
      .then((answer) => {
        if (!answer.sent) return setError(answer.error ?? null);
        setSentTo(address.trim());
        setCode("");
        setWait(RESEND_SECONDS);
      }, () => {})
      .finally(() => setSending(false));
  };

  if (!sentTo) {
    return (
      <form className="email-login" onSubmit={(event) => { event.preventDefault(); if (enabled) send(email); }}>
        <span className="email-login-or muted">{t("login.or")}</span>
        <input className="field" type="email" autoComplete="email" placeholder={t("login.email")} aria-label={t("login.email")}
               value={email} onChange={(event) => setEmail(event.target.value)} />
        <button className="button" type="submit" disabled={!enabled || sending || data?.busy || !email.trim()}>
          {t("login.send_code")}
        </button>
        {error && <p className="account-message error">{error}</p>}
      </form>
    );
  }
  return (
    <form className="email-login" onSubmit={(event) => {
      event.preventDefault();
      post("/api/account/verify-code", { email: sentTo, code });
    }}>
      <p className="muted">{t("login.code_sent", { email: sentTo })}</p>
      <input className="field email-code" inputMode="numeric" autoComplete="one-time-code" maxLength={10} autoFocus
             placeholder={t("login.code")} aria-label={t("login.code")} value={code}
             onChange={(event) => setCode(event.target.value.replace(/\D/g, ""))} />
      <button className="button primary" type="submit" disabled={data?.busy || code.length < 6}>{t("login.verify")}</button>
      <div className="email-login-links">
        <button type="button" className="link-button" disabled={wait > 0 || sending} onClick={() => send(sentTo)}>
          {wait > 0 ? t("login.resend_in", { seconds: wait }) : t("login.resend")}
        </button>
        <button type="button" className="link-button" onClick={() => { setSentTo(null); setError(null); }}>
          {t("login.change_email")}
        </button>
      </div>
      {error && <p className="account-message error">{error}</p>}
    </form>
  );
}

/** Covers the window when it opens logged out with an account service set up; closes once logged in or skipped */
export function LoginScreen({ onDone }: { onDone: () => void }) {
  const { t } = useTexts();
  const { data, reload } = useAccount();
  const [remember, setRemember] = useState(data?.remembered ?? true);
  // An account is made on its first login, so the terms and the consent are ticked before it (api/legal.py)
  const [agreed, setAgreed] = useState(false);
  useEffect(() => {
    if (data?.profile) onDone();
  }, [data?.profile, onDone]);
  return (
    <div className="login-screen">
      <div className="login-card">
        <Logo size={64} />
        <h1>{t("app.title")}</h1>
        <p className="muted">{t("login_screen.lead")}</p>
        <ConsentChecks onChange={setAgreed} />
        <button className="button primary large" disabled={!agreed || data?.busy}
                onClick={() => post("/api/account/login", { remember })}>
          {t("account.login_google")}
        </button>
        {!agreed && <p className="muted consent-needed">{t("consent.needed")}</p>}
        <label className="remember">
          <input type="checkbox" checked={remember} onChange={(event) => setRemember(event.target.checked)} />
          {t("login_screen.remember")}
        </label>
        {EMAIL_LOGIN_SHOWN && <EmailLogin remember={remember} enabled={agreed} />}
        <Message />
        <hr />
        <button className="link-button" disabled={data?.busy} onClick={async () => {
          await post("/api/account/skip", {});
          reload();
          onDone();
        }}>
          {t("account.skip")}
        </button>
      </div>
    </div>
  );
}

/** A device's plays on each of the last seven days, oldest first, as small bars (api/profile.py health) */
function DeviceWeek({ week, label }: { week: number[]; label: string }) {
  const most = Math.max(...week, 1);
  return (
    <span className="device-week" role="img" aria-label={label} title={label}>
      {week.map((count, day) => (
        <span key={day} className={count ? "" : "none"} style={{ height: `${count ? 4 + (14 * count) / most : 3}px` }} />
      ))}
    </span>
  );
}

/** A device that went quiet: what to look at, and "I did not listen" to put it away for a week */
function QuietNote({ name, text }: { name: string; text: string }) {
  const { t } = useTexts();
  const key = `health-snoozed-${name}`;
  const [snoozed, setSnoozed] = useState(() => {
    try {
      return Number(localStorage.getItem(key) ?? 0) > Date.now();
    } catch {
      return false;
    }
  });
  if (snoozed) return null;
  return (
    <div className="device-quiet" role="status">
      <span>{text}</span>
      <button className="link-button" onClick={() => {
        try {
          localStorage.setItem(key, String(Date.now() + 7 * 24 * 3600 * 1000));
        } catch {
          // Without storage it stays hidden until the page opens again
        }
        setSnoozed(true);
      }}>{t("profile.health.snooze")}</button>
    </div>
  );
}

export default function Account({ onLoggedOut }: { onLoggedOut: () => void }) {
  const { t } = useTexts();
  const { data } = useAccount();
  const [wasLoggedIn, setWasLoggedIn] = useState(false);
  const [agreed, setAgreed] = useState(false);
  // Logging out shows the login screen again, as in the Tk window
  useEffect(() => {
    if (data?.profile) setWasLoggedIn(true);
    else if (data && wasLoggedIn) {
      setWasLoggedIn(false);
      onLoggedOut();
    }
  }, [data, wasLoggedIn, onLoggedOut]);

  if (!data) return null;
  const profile = data.profile;
  return (
    <div className="page account-page layout-page ground-page">
      <LayoutGround places={data.page?.stats.top_artists.map((artist) => artist.name) ?? []} />
      <GroundToolbar><h1 className="period-title">{t("account.title")}</h1></GroundToolbar>
      <div className="overview profile">
        {!data.configured && <p className="muted">{t("account.not_configured")}</p>}
        {data.configured && !profile && (
          <section className="card account-login">
            <h2>{t("account.login_title")}</h2>
            <p className="muted">{t("account.login_lead")}</p>
            <ConsentChecks onChange={setAgreed} style={{ maxWidth: 480 }} />
            <button className="button primary" disabled={!agreed || data.busy} onClick={() => post("/api/account/login", {})}>
              {t("account.login_google")}
            </button>
            {!agreed && <p className="muted consent-needed">{t("consent.needed")}</p>}
            {EMAIL_LOGIN_SHOWN && <EmailLogin enabled={agreed} />}
            <Message />
          </section>
        )}
        {profile && data.sync && data.page && <Profile data={data} page={data.page} />}
      </div>
    </div>
  );
}

/** The picture on the profile: the account's photo, or the name's first letter */
function Avatar({ src, name, premium }: { src: string; name: string; premium: boolean }) {
  const [failed, setFailed] = useState(false);
  return (
    <span className={`profile-avatar${premium ? " premium" : ""}`}>
      {failed ? <span className="profile-initial">{name.charAt(0).toUpperCase()}</span>
        : <img src={imageUrl(src)} alt="" onError={() => setFailed(true)} />}
    </span>
  );
}

/** The membership: the days left in a ring beside its kind and who pays, and its stops along a line below */
function MembershipCard({ membership }: { membership: Membership }) {
  const { t } = useTexts();
  const showPremium = useContext(ShowPremiumContext);
  return (
    <section className="card profile-membership">
      <div className="membership-head">
        <span className="membership-ring" style={{ "--left": membership.share } as CSSProperties}>
          <span><strong>{membership.left}</strong><small>{membership.left_label}</small></span>
        </span>
        <div className="membership-text">
          <h2>{membership.title}</h2>
          <strong className="membership-kind">{membership.kind}</strong>
          <span className="muted">{membership.note}</span>
        </div>
        <div className="card-buttons">
          <button className="button primary" onClick={manage}>{t("profile.manage")}</button>
          <button className="button" onClick={() => showPremium()}>{t("profile.change")}</button>
        </div>
      </div>
      <ol className="membership-stops" style={{ "--count": membership.stops.length } as CSSProperties}>
        {membership.stops.map((stop) => (
          <li key={stop.label} className={stop.done ? "done" : ""}>
            <span className="stop-dot" />
            <span className="muted">{stop.label}</span>
            <strong>{stop.date}</strong>
          </li>
        ))}
      </ol>
    </section>
  );
}

/** A part under a link that slides open and shut, kept in the page while it closes so it can slide */
function Fold({ open, children }: { open: boolean; children: ReactNode }) {
  const [kept, setKept] = useState(open);
  useEffect(() => {
    if (open) setKept(true);
  }, [open]);
  return (
    <div className={`profile-fold${open ? " open" : ""}`} aria-hidden={!open}
         onTransitionEnd={(event) => {
           if (!open && event.target === event.currentTarget) setKept(false);
         }}>
      <div>{(open || kept) && children}</div>
    </div>
  );
}

function Profile({ data, page }: { data: AccountData; page: ProfilePage }) {
  const { t } = useTexts();
  const openSettings = useOpenSettings();
  const openFriendsSettings = useOpenFriendsSettings();
  const [checking, setChecking] = useState(false);
  const [dataOpen, setDataOpen] = useState(false);
  // The devices card stands as tall as the links beside it, but keeps that height while a part of the links is
  // open, so opening one grows only the links
  const devicesRef = useRef<HTMLElement>(null);
  const [held, setHeld] = useState<number | null>(null);
  const hold = () => {
    if (held === null && devicesRef.current) setHeld(devicesRef.current.offsetHeight);
  };
  useEffect(() => {
    if (checking || dataOpen || held === null) return;
    // Let go once the part has slid shut and the links are back to their own height
    const timer = window.setTimeout(() => setHeld(null), 320);
    return () => window.clearTimeout(timer);
  }, [checking, dataOpen, held]);
  const profile = data.profile!;
  const sync = data.sync!;
  return (
    <>
      <section className="card profile-hero">
        <div className="profile-head">
          <Avatar src={profile.avatar ?? "/api/avatar"} name={profile.name} premium={profile.premium} />
          <div className="profile-who">
            <div className="profile-name">
              <h2>{profile.name}</h2>
              {profile.premium && <span className="plan-badge">{t("profile.premium")}</span>}
            </div>
            <span className="muted">{page.since}</span>
            {page.stats.top_artists.length > 0 && (
              <div className="profile-artists">
                <span className="muted">{t("profile.top_artists")}</span>
                {page.stats.top_artists.map((artist) => <span key={artist.key} className="profile-chip">{artist.name}</span>)}
              </div>
            )}
          </div>
        </div>
        <div className="profile-numbers">
          {page.stats.numbers.map((item) => (
            <div key={item.label}><strong>{item.value}</strong><span className="muted">{item.label}</span></div>
          ))}
        </div>
      </section>

      {page.membership ? <MembershipCard membership={page.membership} /> : data.plan && <PlanCard card={data.plan} />}

      <div className="profile-row">
        <section ref={devicesRef} className="card profile-devices"
                 style={held === null ? undefined : { minHeight: held, alignSelf: "start" }}>
          <h2 className="card-title">{t("profile.devices")}</h2>
          <div className="device-share" aria-hidden="true">
            {page.devices.map((device) => (
              <span key={device.name} className={device.here ? "here" : device.phone ? "phone" : ""}
                    style={{ flexGrow: device.share }} />
            ))}
          </div>
          {page.devices.map((device) => (
            <Fragment key={device.name}>
              <div className={`device-row${device.here ? " here" : device.phone ? " phone" : ""}`}>
                <span className="device-icon"><Icon name={device.phone ? "phone" : "laptop"} /></span>
                <span className="device-text"><strong>{device.name}</strong><span className="muted">{device.detail}</span></span>
                <DeviceWeek week={device.week} label={device.week_label} />
                <span className="device-plays">{device.plays}</span>
              </div>
              {device.quiet && <QuietNote name={device.name} text={device.quiet} />}
            </Fragment>
          ))}
          <div className="device-sync">
            <span className={`sync-${sync.state}`}>● {sync.text}</span>
            {sync.waiting && <span className={sync.all_sent ? "muted" : ""}>{sync.waiting}</span>}
            {sync.state === "failed" && <span className="event-removed">{sync.counts}</span>}
            {sync.stale && <span className="event-removed">{sync.stale}</span>}
            <button className="button" disabled={data.busy} onClick={() => post("/api/account/sync", {})}>
              {t("profile.sync_now")}
            </button>
          </div>
        </section>

        <section className="card profile-links">
          <button className="profile-link" onClick={() => openSettings()}>
            <span>{t("profile.appearance")}</span><span className="muted">{page.appearance}</span><Icon name="chevron" />
          </button>
          <button className="profile-link" onClick={openFriendsSettings}>
            <span>{t("social.settings")}</span><span /><Icon name="chevron" />
          </button>
          <button className={`profile-link${checking ? " open" : ""}`} aria-expanded={checking}
                  onClick={() => { hold(); setChecking(!checking); }}>
            <span>{t("account.check")}</span>
            <span className={sync.check.same ? "event-added" : "muted"}>{sync.check.same_text || sync.check.at}</span>
            <Icon name="chevron" />
          </button>
          <Fold open={checking}>
            <div className="profile-check">
              {sync.check.lines.map((line) => <span key={line}>{line}</span>)}
              {sync.check.at && <span className="muted">{sync.check.at}</span>}
              <button className="button" disabled={data.busy} onClick={() => post("/api/account/check", {})}>
                {t("account.check_now")}
              </button>
            </div>
          </Fold>
          <button className="profile-link" onClick={() => openSettings()}>
            <span>{t("profile.import")}</span><span /><Icon name="chevron" />
          </button>
          <button className="profile-link" disabled={data.busy} onClick={() => post("/api/account/refresh", {})}>
            <span>{t("account.refresh")}</span><span /><Icon name="sync" />
          </button>
          <button className={`profile-link${dataOpen ? " open" : ""}`} aria-expanded={dataOpen}
                  onClick={() => { hold(); setDataOpen(!dataOpen); }}>
            <span>{t("data.title")}</span><span /><Icon name="chevron" />
          </button>
          <Fold open={dataOpen}>
            <AccountDataPanel busy={data.busy} premium={Boolean(data.profile?.premium)} manage={manage} />
          </Fold>
          <button className="profile-link danger" disabled={data.busy} onClick={() => post("/api/account/logout", {})}>
            <span>{t("account.logout")}</span>
          </button>
        </section>
      </div>
      <Message />
    </>
  );
}
