/**
 * The desktop window: starts the Python backend, shows the React interface (src/) and keeps a tray icon,
 * so recording goes on after the window is closed. Quitting is done from the tray menu.
 */

import {
  app, BrowserWindow, dialog, ipcMain, Menu, nativeImage, nativeTheme, Notification, shell, Tray,
} from "electron";
import fs from "node:fs";
import path from "node:path";
import { Backend, BackendEvent, developmentLaunch, installedLaunch } from "./backend";

interface AppInfo {
  language: string;
  theme: "system" | "light" | "dark";
  close_to_tray: boolean;
  strings: Record<string, string>;
}

const DEV = process.argv.includes("--dev");
// Installed, the app keeps its data in a folder of its own (the earlier program's is copied there the first
// time); the window's own files (cache, storage) go in a folder inside it. PLAYLIST_TRACKER_DATA_DIR names another
// folder, for trying a build without touching the real data or the Windows startup entry. The folder keeps the app's
// first name, Playlist Tracker, so renaming it Songlog left everyone's data where it was
const CUSTOM_DATA_DIR = process.env.PLAYLIST_TRACKER_DATA_DIR;
const DATA_DIR = CUSTOM_DATA_DIR ?? path.join(app.getPath("appData"), "Playlist Tracker");
const APP_ID = "com.xendoksia.playlisttracker";
if (app.isPackaged) app.setPath("userData", path.join(DATA_DIR, "window"));
// The keyboard's play and pause keys are left to the music player: a song preview stopped in the window would
// otherwise take them and play again in Spotify's place
app.commandLine.appendSwitch("disable-features", "HardwareMediaKeyHandling,MediaSessionService");
const MINIMIZED = process.argv.includes("--minimized");
// Opens with last month's summary, to look at it on any day (as app.py --summary)
const SUMMARY = process.argv.includes("--summary");
// With --theme=sky the summary shows in that look, to check the designs (music/wrapped.py THEMES)
const THEME = process.argv.find((arg) => arg.startsWith("--theme="))?.slice("--theme=".length);
const SUMMARY_SEARCH = SUMMARY ? `summary${THEME ? `&theme=${encodeURIComponent(THEME)}` : ""}` : "";
const ICON = path.join(__dirname, "..", "assets", "icon.ico");
// The window's background before the page draws, as the theme's (ui/theme.py "bg")
const BACKGROUND = { light: "#d3d8e0", dark: "#16181d" };
// The page draws the title bar itself in the theme's colors (Windows would paint it in the accent color); only the
// minimize, maximize and close buttons are Windows', on the page's background with the theme's text color.
// The page leaves this much room at the top (styles.css --title-bar)
const TITLE_BAR_HEIGHT = 36;
const SYMBOL = { light: "#1f2328", dark: "#e6e8eb" };

// The color the page shows under the window's buttons (the statistics' backdrop), null for the background's
let titleColor: string | null = null;

function titleBarOverlay(): Electron.TitleBarOverlayOptions {
  const dark = nativeTheme.shouldUseDarkColors;
  return { color: titleColor ?? (dark ? BACKGROUND.dark : BACKGROUND.light), symbolColor: dark ? SYMBOL.dark : SYMBOL.light,
           height: TITLE_BAR_HEIGHT };
}

const backend = new Backend();
let window: BrowserWindow | null = null;
let tray: Tray | null = null;
let info: AppInfo | null = null;
let recording = false;
let quitting = false;
let trayHintShown = false;
// The "summary ready" notifications on display: held, or a click from the notification centre hours later finds
// them collected, and taken off at midnight with the summary
const summaryNotices = new Set<Notification>();

const t = (key: string) => info?.strings[key] ?? key;

/** How long a story page may take to load its slide before it is captured as it is */
const STORY_WAIT_MS = 10000;

/** How a story picture is made: its size as 1080 x 1920 times scale (2 with Premium), and the app's name under
 * the summary's (left out with Premium) */
interface StoryLook {
  scale: number;
  mark: boolean;
}

// How many story windows draw at once when every slide is saved
const STORY_AT_ONCE = 3;

async function storyPicture(id: string, slide: number, look: StoryLook): Promise<string> {
  const scale = Math.min(2, Math.max(1, look.scale));
  const search = `story=${encodeURIComponent(id)}&slide=${slide}${look.mark ? "" : "&mark=0"}`;
  // The story page is 720 x 1280, drawn 1.5 times larger
  return picture(search, 1080 * scale, 1920 * scale, 1.5 * scale);
}

