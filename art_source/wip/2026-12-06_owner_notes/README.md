# Owner's notes of 5-6 Dec 2026 (night): drafted, NOT applied yet

Owner: "when i open the flashlight the phone pops on the camcorder which is very
weird when we click F we should rather have nightvision mode in the camcorder
the phone can be used using tab ... the camcorder model looks very crude we
need to improve it drastically and remove the walking scene in the beginning
try and put it somewhere else in the story where the female ghost walks up
slowly and I would suggest to use some tall weird looking separate ghost".

To apply (from the repo root, in this order):
1. `python art_source/wip/2026-12-06_owner_notes/patch_f_tall.py`
   F/N = camcorder night vision (no phone torch; Tab = phone), camcorder hides
   while the phone is out, sandbox keeps F as the torch, power-cut prompt text,
   StairsSighting arm_flag/cancel_flag, Occupant.hairless, knocks at the
   corridor's end, `back_inside` at the gate seam.
2. `python art_source/wip/2026-12-06_owner_notes/patch_tests_tall.py`
   part1.tscn TallFigure (Occupant scaled 0.82/1.38/0.82, hairless) walking
   Scene2 in Scene 12; unit tests for F; playthrough: knocks at the end,
   the tall figure after the gate.
3. `python art_source/wip/2026-12-06_owner_notes/patch_docs_tall.py`
4. Camcorder rebuild: copy `materials/*.tres` to `assets/materials/kit/`,
   copy `build_camcorder_v2.py` over `tools/blender/build_camcorder.py`, run
   Blender on it, update `tests/specs/camcorder.json` bounds/materials/tris
   from the design, import, look at it (tests/camcorder_captures.tscn).
5. `python tools/greybox/gen_building.py`, import, run_tests.py, captures.
