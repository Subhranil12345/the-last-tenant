# Source of levels/sandbox/phase0_sandbox.tscn. Regenerate with:
#   python tools/greybox/gen_sandbox.py levels/sandbox/phase0_sandbox.tscn
# WARNING: regenerating overwrites any edits made to that scene in the editor.

"""Generates levels/sandbox/phase0_sandbox.tscn (greybox).

Layout (metres, -Z is "forward" from the spawn):
  Lobby        x -4..4,  z 0..-10,  y 0..3
  Stairwell    x -1..1,  z -10..-15, rises y 0 -> 3
  Upper hall   x -1..1,  z -15..-25, y 3..6
  Apt 307      x 1.1..7.1, z -17..-25, y 3..6, door in hall's right wall at z -20..-21
"""
import math, sys

out_path = sys.argv[1]
L = []
w = L.append

def v3(x, y, z):
    return f"Vector3({x:g}, {y:g}, {z:g})"

ext = [
    ("Script", "res://levels/sandbox/sandbox.gd", "1_level"),
    ("PackedScene", "res://player/player.tscn", "2_player"),
    ("PackedScene", "res://props/door/door.tscn", "3_door"),
    ("PackedScene", "res://props/radio/haunted_radio.tscn", "4_radio"),
    ("PackedScene", "res://props/necklace/necklace_pickup.tscn", "5_necklace"),
    ("Script", "res://story/story_trigger.gd", "6_trigger"),
    ("Script", "res://story/dialogue_line.gd", "7_line"),
    ("Script", "res://props/lights/powered_light.gd", "8_light"),
    ("ShaderMaterial", "res://assets/materials/greybox_wall.tres", "9_wall"),
    ("ShaderMaterial", "res://assets/materials/greybox_floor.tres", "10_floor"),
    ("ShaderMaterial", "res://assets/materials/greybox_ceiling.tres", "11_ceiling"),
    ("ShaderMaterial", "res://assets/materials/greybox_prop.tres", "12_prop"),
]

w("[gd_scene format=3]\n")
for t, p, i in ext:
    w(f'[ext_resource type="{t}" path="{p}" id="{i}"]')
w("")

# --- Sub-resources ---------------------------------------------------------
lines = {}
def line(key, text, speaker="", duration=0.0, delay=0.0):
    lines[key] = (text, speaker, duration, delay)

line("cut_0", "[The lights click off]", duration=1.6, delay=0.4)
line("cut_1", "Oh, you've got to be kidding me.")
line("cut_2", "Third floor. Great.")
line("scream_0", "HELP!", speaker="Puja (distant)", duration=1.6)
line("scream_1", "Pu... Puja?", delay=0.5)
line("scream_2", "That's Puja! I need to hurry!")
line("door_0", "[Screaming from inside 307. A man is laughing.]", duration=3.0)
line("locked_0", "PUJA! OPEN THE DOOR! IT'S ME!", duration=2.2)
line("neck_0", "No way...", delay=0.3)
line("neck_1", "Why is this here?")

def esc(s):
    return s.replace("\\", "\\\\").replace('"', '\\"')

for key, (text, speaker, duration, delay) in lines.items():
    w(f'[sub_resource type="Resource" id="Line_{key}"]')
    w('script = ExtResource("7_line")')
    w(f'speaker = "{esc(speaker)}"')
    w(f'text = "{esc(text)}"')
    w(f"duration = {duration:g}")
    w(f"delay_before = {delay:g}")
    w("")

w('[sub_resource type="Environment" id="Env"]')
w("background_mode = 1")
w("background_color = Color(0, 0, 0, 1)")
w("ambient_light_source = 2")
w("ambient_light_color = Color(0.45, 0.5, 0.62, 1)")
w("ambient_light_energy = 0.05")
w("tonemap_mode = 3")
w("ssao_enabled = true")
w("glow_enabled = true")
w("volumetric_fog_enabled = true")
w("volumetric_fog_density = 0.025")
w("volumetric_fog_albedo = Color(0.7, 0.7, 0.7, 1)")
w("")

