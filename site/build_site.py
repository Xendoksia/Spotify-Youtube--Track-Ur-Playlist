"""
The public pages Google Play asks for, made from the same texts the apps show (../legal/*.json), so the two never
differ: the privacy policy, the terms of use, the consent to keep data abroad and how to delete the account, each in
Turkish and English. Writes them to site/public, ready for any static host (GitHub Pages, Cloudflare Pages):

    python site/build_site.py

site/public/index.html is the download page, written by hand with the taste skill (its kit files in
site/public/assets, only the ones it loads); this script only fills in the installer's version, size and SHA-256.
Publishing: everything in site/public except what its .gitignore names goes to the site's public repository, and the
installer to that repository's release as Songlog-Setup.exe, the page's download link.
"""

import html
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = Path(__file__).resolve().parent / "public"
CONTACT = "deniz200214@gmail.com"

STYLE = """
:root { --bg: #f5f7f6; --surface: #ffffff; --ink: #17201c; --muted: #5a6762; --line: #d9e1dd; --green: #168a46;
  --link: #2b67d6; color-scheme: light; }
@media (prefers-color-scheme: dark) { :root { --bg: #15181c; --surface: #1d2126; --ink: #e8ecea; --muted: #9aa5a0;
  --line: #2e353b; --green: #3ccf72; --link: #6b9cf5; color-scheme: dark; } }
* { box-sizing: border-box; }
body { margin: 0; background: var(--bg); color: var(--ink); font: 16px/1.65 "Segoe UI", system-ui, -apple-system,
  Roboto, sans-serif; padding: 0 18px; }
main { max-width: 760px; margin: 0 auto; padding: 36px 0 64px; }
.brand { display: flex; align-items: center; gap: 10px; font-weight: 700; font-size: 18px; color: var(--green);
  text-decoration: none; }
nav.lang { display: flex; gap: 14px; margin: 18px 0 8px; font-size: 14px; }
nav.site { display: flex; flex-wrap: wrap; gap: 6px 18px; margin-top: 40px; padding-top: 18px;
  border-top: 1px solid var(--line); font-size: 14px; }
a { color: var(--link); }
h1 { font-size: 30px; line-height: 1.2; margin: 22px 0 4px; text-wrap: balance; }
h2 { font-size: 18px; margin: 28px 0 6px; }
p { margin: 0 0 10px; }
.updated { color: var(--muted); font-size: 14px; margin-bottom: 18px; }
section.language + section.language { margin-top: 56px; padding-top: 28px; border-top: 1px solid var(--line); }
.steps { background: var(--surface); border: 1px solid var(--line); border-radius: 12px; padding: 16px 20px; }
.steps ol { margin: 0; padding-left: 20px; }
code { font-family: Consolas, "Cascadia Mono", monospace; font-size: 0.92em; }
"""

PAGES = {
    "privacy": "privacy.html",
    "terms": "terms.html",
    "transfer": "consent.html",
}

NAV = {
    "tr": [("privacy.html", "Gizlilik Politikası"), ("terms.html", "Kullanım Koşulları"),
           ("consent.html", "Yurt Dışına Aktarım Rızası"), ("delete.html", "Hesabını sil")],
    "en": [("privacy.html", "Privacy Policy"), ("terms.html", "Terms of Use"),
           ("consent.html", "Consent to Transfer Data Abroad"), ("delete.html", "Delete your account")],
}

DELETE = {
    "tr": {
        "title": "Songlog hesabını silme",
        "sections": [
            ("Uygulamadan silmek", [
                "Songlog'u telefonda ya da bilgisayarda aç.",
                "Hesap sayfasında Verilerin ve hesabın bölümünü aç.",
                "İstersen önce Verilerimi indir ile verilerinin bir kopyasını al.",
                "Hesabımı sil düğmesine bas, geri alınamayacağını onayla ve sil.",
            ]),
        ],
        "after": [
            "Hesabın ve ona bağlı bütün veriler sunucudan hemen ve kalıcı olarak silinir: dinlemeler, ayarlar, "
            "arkadaşlar, özetler, tepkiler ve onaylar. Yedeklerdeki kopyalar yedekleme döngüsü içinde kendiliğinden "
            "kaybolur.",
            "Vergi mevzuatının saklamamızı zorunlu tuttuğu satın alma kayıtları, hesabınla bağı kesilerek ve yasal "
            "süre boyunca saklanır.",
            "Hesabı silmek Premium aboneliğini iptal etmez. Aboneliği Google Play'den ayrıca iptal et.",
        ],
        "mail": "Uygulamayı kuramıyorsan, hesabında kayıtlı e-posta adresinden <code>{mail}</code> adresine "
                "\"Songlog hesap silme\" konulu bir e-posta gönder. Hesabın en geç 30 gün içinde silinir ve sana "
                "haber verilir.",
        "other": "English",
    },
    "en": {
        "title": "Deleting your Songlog account",
        "sections": [
            ("From the app", [
                "Open Songlog on your phone or computer.",
                "On the Account page, open Your data and account.",
                "If you like, first save a copy of your data with Download my data.",
                "Tap Delete my account, confirm that it cannot be undone and delete.",
            ]),
        ],
        "after": [
            "Your account and all data tied to it are removed from the server at once and for good: plays, settings, "
            "friends, summaries, reactions and consents. Copies in backups disappear within the backup cycle.",
            "Purchase records the tax law requires us to keep are kept for the legal period, unlinked from your "
            "account.",
            "Deleting the account does not cancel a Premium subscription. Cancel it in Google Play as well.",
        ],
        "mail": "If you cannot install the app, send an e-mail with the subject \"Songlog account deletion\" from the "
                "address of your account to <code>{mail}</code>. Your account is deleted within 30 days and you are "
                "told when it is done.",
        "other": "Türkçe",
    },
}


