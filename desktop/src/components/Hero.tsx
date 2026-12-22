import { imageUrl } from "../api";
import Change, { RankChange } from "./Change";
import Picture from "./Picture";
import { usePageLayout } from "../layouts";
import { Cassette, CassetteCard } from "../layouts/kaset";
import { HifiMeter } from "../layouts/hifi";
import { Ticket } from "../layouts/bilet";
import { JukeboxPicture } from "../layouts/jukebox";
import { CircledOne } from "../layouts/fanzin";
import { boardLines, Flaps, Module } from "../layouts/pano";
import { RoundPatch } from "../layouts/yama";
import { useCatalog } from "../layouts/caz";
import { usePeriodTitle } from "../layouts/bilet";
import { runningTime } from "./BarList";
import { Hologram, Planet } from "../layouts/uzay";
import { GiltFrame, Medallion } from "../layouts/fantazi";
import { Rarity, TradingCard } from "../layouts/kart";
import { IdCard, NeonSign } from "../layouts/siber";
import { GiltPortrait, NightPost } from "../layouts/buyu";
import { FocusLines, MangaPicture } from "../layouts/manga";
import { ArchWindow, Shemse } from "../layouts/cini";
import { Fan, Print } from "../layouts/ukiyo";
import { useTexts } from "../i18n";

export interface HeroData {
  key?: string;
  caption: string;
  title: string;
  subtitle: string;
  detail: string;
  change?: RankChange | null;
  image: string;
  /** A sentence or two about the artist or the album's length, on detail pages */
  about?: string;
  /** Who took an artist's photo from Wikimedia Commons and its licence, which the licence asks to show */
  credit?: { text: string; source: string } | null;
  /** The number one's plays and the second's, for the Hi-Fi layout's meter */
  plays?: number;
  second?: number;
}

/** An artist of a track's artist line, with the key of their page (null for one without a page) */
export interface ArtistLink {
  name: string;
  key: string | null;
}

/** The number one track or artist of the period, or the subject of a detail page, over a blurred copy of
 * its picture. onClick opens its page; given artists, each of them with a page opens it from the artist line. */