w('[sub_resource type="StandardMaterial3D" id="Mat_tube"]')
w("albedo_color = Color(0.9, 1, 0.9, 1)")
w("emission_enabled = true")
w("emission = Color(0.85, 1, 0.85, 1)")
w("emission_energy_multiplier = 4.0")
w("")
w('[sub_resource type="BoxMesh" id="Mesh_tube"]')
w("size = Vector3(1.2, 0.05, 0.08)")
w("")

# Stair ramp collider. Its top surface runs along the NOSING LINE: it touches
# the front-top corner of every step, so the player's feet never sink into a
# step. Starts on the lobby floor one run before the first step and ends flush
# with the upper floor at the front of the last step.
STEPS, RISE, RUN = 15, 0.2, 5 / 15
RAMP_START = (-10 + RUN, 0.0)                            # (z, y)
RAMP_END = (-10 - (STEPS - 1) * RUN, STEPS * RISE)       # (z, y)
ramp_len = math.hypot(RAMP_END[0] - RAMP_START[0], RAMP_END[1] - RAMP_START[1])
ramp_angle = math.atan2(RISE, RUN)
w('[sub_resource type="BoxShape3D" id="Shape_ramp"]')
w(f"size = {v3(2, 0.2, round(ramp_len, 4))}")
w("")

triggers = {
    "PowerCut": (v3(4, 2.5, 1.5)),
    "Scream": (v3(2, 2.5, 1)),
    "DoorSounds": (v3(1.8, 2.5, 2.5)),
}
for name, size in triggers.items():
    w(f'[sub_resource type="BoxShape3D" id="Shape_{name}"]')
    w(f"size = {size}")
    w("")

# --- Nodes -------------------------------------------------------------------
w('[node name="Phase0Sandbox" type="Node3D"]')
w('script = ExtResource("1_level")')
w("")
w('[node name="WorldEnvironment" type="WorldEnvironment" parent="."]')
w('environment = SubResource("Env")')
w("")

# Building shell: one CSGCombiner so it's a single mesh + collider.
w('[node name="Building" type="CSGCombiner3D" parent="."]')
w("use_collision = true")
w("")
n = 0
def box(name, center, size, mat, parent="Building"):
    w(f'[node name="{name}" type="CSGBox3D" parent="{parent}"]')
    w(f"position = {v3(*center)}")
    w(f"size = {v3(*size)}")
    w(f'material = ExtResource("{mat}")')
    w("")

W, F, C = "9_wall", "10_floor", "11_ceiling"
# Lobby
box("LobbyFloor", (0, -0.1, -5), (8.4, 0.2, 10.4), F)
box("LobbyCeiling", (0, 3.1, -5), (8.4, 0.2, 10.4), C)
box("LobbyWallLeft", (-4.1, 1.5, -5), (0.2, 3, 10), W)
box("LobbyWallRight", (4.1, 1.5, -5), (0.2, 3, 10), W)
box("LobbyWallBack", (0, 1.5, 0.1), (8.4, 3, 0.2), W)
box("LobbyWallFrontL", (-2.55, 1.5, -10.1), (3.1, 3, 0.2), W)
box("LobbyWallFrontR", (2.55, 1.5, -10.1), (3.1, 3, 0.2), W)
box("StairHeaderWall", (0, 4.5, -10.1), (2.4, 3, 0.2), W)
# Stairwell + upper hall
box("HallWallLeft", (-1.1, 3, -17.5), (0.2, 6, 15), W)
box("StairWallRight", (1.1, 3, -12.5), (0.2, 6, 5), W)
box("HallWallRightA", (1.1, 4.5, -17.5), (0.2, 3, 5), W)
box("HallWallRightB", (1.1, 4.5, -23), (0.2, 3, 4), W)
box("DoorLintel307", (1.1, 5.55, -20.5), (0.2, 0.9, 1), W)
box("HallWallEnd", (0, 4.5, -25.1), (2.4, 3, 0.2), W)
box("HallFloor", (0, 2.9, -20), (2.4, 0.2, 10), F)
box("HallCeiling", (0, 6.1, -17.5), (2.4, 0.2, 15.2), C)
# Apartment 307
box("AptFloor", (4.1, 2.9, -21), (6.2, 0.2, 8.2), F)
box("AptCeiling", (4.1, 6.1, -21), (6.2, 0.2, 8.2), C)
box("AptWallFar", (7.2, 4.5, -21), (0.2, 3, 8.4), W)
box("AptWallNorth", (4.1, 4.5, -16.9), (6, 3, 0.2), W)
box("AptWallSouth", (4.1, 4.5, -25.1), (6, 3, 0.2), W)

