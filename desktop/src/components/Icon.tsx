/** Windows' own icon font (Segoe Fluent Icons), with the code points the Tk window used (ui/theme.py). */

const GLYPHS = {
  back: "", forward: "", close: "",
  tracks: "", artists: "", calendar: "", clock: "",
  star: "", tag: "", history: "", disc: "",
  layers: "", area: "", flag: "", bell: "",
  list: "", account: "", sync: "", device: "", help: "", settings: "",
  search: "", lock: "", discover: "",
  music: "", check: "", link: "", add: "", download: "", play: "", pause: "", share: "", hide: "", volume: "\ue767", mute: "\ue74f",
  folder: "\ue8b7", phone: "\ue8ea", laptop: "\ue7f8", chevron: "\ue76c", chevron_left: "\ue76b",
  friends: "\ue716", add_friend: "\ue8fa", more: "\ue712", delete: "\ue74d",
  copy: "", mail: "", admin: "",
} as const;

// Icons the font has no glyph for, drawn as strokes in the text's color at the font's size
const DRAWN = {
  stats: "M4 20V10M10 20V4M16 20v-7M22 20H2",
} as const;

export type IconName = keyof typeof GLYPHS | keyof typeof DRAWN;

export default function Icon({ name, className = "" }: { name: IconName; className?: string }) {
  if (name in DRAWN) {
    return (
      <span className={`icon ${className}`} aria-hidden="true">
        <svg className="drawn" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth={2}
             strokeLinecap="round" strokeLinejoin="round">
          <path d={DRAWN[name as keyof typeof DRAWN]} />
        </svg>
      </span>
    );
  }
  return <span className={`icon ${className}`} aria-hidden="true">{GLYPHS[name as keyof typeof GLYPHS]}</span>;
}