/** A period's share card (pages/Share.tsx), 360 x 640 drawn three times larger as 1080 x 1920 */
function cardPicture(design: string, period: string, offset: number): Promise<string> {
  const search = `card=${encodeURIComponent(design)}&period=${encodeURIComponent(period)}&offset=${offset}`;
  return picture(search, 1080, 1920, 3);
}

/** A page drawn in a hidden window at width x height, zoomed by zoom, once it says it is ready */
async function picture(search: string, width: number, height: number, zoom: number): Promise<string> {
  // Off screen, so the window is not held to the screen's height and nothing shows
  const story = new BrowserWindow({
    width: 400,
    height: 400,
    show: false,
    frame: false,
    backgroundColor: "#000000",
    webPreferences: { preload: path.join(__dirname, "preload.js"), contextIsolation: true, sandbox: true, offscreen: true },
  });
  try {
    story.setContentSize(width, height);
    const ready = new Promise<void>((resolve) => {
      const listener = (event: Electron.IpcMainEvent) => {
        if (event.sender !== story.webContents) return;
        ipcMain.removeListener("story-ready", listener);
        resolve();
      };
      ipcMain.on("story-ready", listener);
      setTimeout(() => {
        ipcMain.removeListener("story-ready", listener);
        resolve();
      }, STORY_WAIT_MS);
    });
    if (DEV) await story.loadURL(`http://127.0.0.1:5173?${search}`);
    else await story.loadFile(path.join(__dirname, "..", "dist", "index.html"), { search });
    story.webContents.setZoomFactor(zoom);
    await ready;
    return (await story.webContents.capturePage()).toDataURL();
  } finally {
    story.destroy();
  }
}

function createWindow(): BrowserWindow {
  const created = new BrowserWindow({
    width: 1440,
    height: 940,
    minWidth: 960,
    minHeight: 640,
    show: false,
    title: t("app.title"),
    icon: ICON,
    autoHideMenuBar: true,
    titleBarStyle: "hidden",
    titleBarOverlay: titleBarOverlay(),
    // Nor is the window's border in the Windows accent color
    accentColor: false,
    backgroundColor: nativeTheme.shouldUseDarkColors ? BACKGROUND.dark : BACKGROUND.light,
    webPreferences: {
      preload: path.join(__dirname, "preload.js"),
      contextIsolation: true,
      sandbox: true,
    },
  });
  created.removeMenu();
  created.on("page-title-updated", (event) => event.preventDefault());
  // Links open in the browser, never inside the app
  created.webContents.setWindowOpenHandler(({ url }) => {
    if (url.startsWith("https://")) shell.openExternal(url);
    return { action: "deny" };
  });
  created.on("close", (event) => {
    // Closing quits when running in the tray is turned off in the settings
    if (quitting || !tray) return;
    if (info && !info.close_to_tray) {
      quit();
      return;
    }
    // Closing hides the window to the tray, so recording goes on
    event.preventDefault();
    created.hide();
    if (!trayHintShown && Notification.isSupported()) {
      trayHintShown = true;
      new Notification({ title: t("app.title"), body: t("tray.hint"), icon: ICON }).show();
    }
  });
  created.once("ready-to-show", () => {
    if (MINIMIZED) return;
    // Shown without taking the focus while a screenshot is taken
    if (process.env.PLAYLIST_TRACKER_SCREENSHOT) created.showInactive();
    else created.show();
  });
  // For checking the interface: PLAYLIST_TRACKER_SCREENSHOT=file.png saves the page a while after it loads, then quits
  const screenshot = process.env.PLAYLIST_TRACKER_SCREENSHOT;
  if (screenshot) {
    // The window opens under the mouse of whoever uses the computer meanwhile: their clicks must not count
    created.setIgnoreMouseEvents(true);
    created.webContents.once("did-finish-load", () => {
      setTimeout(async () => {
        // PLAYLIST_TRACKER_SCREENSHOT_JS runs in the page first, e.g. to click something
        if (process.env.PLAYLIST_TRACKER_SCREENSHOT_JS) {
          await created.webContents.executeJavaScript(process.env.PLAYLIST_TRACKER_SCREENSHOT_JS);
          await new Promise((resolve) => setTimeout(resolve, Number(process.env.PLAYLIST_TRACKER_SCREENSHOT_WAIT ?? 3000)));
        }
        if (process.env.PLAYLIST_TRACKER_SCREENSHOT_SCROLL) {
          await created.webContents.executeJavaScript(
            `document.querySelector(".content").scrollTop = ${Number(process.env.PLAYLIST_TRACKER_SCREENSHOT_SCROLL)}`);
          await new Promise((resolve) => setTimeout(resolve, 500));
        }
        fs.writeFileSync(screenshot, (await created.webContents.capturePage()).toPNG());
        quit();
      }, Number(process.env.PLAYLIST_TRACKER_SCREENSHOT_DELAY ?? 5000));
    });
  }
  if (DEV) {
    created.loadURL(`http://127.0.0.1:5173${SUMMARY ? `?${SUMMARY_SEARCH}` : ""}`);
  } else {
    created.loadFile(path.join(__dirname, "..", "dist", "index.html"), SUMMARY ? { search: SUMMARY_SEARCH } : {});
  }
  return created;
}

