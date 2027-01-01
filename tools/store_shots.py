"""
The Play Store's phone pictures, made from the invented history of tools/demo_data.py, never from real plays:

    python tools/demo_data.py <folder>
    python tools/store_shots.py export <folder>      (shots.json: the plays, covers, photos, genres, Discover)
    cd mobile
    flutter test test_store/store_shots_test.dart --dart-define=SHOTS=<folder> --plain-name <shot>
        (one shot at a time: statistics, track, year, summary, discover, "layout synth"...)
    python tools/store_shots.py frame <folder>       (store/phone: framed 1080x1920, store/phone/plain: 1080x2160)

The frame is the download site's: a light ground, a Geist headline (fetched from Google Fonts once, into the folder)
and a phone with a thin dark bezel and a soft shadow.
"""

from __future__ import annotations

import json
import sqlite3
import sys
import urllib.request
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "store" / "phone"
GEIST = "https://github.com/google/fonts/raw/main/ofl/geist/Geist%5Bwght%5D.ttf"

W, H = 1080, 1920
INK, MUTED = (17, 17, 17), (95, 99, 97)
GROUND_TOP, GROUND_BOTTOM = (246, 248, 247), (228, 236, 231)
GREEN = (27, 122, 62)

# shot, headline, the line under it
PAGES = [
    ("01-statistics", "Ayın nasıl geçti,\ntek bakışta", "Dinleme, süre, şarkı ve sanatçı sayıları", "statistics"),
    ("02-track-1", "Her şarkının\nkendi hikâyesi", "Hangi saatte dinlediğin ve öne çıkanlar", "track"),
    ("04-summary-1", "Her ay sana\nözel bir özet", "Ayın şarkısı, türlerin ve dinleme ritmin", "summary"),
    ("05-discover", "Dinlediklerine göre\nyeni keşifler", "Hiç çalmadığın sanatçılar ve şarkılar", "discover"),
    ("03-year-5", "Yılın en yoğun\nsaatleri", "Ne zaman dinlediğin ve neleri keşfettiğin", "year"),
    ("04-summary-5", "Ayın sanatçıları,\nbir takımyıldız", "Aylık özetin her slaytı paylaşılabilir", "sky"),
    ("07-layout-synth", "19 düzenle\nsana göre görünüm", "Synthwave, Kaset, Siber ve fazlası Premium ile", "synthwave"),
    ("07-layout-ukiyo", "Her düzen\nkendi dünyası", "Renkler, yazılar ve zemin birlikte değişir", "woodblock"),
]


def export(folder: Path) -> None:
    sys.argv = [sys.argv[0], str(folder)]
    sys.path.insert(0, str(ROOT / "tools"))
    import demo_data  # noqa: E402  (points the app's modules at the folder)
    from playlist_tracker.music import artwork  # noqa: E402

    with sqlite3.connect(folder / "listening.db") as connection:
        plays = [dict(uid=u, played_at=p, artist=a, name=n, album=al, ms_played=ms) for u, p, a, n, al, ms in
                 connection.execute("select uid, played_at, artist, name, album, ms_played from listens order by played_at")]
    covers, photos, genres, years = [], {}, {}, []
    for artist, kinds, _, albums in demo_data.ARTISTS:
        photos[artist] = str(artwork.artist_path(artist))
        genres[artist] = kinds
        for album, year, names in albums:
            covers.append(dict(artist=artist, album=album, file=str(artwork.cover_path(artist, album, names[0]))))
            years += [dict(artist=artist, name=name, year=year) for name in names]
    discover = json.loads((folder / "artwork" / "discover.json").read_text(encoding="utf-8"))
    for suggested in discover["artists"]:
        photos[suggested["name"]] = str(artwork.artist_path(suggested["name"]))
    for song in discover["new"]:
        covers.append(dict(artist=song["artist"], album="", name=song["name"],
                           file=str(artwork.cover_path(song["artist"], "", song["name"]))))
    for picture in [c["file"] for c in covers] + list(photos.values()):
        if not Path(picture).exists():
            sys.exit(f"missing {picture}")
    (folder / "shots.json").write_text(json.dumps(dict(plays=plays, covers=covers, photos=photos, genres=genres,
                                                       years=years, discover=discover), ensure_ascii=False),
                                       encoding="utf-8")
    print(len(plays), "plays,", len(covers), "covers,", len(photos), "photos")


def _font(folder: Path, size: int, weight: int) -> ImageFont.FreeTypeFont:
    path = folder / "Geist.ttf"
    if not path.exists():
        urllib.request.urlretrieve(GEIST, path)
    font = ImageFont.truetype(str(path), size)
    font.set_variation_by_axes([weight])
    return font


