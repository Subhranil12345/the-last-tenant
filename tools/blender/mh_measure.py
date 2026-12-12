"""How fast MetaHuman's in-place locomotion clips walk and run (the root does
not move: the game moves the people, and has to match their feet).

    blender --background --factory-startup --python tools/blender/mh_measure.py -- <key>

Prints, for each clip, its length, its cycle (the planted foot's repeat) and
its speed: while a foot is planted it slides back at exactly the speed the
body would travel.
"""
import pathlib
import sys

import bpy
import numpy as np

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import mh_anim as ma  # noqa: E402
import mh_kit as mk  # noqa: E402


def measure(path: pathlib.Path) -> dict:
    clip, start, end = ma.load_clip(path)
    scene = bpy.context.scene
    feet = {}
    for side in ("l", "r"):
        pts = []
        for f in range(start, end + 1):
            scene.frame_set(f)
            pts.append(np.array(clip.matrix_world @ clip.pose.bones[f"ball_{side}"].head))
        feet[side] = np.array(pts)
    fps = scene.render.fps
    speeds = []
    for p in feet.values():
        vel = np.gradient(p, axis=0) * fps
        planted = p[:, 2] < p[:, 2].min() + 0.01
        speeds += list(np.linalg.norm(vel[planted][:, :2], axis=1))
    z = feet["l"][:, 2]
    lows = [i for i in range(1, len(z) - 1) if z[i] <= z[i - 1] and z[i] <= z[i + 1] and z[i] < z.min() + 0.01]
    cycle = float(np.median(np.diff(lows))) / fps if len(lows) > 1 else 0.0
    bpy.data.objects.remove(clip)
    return {"seconds": (end - start) / fps, "cycle_s": cycle, "speed_mps": float(np.median(speeds))}


def main() -> None:
    key = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "him"
    mk.start()
    for clip in sorted((mk.EXPORTS / key / "anim").glob("*.fbx")):
        r = measure(clip)
        print(f"MEASURE {clip.stem}: {r['seconds']:.2f} s, cycle {r['cycle_s']:.2f} s, {r['speed_mps']:.2f} m/s")


main()
