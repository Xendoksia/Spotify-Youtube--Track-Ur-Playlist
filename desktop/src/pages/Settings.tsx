/** Settings (api/settings.py): Spotify and YouTube credentials, language, theme, the automatic check and running in
 * the background, saved together. A changed language or theme builds the window again, as in the Tk window. Spotify's
 * own history is brought in at once from its card (Premium). */

import { createContext, useContext, useEffect, useState } from "react";
import { get, post } from "../api";
import Card from "../components/Card";
import { useDialogs } from "../components/Dialog";
import Icon from "../components/Icon";
import Marker from "../components/Marker";
import { PremiumLock, usePlan } from "../components/Premium";
import { useTexts } from "../i18n";

type Tab = "spotify" | "youtube" | "general";

interface Option {
  id: string;
  label: string;
  /** Opens with Premium (an automatic check more often than once a day) */
  locked?: boolean;
}

interface SettingsData {
  values: Record<string, string>;
  language: string;
  languages: Option[];
  theme: string;
  themes: Option[];
  auto_check: string;
  auto_checks: Option[];
  close_to_tray: boolean;
  autostart: boolean;
  autostart_supported: boolean;
  spotify_steps: string;
}

/** Opens the settings, on a service's tab for its missing credentials */
export const OpenSettingsContext = createContext<(tab?: Tab) => void>(() => {});
/** The sidebar narrowed to its icons: a choice of this window, applied at once (App.tsx keeps it) */
export const NarrowContext = createContext<{ narrow: boolean; setNarrow: (narrow: boolean) => void }>(
  { narrow: false, setNarrow: () => {} });
export const useOpenSettings = () => useContext(OpenSettingsContext);

function Field({ label, name, secret = false, data, setData }: {
  label: string; name: string; secret?: boolean; data: SettingsData; setData: (data: SettingsData) => void;
}) {
  return (
    <label className="setting-row">
      <span>{label}</span>
      <input className="field" type={secret ? "password" : "text"} spellCheck={false} autoComplete="off"
             value={data.values[name] ?? ""}
             onChange={(event) => setData({ ...data, values: { ...data.values, [name]: event.target.value } })} />
    </label>
  );
}

function Choice({ label, options, value, onChange }: {
  label: string; options: Option[]; value: string; onChange: (value: string) => void;
}) {
  return (
    <label className="setting-row">
      <span>{label}</span>
      <select className="field" value={value} onChange={(event) => onChange(event.target.value)}>
        {options.map((option) => (
          <option key={option.id} value={option.id} disabled={option.locked}>
            {option.label}{option.locked ? " · Premium" : ""}
          </option>
        ))}
      </select>
    </label>
  );
}

/** Setup steps written as "1) ..." lines as a numbered list */
function Steps({ text }: { text: string }) {
  const steps = text.split(/\n(?=\d+\)\s)/).map((step) => step.replace(/^\d+\)\s*/, "").trim());
  return (
    <ol className="steps">
      {steps.map((step, index) => <li key={index}><span className="step-number">{index + 1}</span><span>{step}</span></li>)}
    </ol>
  );
}

function Switch({ label, checked, disabled = false, onChange }: {
  label: string; checked: boolean; disabled?: boolean; onChange: (checked: boolean) => void;
}) {
  return (
    <label className={`switch setting-switch${disabled ? " disabled" : ""}`}>
      <span>{label}</span>
      <input type="checkbox" checked={checked} disabled={disabled} onChange={(event) => onChange(event.target.checked)} />
      <span className="switch-track"><span className="switch-thumb" /></span>
    </label>
  );
}

/** Spotify's extended streaming history brought in (music/history_import.py): where to ask for it, the file, and
 * what came in */
function ImportCard() {
  const { t } = useTexts();
  const plan = usePlan();
  const [busy, setBusy] = useState(false);
  const [result, setResult] = useState<{ message: string; detail?: string } | null>(null);
  const choose = async () => {
    const paths = await window.tracker.openPaths(t("settings.import_filter"), ["zip", "json"]);
    if (!paths.length) return;
    setBusy(true);
    setResult(null);
    try {
      setResult(await post<{ message: string; detail?: string }>("/api/import-history", { paths }));
    } finally {
      setBusy(false);
    }
  };
  return (
    <Card icon="history" title={t("settings.import")} className="settings-card">
      <p className="import-note muted">{t("settings.import_note")}</p>
      {plan && !plan.limits.import_history ? <PremiumLock text={t("settings.import_locked")} feature="import" /> : (
        <>
          <div className="import-actions">
            <a className="button" href="https://www.spotify.com/account/privacy/" target="_blank" rel="noreferrer">
              <Icon name="link" />{t("settings.import_ask")}
            </a>
            <button className="button primary" disabled={busy} onClick={choose}>
              <Icon name="download" />{t(busy ? "settings.import_working" : "settings.import_choose")}
            </button>
          </div>
          {result && (
            <p className="import-result">
              <strong>{result.message}</strong>
              {result.detail && <span className="muted">{result.detail}</span>}
            </p>
          )}
        </>
      )}
    </Card>
  );
}

