/** Settings (api/settings.py): language, theme and running in the background, saved together. A changed language or
 * theme builds the window again, as in the Tk window. Spotify's own history is brought in at once from its card
 * (Premium). */

import { createContext, useContext, useEffect, useState } from "react";
import { get, post } from "../api";
import Card from "../components/Card";
import Icon from "../components/Icon";
import { PremiumLock, usePlan } from "../components/Premium";
import { useTexts } from "../i18n";

interface Option {
  id: string;
  label: string;
}

interface SettingsData {
  language: string;
  languages: Option[];
  theme: string;
  themes: Option[];
  /** The statistics' backdrop in the cover's color (styles.css data-backdrop) */
  backdrop: string;
  backdrops: Option[];
  close_to_tray: boolean;
  autostart: boolean;
  autostart_supported: boolean;
  /** The music apps recorded on this computer (music/apps.py) */
  apps: { id: string; label: string; on: boolean }[];
}

/** Show the statistics in a backdrop at once (the first, "a", is the stylesheet's default) */
export function showBackdrop(backdrop: string | undefined) {
  if (backdrop && backdrop !== "a") document.documentElement.dataset.backdrop = backdrop;
  else delete document.documentElement.dataset.backdrop;
}

/** Opens the settings */
export const OpenSettingsContext = createContext<() => void>(() => {});
/** The sidebar narrowed to its icons: a choice of this window, applied at once (App.tsx keeps it) */
export const NarrowContext = createContext<{ narrow: boolean; setNarrow: (narrow: boolean) => void }>(
  { narrow: false, setNarrow: () => {} });
export const useOpenSettings = () => useContext(OpenSettingsContext);