def _rounded(size: tuple[int, int], radius: int) -> Image.Image:
    mask = Image.new("L", size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, size[0] - 1, size[1] - 1), radius=radius, fill=255)
    return mask


def _status_bar(folder: Path, shot: Image.Image) -> Image.Image:
    """The phone's top line over the page's 24 dp inset (the shots leave it): the time and the usual icons"""
    shot = shot.convert("RGB")
    draw = ImageDraw.Draw(shot)
    ink = (236, 238, 240)
    draw.text((54, 36), "12:30", font=_font(folder, 40, 560), fill=ink, anchor="lm")
    x = W - 54
    draw.rounded_rectangle((x - 58, 22, x - 6, 50), radius=7, outline=ink, width=3)
    draw.rectangle((x - 6, 30, x - 1, 42), fill=ink)
    draw.rounded_rectangle((x - 53, 27, x - 20, 45), radius=3, fill=ink)
    for i in range(4):
        draw.rectangle((x - 96 + i * 9, 48 - (i + 1) * 7, x - 90 + i * 9, 48), fill=ink)
    cx, cy = x - 136, 50
    for r in (30, 20, 10):
        draw.pieslice((cx - r, cy - r, cx + r, cy + r), 225, 315, fill=ink)
        draw.pieslice((cx - r + 5, cy - r + 5, cx + r - 5, cy + r - 5), 225, 315, fill=shot.getpixel((cx, 20)))
    draw.pieslice((cx - 5, cy - 5, cx + 5, cy + 5), 225, 315, fill=ink)
    return shot


def _phone(screen: Image.Image, width: int) -> Image.Image:
    screen = screen.resize((width, width * 2), Image.LANCZOS)
    bezel, radius = 16, 64
    body = Image.new("RGBA", (screen.width + 2 * bezel, screen.height + 2 * bezel), (0, 0, 0, 0))
    draw = ImageDraw.Draw(body)
    box = (0, 0, body.width - 1, body.height - 1)
    draw.rounded_rectangle(box, radius=radius + bezel, fill=(24, 25, 29))
    draw.rounded_rectangle(box, radius=radius + bezel, outline=(70, 72, 80), width=3)
    body.paste(screen, (bezel, bezel), _rounded(screen.size, radius))
    middle = body.width // 2
    draw.ellipse((middle - 11, bezel + 14, middle + 11, bezel + 36), fill=(10, 10, 12))
    return body


def _page(folder: Path, screen: Image.Image, headline: str, line: str) -> Image.Image:
    canvas = Image.new("RGB", (W, H))
    draw = ImageDraw.Draw(canvas)
    for y in range(H):
        t = y / (H - 1)
        draw.line([(0, y), (W, y)], fill=tuple(int(a + (b - a) * t) for a, b in zip(GROUND_TOP, GROUND_BOTTOM)))
    # A faint green glow behind the phone, as on the feature graphic
    glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse((140, 760, 940, 1700), fill=(*GREEN, 46))
    canvas = Image.alpha_composite(canvas.convert("RGBA"), glow.filter(ImageFilter.GaussianBlur(120)))
    draw = ImageDraw.Draw(canvas)
    draw.multiline_text((84, 96), headline, font=_font(folder, 84, 640), fill=INK, spacing=10)
    draw.text((86, 330), line, font=_font(folder, 38, 420), fill=MUTED)
    device = _phone(screen, 700)
    x, y = (W - device.width) // 2, 430
    shadow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle((x + 20, y + 40, x + device.width - 20, y + device.height + 30),
                                             radius=90, fill=(0, 0, 0, 120))
    canvas = Image.alpha_composite(canvas, shadow.filter(ImageFilter.GaussianBlur(40)))
    canvas.alpha_composite(device, (x, y))
    return canvas.convert("RGB")


def frame(folder: Path) -> None:
    (OUT / "plain").mkdir(parents=True, exist_ok=True)
    for place, (shot, headline, line, name) in enumerate(PAGES, 1):
        screen = _status_bar(folder, Image.open(folder / "shots" / f"{shot}.png"))
        screen.save(OUT / "plain" / f"{place:02d}-{name}.png", optimize=True)
        _page(folder, screen, headline, line).save(OUT / f"{place:02d}-{name}.png", optimize=True)
    print(f"{len(PAGES)} pictures in {OUT}")


if __name__ == "__main__":
    if len(sys.argv) != 3 or sys.argv[1] not in ("export", "frame"):
        sys.exit(__doc__)
    folder = Path(sys.argv[2]).resolve()
    export(folder) if sys.argv[1] == "export" else frame(folder)
