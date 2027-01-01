/** Settings (api/settings.py): language, theme and running in the background, saved together. A changed language or
 * theme builds the window again, as in the Tk window. Spotify's own history is brought in at once from its card
 * (Premium). */

import { createContext, useContext, useEffect, useState } from "react";
import { get, post } from "../api";
import { setOpenIn } from "../openIn";
import Card from "../components/Card";
import Icon from "../components/Icon";
import { PremiumLock, ShowPremiumContext, usePlan } from "../components/Premium";
import { useTexts } from "../i18n";
import { CLASSIC, previewOf, showBackdrop, showLayout } from "../layouts";

interface Option {
  id: string;
  label: string;
  /** Only with Premium */
  locked?: boolean;
}

interface Layout extends Option {
  /** Built already: the others are offered as coming soon */
  ready: boolean;
}

interface SettingsData {
  language: string;
  languages: Option[];
  theme: string;
  themes: Option[];
  /** The statistics' backdrop in the cover's color (styles.css data-backdrop), for the Classic layout */
  backdrop: string;
  backdrops: Option[];
  /** The statistics' layout (layouts/index.ts) */
  layout: string;
  layouts: Layout[];
  close_to_tray: boolean;
  autostart: boolean;
  autostart_supported: boolean;
  /** The music apps recorded on this computer (music/apps.py) */
  apps: { id: string; label: string; on: boolean }[];
  /** Where songs open from Discover and the feed, on this computer (music/services.py) */
  open_in: string;
  services: Option[];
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

/** The window shows the dark theme: chosen, or the system's */
function darkShown(): boolean {
  const theme = document.documentElement.dataset.theme;
  return theme === "dark" || (!theme && matchMedia("(prefers-color-scheme: dark)").matches);
}

/** The layouts as small pictures of the statistics on a phone, each with its name. A Premium one opens the offer on
 * the free plan, and one not built yet waits as coming soon. Choosing shows it at once, kept with Save. */
function LayoutCard({ layouts, value, onChange }: { layouts: Layout[]; value: string; onChange: (layout: string) => void }) {
  const { t } = useTexts();
  const showPremium = useContext(ShowPremiumContext);
  const dark = darkShown();
  return (
    <Card icon="star" title={t("settings.layout")} className="settings-card layout-card">
      <p className="import-note muted">{t("settings.layout_note")}</p>
      <div className="layout-grid" role="radiogroup" aria-label={t("settings.layout")}>
        {layouts.map((layout) => (
          <button key={layout.id} role="radio" aria-checked={layout.id === value} disabled={!layout.ready}
                  className={`layout-pick${layout.id === value ? " selected" : ""}`}
                  onClick={() => (layout.locked ? showPremium("layouts") : onChange(layout.id))}>
            <img src={previewOf(layout.id, dark)} alt="" loading="lazy" />
            <span className="layout-name">
              {layout.label}
              {layout.locked && layout.ready && <Icon name="lock" />}
            </span>
            {!layout.ready && <span className="layout-soon">{t("layout.soon")}</span>}
          </button>
        ))}
      </div>
    </Card>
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
  // The settings as last read or saved, to tell whether anything waits for Save and to go back to them
  const [saved, setSaved] = useState<SettingsData | null>(null);
  const [message, setMessage] = useState("");
  const [saving, setSaving] = useState(false);
  const showPremium = useContext(ShowPremiumContext);

  // Read anew from the saved settings each time the page is shown
  useEffect(() => {
    if (hidden) return;
    setMessage("");
    get<SettingsData>("/api/settings").then((answer) => {
      setData(answer);
      setSaved(answer);
      showBackdrop(answer.backdrop);
      showLayout(answer.layout);
    }, () => {});
  }, [hidden]);

  // The saved note stays a moment in the bar, then the bar goes
  useEffect(() => {
    if (!message) return;
    const timer = window.setTimeout(() => setMessage(""), 4000);
    return () => window.clearTimeout(timer);
  }, [message]);

  if (!data || !saved) return null;
  const changed = JSON.stringify(data) !== JSON.stringify(saved);
  const save = async () => {
    setSaving(true);
    const result = await post<{ message?: string; appearance_changed?: boolean }>("/api/settings", data)
      .finally(() => setSaving(false));
    // A new language or theme: the window is built again, back on the settings
    if (result.appearance_changed) {
      location.search = "?section=settings";
      return;
    }
    setOpenIn(data.open_in);
    setSaved(data);
    setMessage(result.message ?? "");
  };
  // Back to the saved settings, the previewed layout and backdrop too
  const discard = () => {
    setData(saved);
    showBackdrop(saved.backdrop);
    showLayout(saved.layout);
  };

  return (
    <div className="page settings-page" hidden={hidden}>
      <header className="toolbar settings-toolbar">
        <h1 className="period-title">{t("settings.title")}</h1>
      </header>
      <div className="settings-cards">
        <Card icon="star" title={t("settings.appearance")} className="settings-card">
          <Choice label={t("settings.language")} options={data.languages} value={data.language}
                  onChange={(language) => setData({ ...data, language })} />
          <Choice label={t("settings.theme")} options={data.themes} value={data.theme}
                  onChange={(theme) => setData({ ...data, theme })} />
          <Choice label={t("settings.open_in")} options={data.services} value={data.open_in}
                  onChange={(open_in) => setData({ ...data, open_in })} />
          <p className="import-note muted">{t("settings.open_in_note")}</p>
          {data.open_in !== "spotify" && !data.apps.find((app) => app.id === "browser")?.on && (
            <div className="open-in-browser">
              <span>{t("settings.open_in_browser", {
                service: data.services.find((service) => service.id === data.open_in)?.label ?? "" })}</span>
              <button className="button" onClick={() => setData({ ...data, apps: data.apps.map((app) =>
                app.id === "browser" ? { ...app, on: true } : app) })}>
                {t("settings.open_in_browser_on")}
              </button>
            </div>
          )}
          {data.layout === CLASSIC && (
            <Choice label={t("settings.backdrop")} value={data.backdrop}
                    options={data.backdrops.map((option) => option.locked
                      ? { ...option, label: t("backdrop.premium", { name: option.label }) } : option)}
                    onChange={(backdrop) => {
                      if (data.backdrops.find((option) => option.id === backdrop)?.locked) return showPremium("layouts");
                      setData({ ...data, backdrop });
                      showBackdrop(backdrop);
                    }} />
          )}
          <p className="setting-note muted">{t("settings.restart_note")}</p>
          <Switch label={t("settings.narrow_sidebar")} checked={sidebar.narrow} onChange={sidebar.setNarrow} />
        </Card>
        <LayoutCard layouts={data.layouts} value={data.layout} onChange={(layout) => {
          setData({ ...data, layout });
          showLayout(layout);
        }} />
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
      {/* Save comes up at the foot of the cards only while a change waits for it, and says so after saving */}
      {(changed || message) && (
        <div className={`card settings-savebar${changed ? "" : " done"}`} role="region" aria-label={t("settings.save")}>
          {changed ? (
            <>
              <span className="settings-savebar-dot" aria-hidden="true" />
              <span className="settings-savebar-text">{t("settings.unsaved")}</span>
              <button className="button" disabled={saving} onClick={discard}>{t("settings.discard")}</button>
              <button className="button primary" disabled={saving} onClick={save}>
                <Icon name="check" />{t("settings.save")}
              </button>
            </>
          ) : (
            <span className="settings-savebar-text" aria-live="polite"><Icon name="check" />{message}</span>
          )}
        </div>
      )}
    </div>
  );
}
