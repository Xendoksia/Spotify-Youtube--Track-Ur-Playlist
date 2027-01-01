import { useCallback, useEffect, useMemo, useState } from "react";
import { get, picturesChanged } from "./api";
import Icon, { IconName } from "./components/Icon";
import { AppInfo, makeTexts, TextsContext } from "./i18n";
import Logo from "./components/Logo";
import MiniPlayer from "./components/MiniPlayer";
import { NowPlayingContext, useNowPlayingPoll } from "./nowPlaying";
import Listening, { OpenRequest } from "./pages/Listening";
import Discover from "./pages/Discover";
import Releases from "./pages/Releases";
import Friends, { OpenFriendsSettingsContext } from "./pages/Friends";
import { OpenFriendsContext } from "./navigation";
import { ConsentScreen, useConsentState } from "./components/Legal";
import { BrowserQuestion, useBrowserQuestion } from "./components/BrowserQuestion";
import { OpenInQuestion, useOpenInQuestion } from "./components/OpenInQuestion";
import { setOpenIn } from "./openIn";
import Account, { AccountContext, LoginScreen, useAccountState } from "./pages/Account";
import { DialogProvider } from "./components/Dialog";
import { PlanContext, ShowPremiumContext, usePlanState } from "./components/Premium";
import Marker from "./components/Marker";
import Help from "./pages/Help";
import Offer from "./pages/Offer";
import Admin from "./pages/Admin";
import { refreshTitleColor, TitleColor } from "./titleColor";
import Settings, { NarrowContext, OpenSettingsContext } from "./pages/Settings";
import { showBackdrop, showLayout, useLayout } from "./layouts";
import { PixelIcon } from "./layouts/pixel";

type Section = "listening" | "releases" | "discover" | "friends" | "account" | "settings" | "help" | "premium" | "admin";

// The sections of the sidebar, as in the Tk window: the app's own at the top, the rest at the bottom
const SECTIONS: { name: Section; label: string; icon: IconName; bottom?: boolean }[] = [
  { name: "listening", label: "nav.listening", icon: "stats" },
  { name: "releases", label: "nav.releases", icon: "disc" },
  { name: "discover", label: "nav.discover", icon: "discover" },
  { name: "friends", label: "nav.friends", icon: "friends" },
  { name: "account", label: "nav.account", icon: "account", bottom: true },
  // Only for an account in public.admins (api/admin.py state)
  { name: "admin", label: "nav.admin", icon: "admin", bottom: true },
  { name: "help", label: "nav.help", icon: "help", bottom: true },
  { name: "settings", label: "settings.title", icon: "settings", bottom: true },
];

// Whether the sidebar is narrowed to its icons, kept for the next start (a per-window convenience)
const NARROW_KEY = "sidebar-icons-only";

function storedNarrow() {
  try {
    return localStorage.getItem(NARROW_KEY) === "1";
  } catch {
    return false;
  }
}

// After a language or theme change the window is built again on the section it was on (?section=settings)
const START_SECTION = new URLSearchParams(location.search).get("section") as Section | null;

