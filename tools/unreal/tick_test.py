"""Checks that the editor ticks under ue.py (run_steps needs it) and that a
scene capture renders. Throwaway diagnostic.

    python tools/unreal/ue.py tools/unreal/tick_test.py
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import tlt_ue  # noqa: E402

import unreal  # noqa: E402


def steps():
    tlt_ue.log(f"world: {tlt_ue.editor_world()}")
    for i in range(5):
        tlt_ue.log(f"tick {i}")
        yield
    yield 1.0
    rig = tlt_ue.CaptureRig(512, 512)
    cube = tlt_ue.spawn(unreal.StaticMeshActor, (0, 0, 100))
    cube.static_mesh_component.set_static_mesh(unreal.load_asset("/Engine/BasicShapes/Sphere.Sphere"))
    rig.aim((300, 0, 120), (0, 0, 100))
    yield 2.0
    path = rig.shoot(tlt_ue.EXPORTS / "_probe", "tick_test.png")
    tlt_ue.log(f"captured {path}")


tlt_ue.run_steps(steps())