# Visible steps. Collision is ON and matches the geometry exactly; the ramp
# sits on top of their corners, so it is what the player actually rides on.
w('[node name="StairSteps" type="CSGCombiner3D" parent="."]')
w("use_collision = true")
w("")
steps, rise, run = STEPS, RISE, RUN
for i in range(steps):
    top = rise * (i + 1)
    box(f"Step{i:02d}", (0, top / 2, round(-10 - (i + 0.5) * run, 4)), (2, round(top, 3), round(run, 4)), F, parent="StairSteps")

# Ramp collider
mid_z = (RAMP_START[0] + RAMP_END[0]) / 2
mid_y = (RAMP_START[1] + RAMP_END[1]) / 2
nx, ny, nz = 0, math.cos(ramp_angle), math.sin(ramp_angle)  # surface normal
cy, cz = mid_y - ny * 0.1, mid_z - nz * 0.1
w('[node name="StairRamp" type="StaticBody3D" parent="." groups=["collision_proxy"]]')
w(f"position = {v3(0, round(cy, 4), round(cz, 4))}")
w(f"rotation = {v3(round(ramp_angle, 5), 0, 0)}")
w("")
w('[node name="CollisionShape3D" type="CollisionShape3D" parent="StairRamp"]')
w('shape = SubResource("Shape_ramp")')
w("")

# Furniture (apartment)
w('[node name="Furniture" type="CSGCombiner3D" parent="."]')
w("use_collision = true")
w("")
box("Bed", (5.9, 3.25, -23.3), (1.6, 0.5, 2.2), "12_prop", parent="Furniture")
box("Pillow", (5.9, 3.57, -24.1), (1.2, 0.14, 0.45), "12_prop", parent="Furniture")
box("SecurityDesk", (3, 0.45, -1.8), (0.6, 0.9, 1.6), "12_prop", parent="Furniture")
box("SecurityChair", (3.6, 0.25, -1.8), (0.45, 0.5, 0.45), "12_prop", parent="Furniture")

# Lights
def powered_light(name, pos, rng, energy, flicker, tube_name):
    w(f'[node name="{tube_name}" type="MeshInstance3D" parent="Lights"]')
    w(f"position = {v3(pos[0], pos[1] + 0.2, pos[2])}")
    w('mesh = SubResource("Mesh_tube")')
    w('material_override = SubResource("Mat_tube")')
    w("cast_shadow = 0")
    w("")
    w(f'[node name="{name}" type="OmniLight3D" parent="Lights" node_paths=PackedStringArray("lit_mesh")]')
    w(f"position = {v3(*pos)}")
    w("light_color = Color(0.88, 1, 0.86, 1)")
    w(f"light_energy = {energy:g}")
    w("shadow_enabled = true")
    w(f"omni_range = {rng:g}")
    w('script = ExtResource("8_light")')
    w(f"flicker = {'true' if flicker else 'false'}")
    w(f'lit_mesh = NodePath("../{tube_name}")')
    w("")

