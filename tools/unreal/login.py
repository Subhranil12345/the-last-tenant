"""Signs in to Epic's MetaHuman cloud once, so the build's cloud stage (face
rig, skin textures) can run without a window afterwards: Epic keeps the
login on this machine (EOS persistent auth).

    python tools/unreal/ue.py --gui tools/unreal/login.py

Opens the Unreal editor with its window (the sign-in overlay needs one; run
headless, it fell back to a browser page nobody saw and timed out, 12 Dec
2026), asks for the sign-in, waits up to 15 minutes for it, then quits.
"""
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import tlt_ue  # noqa: E402

import unreal  # noqa: E402

WAIT = 15 * 60


def steps():
    identity = unreal.new_object(unreal.MetaHumanIdentity)
    if identity.is_logged_in_to_service():
        tlt_ue.log("already signed in (a stored session)")
        return
    tlt_ue.log("asking for the Epic sign-in: complete it in the window or browser that opens")
    identity.log_in_to_auto_rig_service()
    start = time.time()
    while time.time() - start < WAIT:
        yield 2.0
        if identity.is_logged_in_to_service():
            tlt_ue.log("signed in")
            yield 3.0          # let the session be written
            return
    raise RuntimeError("no sign-in within 15 minutes")


tlt_ue.run_steps(steps())