export default function App() {
  const [info, setInfo] = useState<AppInfo | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [section, setSection] = useState<Section>(START_SECTION ?? "listening");
  // The navigation drawn in the chosen layout (its icons)
  const layout = useLayout();
  const openSettings = useCallback(() => setSection("settings"), []);
  useEffect(refreshTitleColor, [section]);
  // The account page's "Friends and privacy" opens the Friends section on its form
  const [friendsEdit, setFriendsEdit] = useState(0);
  const openFriendsSettings = useCallback(() => {
    setSection("friends");
    setFriendsEdit((count) => count + 1);
  }, []);
  const openFriends = useCallback(() => setSection("friends"), []);
  const openAccount = useCallback(() => setSection("account"), []);
  const [request, setRequest] = useState<OpenRequest | null>(null);
  const [narrow, setNarrowState] = useState(storedNarrow);
  // Chosen in the settings, applied at once
  const sidebar = useMemo(() => ({
    narrow,
    setNarrow: (value: boolean) => {
      setNarrowState(value);
      try {
        localStorage.setItem(NARROW_KEY, value ? "1" : "0");
      } catch {
        // Remembered only while the window is open
      }
    },
  }), [narrow]);
  const now = useNowPlayingPoll();
  const account = useAccountState();
  const plan = usePlanState();
  // Whether the account logged in may open the admin section, asked again when it changes
  const [admin, setAdmin] = useState(false);
  const accountId = account.data?.profile?.id || null;
  useEffect(() => {
    if (!accountId) return setAdmin(false);
    const ask = () => get<{ admin: boolean }>("/api/admin/state").then((found) => setAdmin(found.admin), () => setAdmin(false));
    ask();
    // Asked again each time the window comes back: an answer that failed (offline, or the account service not
    // ready yet) is not kept by the backend, a found one is, so this costs nothing once known
    const onVisible = () => !document.hidden && ask();
    document.addEventListener("visibilitychange", onVisible);
    return () => document.removeEventListener("visibilitychange", onVisible);
  }, [accountId]);
  // A signed in account that has not agreed to the current terms and consent is asked before anything else
  const consent = useConsentState(account.data?.profile?.id || null);
  // Then, once on this computer, whether music played in a web browser is recorded too
  const browser = useBrowserQuestion(account.data?.profile?.id || null);
  // And once, which music app songs open in from Discover and the feed
  const openIn = useOpenInQuestion(account.data?.profile?.id || null);
  // The login screen covers the window when it opens logged out, once the account is known (not in the tray)
  const [loginScreen, setLoginScreen] = useState<boolean | null>(null);
  useEffect(() => {
    // Started in the tray: decided when the window is first shown
    const decide = () => {
      if (loginScreen === null && account.data && !document.hidden) setLoginScreen(account.data.needs_login);
    };
    decide();
    document.addEventListener("visibilitychange", decide);
    return () => document.removeEventListener("visibilitychange", decide);
  }, [account.data, loginScreen]);
  const closeLogin = useCallback(() => {
    setLoginScreen(false);
    setSection("listening");
  }, []);
  const [pictures, setPictures] = useState(0);
  // A new language or theme, here or from another device: built again with its texts and colors
  useEffect(() => window.tracker.onEvent((message) => {
    if (message.event === "appearance") location.search = `?section=${section}`;
    // The summary a notification opens shows in the Listening section
    if (message.event === "open-summary") setSection("listening");
    // A new release's notification opens the Feed
    if (message.event === "open-releases") setSection("releases");
    // A friend's request or reaction opens Friends
    if (message.event === "open-friends") setSection("friends");
    // The week in review's notification opens Discover, where the week's note stands on top
    if (message.event === "open-discover") setSection("discover");
    // Covers turned off or on from afar: the pages built again, each picture asked for again
    if (message.event === "covers") {
      picturesChanged();
      setPictures((n) => n + 1);
    }
  }), [section]);

  // The mini player's song and Discover's artists open in the Listening section, from any section, and closing
  // the page returns to the section it was opened from
  const openPage = (column: OpenRequest["column"], key: string) => {
    const from = section;
    const scrolled = document.querySelector(".content")?.scrollTop ?? 0;
    const back = () => {
      setSection(from);
      requestAnimationFrame(() => document.querySelector(".content")?.scrollTo(0, scrolled));
    };
    setSection("listening");
    setRequest((before) => ({ column, key, n: (before?.n ?? 0) + 1, back: from === "listening" ? undefined : back }));
  };
  const openTrack = (key: string) => openPage("track_key", key);
  // The offer page over the section it was opened from, with the row of the lock that opened it marked; a click
  // handler handed in directly passes its event, which names no row
  const [offer, setOffer] = useState<{ feature: string | null; from: Section } | null>(null);
  const showPremium = useCallback((feature?: unknown) => {
    setOffer({ feature: typeof feature === "string" ? feature : null, from: section === "premium" ? "listening" : section });
    setSection("premium");
  }, [section]);
  const closeOffer = useCallback(() => {
    setSection(offer?.from ?? "listening");
    setOffer(null);
  }, [offer]);

  useEffect(() => {
    get<AppInfo>("/api/app").then(setInfo, (reason) => setError(String(reason)));
  }, []);

  useEffect(() => {
    if (info && info.theme !== "system") document.documentElement.dataset.theme = info.theme;
    else delete document.documentElement.dataset.theme;
    if (info) document.documentElement.lang = info.language;
    if (info) showBackdrop(info.backdrop);
    if (info) showLayout(info.layout);
    if (info) setOpenIn(info.open_in);
  }, [info]);

  const texts = useMemo(() => (info ? makeTexts(info) : null), [info]);
  if (error) return <div className="splash">{error}</div>;
  if (!texts) return <div className="splash" />;
  const { t } = texts;

  return (
    <TextsContext.Provider value={texts}>
      <NowPlayingContext.Provider value={now}>
      <PlanContext.Provider value={plan}>
      <ShowPremiumContext.Provider value={showPremium}>
      <DialogProvider>
      <AccountContext.Provider value={account}>
      <OpenSettingsContext.Provider value={openSettings}>
      <OpenFriendsSettingsContext.Provider value={openFriendsSettings}>
      <OpenFriendsContext.Provider value={openFriends}>
      <NarrowContext.Provider value={sidebar}>
      {/* Moves the window, along the top where Windows' title bar was; its buttons sit on the right */}
      <div className="title-bar" />
      <div className={`shell${narrow ? " narrow" : ""}`}>
        <nav className="sidebar">
          <Marker watch={`${section}${narrow}`} bar />
          <div className="brand">
            <Logo size={30} />
            <span className="label">{t("app.title")}</span>
          </div>
          {SECTIONS.filter((item) => item.name !== "admin" || admin).map((item, index, shown) => {
            // The account item shows the logged-in user's first name
            const label = item.name === "account" && account.data?.profile ? account.data.profile.first_name : t(item.label);
            return (
              <button
                key={item.name}
                className={`nav-item${section === item.name ? " selected" : ""}${
                  item.bottom && !shown[index - 1]?.bottom ? " first-bottom" : ""}`}
                title={narrow ? label : undefined}
                onClick={() => item.name === "settings" ? openSettings() : setSection(item.name)}
              >
                {layout === "pixel" ? <PixelIcon name={item.icon} /> : <Icon name={item.icon} />}
                <span className="label">{label}</span>
              </button>
            );
          })}
        </nav>
        <main className="main">
          <div className="content" key={pictures}>
            <div hidden={section !== "listening"}><Listening request={request} /></div>
            <Releases hidden={section !== "releases"} openArtist={(key) => openPage("artist_key", key)} />
            <Discover hidden={section !== "discover"} openArtist={(key) => openPage("artist_key", key)} />
            <Friends hidden={section !== "friends"} editRequest={friendsEdit} backToAccount={openAccount} />
            <div hidden={section !== "account"}><Account onLoggedOut={() => setLoginScreen(true)} /></div>
            {section === "help" && <Help />}
            {admin && <Admin hidden={section !== "admin"} />}
            {section === "premium" && <Offer feature={offer?.feature ?? null} onClose={closeOffer} />}
            <Settings hidden={section !== "settings"} />
          </div>
          <MiniPlayer openTrack={openTrack} />
          <TitleColor />
        </main>
      </div>
      {loginScreen && <LoginScreen onDone={closeLogin} />}
      {!loginScreen && account.data?.profile && (consent.state?.missing.length ?? 0) > 0 && (
        <ConsentScreen again={consent.state!.before} onDone={consent.done} />
      )}
      {/* Where songs open first: a browser service asks about the browser in the same card */}
      {!loginScreen && account.data?.profile && consent.state && consent.state.missing.length === 0 && openIn.question && (
        <OpenInQuestion services={openIn.question.services} browser={openIn.question.browser}
                        onDone={() => { openIn.done(); browser.recheck(); }} />
      )}
      {!loginScreen && account.data?.profile && consent.state && consent.state.missing.length === 0 && openIn.known
        && !openIn.question && browser.ask && <BrowserQuestion onDone={browser.done} />}
      </NarrowContext.Provider>
      </OpenFriendsContext.Provider>
      </OpenFriendsSettingsContext.Provider>
      </OpenSettingsContext.Provider>
      </AccountContext.Provider>
      </DialogProvider>
      </ShowPremiumContext.Provider>
      </PlanContext.Provider>
      </NowPlayingContext.Provider>
    </TextsContext.Provider>
  );
}