def page(title: str, body: str, description: str) -> str:
    return f"""<!doctype html>
<html lang="tr">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{html.escape(title)} · Songlog</title>
<meta name="description" content="{html.escape(description)}">
<style>{STYLE}</style>
</head>
<body>
<main>
<a class="brand" href="index.html">Songlog</a>
{body}
</main>
</body>
</html>
"""


def nav(language: str) -> str:
    links = " ".join(f'<a href="{href}">{html.escape(label)}</a>' for href, label in NAV[language])
    return f'<nav class="site">{links}</nav>'


def legal_page(document: str) -> str:
    data = json.loads((ROOT / "legal" / f"{document}.json").read_text(encoding="utf-8"))
    parts = ['<nav class="lang"><a href="#tr">Türkçe</a><a href="#en">English</a></nav>']
    for language in ("tr", "en"):
        text = data[language]
        sections = "".join(
            f"<h2>{html.escape(section['h'])}</h2>" + "".join(f"<p>{html.escape(p)}</p>" for p in section["p"])
            for section in text["sections"])
        parts.append(f'<section class="language" id="{language}" lang="{language}"><h1>{html.escape(text["title"])}</h1>'
                     f'<p class="updated">{html.escape(text["updated"])} · v{data["version"]}</p>{sections}'
                     f"{nav(language)}</section>")
    return page(data["tr"]["title"], "".join(parts), data["en"]["title"])


def delete_page() -> str:
    parts = ['<nav class="lang"><a href="#tr">Türkçe</a><a href="#en">English</a></nav>']
    for language in ("tr", "en"):
        text = DELETE[language]
        steps = "".join(
            f"<h2>{html.escape(heading)}</h2><div class=\"steps\"><ol>"
            + "".join(f"<li>{html.escape(step)}</li>" for step in items) + "</ol></div>"
            for heading, items in text["sections"])
        after = "".join(f"<p>{html.escape(p)}</p>" for p in text["after"])
        mail = text["mail"].format(mail=CONTACT)
        heading = "Ne silinir" if language == "tr" else "What is deleted"
        by_mail = "E-postayla istemek" if language == "tr" else "By e-mail"
        parts.append(f'<section class="language" id="{language}" lang="{language}"><h1>{html.escape(text["title"])}</h1>'
                     f"{steps}<h2>{heading}</h2>{after}<h2>{by_mail}</h2><p>{mail}</p>{nav(language)}</section>")
    return page(DELETE["tr"]["title"], "".join(parts), DELETE["en"]["title"])


# The download page (index.html, written by hand) names the installer's version, size and SHA-256: they are
# filled in from the newest installer the desktop build left (desktop/release), so the page never tells another
# file's. The installer is uploaded to the site's GitHub release as Songlog-Setup.exe (the page's download link).
RELEASE = ROOT / "desktop" / "release"
DOWNLOAD_FIELDS = ("dl-version", "dl-size", "dl-sha")


def installer() -> Path | None:
    found = sorted(RELEASE.glob("Songlog Setup *.exe"), key=lambda path: path.stat().st_mtime)
    return found[-1] if found else None


def download_facts(path: Path) -> dict[str, str]:
    import hashlib
    digest = hashlib.sha256()
    with path.open("rb") as file:
        for block in iter(lambda: file.read(1 << 20), b""):
            digest.update(block)
    version = json.loads((ROOT / "desktop" / "package.json").read_text(encoding="utf-8"))["version"]
    return {"dl-version": version, "dl-size": f"{round(path.stat().st_size / 1_048_576)} MB",
            "dl-sha": digest.hexdigest()}


def stamp_download(page: str, facts: dict[str, str]) -> str:
    """The page with each download field's element holding its fact."""
    import re
    for field, value in facts.items():
        page = re.sub(rf'(id="{field}"[^>]*>)[^<]*(<)', lambda m: m.group(1) + html.escape(value) + m.group(2), page)
    return page


def build() -> list[Path]:
    OUT.mkdir(parents=True, exist_ok=True)
    written = []
    for document, name in PAGES.items():
        written.append(OUT / name)
        written[-1].write_text(legal_page(document), encoding="utf-8")
    written.append(OUT / "delete.html")
    written[-1].write_text(delete_page(), encoding="utf-8")
    index = OUT / "index.html"
    found = installer()
    if index.exists() and found:
        index.write_text(stamp_download(index.read_text(encoding="utf-8"), download_facts(found)), encoding="utf-8")
        written.append(index)
    return written


if __name__ == "__main__":
    for path in build():
        print(path.relative_to(ROOT))
