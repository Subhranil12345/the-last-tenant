"""Docs for the owner's notes of 5 Dec 2026 (night): F = night vision, the
stairs walk moved to Scene 12 with a tall separate figure, the camcorder
rebuilt."""
from pathlib import Path

ROOT = Path("C:/Dev/TheLastTenant")


def edit(path, pairs):
    p = ROOT / path
    s = p.read_bytes().decode("utf-8").replace("\r\n", "\n")
    for a, b in pairs:
        assert s.count(a) == 1, (path, a[:70], s.count(a))
        s = s.replace(a, b)
    p.write_bytes(s.encode("utf-8"))


edit("docs/investigation/02_part1_screenplay.md", [
    ("""5. APPROVED (built), optional: at the corridor's end he turns round.
   - A dark figure crosses the lit stair landing, stops, faces him, and goes
     up.
   - It is the Occupant imitating the last tenant (D3).
6. BIBLE: Three knocks from upstairs.
   - They come as the figure goes out of sight.
   - If he never went down the corridor, they come at the foot of the stairs.""",
     """5. **Owner, 5 Dec 2026 (night):** "remove the walking scene in the
   beginning ... put it somewhere else in the story ... some tall weird
   looking separate ghost". The figure on the stairs is moved to Scene 12.
6. BIBLE: Three knocks from upstairs.
   - They come when he reaches the far end of the corridor, where the lure
     drew him.
   - If he never went down the corridor, they come at the foot of the stairs."""),
    ("""5. BIBLE: The power fails (the built trigger on the stairs). The phone torch
   comes on.
   - The camera keeps working; the night-mode hint comes here.
   - Torch in the left hand, camcorder in the right: both at once, no
     switching (08 §1.8).""",
     """5. BIBLE: The power fails (the built trigger on the stairs).
   - **Owner, 5 Dec 2026 (night):** F is the camcorder's night vision, and
     there is no phone torch. The phone is for messages, on Tab. The hint
     here says so.
   - The camera keeps working."""),
    ("""4. BIBLE: The compound gate. Rain beyond it. He steps through, and he is back
   inside, at the far end of the ground-floor corridor, facing the stairs.""",
     """4. BIBLE: The compound gate. Rain beyond it. He steps through, and he is back
   inside, at the far end of the ground-floor corridor, facing the stairs.
   - **Owner, 5 Dec 2026 (night):** turning round, he sees a tall, thin,
     faceless figure, about 2.2 m and plainly not Maya, cross the lit
     landing. It stops facing him, then goes slowly up the stairs ahead of
     him, toward 307. This was the 5 Dec walk, moved here.
   - [PLACEHOLDER figure: the Occupant drawn long and thin, no hair.]"""),
])
edit("docs/investigation/04_camera_spec.md", [
    ("""| **Night mode** | N while raised |""",
     """| **Night mode** | F or N (owner, 5 Dec 2026). Lowered, it brings the camera up in night mode and keeps it up; F again puts it down. No phone torch |"""),
])
edit("CLAUDE.md", [
    ("""- Keys (project input map): `camera_raise` right mouse (hold), `record` left
  mouse while raised (E still interacts), `zoom_in` / `zoom_out` wheel,
  `night_mode` N. Sprinting lowers it.""",
     """- Keys (project input map): `camera_raise` right mouse (hold), `record` left
  mouse while raised (E still interacts), `zoom_in` / `zoom_out` wheel,
  `playback` V. F (`flashlight`) or N (`night_mode`) is night vision (owner,
  5 Dec 2026): lowered, it brings the camera up in night mode and keeps it up;
  F again puts it down. There is no phone torch once he has the camcorder (the
  sandbox, which has none, keeps F as the torch for its tests). The phone is
  for messages, on Tab; while it is out, the camcorder is put away. Sprinting
  lowers it."""),
    ("""- `levels/part1/stairs_sighting.gd` (node `Scene2`): "Hello?" sets""",
     """- [Moved 5 Dec 2026 (night): the walk up the stairs is Scene 12's now, by a
  tall thin separate figure (`TallFigure`), armed by `back_inside`. Scene 1
  keeps the lure; the knocks come at the corridor's end.]
- `levels/part1/stairs_sighting.gd` (node `Scene2`): "Hello?" sets"""),
])
print("docs patched")
