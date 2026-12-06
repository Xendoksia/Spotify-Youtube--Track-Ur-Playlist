/** Friends (api/social.py, canvas "Sosyal · arkadaşlar", layout B chosen 2026-12-06). The first time it is the setup:
 * the name friends see, the username they find you by, checked as it is typed, and the switches of what they may see,
 * all on. The same form opens again from the section's toolbar and the account page. Friends themselves, the match
 * cards and the week's podium come in the next parts. */

import { createContext, useContext, useEffect, useState } from "react";
import { get, post } from "../api";
import Icon from "../components/Icon";
import { useTexts } from "../i18n";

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
function SocialForm({ data, first, onSaved, onCancel }: {
  data: SocialData; first: boolean; onSaved: (profile: SocialProfile) => void; onCancel?: () => void;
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
    : check.problem || (check.free ? t("social.username.free") : t("social.username.rules"));

  const submit = () => {
    setBusy(true);
    setError(null);
    post<{ profile?: SocialProfile; error?: string }>("/api/social/profile", { display_name: shown, username: name, ...switches })
      .then((answer) => (answer.profile ? onSaved(answer.profile) : setError(answer.error ?? null)), () => {})
      .finally(() => setBusy(false));
  };

  return (
    <form className="social-form" onSubmit={(event) => { event.preventDefault(); submit(); }}>
      {first && (
        <div className="social-intro">
          <span className="social-faces" aria-hidden="true">
            <span className="social-face me">{(shown || "?").charAt(0).toUpperCase()}</span>
            <span className="social-face one" />
            <span className="social-face two" />
          </span>
          <h2>{t("social.intro.title")}</h2>
          <p className="muted">{t("social.intro.lead")}</p>
        </div>
      )}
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

      <h3 className="social-heading">{t("social.sees")}</h3>
      <div className="card social-switches">
        {data.switches?.map((item) => (
          <label key={item.key} className="switch social-switch">
            <span className="social-switch-text"><strong>{item.title}</strong><span className="muted">{item.detail}</span></span>
            <input type="checkbox" checked={switches[item.key]}
                   onChange={(event) => setSwitches({ ...switches, [item.key]: event.target.checked })} />
            <span className="switch-track"><span className="switch-thumb" /></span>
          </label>
        ))}
      </div>
      <p className="social-note"><Icon name="lock" /><span>{t("social.privacy_note")}</span></p>
      {error && <p className="account-message error">{error}</p>}
      <div className="social-actions">
        {onCancel && <button type="button" className="button" onClick={onCancel}>{t("social.cancel")}</button>}
        <button type="submit" className="button primary large"
                disabled={busy || !shown.trim() || !name.trim() || broken || check === null}>
          {t(first ? "social.start" : "social.save")}
        </button>
      </div>
    </form>
  );
}

export default function Friends({ hidden, editRequest }: { hidden: boolean; editRequest: number }) {
  const { t } = useTexts();
  const [data, setData] = useState<SocialData | null>(null);
  const [editing, setEditing] = useState(false);
  const [saved, setSaved] = useState(false);
  const load = () => get<SocialData>("/api/social").then(setData, () => {});
  // Read again each time the section is shown, as the profile may change on the phone
  useEffect(() => {
    if (!hidden) load();
  }, [hidden]);
  // The account page's link opens the form
  useEffect(() => {
    if (editRequest) setEditing(true);
  }, [editRequest]);

  if (hidden || !data) return null;
  const profile = data.profile;
  return (
    <div className="page friends">
      <header className="toolbar">
        <h1 className="period-title">{t("social.title")}</h1>
        {profile && !editing && (
          <div className="toolbar-actions">
            <button className="icon-button" title={t("social.edit")} aria-label={t("social.edit")}
                    onClick={() => { setSaved(false); setEditing(true); }}>
              <Icon name="settings" />
            </button>
          </div>
        )}
      </header>
      <div className="friends-body">
        {!data.logged_in && <p className="muted friends-message">{t("social.login_needed")}</p>}
        {data.logged_in && data.offline && (
          <div className="friends-message">
            <p className="muted">{t("social.offline")}</p>
            <button className="button" onClick={load}>{t("social.retry")}</button>
          </div>
        )}
        {data.logged_in && !data.offline && (!profile || editing) && (
          <SocialForm key={profile ? "edit" : "first"} data={data} first={!profile}
                      onCancel={profile ? () => setEditing(false) : undefined}
                      onSaved={(next) => {
                        setData({ ...data, profile: next });
                        setEditing(false);
                        setSaved(Boolean(profile));
                      }} />
        )}
        {profile && !editing && (
          <div className="empty-state friends-empty">
            <span className="social-faces" aria-hidden="true">
              <span className="social-face me">{profile.display_name.charAt(0).toUpperCase()}</span>
              <span className="social-face one" />
              <span className="social-face two" />
            </span>
            <h2>{t("social.empty.title")}</h2>
            <p>{t("social.empty.lead", { username: profile.username })}</p>
            {saved && <p className="event-added" role="status">{t("social.saved")}</p>}
          </div>
        )}
      </div>
    </div>
  );
}
