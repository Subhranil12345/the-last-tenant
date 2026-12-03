"""Fetches MPFB (MakeHuman Plugin For Blender) for building Maya's ghost
(owner, 3 Dec 2026: "go with MakeHuman for Maya's ghost").

    python tools/blender/fetch_mpfb.py

MPFB's code is GPL-3.0; its bundled assets (base mesh, modelling targets,
rigs, weights, textures) are CC0 (LICENSE.ASSETS.md in its repository), so
what is built from them is ours to use. The code is NOT committed: it lands in
art_source/thirdparty/ (git-ignored), installed as a Blender extension in a
Blender profile of its own, so the user's Blender is untouched. Build scripts
run Blender with
    BLENDER_USER_RESOURCES=art_source/thirdparty/blender_user
and enable the module "bl_ext.user_default.mpfb".

MPFB's code carries the body, its targets, rigs and skins, but no hair,
eyebrows, eyes or clothes: those are MakeHuman's "system assets", a separate
pack published as CC0 (makehuman_system_assets_cc0.zip, about 280 MB). It is
unpacked where MPFB looks for its library (the extension's user folder,
blender_user/extensions/.user/user_default/mpfb/data), so
MPFB's asset services find it. Pass --no-assets to skip it.
"""
import pathlib
import sys
import urllib.request
import zipfile

VERSION = "2.0.18"
ROOT = pathlib.Path(__file__).resolve().parents[2]
THIRD = ROOT / "art_source" / "thirdparty"
ZIP = THIRD / f"mpfb2-v{VERSION}.zip"
EXT = THIRD / "blender_user" / "extensions" / "user_default" / "mpfb"
URL = f"https://codeload.github.com/makehumancommunity/mpfb2/zip/refs/tags/v{VERSION}"
ASSETS_URL = "http://files.makehumancommunity.org/asset_packs/makehuman_system_assets/makehuman_system_assets_cc0.zip"
ASSETS_ZIP = THIRD / "makehuman_system_assets_cc0.zip"
LIBRARY = THIRD / "blender_user" / "extensions" / ".user" / "user_default" / "mpfb" / "data"   # bpy.utils.extension_path_user(mpfb)


def main() -> None:
    THIRD.mkdir(parents=True, exist_ok=True)
    if not ZIP.exists():
        print(f"downloading MPFB {VERSION} ...")
        with urllib.request.urlopen(urllib.request.Request(URL, headers={"User-Agent": "asset-fetch"})) as r:
            ZIP.write_bytes(r.read())
    prefix = f"mpfb2-{VERSION}/src/mpfb/"
    count = 0
    with zipfile.ZipFile(ZIP) as z:
        for info in z.infolist():
            if info.filename.startswith(prefix) and not info.is_dir():
                dest = EXT / info.filename[len(prefix):]
                dest.parent.mkdir(parents=True, exist_ok=True)
                dest.write_bytes(z.read(info))
                count += 1
    print(f"MPFB {VERSION}: {count} files in {EXT}")
    if "--no-assets" not in sys.argv:
        fetch_system_assets()


def fetch_system_assets() -> None:
    """MakeHuman's CC0 system assets (hair, eyebrows, eyes, clothes ...)."""
    if not ASSETS_ZIP.exists():
        print("downloading the MakeHuman system assets (CC0, ~280 MB) ...")
        part = ASSETS_ZIP.with_suffix(".part")
        with urllib.request.urlopen(urllib.request.Request(ASSETS_URL, headers={"User-Agent": "asset-fetch"})) as r,                 part.open("wb") as out:
            while chunk := r.read(1 << 20):
                out.write(chunk)
        part.rename(ASSETS_ZIP)
    count = 0
    with zipfile.ZipFile(ASSETS_ZIP) as z:
        for info in z.infolist():
            if info.is_dir():
                continue
            dest = LIBRARY / info.filename
            dest.parent.mkdir(parents=True, exist_ok=True)
            dest.write_bytes(z.read(info))
            count += 1
    print(f"system assets: {count} files in {LIBRARY}")


if __name__ == "__main__":
    main()