function showWindow(): void {
  if (!window) return;
  if (window.isMinimized()) window.restore();
  window.show();
  window.focus();
}

function updateTrayMenu(): void {
  if (!tray) return;
  const items: Electron.MenuItemConstructorOptions[] = [{ label: t("tray.open"), click: showWindow }];
  if (backend.connection?.recording) {
    items.push({
      label: t("tray.pause"),
      type: "checkbox",
      checked: !recording,
      click: (item) => setRecording(!item.checked),
    });
  }
  items.push({ type: "separator" }, { label: t("tray.quit"), click: quit });
  tray.setContextMenu(Menu.buildFromTemplate(items));
}

async function setRecording(enabled: boolean): Promise<void> {
  try {
    const result = await backend.request<{ enabled: boolean }>("/api/recording", { enabled });
    recording = result.enabled;
  } catch (error) {
    console.error(error);
  }
  updateTrayMenu();
}

function onBackendEvent(message: BackendEvent): void {
  switch (message.event) {
    case "show":
      showWindow();
      break;
    case "notify":
      if (Notification.isSupported()) {
        // A click shows the window and opens the summary that is ready, or the Feed of a new release, while its
        // day lasts
        const notification = new Notification({ title: t("app.title"), body: String(message.message), icon: ICON });
        const opens = message.open === "releases" ? "open-releases"
          : message.open === "friends" ? "open-friends"
          : message.open === "discover" ? "open-discover" : "open-summary";
        summaryNotices.add(notification);
        notification.on("click", () => {
          showWindow();
          window?.webContents.send("backend-event", { event: opens });
        });
        notification.show();
        const midnight = new Date();
        midnight.setHours(24, 0, 0, 0);
        setTimeout(() => {
          notification.close();
          summaryNotices.delete(notification);
        }, midnight.getTime() - Date.now());
      }
      break;
    case "appearance":
    case "settings":
      // New texts for the tray menu, the theme and whether closing keeps running in the tray
      backend.request<AppInfo>("/api/app").then((fresh) => {
        info = fresh;
        nativeTheme.themeSource = fresh.theme;
        tray?.setToolTip(t("app.title"));
        updateTrayMenu();
      }, console.error);
      break;
    case "recording":
      recording = Boolean(message.enabled);
      updateTrayMenu();
      break;
  }
  window?.webContents.send("backend-event", message);
}

function quit(): void {
  quitting = true;
  app.quit();
}