function Choice({ label, options, value, onChange }: {
  label: string; options: Option[]; value: string; onChange: (value: string) => void;
}) {
  return (
    <label className="setting-row">
      <span>{label}</span>
      <select className="field" value={value} onChange={(event) => onChange(event.target.value)}>
        {options.map((option) => (
          <option key={option.id} value={option.id}>{option.label}</option>
        ))}
      </select>
    </label>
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

/** The artists and songs left out of the statistics (api/trust.py), each counted again with its button */
function IgnoredCard({ hidden }: { hidden: boolean }) {
  const { t } = useTexts();
  const [items, setItems] = useState<{ kind: "artist" | "track"; key: string; name: string }[]>([]);
  useEffect(() => {
    if (!hidden) get<{ items: typeof items }>("/api/ignored").then((answer) => setItems(answer.items), () => {});
  }, [hidden]);
  const countAgain = (item: (typeof items)[number]) =>
    post<{ items: typeof items }>("/api/ignored", { kind: item.kind, key: item.key, on: false })
      .then((answer) => setItems(answer.items), () => {});
  return (
    <Card icon="hide" title={t("trust.ignored_title")} className="settings-card">
      <p className="import-note muted">{t("trust.ignored_note")}</p>
      {items.length === 0 && <p className="muted">{t("trust.ignored_empty")}</p>}
      <ul className="ignored-list">
        {items.map((item) => (
          <li key={`${item.kind}:${item.key}`}>
            <span className="ignored-kind muted">{t(item.kind === "artist" ? "trust.kind_artist" : "trust.kind_track")}</span>
            <span className="ignored-name">{item.name}</span>
            <button className="button" onClick={() => countAgain(item)}>{t("trust.count_again")}</button>
          </li>
        ))}
      </ul>
    </Card>
  );
}

// The hidden suggestions shown before the rest open with their button
const HIDDEN_SHOWN = 8;

/** The suggestions hidden in Discover (api/recommend.py hidden_list), each coming back by itself after a month or
 * at once with its button, the latest hidden first */
function HiddenCard({ hidden }: { hidden: boolean }) {
  const { t, number } = useTexts();
  type Item = { kind: "artist" | "song"; key: string; name: string; back_in: number };
  const [list, setList] = useState<{ days: number; items: Item[] }>({ days: 30, items: [] });
  const [all, setAll] = useState(false);
  useEffect(() => {
    if (!hidden) get<typeof list>("/api/recommend/hidden").then(setList, () => {});
  }, [hidden]);
  const suggestAgain = (item: Item) =>
    post<typeof list>("/api/recommend/show", { kind: item.kind, key: item.key }).then(setList, () => {});
  return (
    <Card icon="hide" title={t("discover.hidden_title")} className="settings-card">
      <p className="import-note muted">{t("discover.hidden_summary", { days: list.days })}</p>
      {list.items.length === 0 && <p className="muted">{t("discover.hidden_empty")}</p>}
      <ul className="ignored-list hidden-list">
        {list.items.slice(0, all ? undefined : HIDDEN_SHOWN).map((item) => (
          <li key={`${item.kind}:${item.key}`}>
            <span className="ignored-name">{item.name}</span>
            <span className="ignored-kind muted">{t("discover.hidden_back", { days: item.back_in })}</span>
            <button className="button" onClick={() => suggestAgain(item)}>{t("discover.suggest_again")}</button>
          </li>
        ))}
      </ul>
      {list.items.length > HIDDEN_SHOWN && (
        <button className="button hidden-more" onClick={() => setAll(!all)}>
          {all ? t("discover.hidden_less") : t("discover.hidden_all", { count: number(list.items.length) })}
        </button>
      )}
    </Card>
  );
}

export default function Settings({ hidden }: { hidden: boolean }) {
  const { t } = useTexts();
  const sidebar = useContext(NarrowContext);
  const [data, setData] = useState<SettingsData | null>(null);
  const [message, setMessage] = useState("");

  // Read anew from the saved settings each time the page is shown
  useEffect(() => {
    if (hidden) return;
    setMessage("");
    get<SettingsData>("/api/settings").then((answer) => {
      setData(answer);
      showBackdrop(answer.backdrop);
    }, () => {});
  }, [hidden]);

  if (!data) return null;
  const save = async () => {
    const result = await post<{ message?: string; appearance_changed?: boolean }>("/api/settings", data);
    // A new language or theme: the window is built again, back on the settings
    if (result.appearance_changed) {
      location.search = "?section=settings";
      return;
    }
    setMessage(result.message ?? "");
  };

  return (
    <div className="page" hidden={hidden}>
      {/* Save in the title row over the cards' right edge, stuck at the top while the cards scroll */}
      <header className="toolbar settings-toolbar">
        <h1 className="period-title">{t("settings.title")}</h1>
        <span className="spacer" />
        <span className="muted settings-message" aria-live="polite">{message}</span>
        <button className="button primary" onClick={save}><Icon name="check" />{t("settings.save")}</button>
      </header>
      <div className="settings-cards">
        <Card icon="star" title={t("settings.appearance")} className="settings-card">
          <Choice label={t("settings.language")} options={data.languages} value={data.language}
                  onChange={(language) => setData({ ...data, language })} />
          <Choice label={t("settings.theme")} options={data.themes} value={data.theme}
                  onChange={(theme) => setData({ ...data, theme })} />
          <Choice label={t("settings.backdrop")} options={data.backdrops} value={data.backdrop}
                  onChange={(backdrop) => {
                    setData({ ...data, backdrop });
                    showBackdrop(backdrop);
                  }} />
          <p className="setting-note muted">{t("settings.restart_note")}</p>
          <Switch label={t("settings.narrow_sidebar")} checked={sidebar.narrow} onChange={sidebar.setNarrow} />
        </Card>
        <Card icon="device" title={t("settings.background")} className="settings-card">
          <Switch label={t("settings.close_to_tray")} checked={data.close_to_tray}
                  onChange={(checked) => setData({ ...data, close_to_tray: checked })} />
          <Switch label={t("settings.autostart")} checked={data.autostart} disabled={!data.autostart_supported}
                  onChange={(checked) => setData({ ...data, autostart: checked })} />
        </Card>
        <Card icon="music" title={t("apps.title")} className="settings-card">
          <p className="import-note muted">{t("apps.lead")}</p>
          {data.apps.map((app) => (
            <Switch key={app.id} label={app.label} checked={app.on}
                    onChange={(checked) => setData({ ...data, apps: data.apps.map((each) =>
                      each.id === app.id ? { ...each, on: checked } : each) })} />
          ))}
          <p className="setting-note muted">{t("apps.browser_note")}</p>
        </Card>
        <ImportCard />
        <IgnoredCard hidden={hidden} />
        <HiddenCard hidden={hidden} />
      </div>
    </div>
  );
}
