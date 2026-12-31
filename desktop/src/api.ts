/** The Python backend's API (playlist_tracker/api/server.py), reached through the address preload.ts gives. */

export interface Connection {
  base: string;
  token: string;
  recording: boolean;
}

export interface BackendEvent {
  event: string;
  [key: string]: unknown;
}

/** A story picture's size (1080 x 1920 times scale) and whether Songlog's name is under the summary's */
export interface StoryLook {
  scale: number;
  mark: boolean;
}

declare global {
  interface Window {
    tracker: {
      backend: () => Promise<Connection>;
      savePath: (name: string, filter: string) => Promise<string | null>;
      openPaths: (filter: string, extensions: string[]) => Promise<string[]>;
      story: (id: string, slide: number, look: StoryLook) => Promise<string>;
      storyAll: (id: string, count: number, look: StoryLook, name: string) => Promise<number>;
      onStoryProgress: (listener: (done: number, count: number) => void) => () => void;
      storyReady: () => void;
      /** The color under the window's buttons, the page's at the top right, or null for the background's */
      titleColor: (color: string | null) => void;
      card: (design: string, period: string, offset: number) => Promise<string>;
      saveImage: (name: string, filter: string, dataUrl: string) => Promise<boolean>;
      capture: (rect: { x: number; y: number; width: number; height: number }) => Promise<string>;
      onEvent: (listener: (message: BackendEvent) => void) => () => void;
    };
  }
}

let connection: Connection | null = null;

export async function connect(): Promise<Connection> {
  connection ??= await window.tracker.backend();
  return connection;
}

export async function get<T>(route: string, params: Record<string, string | number> = {}): Promise<T> {
  const { base, token } = await connect();
  const query = new URLSearchParams(Object.entries(params).map(([k, v]) => [k, String(v)]));
  const response = await fetch(`${base}${route}${query.size ? `?${query}` : ""}`, { headers: { "X-Token": token } });
  if (!response.ok) throw new Error(`${route}: ${response.status}`);
  return (await response.json()) as T;
}

export async function post<T>(route: string, body: unknown): Promise<T> {
  const { base, token } = await connect();
  const response = await fetch(base + route, {
    method: "POST",
    headers: { "X-Token": token, "Content-Type": "application/json" },
    body: JSON.stringify(body),
  });
  if (!response.ok) throw new Error(`${route}: ${response.status}`);
  return (await response.json()) as T;
}

// Raised when the covers were turned off or on from afar (the backend's "covers" event, music/cover_policy.py), so
// every picture is asked for again rather than shown from the window's cache
let pictures = 0;

export function picturesChanged(): void {
  pictures++;
}

/** The address of an image route such as /api/cover?..., with the token an <img> cannot send as a header */
export function imageUrl(route: string): string {
  if (!connection) return "";
  return `${connection.base}${route}${route.includes("?") ? "&" : "?"}token=${connection.token}${pictures ? `&p=${pictures}` : ""}`;
}
