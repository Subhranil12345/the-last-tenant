"""The game's words for the level generators: story/text/text_table.json
(Japanese with its English layer; the Japanese conversion, approved 13 Dec
2026). The game reads the same table through story/text/text_table.gd."""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[2]
_TABLE = json.loads((ROOT / "story" / "text" / "text_table.json").read_text(encoding="utf-8"))["strings"]
SIGN_FONT = "res://assets/fonts/noto_sans_jp/sign_bold.tres"


def ja(key: str) -> str:
    return _TABLE[key]["ja"]


def en(key: str) -> str:
    return _TABLE[key]["en"]


def keys(prefix: str) -> list[str]:
    return sorted(k for k in _TABLE if k.startswith(prefix))


def escape(text: str) -> str:
    """For a .tscn string."""
    return text.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n")
