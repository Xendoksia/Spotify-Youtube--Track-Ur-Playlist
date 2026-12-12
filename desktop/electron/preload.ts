/** What the page may ask of the main process: the backend's address and its events. */

import { contextBridge, ipcRenderer, IpcRendererEvent } from "electron";

contextBridge.exposeInMainWorld("tracker", {
  backend: () => ipcRenderer.invoke("backend"),
  savePath: (name: string, filter: string) => ipcRenderer.invoke("save-path", name, filter),
  openPaths: (filter: string, extensions: string[]) => ipcRenderer.invoke("open-paths", filter, extensions),
  story: (id: string, slide: number, look: { scale: number; mark: boolean }) => ipcRenderer.invoke("story", id, slide, look),
  storyAll: (id: string, count: number, look: { scale: number; mark: boolean }, name: string) =>
    ipcRenderer.invoke("story-all", id, count, look, name),
  onStoryProgress: (listener: (done: number, count: number) => void) => {
    const handler = (_event: IpcRendererEvent, done: number, count: number) => listener(done, count);
    ipcRenderer.on("story-progress", handler);
    return () => ipcRenderer.removeListener("story-progress", handler);
  },
  storyReady: () => ipcRenderer.send("story-ready"),
  titleColor: (color: string | null) => ipcRenderer.send("title-color", color),
  card: (design: string, period: string, offset: number) => ipcRenderer.invoke("card", design, period, offset),
  saveImage: (name: string, filter: string, dataUrl: string) => ipcRenderer.invoke("save-image", name, filter, dataUrl),
  capture: (rect: { x: number; y: number; width: number; height: number }) => ipcRenderer.invoke("capture", rect),
  onEvent: (listener: (message: unknown) => void) => {
    const handler = (_event: IpcRendererEvent, message: unknown) => listener(message);
    ipcRenderer.on("backend-event", handler);
    return () => ipcRenderer.removeListener("backend-event", handler);
  },
});
