"""Shared helpers for the Unreal side of the character build (run by
tools/unreal/ue.py). Import from a script with

    import sys, os; sys.path.insert(0, os.path.dirname(__file__)); import tlt_ue

- `args()`: the script's arguments (ue.py passes them as JSON in TLT_ARGS).
- `run_steps(generator)`: runs a generator across editor frames: yield
  nothing to wait one frame, a number to wait that many seconds. Shaders,
  textures and the MetaHuman preview assemble asynchronously, so work that
  renders must let the editor tick. The editor quits when the generator ends
  (exit code 1 if it raised).
- `CaptureRig`: a studio for looking at a character: key, fill and rim
  lights, a SceneCapture2D into a render target, PNG out.
"""
import json
import math
import os
import pathlib
import time
import traceback

import unreal

REPO = pathlib.Path(os.environ.get("TLT_REPO", pathlib.Path(__file__).resolve().parents[2]))
EXPORTS = REPO / "art_source" / "metahuman"


def args() -> list[str]:
    return json.loads(os.environ.get("TLT_ARGS", "[]"))


def option(name: str, default: str = "") -> str:
    """--name=value from the script's arguments."""
    prefix = f"--{name}="
    for arg in args():
        if arg.startswith(prefix):
            return arg[len(prefix):]
    return default


def log(message: str) -> None:
    unreal.log(f"[TLT] {message}")
    print(f"[TLT] {message}", flush=True)


class _Stepper:
    def __init__(self, generator, quit_when_done: bool):
        self.generator = generator
        self.quit_when_done = quit_when_done
        self.wait_until = 0.0
        self.failed = False
        self.busy = False      # editor calls (new_level, loads) can tick Slate inside a step
        self.done = False
        self.handle = unreal.register_slate_post_tick_callback(self._tick)

    def _finish(self) -> None:
        self.done = True
        unreal.unregister_slate_post_tick_callback(self.handle)
        if self.quit_when_done:
            if self.failed:
                os._exit(1)    # a clean quit would report success
            unreal.SystemLibrary.quit_editor()

    def _tick(self, _delta: float) -> None:
        if self.busy or self.done or time.time() < self.wait_until:
            return
        self.busy = True
        try:
            wait = next(self.generator)
        except StopIteration:
            log("steps done")
            self._finish()
            return
        except Exception:  # noqa: BLE001 - report every failure, then stop
            log("FAILED\n" + traceback.format_exc())
            self.failed = True
            self._finish()
            return
        finally:
            self.busy = False
        if isinstance(wait, (int, float)):
            self.wait_until = time.time() + float(wait)


def run_steps(generator, quit_when_done: bool = True) -> None:
    """Keeps a reference so the callback outlives the script. -ExecutePythonScript
    quits the editor on the next frame after the script returns unless the
    script asks to be kept alive (EditorPythonExecuter.cpp)."""
    global _CURRENT
    unreal.EditorPythonScripting.set_keep_python_script_alive(True)
    _CURRENT = _Stepper(generator, quit_when_done)


_CURRENT = None


def editor_world():
    return unreal.get_editor_subsystem(unreal.UnrealEditorSubsystem).get_editor_world()


def rotator(pitch: float = 0.0, yaw: float = 0.0, roll: float = 0.0) -> unreal.Rotator:
    """unreal.Rotator's positional order is (roll, pitch, yaw): always use this."""
    return unreal.Rotator(roll=roll, pitch=pitch, yaw=yaw)


def spawn(actor_class, location=(0, 0, 0), rotation=(0, 0, 0)):
    """rotation: (pitch, yaw, roll) in degrees."""
    actors = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
    return actors.spawn_actor_from_class(
        actor_class, unreal.Vector(*location), rotator(*rotation), transient=True)


def look_at_rotation(eye, target) -> unreal.Rotator:
    return unreal.MathLibrary.find_look_at_rotation(unreal.Vector(*eye), unreal.Vector(*target))


EXPOSURE_BIAS = -0.5    # with the default level's sun gone (clear_level)


def clear_level() -> None:
    """Removes what the editor's default level brings (sun, sky, fog, floor):
    the capture rig's lights are the only light."""
    actors = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
    for actor in actors.get_all_level_actors():
        name = actor.get_class().get_name()
        if name not in ("WorldSettings", "Brush", "DefaultPhysicsVolume", "WorldDataLayers", "WorldPartitionMiniMap"):
            actor.destroy_actor()