async function start(): Promise<void> {
  // Events that come before the window and the tray are there (a notification about copied data) wait for them
  const early: BackendEvent[] = [];
  let started = false;
  backend.on("event", (message: BackendEvent) => (started ? onBackendEvent(message) : early.push(message)));
  // How Windows starts the app at login, when that is turned on in the settings
  let launch = developmentLaunch(`"${process.execPath}" "${app.getAppPath()}" --minimized`);
  if (app.isPackaged) {
    fs.mkdirSync(DATA_DIR, { recursive: true });
    launch = installedLaunch(DATA_DIR, CUSTOM_DATA_DIR ? "" : `"${process.execPath}" --minimized`);
  }
  const connection = await backend.start(launch);
  backend.on("exit", () => {
    if (!quitting) console.error("The backend stopped");
  });
  info = await backend.request<AppInfo>("/api/app");
  nativeTheme.themeSource = info.theme;
  if (connection.recording) {
    recording = (await backend.request<{ enabled: boolean }>("/api/recording")).enabled;
  }

  // A theme chosen in the settings or Windows switching between light and dark
  nativeTheme.on("updated", () => {
    window?.setTitleBarOverlay(titleBarOverlay());
    window?.setBackgroundColor(nativeTheme.shouldUseDarkColors ? BACKGROUND.dark : BACKGROUND.light);
  });
  ipcMain.handle("backend", () => backend.connection);
  ipcMain.on("title-color", (_event, color: string | null) => {
    if (color === titleColor) return;
    titleColor = color;
    window?.setTitleBarOverlay(titleBarOverlay());
  });
  // Where to save a file (the history as CSV): the chosen path, or null when cancelled
  ipcMain.handle("save-path", async (_event, name: string, filter: string) => {
    const result = await dialog.showSaveDialog(window!, {
      defaultPath: name,
      filters: [{ name: filter, extensions: [path.extname(name).slice(1)] }],
    });
    return result.canceled ? null : result.filePath;
  });
  // Files the person picks to read (Spotify's history), an empty list when the dialog is closed
  ipcMain.handle("open-paths", async (_event, filter: string, extensions: string[]) => {
    const result = await dialog.showOpenDialog(window!, {
      properties: ["openFile", "multiSelections"],
      filters: [{ name: filter, extensions }],
    });
    return result.canceled ? [] : result.filePaths;
  });
  // A summary slide as a story picture (1080 x 1920 PNG, twice that with Premium): the page lays the slide out
  // alone at 720 x 1280 in a hidden window drawn at one and a half (or three) times, says when its pictures are
  // in, and the window is captured
  ipcMain.handle("story", (_event, id: string, slide: number, look: StoryLook) => storyPicture(id, slide, look));
  ipcMain.handle("card", (_event, design: string, period: string, offset: number) => cardPicture(design, period, offset));
  // Every slide of a summary as story pictures in the folder the person chooses, a few drawn at once, telling the
  // page how many are done ("story-progress"). The number saved, 0 when no folder was chosen
  ipcMain.handle("story-all", async (event, id: string, count: number, look: StoryLook, name: string) => {
    const result = await dialog.showOpenDialog(window!, { properties: ["openDirectory", "createDirectory"] });
    if (result.canceled || !result.filePaths[0]) return 0;
    const folder = result.filePaths[0];
    let next = 0;
    let done = 0;
    const draw = async () => {
      while (next < count) {
        const slide = next++;
        const picture = await storyPicture(id, slide, look);
        await fs.promises.writeFile(path.join(folder, `${name}-${slide + 1}.png`), nativeImage.createFromDataURL(picture).toPNG());
        event.sender.send("story-progress", ++done, count);
      }
    };
    await Promise.all(Array.from({ length: Math.min(STORY_AT_ONCE, count) }, draw));
    return done;
  });
  // A part of the window as a picture (a collage to save or copy), the rect in the page's pixels
  ipcMain.handle("capture", async (_event, rect: { x: number; y: number; width: number; height: number }) => {
    const area = { x: Math.round(rect.x), y: Math.round(rect.y), width: Math.round(rect.width), height: Math.round(rect.height) };
    return (await window!.webContents.capturePage(area)).toDataURL();
  });
  // A picture saved where the person chooses (true) or not saved (false)
  ipcMain.handle("save-image", async (_event, name: string, filter: string, dataUrl: string) => {
    const result = await dialog.showSaveDialog(window!, { defaultPath: name, filters: [{ name: filter, extensions: ["png"] }] });
    if (result.canceled || !result.filePath) return false;
    await fs.promises.writeFile(result.filePath, nativeImage.createFromDataURL(dataUrl).toPNG());
    return true;
  });
  tray = new Tray(ICON);
  tray.setToolTip(t("app.title"));
  tray.on("click", showWindow);
  updateTrayMenu();
  window = createWindow();
  started = true;
  early.forEach(onBackendEvent);
}

if (!app.requestSingleInstanceLock()) {
  app.quit();
} else {
  // The same as the installer's, so notifications carry the app's name and icon
  app.setAppUserModelId(APP_ID);
  app.on("second-instance", showWindow);
  app.on("before-quit", () => {
    quitting = true;
    backend.stop();
  });
  // The tray keeps the app running with no window open
  app.on("window-all-closed", () => {});
  app.whenReady().then(start).catch((error) => {
    console.error(error);
    app.quit();
  });
}
