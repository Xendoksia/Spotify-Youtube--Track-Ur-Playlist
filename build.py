"""
Builds the program the desktop window (desktop/) starts behind itself, into build/backend:

    python -m pip install pyinstaller -r requirements.txt
    python build.py

It needs no Python installation. The window's installer (npm run dist in desktop/) runs this and takes it
from there.
"""

import os
import shutil
import subprocess
import sys
from pathlib import Path

from playlist_tracker import background

ROOT = Path(__file__).resolve().parent
BUILD_DIR = ROOT / "build"


BACKEND_NAME = "PlaylistTrackerBackend"


ICON_SIZES = (16, 24, 32, 48, 64, 256)


def save_icon(path: Path) -> None:
    """The app's icon file, each size drawn on its own so the small ones keep only what still reads."""
    images = [background.icon_image(size) for size in ICON_SIZES]
    images[-1].save(path, sizes=[(size, size) for size in ICON_SIZES], append_images=images[:-1])


def same_icon(one: Path, other: Path) -> bool:
    """Whether two icon files draw the same pixels at every size, as each save packs them a little differently."""
    from PIL import Image, ImageChops
    try:
        first, second = Image.open(one), Image.open(other)
        for size in ICON_SIZES:
            first.size = second.size = (size, size)
            if ImageChops.difference(first.convert("RGBA"), second.convert("RGBA")).getbbox():
                return False
        return True
    except (OSError, KeyError, ValueError):  # missing, or a size it does not have
        return False


def make_icon():
    BUILD_DIR.mkdir(exist_ok=True)
    icon = BUILD_DIR / "icon.ico"
    save_icon(icon)
    # The window's icon (desktop/package.json, desktop/electron/main.ts): the same file, written only when the
    # drawing changed, so a build does not leave it changed in git
    window_icon = ROOT / "desktop" / "assets" / "icon.ico"
    if not same_icon(icon, window_icon):
        shutil.copyfile(icon, window_icon)
    return icon


def write_app_settings() -> Path:
    """The account service's address and public key for every installed copy (core/config.py shipped), from the
    phone's mobile/config.json, which carries the same two for its build. Nothing else from it goes in."""
    import json
    source = ROOT / "mobile" / "config.json"
    found = json.loads(source.read_text(encoding="utf-8")) if source.exists() else {}
    settings = {key: found[key] for key in ("SUPABASE_URL", "SUPABASE_KEY") if found.get(key)}
    if len(settings) < 2:
        sys.exit(f"{source} has no SUPABASE_URL and SUPABASE_KEY: an installed copy would have no account service")
    if settings["SUPABASE_KEY"].startswith("sb_secret_"):
        sys.exit("SUPABASE_KEY is the secret key: only the publishable one may ship")
    BUILD_DIR.mkdir(exist_ok=True)
    path = BUILD_DIR / "app_settings.json"
    path.write_text(json.dumps(settings), encoding="utf-8")
    return path


def build_backend() -> None:
    """A folder rather than one file: it starts at once, where one file unpacks itself first every time. It is a
    console program because the window talks to it through its standard input and output; the window starts
    it hidden."""
    icon = make_icon()
    settings = write_app_settings()
    subprocess.run([
        sys.executable, "-m", "PyInstaller", str(ROOT / "playlist_tracker" / "backend.py"),
        "--name", BACKEND_NAME,
        "--onedir", "--console", "--noconfirm", "--clean",
        "--icon", str(icon),
        "--paths", str(ROOT),
        "--distpath", str(BUILD_DIR),
        "--workpath", str(BUILD_DIR / "backend-work"),
        "--specpath", str(BUILD_DIR),
        "--collect-submodules", "winrt",
        # Nothing of the backend uses numpy: only Pillow's type hints name it (PIL._typing, never at run time),
        # and it would ship about 28 MB
        "--exclude-module", "numpy",
        # The suggestion models (music/model.py), read from the backend's own folder
        "--add-data", f"{ROOT / 'models'}{os.pathsep}models",
        # The terms, privacy notice and consent the window shows and the login asks for (core/legal.py)
        "--add-data", f"{ROOT / 'legal'}{os.pathsep}legal",
        # The account service's address and public key (core/config.py shipped)
        "--add-data", f"{settings}{os.pathsep}.",
    ], check=True, cwd=ROOT)
    # PyInstaller names the folder after the program; the installer looks for build/backend
    target = BUILD_DIR / "backend"
    if target.exists():
        shutil.rmtree(target)
    (BUILD_DIR / BACKEND_NAME).rename(target)
    print(f"\nDone: {target / (BACKEND_NAME + '.exe')}")


def main() -> None:
    build_backend()


if __name__ == "__main__":
    main()
