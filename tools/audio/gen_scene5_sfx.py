"""Synthesises the sounds of Scene 5, "Something above"
(levels/part1/scene5_sequence.gd). PLACEHOLDERS until the audio-production
decision (owner, 4 Dec 2026: "keep audio placeholders"): a recording saved
under the same file name replaces either of them.

    python tools/audio/gen_scene5_sfx.py

Writes assets/audio/sfx/ (mono, 16-bit, 44.1 kHz):
  creak_above.wav      something giving under a weight on the floor above: a
                       slow, dry creak of old wood (a door, a cupboard, a
                       loose board under the matting), heard through the
                       slab: dull, its top end gone
  footstep_heavy.wav   one heavy footstep in shoes on concrete, heard from
                       the floor below: a thud through the slab and the
                       stairwell's echo
"""
import pathlib
import sys

import numpy as np

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from gen_scene4_sfx import RATE, bandpass, lowpass, reverb, t_axis, write  # noqa: E402

rng = np.random.default_rng(505)


def creak_above() -> np.ndarray:
    """A slow stick-slip creak (a rasping pulse train whose rate wanders),
    muffled by the slab between."""
    t = t_axis(1.6)
    rate = 95 + 40 * np.sin(2 * np.pi * 0.7 * t) + 25 * rng.standard_normal(len(t)).cumsum() / np.sqrt(len(t))
    pulses = np.sign(np.sin(2 * np.pi * np.cumsum(rate) / RATE)) * (0.6 + 0.4 * rng.standard_normal(len(t)))
    body = bandpass(pulses, 520, 300) + 0.6 * bandpass(pulses, 1150, 400)
    env = np.clip(t / 0.15, 0, 1) * np.clip((1.25 - t) / 0.35, 0, 1) ** 1.5
    return reverb(lowpass(body * env, 1800), 1.0, 0.45, 0.3)


def footstep_heavy() -> np.ndarray:
    """Heel, then sole: a thump carried by the slab, a scuff on top."""
    t = t_axis(1.0)
    out = np.zeros_like(t)
    for at, loud in ((0.0, 1.0), (0.05, 0.5)):
        tt = np.clip(t - at, 0, None)
        on = t >= at
        thud = (np.sin(2 * np.pi * 62 * tt) + 0.5 * np.sin(2 * np.pi * 118 * tt)) * np.exp(-tt / 0.05)
        scuff = bandpass(rng.standard_normal(len(t)), 900, 700) * np.exp(-tt / 0.02) * 0.5
        out += (thud + scuff) * on * loud
    return reverb(lowpass(out, 1500), 0.9, 0.5, 0.25)


def main() -> None:
    write("creak_above.wav", creak_above(), peak=0.6)
    write("footstep_heavy.wav", footstep_heavy(), peak=0.8)


if __name__ == "__main__":
    main()
