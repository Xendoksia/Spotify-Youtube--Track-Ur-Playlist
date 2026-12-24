import { useEffect, useState } from "react";
import { imageUrl } from "../api";

/** A cover or artist photo from the backend, which looks missing ones up (Wikidata, MusicBrainz, the Cover Art
 * Archive, or Deezer with its setting on); the initial without one.
 * `eager` loads at once and shows without fading in, for a picture already in the cache that moves itself.
 * `fallback` is tried when src has no picture, such as the artist's photo for a song without a cover. */
export default function Picture({ src, alt, round = false, className = "", eager = false, fallback }: {
  src: string; alt: string; round?: boolean; className?: string; eager?: boolean; fallback?: string;
}) {
  const [failed, setFailed] = useState(false);
  const [loaded, setLoaded] = useState(false);
  const [second, setSecond] = useState(false);
  useEffect(() => {
    setFailed(false);
    setLoaded(false);
    setSecond(false);
  }, [src]);
  const shape = `picture ${round ? "round" : ""} ${className}`;
  const initial = alt.trim().charAt(0).toUpperCase();
  if (failed) return <span className={`${shape} placeholder`}>{initial}</span>;
  return (
    <img
      className={`${shape}${loaded && !eager ? " loaded" : ""}`}
      src={imageUrl(second && fallback ? fallback : src)}
      alt=""
      // The backend answers only once it has looked the picture up, which can take a while when the catalogs are
      // busy: the initial shows meanwhile, as it would without a picture
      style={loaded || !initial ? undefined : { backgroundImage: initialImage(initial) }}
      loading={eager ? "eager" : "lazy"}
      onLoad={() => setLoaded(true)}
      onError={() => (fallback && !second ? setSecond(true) : setFailed(true))}
    />
  );
}

/** The initial drawn as an image, in a grey that reads on both themes, scaled with the picture */
function initialImage(initial: string): string {
  const letter = initial.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
  const svg = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 40 40"><text x="20" y="20" dy="0.35em" ` +
    `text-anchor="middle" font-family="Segoe UI, sans-serif" font-weight="600" font-size="15" fill="#8b93a1">` +
    `${letter}</text></svg>`;
  return `url("data:image/svg+xml,${encodeURIComponent(svg)}")`;
}