export default function Hero({ data, caption, empty, round, large = false, onClick, artists, onArtist }: {
  data: HeroData | null; caption: string; empty: string; round: boolean; large?: boolean;
  onClick?: () => void; artists?: ArtistLink[]; onArtist?: (key: string) => void;
}) {
  const layout = usePageLayout();
  const { t, number } = useTexts();
  const period = usePeriodTitle();
  const catalog = useCatalog();
  if (data && (layout === "uzay" || layout === "fantazi" || layout === "siber") && !large) {
    // The Space opera layout's song over a hologram projector and artist as a ringed planet, the High fantasy
    // layout's song in a gilt frame under a wax seal and artist in a medallion of runes, the Cyberpunk layout's song
    // on a neon sign and artist on an ID card
    const picture = layout === "uzay"
      ? (round ? <Planet image={data.image} title={data.title} /> : <Hologram image={data.image} title={data.title} />)
      : layout === "siber"
        ? (round ? <IdCard image={data.image} title={data.title} /> : <NeonSign image={data.image} title={data.title} />)
        : (round ? <Medallion image={data.image} title={data.title} /> : <GiltFrame image={data.image} title={data.title} />);
    return (
      <section className={`hero ${layout}-hero${round ? " round" : ""}${onClick ? " clickable" : ""}`} onClick={onClick}>
        {picture}
        <div className="hero-text">
          <span className="hero-caption">{data.caption}</span>
          <span className="hero-title">{data.title}</span>
          <span className="hero-subtitle">{data.subtitle}</span>
          <span className="hero-detail">{data.detail}</span>
          {data.change !== undefined && <Change change={data.change} long />}
        </div>
      </section>
    );
  }
  if (data && (layout === "cini" || layout === "ukiyo") && !large) {
    // The Tiles and marbling layout's song in a pointed window arch and artist in a shemse, the Woodblock print
    // layout's song as a print with a cherry sprig and its seal and artist on an open fan
    const picture = layout === "cini"
      ? (round ? <Shemse image={data.image} title={data.title} /> : <ArchWindow image={data.image} title={data.title} />)
      : (round ? <Fan image={data.image} title={data.title} /> : <Print image={data.image} title={data.title} />);
    return (
      <section className={`hero ${layout}-hero${round ? " round" : ""}${onClick ? " clickable" : ""}`} onClick={onClick}>
        {picture}
        <div className="hero-text">
          <span className="hero-caption">{data.caption}</span>
          <span className="hero-title">{data.title}</span>
          <span className="hero-subtitle">{data.subtitle}</span>
          <span className="hero-detail">{data.detail}</span>
          {data.change !== undefined && <Change change={data.change} long />}
        </div>
      </section>
    );
  }
  if (data && (layout === "buyu" || layout === "manga") && !large) {
    // The Wizard school layout's song as a portrait in a gilt frame and artist on a newspaper's front page, the
    // Manga layout's number ones drawn at with focus lines and their sound effects
    return (
      <section className={`hero ${layout}-hero${round ? " round" : ""}${onClick ? " clickable" : ""}`} onClick={onClick}>
        {layout === "manga" && <FocusLines seed={round ? 5 : 3} cx={round ? 70 : 66} cy={80} inner={round ? 52 : 56} />}
        {layout === "buyu"
          ? (round ? <NightPost image={data.image} title={data.title} /> : <GiltPortrait image={data.image} title={data.title} />)
          : <MangaPicture image={data.image} title={data.title} round={round} />}
        <div className="hero-text">
          <span className="hero-caption">{data.caption}</span>
          <span className="hero-title">{data.title}</span>
          <span className="hero-subtitle">{data.subtitle}</span>
          <span className="hero-detail">{data.detail}</span>
          {data.change !== undefined && <Change change={data.change} long />}
        </div>
      </section>
    );
  }
  if (data && layout === "kart" && !large) {
    // The Card game layout's number ones as trading cards: the song legendary, the artist epic
    return (
      <section className={`hero kart-hero${round ? " round" : ""}${onClick ? " clickable" : ""}`} onClick={onClick}>
        <TradingCard image={data.image} title={data.title} round={round} time={runningTime(data.detail)} plays={data.plays} />
        <div className="hero-text">
          <span className="hero-caption">{data.caption}</span>
          <span className="hero-title">{data.title}</span>
          <span className="hero-subtitle">{data.subtitle}</span>
          <span className="hero-detail">{data.detail}</span>
          <Rarity round={round} />
          {data.change !== undefined && <Change change={data.change} long />}
        </div>
      </section>
    );
  }
  if (data && layout === "synth" && !large) {
    // Before a small striped sun
    return (
      <section className={`hero synth-hero${round ? " round" : ""}${onClick ? " clickable" : ""}`} onClick={onClick}>
        <div className="sw-scene"><div className="sw-sun" /><Picture src={data.image} alt={data.title} round={round} className="hero-picture" /></div>
        <div className="hero-text">
          <span className="hero-caption">{data.caption}</span>
          <span className="hero-title">{data.title}</span>
          <span className="hero-subtitle">{data.subtitle}</span>
          <span className="hero-detail">{data.detail}</span>
          {data.change !== undefined && <Change change={data.change} long />}
        </div>
      </section>
    );
  }
  if (data && layout === "plak" && !large) {
    // The song half out of its sleeve with a shelf note beside it, the artist behind a divider with their initial
    return (
      <section className={`hero shop-hero${round ? " round" : ""}${onClick ? " clickable" : ""}`} onClick={onClick}>
        {round ? (
          <>
            <span className="pd-letter" aria-hidden>{[...data.title.trim()][0]?.toLocaleUpperCase()}</span>
            <Picture src={data.image} alt={data.title} round className="hero-picture" />
          </>
        ) : (
          <div className="pd-sleeve"><span className="pd-disc" /><Picture src={data.image} alt={data.title} round={false} className="hero-picture" /></div>
        )}
        <div className="hero-text">
          <span className="hero-caption">{data.caption}</span>
          <span className="hero-title">{data.title}</span>
          <span className="hero-subtitle">{data.subtitle}</span>
          {round && <span className="hero-detail">{data.detail}</span>}
          {data.change !== undefined && <Change change={data.change} long={round} />}
          {!round && <span className="pd-talk">{t("layout.plak.talk")}<br />{data.detail}</span>}
        </div>
      </section>
    );
  }
  if (data && layout === "tele" && !large) {
    // A teletext page: the caption in a band, the title in double height
    return (
      <section className={`hero tele-hero${onClick ? " clickable" : ""}`} onClick={onClick}>
        <span className="tt-band">{data.caption}</span>
        <Picture src={data.image} alt={data.title} round={round} className="hero-picture" />
        <div className="hero-text">
          <span className="hero-title"><span className="tt-dh">{data.title}</span></span>
          <span className="hero-subtitle">{data.subtitle}</span>
          <span className="hero-detail">{data.detail}</span>
          {data.change !== undefined && <Change change={data.change} long />}
        </div>
      </section>
    );
  }
  if (data && layout === "caz" && !large) {
    // A record sleeve: the picture on a block of the page's color, a tall title and the month's catalog number
    return (
      <section className={`hero jazz-hero${round ? " round" : ""}${onClick ? " clickable" : ""}`} onClick={onClick}>
        <div className="cz-duo"><Picture src={data.image} alt={data.title} round={round} className="hero-picture" /></div>
        <div className="hero-text">
          <span className="hero-caption">{data.caption.toLocaleLowerCase()}</span>
          <span className="hero-title">{data.title}</span>
          <span className="hero-subtitle">{data.subtitle}</span>
          <span className="hero-detail">{data.detail}</span>
          {data.change !== undefined && <Change change={data.change} long />}
          <span className="cz-cat">{catalog} · {round ? "B" : "A"}1</span>
        </div>
      </section>
    );
  }
  if (data && layout === "pano" && !large && data.plays !== undefined) {
    // The board's first line: a lamp, the picture with its split, the name on modules and the fields on flaps
    return (
      <section className={`hero board-hero${round ? " round" : ""}${onClick ? " clickable" : ""}`} onClick={onClick}>
        <span className="pn-h"><i className="pn-lamp" />{t("layout.pano.first")} · {data.caption}</span>
        <div className="pn-hero">
          <div className="pn-pic"><Picture src={data.image} alt={data.title} round={round} className="hero-picture" /></div>
          <div className="pn-lines">
            {boardLines(data.title, 17).map((line) => <Module key={line} text={line} />)}
            <Module text={data.subtitle} sub />
          </div>
        </div>
        <div className="pn-fields">
          <div><small>{t("layout.bilet.plays")}</small><Flaps text={number(data.plays)} /></div>
          <div><small>{t("layout.bilet.time")}</small><Module text={runningTime(data.detail) || "–"} /></div>
          <div><small>{t("layout.pano.status")}</small>{data.change ? <Change change={data.change} /> : <Module text="–" />}</div>
        </div>
      </section>
    );
  }
  if (data && layout === "yama" && round && !large) {
    // The number one artist sewn on as a round patch, its names on the denim beside it
    return (
      <section className={`hero patch-hero${onClick ? " clickable" : ""}`} onClick={onClick}>
        <RoundPatch image={data.image} title={data.title}
                    ring={`${data.caption} • ${period} • `.toLocaleUpperCase()} />
        <div className="hero-text">
          <span className="hero-caption">{data.caption}</span>
          <span className="hero-title">{data.title}</span>
          <span className="hero-subtitle">{data.subtitle}</span>
          <span className="hero-detail">{data.detail}</span>
          {data.change !== undefined && <Change change={data.change} long />}
        </div>
      </section>
    );
  }
  if (data && layout === "fanzin" && !large) {
    // A cut out picture in its photocopied frame, the number one circled in marker
    return (
      <section className={`hero zine-hero${onClick ? " clickable" : ""}`} onClick={onClick}>
        <Picture src={data.image} alt={data.title} round={round} className="hero-picture fz-x" />
        <div className="hero-text">
          <span className="hero-caption">{data.caption.toLocaleLowerCase()}</span>
          <span className="hero-title">{data.title}</span>
          <span className="hero-subtitle">{data.subtitle}</span>
          <span className="hero-detail">{data.detail}</span>
          {data.change !== undefined && <Change change={data.change} long />}
        </div>
        <CircledOne />
      </section>
    );
  }
  if (data && layout === "jukebox" && !large) {
    // Under an arch: the song spinning as a 45, the artist in a chrome porthole
    return (
      <section className={`hero jukebox-hero${onClick ? " clickable" : ""}`} onClick={onClick}>
        <JukeboxPicture image={data.image} round={round} />
        <div className="hero-text">
          <span className="hero-caption">{data.caption}</span>
          <span className="hero-title">{data.title}</span>
          <span className="hero-subtitle">{data.subtitle}</span>
          <span className="hero-detail">{data.detail}</span>
          {data.change !== undefined && <Change change={data.change} long />}
        </div>
      </section>
    );
  }
  if (data && layout === "bilet" && !large && data.plays !== undefined) {
    // A whole ticket with a stub
    return (
      <section className={`hero ticket-hero${round ? " round" : ""}${onClick ? " clickable" : ""}`} onClick={onClick}>
        <Ticket caption={data.caption} title={data.title} subtitle={data.subtitle} plays={String(data.plays)}
                time={runningTime(data.detail)}
                picture={<Picture src={data.image} alt={data.title} round={round} className="hero-picture" />}
                change={data.change ? <Change change={data.change} /> : null} />
      </section>
    );
  }
  if (data && layout === "hifi" && !large && data.plays !== undefined) {
    // A VU meter whose needle is at the number one's plays, its red zone from the second's, and the title on the
    // display glass under it
    return (
      <section className={`hero hifi-hero${round ? " round" : ""}${onClick ? " clickable" : ""}`} onClick={onClick}>
        <HifiMeter plays={data.plays} second={data.second ?? 0} label={t(round ? "layout.hifi.artist" : "layout.hifi.track")} />
        <div className="hf-now">
          <Picture src={data.image} alt={data.title} round={round} className="hero-picture" />
          <span className="hf-disp hf-title">
            <span className="hero-title">{data.title}</span>
            <span className="hero-subtitle">{data.subtitle}</span>
          </span>
          {data.change !== undefined && <Change change={data.change} />}
        </div>
        <span className="hero-detail">{data.caption} · {data.detail}</span>
      </section>
    );
  }
  if (data && layout === "kaset" && !large) {
    return round ? (
      <section className={`hero kaset-artist${onClick ? " clickable" : ""}`} onClick={onClick}>
        <CassetteCard title={data.title} spine={data.title} image={data.image}>
          <span className="hero-caption">{data.caption}</span>
          <span className="hero-subtitle">{data.subtitle}</span>
          <span className="hero-detail">{data.detail}</span>
          {data.change !== undefined && <Change change={data.change} long />}
        </CassetteCard>
      </section>
    ) : (
      <section className={`hero kaset-hero${onClick ? " clickable" : ""}`} onClick={onClick}>
        <Cassette title={data.title} artist={data.subtitle} image={data.image} />
        <div className="k-under">
          <span className="hero-caption">{data.caption}</span>
          <span className="hero-detail">{data.detail}</span>
          {data.change !== undefined && <Change change={data.change} long />}
        </div>
      </section>
    );
  }
  if (!data) {
    return (
      <section className="hero">
        <div className="hero-body">
          <div className="hero-text">
            <span className="hero-caption">{caption}</span>
            <p className="empty">{empty}</p>
          </div>
        </div>
      </section>
    );
  }
  return (
    <section className={`hero${onClick ? " clickable" : ""}${large ? " large" : ""}`} onClick={onClick}>
      <div className="hero-backdrop" style={{ backgroundImage: `url("${imageUrl(data.image)}")` }} />
      <div className="hero-body">
        <Picture src={data.image} alt={data.title} round={round} className="hero-picture" />
        <div className="hero-text">
          <span className="hero-caption">{data.caption}</span>
          <span className="hero-title">{data.title}</span>
          {artists?.length && onArtist ? (
            <span className="hero-subtitle hero-artists">
              {artists.map((artist, index) => (
                <span key={`${artist.name}${index}`}>
                  {index > 0 && ", "}
                  {artist.key ? (
                    <button className="link" onClick={(event) => {
                      event.stopPropagation();
                      onArtist(artist.key!);
                    }}>
                      {artist.name}
                    </button>
                  ) : artist.name}
                </span>
              ))}
            </span>
          ) : (
            <span className="hero-subtitle">{data.subtitle}</span>
          )}
          <span className="hero-detail">{data.detail}</span>
          {data.about && <span className="hero-about">{data.about}</span>}
          {data.credit && (
            <a className="hero-credit" href={data.credit.source} target="_blank" rel="noreferrer"
               onClick={(event) => event.stopPropagation()}>{data.credit.text}</a>
          )}
          {data.change !== undefined && <Change change={data.change} long />}
        </div>
      </div>
    </section>
  );
}
