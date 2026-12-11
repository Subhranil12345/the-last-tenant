"""Synthesize the apartment lift's short failing motor run.

    python tools/audio/gen_lift_sfx.py

The motor slows into a relay clunk as the car loses power between floors.
"""
import json
import math
import pathlib
import random
import struct
import wave

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "audio" / "sfx" / "lift_motor.wav"
MANIFEST = OUT.parent / "sfx_manifest.json"
RATE = 44100
DURATION = 2.4


def render() -> bytes:
	frames = int(RATE * DURATION)
	data = bytearray(frames * 2)
	rng = random.Random(72)
	for i in range(frames):
		t = i / RATE
		progress = t / DURATION
		# A slow, hollow induction-motor hum with a higher belt whine that sags.
		motor_phase = 2.0 * math.pi * (72.0 * t - 10.0 * t * progress)
		whine_phase = 2.0 * math.pi * (205.0 * t - 56.0 * t * progress)
		start = min(t / 0.08, 1.0)
		stop = min(max((DURATION - t) / 0.06, 0.0), 1.0)
		envelope = start * stop
		hum = 0.26 * math.sin(motor_phase) + 0.12 * math.sin(2.0 * motor_phase + 0.1)
		whine = 0.09 * math.sin(whine_phase + 0.2 * math.sin(7.0 * t))
		gear = 0.035 * math.sin(motor_phase * 5.0 + 0.35 * math.sin(11.0 * t))
		value = envelope * (hum + whine + gear + rng.uniform(-0.025, 0.025))
		# The relay cuts the motor with a brief, dull contactor click.
		click_t = t - 2.27
		if click_t >= 0.0:
			value += 0.18 * math.sin(2.0 * math.pi * 640.0 * click_t) * math.exp(-click_t * 82.0)
		sample = max(-1.0, min(1.0, value))
		struct.pack_into("<h", data, i * 2, int(sample * 32767.0))
	return bytes(data)


def main() -> None:
	OUT.parent.mkdir(parents=True, exist_ok=True)
	with wave.open(str(OUT), "wb") as sound:
		sound.setnchannels(1)
		sound.setsampwidth(2)
		sound.setframerate(RATE)
		sound.writeframes(render())
	manifest = json.loads(MANIFEST.read_text(encoding="utf-8"))
	manifest["lift_motor.wav"] = {
		"prompt": "Local procedural synthesis: a short old apartment lift motor starts, sags in pitch, and ends with a relay click",
		"duration": DURATION,
		"loop": False,
		"source": "tools/audio/gen_lift_sfx.py",
		"model": "local procedural synthesis",
		"path": "res://assets/audio/sfx/lift_motor.wav",
		"plan": "procedural",
		"date": "2026-12-07",
		"use": "Scene 2: the lift begins moving and dies before it reaches the protagonist",
	}
	MANIFEST.write_text(json.dumps(dict(sorted(manifest.items())), indent="\t", ensure_ascii=False) + "\n", encoding="utf-8")
	print(f"wrote {OUT.relative_to(ROOT)}")


if __name__ == "__main__":
	main()
