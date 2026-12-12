"""Runs a Python script inside Unreal Engine 5.8 for the MetaHuman character
build (owner, 12 Dec 2026: "build the characters from scratch ... as
realistic as possible"; MetaHuman chosen over a MakeHuman rebuild).

    python tools/unreal/ue.py <script.py> [-- args for the script]
    python tools/unreal/ue.py --setup          # write the Unreal project only
    python tools/unreal/ue.py --gui <script>   # with the editor's window (sign-in)

The Unreal project is not part of the game: it lives beside the repository
(UE_PROJECT, default C:/Dev/TLT_MetaHumans) because its caches run to many
gigabytes. It is written here, so it can always be made again. The scripts it
runs live in tools/unreal/ and are the source of truth for every character;
what they export lands in art_source/metahuman/<character>/ (git-ignored,
regenerated), and tools/blender/build_people_mh.py turns that into the
game's GLBs.

Needs, besides UE 5.8: the launcher's "MetaHuman Creator Core Data" option
(presets, grooms, texture models), and an Epic sign-in the first time a
script asks Epic's cloud for a face rig or the high resolution textures
(Unreal opens the browser for it).

Environment overrides: UE_ROOT (the engine folder), UE_PROJECT.
"""
import json
import os
import pathlib
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
UE_ROOT = pathlib.Path(os.environ.get("UE_ROOT", r"C:\Program Files\Epic Games\UE_5.8"))
UE_PROJECT = pathlib.Path(os.environ.get("UE_PROJECT", r"C:\Dev\TLT_MetaHumans"))
PROJECT_NAME = "TLTCharacters"
EDITOR_CMD = UE_ROOT / "Engine" / "Binaries" / "Win64" / "UnrealEditor-Cmd.exe"
EDITOR_GUI = UE_ROOT / "Engine" / "Binaries" / "Win64" / "UnrealEditor.exe"

PLUGINS = [
    "MetaHumanCharacter",      # MetaHuman Creator: the character asset, its editor subsystem
    "PythonScriptPlugin",
    "EditorScriptingUtilities",
    "GLTFExporter",
    "IKRig",                   # retargeting the animations onto each body
]

# Project settings. Substrate off: the DCC export's base colour came out
# corrupted with Substrate materials on (forum reports, UE 5.7). Python
# developer mode writes the API stub (Intermediate/PythonStub/unreal.py),
# which is how the scripts were checked against this engine's API.
DEFAULT_ENGINE_INI = """[/Script/Engine.RendererSettings]
r.Substrate=False
r.GenerateMeshDistanceFields=True
r.DefaultFeature.AutoExposure=False

[/Script/PythonScriptPlugin.PythonScriptPluginSettings]
bDeveloperMode=True
bRemoteExecution=False

[/Script/HardwareTargeting.HardwareTargetingSettings]
TargetedHardwareClass=Desktop
DefaultGraphicsPerformance=Maximum
"""

DEFAULT_GAME_INI = """[/Script/EngineSettings.GeneralProjectSettings]
ProjectName=The Last Tenant characters
Description=MetaHuman builds for The Last Tenant (Godot). Made by tools/unreal/ue.py.
"""


def setup_project() -> pathlib.Path:
    """Writes the .uproject and its config if missing; returns the .uproject."""
    UE_PROJECT.mkdir(parents=True, exist_ok=True)
    uproject = UE_PROJECT / f"{PROJECT_NAME}.uproject"
    data = {
        "FileVersion": 3,
        "EngineAssociation": "5.8",
        "Category": "",
        "Description": "MetaHuman character builds for The Last Tenant",
        "Plugins": [{"Name": name, "Enabled": True} for name in PLUGINS],
    }
    text = json.dumps(data, indent="\t") + "\n"
    if not uproject.exists() or uproject.read_text(encoding="utf-8") != text:
        uproject.write_text(text, encoding="utf-8")
    config = UE_PROJECT / "Config"
    config.mkdir(exist_ok=True)
    for name, body in (("DefaultEngine.ini", DEFAULT_ENGINE_INI), ("DefaultGame.ini", DEFAULT_GAME_INI)):
        path = config / name
        if not path.exists():
            path.write_text(body, encoding="utf-8")
    (UE_PROJECT / "Content").mkdir(exist_ok=True)
    return uproject


def run_script(script: pathlib.Path, args: list[str], timeout: float | None = None, gui: bool = False) -> int:
    """Runs script in the editor (no UI, but with a GPU: texture synthesis and
    the build need rendering). The script's own arguments reach it through
    the environment (TLT_ARGS, JSON), since -ExecutePythonScript keeps only
    what fits in one quoted string."""
    uproject = setup_project()
    env = dict(os.environ)
    env["TLT_ARGS"] = json.dumps(args)
    env["TLT_REPO"] = str(ROOT)
    if gui:
        # The editor as a person uses it: a window, dialogs allowed. Its log
        # is UE_PROJECT/Saved/Logs/TLTCharacters.log.
        cmd = [str(EDITOR_GUI), str(uproject), f"-ExecutePythonScript={script.resolve()}",
               "-nosplash", "-NoLiveCoding"]
    else:
        cmd = [
            str(EDITOR_CMD), str(uproject),
            f"-ExecutePythonScript={script.resolve()}",
            "-unattended", "-nosplash", "-nopause", "-stdout", "-FullStdOutLogOutput",
            "-NoLiveCoding", "-NoSound",
        ]
    print(" ".join(cmd), flush=True)
    return subprocess.run(cmd, env=env, timeout=timeout).returncode


def main() -> int:
    argv = sys.argv[1:]
    if not argv or argv[0] in ("-h", "--help"):
        print(__doc__)
        return 0
    if argv[0] == "--setup":
        print(setup_project())
        return 0
    gui = argv[0] == "--gui"
    if gui:
        argv = argv[1:]
    script = pathlib.Path(argv[0])
    if not script.is_absolute():
        script = (pathlib.Path.cwd() / script).resolve()
    rest = argv[1:]
    if rest and rest[0] == "--":
        rest = rest[1:]
    return run_script(script, rest, gui=gui)


if __name__ == "__main__":
    sys.exit(main())