w('[node name="Lights" type="Node3D" parent="."]')
w("")
powered_light("LobbyLight", (0, 2.7, -5), 10, 2.2, True, "LobbyTube")
powered_light("HallLight", (0, 5.7, -19), 7, 1.0, False, "HallTube")

# Props
w('[node name="Door307" parent="." instance=ExtResource("3_door")]')
w(f"position = {v3(1.1, 3, -20)}")
w("locked = true")
w("breachable = true")
w("open_angle_degrees = -100.0")
w('breach_flag = &"door_307_breached"')
w('first_locked_lines = Array[ExtResource("7_line")]([SubResource("Line_locked_0")])')
w("")
w('[node name="Sign307" type="Label3D" parent="."]')
w(f"position = {v3(0.98, 5.45, -20.5)}")
w(f"rotation = {v3(0, -1.5708, 0)}")
w("pixel_size = 0.004")
w('text = "307"')
w("font_size = 64")
w("modulate = Color(0.8, 0.75, 0.6, 1)")
w("")
w('[node name="Radio" parent="." instance=ExtResource("4_radio")]')
w(f"position = {v3(3.4, 3, -19.2)}")
w(f"rotation = {v3(0, -2.08, 0)}")
w('switched_off_flag = &"radio_switched_off"')
w("")
w('[node name="Necklace" parent="." instance=ExtResource("5_necklace")]')
w(f"position = {v3(4.75, 3, -22.9)}")
w(f"rotation = {v3(0, 0.6, 0)}")
w('lines_after_inspect = Array[ExtResource("7_line")]([SubResource("Line_neck_0"), SubResource("Line_neck_1")])')
w("")

# Triggers
def trigger(name, pos, props):
    w(f'[node name="{name}" type="Area3D" parent="Triggers"]')
    w(f"position = {v3(*pos)}")
    w('script = ExtResource("6_trigger")')
    for p in props:
        w(p)
    w("")
    w(f'[node name="CollisionShape3D" type="CollisionShape3D" parent="Triggers/{name}"]')
    w(f'shape = SubResource("Shape_{name}")')
    w("")

def line_array(*keys):
    inner = ", ".join(f'SubResource("Line_{k}")' for k in keys)
    return f'lines = Array[ExtResource("7_line")]([{inner}])'

w('[node name="Triggers" type="Node3D" parent="."]')
w("")
trigger("PowerCut", (0, 1.25, -8.6), [
    'set_flags = Array[StringName]([&"power_out"])',
    line_array("cut_0", "cut_1", "cut_2"),
    'tutorial_prompt = "Press {flashlight} for your phone flashlight"',
    "tutorial_duration = 5.0",
])
trigger("Scream", (0, 1.4, -12), [
    'required_flags = Array[StringName]([&"power_out"])',
    'set_flags = Array[StringName]([&"heard_puja_scream", &"sprint_unlocked"])',
    'objective = "Get to apartment 307"',
    line_array("scream_0", "scream_1", "scream_2"),
    "interrupt_dialogue = true",
    "hold_player_during_lines = true",
    'tutorial_prompt = "Hold {sprint} to sprint"',
    "tutorial_duration = 5.0",
    "delay = 0.2",
])
trigger("DoorSounds", (0, 4.25, -19.2), [
    'required_flags = Array[StringName]([&"heard_puja_scream"])',
    'blocking_flags = Array[StringName]([&"door_307_breached"])',
    line_array("door_0"),
])

# Player + audio
w('[node name="Player" parent="." instance=ExtResource("2_player")]')
w(f"position = {v3(0, 0, -2)}")
w("")
w('[node name="PowerCutAudio" type="AudioStreamPlayer" parent="."]')
w('bus = &"SFX"')
w("")

open(out_path, "w", encoding="utf-8", newline="\n").write("\n".join(L))
print("wrote", out_path, len(L), "lines")