export default function Settings({ tab, setTab, hidden }: { tab: Tab; setTab: (tab: Tab) => void; hidden: boolean }) {
  const { t } = useTexts();
  const dialogs = useDialogs();
  const sidebar = useContext(NarrowContext);
  const [data, setData] = useState<SettingsData | null>(null);
  const [message, setMessage] = useState("");

  // Read anew from the saved settings each time the page is shown
  useEffect(() => {
    if (hidden) return;
    setMessage("");
    get<SettingsData>("/api/settings").then(setData, () => {});
  }, [hidden]);

  if (!data) return null;
  const filled = (...names: string[]) => names.every((name) => (data.values[name] ?? "").trim());
  // Whether each service can be used with what is typed in now
  const ready = {
    spotify: filled("CLIENT_ID", "CLIENT_SECRET"),
    youtube: filled("YOUTUBE_API_KEY") || filled("YOUTUBE_CLIENT_ID", "YOUTUBE_CLIENT_SECRET"),
  };
  const save = async () => {
    const result = await post<{ ok: boolean; tab?: Tab; title?: string; message?: string; appearance_changed?: boolean }>(
      "/api/settings", data);
    if (!result.ok) {
      setTab(result.tab!);
      await dialogs.alert(result.title!, result.message!);
      return;
    }
    // A new language or theme: the window is built again, back on the settings
    if (result.appearance_changed) {
      location.search = "?section=settings";
      return;
    }
    setMessage(result.message ?? "");
  };

  return (
    <div className="page" hidden={hidden}>
      <header className="toolbar"><h1 className="period-title">{t("settings.title")}</h1></header>
      <nav className="tabs inline">
        <Marker watch={tab} underline />
        {(["spotify", "youtube", "general"] as Tab[]).map((name) => (
          <button key={name} className={tab === name ? "selected" : ""} onClick={() => setTab(name)}>
            {name === "spotify" ? "Spotify" : name === "youtube" ? "YouTube" : t("settings.general")}
            {name !== "general" && (
              <span className={`setup-dot${ready[name] ? " ready" : ""}`}
                    title={t(ready[name] ? "settings.ready" : "settings.missing")} />
            )}
          </button>
        ))}
      </nav>
      <div className="settings-cards">
        {tab === "spotify" && (
          <>
            <Card icon="list" title={t("settings.how_to")} className="settings-card">
              <Steps text={data.spotify_steps} />
              <a className="button setting-link" href="https://developer.spotify.com/dashboard" target="_blank" rel="noreferrer">
                <Icon name="link" />{t("settings.open_dashboard")}
              </a>
            </Card>
            <Card icon="account" title={t("settings.keys")} className="settings-card">
              <Field label={t("settings.client_id")} name="CLIENT_ID" data={data} setData={setData} />
              <Field label={t("settings.client_secret")} name="CLIENT_SECRET" secret data={data} setData={setData} />
            </Card>
          </>
        )}
        {tab === "youtube" && (
          <>
            <Card icon="list" title={t("settings.how_to")} className="settings-card">
              <Steps text={t("settings.youtube_steps")} />
              <a className="button setting-link" href="https://console.cloud.google.com/apis/library/youtube.googleapis.com"
                 target="_blank" rel="noreferrer">
                <Icon name="link" />{t("settings.open_console")}
              </a>
            </Card>
            <Card icon="account" title={t("settings.keys")} className="settings-card">
              <Field label={t("settings.api_key")} name="YOUTUBE_API_KEY" secret data={data} setData={setData} />
              <Field label={t("settings.oauth_client_id")} name="YOUTUBE_CLIENT_ID" data={data} setData={setData} />
              <Field label={t("settings.oauth_client_secret")} name="YOUTUBE_CLIENT_SECRET" secret data={data}
                     setData={setData} />
            </Card>
          </>
        )}
        {tab === "general" && (
          <>
            <Card icon="star" title={t("settings.appearance")} className="settings-card">
              <Choice label={t("settings.language")} options={data.languages} value={data.language}
                      onChange={(language) => setData({ ...data, language })} />
              <Choice label={t("settings.theme")} options={data.themes} value={data.theme}
                      onChange={(theme) => setData({ ...data, theme })} />
              <p className="setting-note muted">{t("settings.restart_note")}</p>
              <Switch label={t("settings.narrow_sidebar")} checked={sidebar.narrow} onChange={sidebar.setNarrow} />
            </Card>
            <Card icon="sync" title={t("settings.checking")} className="settings-card">
              <Choice label={t("settings.auto_check")} options={data.auto_checks} value={data.auto_check}
                      onChange={(value) => setData({ ...data, auto_check: value })} />
              <p className="setting-note muted">{t("settings.auto_check_note")}</p>
            </Card>
            <Card icon="device" title={t("settings.background")} className="settings-card">
              <Switch label={t("settings.close_to_tray")} checked={data.close_to_tray}
                      onChange={(checked) => setData({ ...data, close_to_tray: checked })} />
              <Switch label={t("settings.autostart")} checked={data.autostart} disabled={!data.autostart_supported}
                      onChange={(checked) => setData({ ...data, autostart: checked })} />
            </Card>
            <ImportCard />
          </>
        )}
      </div>
      <div className="settings-footer">
        <span className="muted">{message}</span>
        <button className="button primary" onClick={save}><Icon name="check" />{t("settings.save")}</button>
      </div>
    </div>
  );
}