class CaptureRig:
    """Key, fill and rim lights round the origin, and a scene capture.

    UE units are centimetres, Z up. Lights are placed for a figure standing
    at the origin facing +X; `aim(eye, target)` places the camera."""

    def __init__(self, width: int = 1024, height: int = 1024, fov: float = 30.0):
        world = editor_world()
        clear_level()
        self.target = unreal.RenderingLibrary.create_render_target2d(
            world, width, height, unreal.TextureRenderTargetFormat.RTF_RGBA8_SRGB,
            unreal.LinearColor(0.18, 0.18, 0.19, 1.0))
        self.camera = spawn(unreal.SceneCapture2D)
        capture = self.camera.capture_component2d
        capture.texture_target = self.target
        capture.capture_source = unreal.SceneCaptureSource.SCS_FINAL_TONE_CURVE_HDR
        capture.fov_angle = fov
        capture.capture_every_frame = False
        capture.capture_on_movement = False
        settings = capture.post_process_settings
        settings.override_auto_exposure_method = True
        settings.auto_exposure_method = unreal.AutoExposureMethod.AEM_MANUAL
        settings.override_auto_exposure_bias = True
        settings.auto_exposure_bias = EXPOSURE_BIAS
        settings.override_auto_exposure_apply_physical_camera_exposure = True
        settings.auto_exposure_apply_physical_camera_exposure = False
        capture.post_process_settings = settings
        self.lights = []
        self._light(unreal.DirectionalLight, (0, 0, 0), (-35, -150, 0), 1.2, (1.0, 0.96, 0.9))     # key: from front left (yaw -150 points it back at +X's left), 35 degrees down
        self._point((140, -120, 150), 120.0, (0.85, 0.9, 1.0))                                      # fill, front, the other side from the key
        self._point((-120, -60, 190), 260.0, (1.0, 1.0, 1.0))                                       # rim, behind
        sky = spawn(unreal.SkyLight)
        sky.light_component.set_editor_property("source_type", unreal.SkyLightSourceType.SLS_SPECIFIED_CUBEMAP)
        sky.light_component.set_intensity(0.15)
        self.lights.append(sky)
        # A grey card behind the subject, moved with the camera (aim): skin
        # tones read against grey, not against black or a sky.
        self.backdrop = spawn(unreal.StaticMeshActor)
        self.backdrop.static_mesh_component.set_static_mesh(unreal.load_asset("/Engine/BasicShapes/Plane.Plane"))
        self.backdrop.set_actor_scale3d(unreal.Vector(30.0, 30.0, 1.0))
        self.lights.append(self.backdrop)

    def _light(self, cls, location, rotation, intensity, colour):
        light = spawn(cls, location, rotation)
        light.light_component.set_intensity(intensity)
        light.light_component.set_light_color(unreal.LinearColor(*colour, 1.0))
        self.lights.append(light)
        return light

    def _point(self, location, intensity, colour):
        light = self._light(unreal.PointLight, location, (0, 0, 0), intensity, colour)
        light.light_component.set_attenuation_radius(1000.0)
        return light

    def aim(self, eye, target, fov: float | None = None) -> None:
        self.camera.set_actor_location_and_rotation(
            unreal.Vector(*eye), look_at_rotation(eye, target), False, True)
        # The card 3 m behind the target, square to the line of sight (a
        # plane's normal is its +Z: pitch it up to face the camera).
        e, t = unreal.Vector(*eye), unreal.Vector(*target)
        d = t - e
        d.normalize()
        behind = t + d * 300.0
        look = look_at_rotation(target, eye)
        # +Z (the plane's face) turned to the camera: pitch -90 takes +Z to +X.
        self.backdrop.set_actor_location_and_rotation(
            behind, rotator(look.pitch - 90.0, look.yaw), False, True)
        if fov is not None:
            self.camera.capture_component2d.fov_angle = fov

    def shoot(self, folder: pathlib.Path, name: str) -> pathlib.Path:
        folder.mkdir(parents=True, exist_ok=True)
        self.camera.capture_component2d.capture_scene()
        unreal.RenderingLibrary.export_render_target(editor_world(), self.target, str(folder), name)
        return folder / name

    def destroy(self) -> None:
        for actor in [self.camera, *self.lights]:
            actor.destroy_actor()


def socket_location(actor, socket: str):
    for component in actor.get_components_by_class(unreal.SkeletalMeshComponent):
        if component.does_socket_exist(socket):
            return component.get_socket_location(socket)
    return None


def face_forward(actor) -> unreal.Vector:
    """Turns a spawned MetaHuman to face +X (the capture rig's lights are
    placed for that) and returns the point between its eyes. The facing is
    measured: from the head joint to the eyes, flattened."""
    head = socket_location(actor, "head")
    left = socket_location(actor, "FACIAL_L_Eye")
    right = socket_location(actor, "FACIAL_R_Eye")
    if head is None or left is None or right is None:
        raise RuntimeError(f"{actor.get_name()}: head or eye joints missing")
    eyes = (left + right) * 0.5
    forward = eyes - head
    yaw = math.degrees(math.atan2(forward.y, forward.x))
    if abs(yaw) > 0.5:
        actor.set_actor_rotation(rotator(0.0, actor.get_actor_rotation().yaw - yaw), False)
        left = socket_location(actor, "FACIAL_L_Eye")
        right = socket_location(actor, "FACIAL_R_Eye")
        eyes = (left + right) * 0.5
    return eyes
