"""Generates levels/kit_test/architecture_kit_test.tscn: a corridor assembled
only from the Blender architecture kit, to prove pieces snap together on the
grid, render correctly and have aligned collision.

    python tools/levels/gen_kit_test.py

Layout (Godot coords): corridor x 0..2, z 0..-6, one storey (floor at 0,
ceiling underside at 2.8). Doorway in the right wall at z -3..-4 opening
onto a small landing. Barred window in the end wall.
"""
import math
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "levels" / "kit_test" / "architecture_kit_test.tscn"

PIECES = ["Wall_1m", "Wall_2m", "Wall_4m", "Wall_Doorway_1m", "Wall_Window_2m",
          "Pillar_Corner", "Slab_2x2"]
EAST, WEST, SOUTH = -math.pi / 2, math.pi / 2, math.pi  # yaw so the front faces -X / +X / -Z

placements = []  # (node name, piece, (x, y, z), yaw)


def put(name, piece, pos, yaw=0.0):
    placements.append((name, piece, pos, yaw))


# Floor and ceiling (slab top at y; extends +X and -Z from the pivot).
for i, z in enumerate((0, -2, -4)):
    put(f"Floor{i}", "Slab_2x2", (0, 0, z))
    put(f"Ceiling{i}", "Slab_2x2", (0, 3, z))
put("LandingFloor", "Slab_2x2", (2.2, 0, -2))

# Left wall: face toward +X, runs 0 -> -6.
put("LeftWall_A", "Wall_4m", (0, 0, 0), WEST)
put("LeftWall_B", "Wall_2m", (0, 0, -4), WEST)
# Right wall: face toward -X, built from the far end back toward the start.
put("RightWall_A", "Wall_2m", (2, 0, -6), EAST)
put("RightDoorway", "Wall_Doorway_1m", (2, 0, -4), EAST)
put("RightWall_B", "Wall_2m", (2, 0, -3), EAST)
put("RightWall_C", "Wall_1m", (2, 0, -1), EAST)
# End wall with the window (faces +Z), start wall (faces -Z).
put("EndWindow", "Wall_Window_2m", (0, 0, -6))
put("StartWall", "Wall_2m", (2, 0, 0), SOUTH)
# Outer corners.
put("CornerNW", "Pillar_Corner", (-0.2, 0, -6))
put("CornerNE", "Pillar_Corner", (2, 0, -6))
put("CornerSW", "Pillar_Corner", (-0.2, 0, 0.2))
put("CornerSE", "Pillar_Corner", (2, 0, 0.2))

L = ["[gd_scene format=3]", ""]
L.append('[ext_resource type="PackedScene" path="res://player/player.tscn" id="player"]')
for p in PIECES:
    L.append(f'[ext_resource type="PackedScene" path="res://assets/models/architecture/{p}.glb" id="{p}"]')
L += ["",
      '[sub_resource type="Environment" id="Env"]',
      "background_mode = 1", "background_color = Color(0, 0, 0, 1)",
      "ambient_light_source = 2", "ambient_light_color = Color(0.45, 0.5, 0.62, 1)",
      "ambient_light_energy = 0.08", "tonemap_mode = 3", "ssao_enabled = true",
      "glow_enabled = true", "volumetric_fog_enabled = true", "volumetric_fog_density = 0.02", "",
      '[node name="ArchitectureKitTest" type="Node3D"]', "",
      '[node name="WorldEnvironment" type="WorldEnvironment" parent="."]',
      'environment = SubResource("Env")', "",
      '[node name="Kit" type="Node3D" parent="."]', ""]
for name, piece, (x, y, z), yaw in placements:
    L.append(f'[node name="{name}" parent="Kit" instance=ExtResource("{piece}")]')
    L.append(f"position = Vector3({x:g}, {y:g}, {z:g})")
    if yaw:
        L.append(f"rotation = Vector3(0, {yaw:.7f}, 0)")
    L.append("")
L += ['[node name="Bulb" type="OmniLight3D" parent="."]',
      "position = Vector3(1, 2.55, -3.2)",
      "light_color = Color(1, 0.78, 0.5, 1)", "light_energy = 1.6",
      "shadow_enabled = true", "omni_range = 7.0", "",
      '[node name="Player" parent="." instance=ExtResource("player")]',
      "position = Vector3(1, 0, -0.8)", ""]
OUT.parent.mkdir(parents=True, exist_ok=True)
OUT.write_text("\n".join(L), encoding="utf-8", newline="\n")
print("wrote", OUT.relative_to(ROOT), len(placements), "pieces")
