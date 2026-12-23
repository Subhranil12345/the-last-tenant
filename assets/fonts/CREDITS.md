# Font credits

All four fonts are under the SIL Open Font License 1.1 (the `OFL.txt` beside
each). They may be bundled with the game and embedded in its textures; the
licence asks that the fonts themselves are not sold on their own and that a
modified copy is not given a Reserved Font Name.

| Font | Use | Source |
|---|---|---|
| `noto_sans_jp/NotoSansJP-Variable.ttf` | Printed signs and notices, subtitles, UI | Noto Sans JP, [google/fonts `ofl/notosansjp`](https://github.com/google/fonts/tree/main/ofl/notosansjp) (Adobe / Google, "Source" is a Reserved Font Name) |
| `shippori_mincho/ShipporiMincho-Regular.ttf`, `-SemiBold.ttf` | The HUD's words: prompts, the tutorial line, subtitles, objectives, what he looks at, the pause menu (ui/theme/) | Shippori Mincho, [google/fonts `ofl/shipporimincho`](https://github.com/google/fonts/tree/main/ofl/shipporimincho) (The Shippori Mincho Project Authors), fetched 18 Dec 2026 |
| `yomogi/Yomogi-Regular.ttf` | Resident handwriting: the caretaker's log and register, the 405 tenant's notes, the key tag | Yomogi, [google/fonts `ofl/yomogi`](https://github.com/google/fonts/tree/main/ofl/yomogi) (The Yomogi Project Authors) |
| `mplus_rounded/MPLUSRounded1c-ExtraBold.ttf` | The enamel number plates and the stencilled floor numbers (drawn into textures by tools/textures/make_signs.py) | M PLUS Rounded 1c, [google/fonts `ofl/mplusrounded1c`](https://github.com/google/fonts/tree/main/ofl/mplusrounded1c) (The M+ FONTS Project Authors), fetched 23 Dec 2026 |

Fetched 13 Dec 2026. `story/text/text_table.gd` picks the face for a string by
its kind; the unit test checks that each face has every character of the
strings it draws.
