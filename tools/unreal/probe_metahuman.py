"""Lists what this Unreal's MetaHuman Creator offers to a script: the Python
API of the character subsystem and asset, its enums, and every asset under
the plugin's mount (presets, wardrobe items: hair, eyebrows, beards,
outfits; build pipelines). Read-only. Run inside Unreal:

    python tools/unreal/ue.py tools/unreal/probe_metahuman.py

Writes art_source/metahuman/_probe/{api,assets}.txt.
"""
import inspect
import os
import pathlib

import unreal

REPO = pathlib.Path(os.environ.get("TLT_REPO", "."))
OUT = REPO / "art_source" / "metahuman" / "_probe"


def members(cls) -> list[str]:
    lines = []
    for name in sorted(dir(cls)):
        if name.startswith("_"):
            continue
        try:
            attr = getattr(cls, name)
        except Exception as error:  # noqa: BLE001 - a probe reports what it can
            lines.append(f"    {name}: <{error}>")
            continue
        doc = (inspect.getdoc(attr) or "").strip().splitlines()
        lines.append(f"    {name}: {doc[0] if doc else ''}")
        for extra in doc[1:12]:
            lines.append(f"        {extra}")
    return lines


def api() -> list[str]:
    lines = []
    wanted = [n for n in dir(unreal) if "MetaHuman" in n or n.startswith("IKRetarget") or n in (
        "AssetExportTask", "FbxExportOption", "GLTFExportOptions", "GLTFExporter")]
    for name in sorted(wanted):
        obj = getattr(unreal, name)
        kind = "enum" if isinstance(obj, type) and issubclass(obj, unreal.EnumBase) else "class"
        lines.append(f"{kind} {name}")
        if kind == "enum":
            lines.extend(f"    {m}" for m in dir(obj) if m.isupper())
        else:
            lines.extend(members(obj))
    return lines


def assets() -> list[str]:
    registry = unreal.AssetRegistryHelpers.get_asset_registry()
    lines = []
    for root in ("/MetaHumanCharacter", "/MetaHumanCoreTech", "/MetaHumanSDK", "/MetaHuman"):
        found = registry.get_assets_by_path(root, recursive=True)
        lines.append(f"== {root}: {len(found)} assets")
        for data in sorted(found, key=lambda d: str(d.package_name)):
            cls = data.asset_class_path.asset_name if hasattr(data, "asset_class_path") else data.asset_class
            lines.append(f"{data.package_name}  [{cls}]")
    return lines


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "api.txt").write_text("\n".join(api()) + "\n", encoding="utf-8")
    (OUT / "assets.txt").write_text("\n".join(assets()) + "\n", encoding="utf-8")
    unreal.log(f"probe written to {OUT}")


try:
    main()
finally:
    unreal.SystemLibrary.quit_editor()
