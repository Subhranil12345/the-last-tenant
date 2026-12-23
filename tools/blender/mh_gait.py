"""Gaits keyed from paths, not from motion capture: the Occupant's limp and
its lurking stance (owner, 21 Dec 2026: "the Ghost in Black ... is walking
quite effortlessly. It should walk sluggishly ... drag one of its legs ...
walk in a creepy manner").

A gait is where the feet and the pelvis are over one cycle, in the figure's
own space (it faces -Y, +X is its left, feet on z = 0), while the game moves
the figure along at a steady speed: a planted foot slides back at exactly that
speed, so on the floor it stays put. Each frame the pelvis is placed and
turned, the spine bent, each leg solved to its foot (two bones, the knee
toward a pole, the knee kept a hinge), the foot laid at its angle with its
toes, the arms hung, and every bone keyed.

Its run and its crawl (owner, 23 Dec 2026: "the footsteps of the ghost does not go
well it does not crawl if i crawl through the wrong vent make it crawl"): the run was
a jogger's, captured at 5.6 m/s and moved at 3, so its feet skated. Now both are
its own: the run a limp at speed, thrown from the good leg onto the stiff one, bent
over, an arm out for him; the crawl low enough for an air duct (CRAWL_TALL,
CRAWL_WIDE), on long hands with its elbows up past its back, the bad leg dragged.
The game draws its arms out longer (props/occupant/elongate.gd), so the crawl's
hands are solved for arms that long (DRAWN).

The limp: its right leg is the bad one, stiff and turned in. The left steps
out, long and quick, and the body falls onto it; then the right is hauled up
after it on its toes, scraping, in two pulls, the right hip hitched to clear
it, the trunk leaning over the good leg; the heel drops, and again. The arms
hang and swing only as the lurches throw them. The game moves it at
LIMP_SPEED (props/occupant/occupant.gd WALK_SPEED: change both).
"""
import math
from dataclasses import dataclass

import bpy
from mathutils import Matrix, Quaternion, Vector

import camcorder_grip as cg
import mh_kit as mk
import mpfb_kit as mh

X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
FORWARD = Vector((0, -1, 0))
FPS = 30

# The limp: one cycle is a step of the good leg and a drag of the bad one.
LIMP_FRAMES = 33                       # 1.1 s
LIMP_STRIDE = 0.70                     # metres a cycle
LIMP_SPEED = LIMP_STRIDE * FPS / LIMP_FRAMES   # 0.636 m/s (a third of its old walk's 1.90)
# The run: one cycle is a bound off the good leg and a vault over the bad one.
RUN_FRAMES = 17                        # 0.567 s
RUN_STRIDE = 1.70
RUN_SPEED = RUN_STRIDE * FPS / RUN_FRAMES      # 3.0 m/s (Occupant.RUN_SPEED)
# The crawl: each hand and each leg once.
CRAWL_FRAMES = 32                      # 1.07 s
CRAWL_STRIDE = 0.96
CRAWL_SPEED = CRAWL_STRIDE * FPS / CRAWL_FRAMES   # 0.9 m/s (Occupant.CRAWL_SPEED)
CRAWL_TALL, CRAWL_WIDE = 0.66, 0.74    # it must fit (a duct is 0.72 by 0.80 inside)
# Elongate's stretch of the upper arm and the forearm (elongate.gd: change both).
DRAWN = (1.14, 1.24)
# The lurking stance: three seconds, two laboured breaths and a jolt.
LURK_FRAMES = 90

# How far each leg may reach, of its full length: the bad leg nearly locked,
# the good one easier at the knee.
REACH = {"l": 0.99, "r": 0.997}


@dataclass
class Foot:
    """Where a foot is, from its rest place: the ball of the foot `f` metres
    forward (along -Y) and `x` to its left (+X), `z` up; the heel raised by
    `pitch` degrees about the ball; the toe turned `yaw` degrees toward +X;
    the toes bent `toes` degrees down from flat."""
    f: float = 0.0
    x: float = 0.0
    z: float = 0.0
    pitch: float = 0.0
    yaw: float = 0.0
    toes: float = 0.0


@dataclass
class Pelvis:
    """The pelvis from its rest place (metres: f forward, x to its left, dz
    up) and turned (degrees: pitch its top forward, roll its right hip up,
    yaw its front toward its left)."""
    f: float = 0.0
    x: float = 0.0
    dz: float = 0.0
    pitch: float = 0.0
    roll: float = 0.0
    yaw: float = 0.0


# --- Curves ------------------------------------------------------------------------

def smooth(u: float, a: float, b: float) -> float:
    """0 before a, 1 after b, eased between."""
    if b <= a:
        return 0.0 if u < a else 1.0
    s = min(max((u - a) / (b - a), 0.0), 1.0)
    return s * s * (3.0 - 2.0 * s)


def ramp(u: float, a: float, b: float) -> float:
    """0 before a, 1 after b, straight between."""
    return min(max((u - a) / (b - a), 0.0), 1.0) if b > a else float(u >= a)


def eased(u: float, points: list[tuple[float, float]]) -> float:
    """Eased from point to point (u, value), held before the first and after
    the last: each point is a stop (a lurch, not a glide)."""
    if u <= points[0][0]:
        return points[0][1]
    for (u0, v0), (u1, v1) in zip(points, points[1:]):
        if u <= u1:
            return v0 + (v1 - v0) * smooth(u, u0, u1)
    return points[-1][1]


def looped(u: float, points: list[tuple[float, float]]) -> float:
    """A smooth closed curve through (u, value) points in [0, 1): the value at
    1 is the value at 0 (cubic Hermite, tangents from the neighbours)."""
    n = len(points)
    us = [p[0] for p in points]
    vs = [p[1] for p in points]
    u = u % 1.0

    def at(i: int) -> tuple[float, float]:
        k, wrap = divmod(i, n)
        return us[wrap] + k, vs[wrap]

    i = max(j for j in range(n) if us[j] <= u) if u >= us[0] else -1
    u0, v0 = at(i)
    u1, v1 = at(i + 1)
    um, vm = at(i - 1)
    u2, v2 = at(i + 2)
    m0 = (v1 - vm) / (u1 - um)
    m1 = (v2 - v0) / (u2 - u0)
    h = u1 - u0
    t = (u - u0) / h
    t2, t3 = t * t, t * t * t
    return ((2 * t3 - 3 * t2 + 1) * v0 + (t3 - 2 * t2 + t) * h * m0
            + (-2 * t3 + 3 * t2) * v1 + (t3 - t2) * h * m1)


def bump(u: float, centre: float, width: float) -> float:
    """1 at centre, falling to 0 a width either side (a cosine hump, wrapped)."""
    d = abs(((u - centre + 0.5) % 1.0) - 0.5)
    return 0.5 * (1.0 + math.cos(math.pi * d / width)) if d < width else 0.0


# --- Bones -------------------------------------------------------------------------

def _basis(along: Vector, front: Vector) -> Matrix:
    """An orthonormal frame (columns: side, along, front), front squared to along."""
    a = along.normalized()
    f = (front - a * front.dot(a)).normalized()
    return Matrix((a.cross(f), a, f)).transposed()


def _rot(axis: Vector, degrees: float) -> Matrix:
    return Quaternion(axis, math.radians(degrees)).to_matrix()


class Body:
    """The rig measured at rest: what the gaits need of it."""

    def __init__(self, rig: bpy.types.Object):
        self.rig = rig
        mk.clear_pose(rig)
        pose = rig.pose.bones
        self.rest = {pb.name: pb.matrix.copy() for pb in pose}
        self.front = {}                 # bone -> the knee's front (-Y at rest) in the bone's own axes
        for side in "lr":
            for b in ("thigh", "calf"):
                n = f"{b}_{side}"
                self.front[n] = self.rest[n].to_3x3().normalized().inverted() @ FORWARD
        self.pelvis = pose["pelvis"].head.copy()
        self.hip = {s: pose[f"thigh_{s}"].head.copy() for s in "lr"}
        self.knee = {s: pose[f"calf_{s}"].head.copy() for s in "lr"}
        self.ankle = {s: pose[f"foot_{s}"].head.copy() for s in "lr"}
        self.ball = {s: pose[f"ball_{s}"].head.copy() for s in "lr"}
        self.thigh = {s: (self.knee[s] - self.hip[s]).length for s in "lr"}
        self.shin = {s: (self.ankle[s] - self.knee[s]).length for s in "lr"}
        # Its arms: the elbow's outside (where it points) in each bone's own axes, and
        # its lengths as the game draws them.
        self.shoulder = {s: pose[f"upperarm_{s}"].head.copy() for s in "lr"}
        self.wrist = {s: pose[f"hand_{s}"].head.copy() for s in "lr"}
        self.upper, self.fore, self.elbow_out = {}, {}, {}
        for side in "lr":
            elbow = pose[f"lowerarm_{side}"].head.copy()
            a, b = elbow - self.shoulder[side], self.wrist[side] - elbow
            self.upper[side], self.fore[side] = a.length * DRAWN[0], b.length * DRAWN[1]
            along = (self.wrist[side] - self.shoulder[side]).normalized()
            out = (a - along * a.dot(along)).normalized()
            for b in ("upperarm", "lowerarm"):
                n = f"{b}_{side}"
                self.elbow_out[n] = self.rest[n].to_3x3().normalized().inverted() @ out
        self.missed = 0.0               # the worst a solved ankle fell short of its mark (m)

    def update(self) -> None:
        bpy.context.view_layer.update()

    def _turn(self, bone: str, centre: Vector, r3: Matrix) -> None:
        pb = self.rig.pose.bones[bone]
        pb.matrix = Matrix.Translation(centre) @ r3.to_4x4() @ Matrix.Translation(-centre) @ pb.matrix
        self.update()

    def _turned(self, bone: str) -> Matrix:
        """How far a bone is turned from rest (armature axes)."""
        pb = self.rig.pose.bones[bone]
        return pb.matrix.to_3x3().normalized() @ self.rest[bone].to_3x3().normalized().inverted()

    def set_pelvis(self, p: Pelvis) -> None:
        q = _rot(Z, p.yaw) @ _rot(Y, p.roll) @ _rot(X, p.pitch)
        move = Vector((p.x, -p.f, p.dz))
        self.rig.pose.bones["pelvis"].matrix = Matrix.Translation(self.pelvis + move) @ q.to_4x4() \
            @ Matrix.Translation(-self.pelvis) @ self.rest["pelvis"]
        self.update()

    def hip_after(self, p: Pelvis, side: str) -> Vector:
        """Where a hip joint would be with the pelvis placed so (no posing)."""
        q = _rot(Z, p.yaw) @ _rot(Y, p.roll) @ _rot(X, p.pitch)
        return self.pelvis + Vector((p.x, -p.f, p.dz)) + q @ (self.hip[side] - self.pelvis)

    def foot_turn(self, foot: Foot) -> Matrix:
        return _rot(Z, foot.yaw) @ _rot(X, foot.pitch)

    def ankle_at(self, side: str, foot: Foot) -> Vector:
        """Where the ankle must be for the foot to lie so."""
        ball = self.ball[side] + Vector((foot.x, -foot.f, foot.z))
        return ball + self.foot_turn(foot) @ (self.ankle[side] - self.ball[side])

    def highest_pelvis(self, p: Pelvis, side: str, foot: Foot) -> float:
        """The highest dz at which the leg still reaches its foot."""
        hip = self.hip_after(Pelvis(p.f, p.x, 0.0, p.pitch, p.roll, p.yaw), side)
        ankle = self.ankle_at(side, foot)
        reach = (self.thigh[side] + self.shin[side]) * REACH[side]
        flat = Vector((hip.x - ankle.x, hip.y - ankle.y)).length
        if flat >= reach:
            return -1.0
        return ankle.z + math.sqrt(reach * reach - flat * flat) - hip.z

    def stiff(self, side: str, foot: Foot, most: float) -> Foot:
        """The foot with its heel raised just enough (up to `most` degrees)
        for the leg to reach it straight from the hip where it is now: a
        stiff leg left behind goes up onto its toes, and comes down flat as
        it is brought under the hip."""
        hip = self.rig.pose.bones[f"thigh_{side}"].head.copy()
        reach = (self.thigh[side] + self.shin[side]) * REACH[side]

        def at(pitch: float) -> Foot:          # foot.z is its lift fully on its toes
            return Foot(foot.f, foot.x, foot.z * pitch / most, pitch, foot.yaw, foot.toes)

        def gap(pitch: float) -> float:
            return (self.ankle_at(side, at(pitch)) - hip).length - reach

        lo, hi = 0.0, most
        if gap(lo) <= 0.0:
            return at(0.0)
        for _ in range(30):
            mid = 0.5 * (lo + hi)
            lo, hi = (mid, hi) if gap(mid) > 0.0 else (lo, mid)
        return at(hi)

    def set_leg(self, side: str, foot: Foot, pole: Vector) -> None:
        pose = self.rig.pose.bones
        thigh, calf, ankle_bone = f"thigh_{side}", f"calf_{side}", f"foot_{side}"
        target = self.ankle_at(side, foot)
        hip = pose[thigh].head.copy()
        l1, l2 = self.thigh[side], self.shin[side]
        d = target - hip
        dist = min(max(d.length, abs(l1 - l2) + 1e-4), (l1 + l2) * 0.99995)
        u = d.normalized()
        p = (pole - u * pole.dot(u)).normalized()
        cos_a = max(-1.0, min(1.0, (l1 * l1 + dist * dist - l2 * l2) / (2.0 * l1 * dist)))
        a = math.acos(cos_a)
        knee = hip + u * (l1 * math.cos(a)) + p * (l1 * math.sin(a))
        ankle = hip + u * dist
        now = _basis(pose[calf].head - hip, pose[thigh].matrix.to_3x3().normalized() @ self.front[thigh])
        self._turn(thigh, hip, _basis(knee - hip, p) @ now.transposed())
        at_knee = pose[calf].head.copy()
        now = _basis(pose[ankle_bone].head - at_knee, pose[calf].matrix.to_3x3().normalized() @ self.front[calf])
        self._turn(calf, at_knee, _basis(ankle - at_knee, p) @ now.transposed())
        self.missed = max(self.missed, (pose[ankle_bone].head - target).length)
        # The foot at its angle, then the toes.
        self._turn(ankle_bone, pose[ankle_bone].head.copy(),
                   self.foot_turn(foot) @ self._turned(ankle_bone).inverted())
        ball = f"ball_{side}"
        toes = _rot(Z, foot.yaw) @ _rot(X, foot.toes)
        self._turn(ball, pose[ball].head.copy(), toes @ self._turned(ball).inverted())

    def bend(self, bone: str, axis: Vector, degrees: float) -> None:
        if abs(degrees) > 1e-4:
            mh.turn(self.rig, bone, tuple(axis), degrees)

    def hang_arm(self, side: str, swing: float, out: float, elbow: float, curl: float) -> None:
        """The arm hanging from the shoulder, swung `swing` (m per m down: +
        back) and `out` (+ away from the body), the elbow bent `elbow`."""
        sign = 1.0 if side == "l" else -1.0
        upper = Vector((sign * out, swing, -1.0))
        cg.aim(self.rig, f"upperarm_{side}", upper)
        lower = _rot(X, -elbow) @ upper.normalized()      # the forearm forward of the upper arm
        cg.aim(self.rig, f"lowerarm_{side}", lower)
        cg.aim(self.rig, f"hand_{side}", lower + Vector((0.0, 0.05, -0.1)))
        cg.relax_hand(self.rig, side, curl)


    def set_arm(self, side: str, wrist: Vector, pole: Vector, along: Vector, palm: Vector) -> None:
        """The arm solved so that, drawn out as the game draws it, its wrist is at
        `wrist`, the elbow toward `pole`; the hand laid with its fingers `along` and
        its palm toward `palm`."""
        pose = self.rig.pose.bones
        upper, fore, hand = f"upperarm_{side}", f"lowerarm_{side}", f"hand_{side}"
        at = pose[upper].head.copy()
        l1, l2 = self.upper[side], self.fore[side]
        d = wrist - at
        dist = min(max(d.length, abs(l1 - l2) + 1e-3), (l1 + l2) * 0.9995)
        u = d.normalized()
        p = (pole - u * pole.dot(u)).normalized()
        a = math.acos(max(-1.0, min(1.0, (l1 * l1 + dist * dist - l2 * l2) / (2.0 * l1 * dist))))
        elbow = at + u * (l1 * math.cos(a)) + p * (l1 * math.sin(a))
        now = _basis(pose[fore].head - at, pose[upper].matrix.to_3x3().normalized() @ self.elbow_out[upper])
        self._turn(upper, at, _basis(elbow - at, p) @ now.transposed())
        joint = pose[fore].head.copy()
        now = _basis(pose[hand].head - joint, pose[fore].matrix.to_3x3().normalized() @ self.elbow_out[fore])
        self._turn(fore, joint, _basis(at + u * dist - elbow, p) @ now.transposed())
        self.missed_hand = max(getattr(self, "missed_hand", 0.0), d.length - dist)
        n, f = cg.palm_normal(self.rig, side)
        self._turn(hand, pose[hand].head.copy(), _basis(along, palm) @ _basis(f, n).transposed())


def key_cycle(body: Body, name: str, frames: int, pose_at) -> bpy.types.Action:
    """Action `name`, frames 0..frames, pose_at(body, u) for u in 0..1 (the
    last frame is the first again, so it loops)."""
    rig = body.rig
    rig.animation_data_create()
    action = bpy.data.actions.new(name)
    rig.animation_data.action = action
    for i in range(frames + 1):
        mk.clear_pose(rig)
        pose_at(body, (i % frames) / frames)
        for pb in rig.pose.bones:
            pb.rotation_mode = "QUATERNION"
            pb.keyframe_insert("rotation_quaternion", frame=i)
            pb.keyframe_insert("location", frame=i)
    return action


# --- The limp ----------------------------------------------------------------------

BACK = 0.06          # the bad foot stands this far behind the good one
STEP = (0.02, 0.30)  # the good leg's swing
DRAG = (0.45, 0.92)  # the bad foot hauled forward on its toes
ON_TOES = 65.0       # the most its heel goes up (left far behind)


def limp_feet(u: float) -> tuple[Foot, Foot]:
    """(left, right) at u, root space: the root moves LIMP_STRIDE a cycle."""
    travel = LIMP_STRIDE * u
    # The good (left) foot: heel off, a long quick step, down flat.
    s = ramp(u, *STEP)
    left = Foot(f=LIMP_STRIDE * smooth(u, *STEP) - travel,
                x=-0.01 * math.sin(math.pi * s),
                z=0.11 * math.sin(math.pi * s) ** 0.8 if 0.0 < s < 1.0 else 0.0,
                pitch=eased(u, [(0.0, 0.0), (0.08, 22.0), (0.2, -6.0), (STEP[1], 0.0)]),
                yaw=8.0)
    # The bad (right) foot: planted, turned in; up onto its toes; hauled in
    # two pulls with a hitch between, swung out round the good leg; the heel
    # comes down.
    d = ramp(u, *DRAG)
    pulled = 0.6 * smooth(d, 0.0, 0.42) + 0.4 * smooth(d, 0.58, 1.0)
    right = Foot(f=-BACK + LIMP_STRIDE * pulled - travel,
                 x=-0.05 * math.sin(math.pi * d),
                 z=0.006,                           # on its toes the ball's pad, rolled under, would go 5 mm in
                 pitch=ON_TOES,                     # at most: limp_pose raises it just enough (Body.stiff)
                 yaw=eased(u, [(0.40, 14.0), (DRAG[0], 22.0), (DRAG[1], 26.0), (1.0, 14.0)]),
                 toes=-6.0 * bump(u, 0.7, 0.3))     # the toes take its weight, bent back
    return left, right


def limp_pose(body: Body, u: float) -> None:
    left, right = limp_feet(u)
    # The pelvis: it vaults over the stiff leg, falls onto the good one, and
    # labours forward over it while the bad one is hauled.
    p = Pelvis(f=looped(u, [(0.0, -0.03), (0.30, 0.085), (0.42, 0.10), (0.90, 0.02)]),
               x=looped(u, [(0.0, -0.02), (0.2, -0.035), (0.36, 0.01), (0.62, 0.045), (0.86, 0.03)]),
               pitch=7.0 + 5.0 * bump(u, 0.34, 0.16),
               roll=looped(u, [(0.0, 3.0), (0.2, 6.0), (0.36, 2.0), (0.62, 11.0), (0.86, 7.0)]),
               yaw=looped(u, [(0.0, 4.0), (0.3, -8.0), (0.6, -3.0), (0.9, 5.0)]))
    want = looped(u, [(0.0, -0.008), (0.18, 0.0), (0.34, -0.05), (0.46, -0.03), (0.7, 0.0), (0.9, -0.004)])
    # No lower than it wants, no higher than both legs reach (the swinging
    # foot is up, so it is the easier: no jump as it lands).
    p.dz = min(want, body.highest_pelvis(p, "l", left), body.highest_pelvis(p, "r", right))
    body.set_pelvis(p)
    right = body.stiff("r", right, ON_TOES)
    # The trunk bent over, thrown forward as it falls onto the good leg,
    # leaning over the good leg while the bad one is hauled; the shoulders
    # turned against the hips.
    lurch = bump(u, 0.36, 0.14)
    body.bend("spine_01", X, 3.0)
    body.bend("spine_03", X, 5.0 + 6.0 * lurch)
    body.bend("spine_05", X, 7.0 + 3.0 * lurch)
    body.bend("spine_03", Y, looped(u, [(0.0, -2.0), (0.3, -1.0), (0.65, 5.0), (0.9, 2.0)]))
    body.bend("spine_04", Z, -0.7 * p.yaw)
    # Its legs: the knees forward and a little out.
    body.set_leg("l", left, Vector((0.25, -1.0, 0.0)))
    body.set_leg("r", right, Vector((-0.35, -1.0, 0.0)))
    # The arms hang and are thrown: the good side's swings against the step,
    # the bad side's hangs dead and lags.
    body.hang_arm("l", -0.12 + 0.16 * math.cos(2 * math.pi * (u - 0.32)), 0.16, 10.0, 1.3)
    body.hang_arm("r", -0.20 + 0.07 * math.cos(2 * math.pi * (u - 0.5)), 0.08, 18.0, 1.6)
    # Its head hung, nodding late as it falls.
    body.bend("neck_01", X, 10.0 + 6.0 * bump(u, 0.42, 0.14))
    body.bend("head", X, 6.0)


def _measured(rig: bpy.types.Object) -> Body:
    """The rig at rest, no action on it (an action would put its pose back)."""
    if rig.animation_data:
        rig.animation_data.action = None
    return Body(rig)


def limp(rig: bpy.types.Object, name: str = "Walk-loop") -> bpy.types.Action:
    body = _measured(rig)
    action = key_cycle(body, name, LIMP_FRAMES, limp_pose)
    assert body.missed < 0.004, f"a foot missed its mark by {body.missed * 1000:.1f} mm"
    return action


# --- The run -----------------------------------------------------------------------

RUN_GOOD = (0.0, 0.34)       # the good (left) foot on the floor
RUN_BAD = (0.58, 0.82)       # the bad one: stiff, late, and off it as soon as it can be


def _stride_foot(u: float, on: tuple[float, float], land: float, swing: list[tuple[float, float, float]]) -> tuple[float, float, float]:
    """(f, z, 0..1 through its time on the floor, or -1 in the air) of a foot down
    from on[0] to on[1], landing `land` ahead; in the air through swing's points
    (0..1 of the swing: f, z)."""
    v = (u - on[0]) % 1.0
    held = on[1] - on[0]
    if v <= held:
        return land - RUN_STRIDE * v, 0.0, v / held
    s = (v - held) / (1.0 - held)
    off = land - RUN_STRIDE * held
    points = [(0.0, off, 0.0), *swing, (1.0, land, 0.0)]
    for (a, fa, za), (b, fb, zb) in zip(points, points[1:]):
        if s <= b:
            k = smooth(s, a, b)
            return fa + (fb - fa) * k, za + (zb - za) * k, -1.0
    return land, 0.0, -1.0


def run_pose(body: Body, u: float) -> None:
    lf, lz, ls = _stride_foot(u, RUN_GOOD, 0.27, [(0.30, -0.46, 0.30), (0.62, 0.05, 0.26), (0.90, 0.36, 0.09)])
    rf, rz, rs = _stride_foot(u, RUN_BAD, 0.16, [(0.35, -0.36, 0.07), (0.70, -0.02, 0.05), (0.92, 0.20, 0.05)])
    left = Foot(f=lf, x=-0.02, z=lz, yaw=6.0,
                pitch=eased(ls, [(0.0, 0.0), (0.55, 4.0), (1.0, 46.0)]) if ls >= 0.0
                else eased((u - RUN_GOOD[1]) / (1.0 - RUN_GOOD[1]), [(0.0, 46.0), (0.3, 78.0), (0.65, 30.0), (0.9, -6.0), (1.0, 0.0)]))
    right = Foot(f=rf, x=-0.02 - 0.07 * bump(u, 0.12, 0.3), z=rz, yaw=-20.0,
                 pitch=eased(rs, [(0.0, 14.0), (0.25, 4.0), (0.6, 10.0), (1.0, 40.0)]) if rs >= 0.0
                 else eased(((u - RUN_BAD[1]) % 1.0) / (1.0 - RUN_BAD[1] + RUN_BAD[0]), [(0.0, 40.0), (0.4, 48.0), (0.8, 30.0), (1.0, 14.0)]))
    # The pelvis: down and deep onto the good leg, thrown up off it, a hard short
    # vault over the stiff one, the hip hitched to swing it through.
    p = Pelvis(f=0.02 + 0.03 * math.sin(2 * math.pi * (u - 0.1)),
               x=looped(u, [(0.0, 0.01), (0.17, 0.045), (0.46, 0.0), (0.70, -0.035), (0.90, 0.0)]),
               pitch=20.0 + 5.0 * bump(u, 0.70, 0.2),
               roll=looped(u, [(0.0, 5.0), (0.2, 12.0), (0.48, 2.0), (0.70, -5.0), (0.90, 3.0)]),
               yaw=looped(u, [(0.0, -11.0), (0.25, 2.0), (0.57, 9.0), (0.80, -3.0)]))
    want = looped(u, [(0.0, -0.075), (0.15, -0.135), (0.32, -0.07), (0.45, -0.03), (0.60, -0.06), (0.71, -0.08), (0.86, -0.055), (0.94, -0.06)])
    down = [(s, f) for s, f, on in (("l", left, ls), ("r", right, rs)) if on >= 0.0]
    p.dz = min([want] + [body.highest_pelvis(p, s, f) for s, f in down])
    body.set_pelvis(p)
    # In the air a foot goes no further than its leg does.
    for side, foot, on in (("l", left, ls), ("r", right, rs)):
        if on < 0.0:
            hip = body.rig.pose.bones[f"thigh_{side}"].head
            reach = (body.thigh[side] + body.shin[side]) * 0.985
            for _ in range(40):
                if (body.ankle_at(side, foot) - hip).length <= reach:
                    break
                foot.z += 0.01
                foot.f *= 0.97
    # Bent double over its run, falling to the bad side each time it lands on it.
    fall = bump(u, 0.70, 0.22)
    body.bend("spine_01", X, 6.0)
    body.bend("spine_03", X, 9.0 + 6.0 * fall)
    body.bend("spine_05", X, 8.0 + 3.0 * bump(u, 0.12, 0.2))
    body.bend("spine_03", Y, looped(u, [(0.0, 2.0), (0.2, 6.0), (0.48, 0.0), (0.70, -10.0), (0.90, -2.0)]))
    body.bend("spine_04", Z, -1.1 * p.yaw)
    body.set_leg("l", left, Vector((0.18, -1.0, 0.1)))
    body.set_leg("r", right, Vector((-0.30, -1.0, 0.0)))
    # The good arm is out for him, clawing at each stride; the other is flung.
    claw = math.sin(2 * math.pi * (u - 0.35))
    cg.aim(body.rig, "upperarm_l", (0.34, -0.88, -0.36 + 0.16 * claw))
    cg.aim(body.rig, "lowerarm_l", (0.02, -0.95, 0.10 + 0.22 * claw))
    cg.aim(body.rig, "hand_l", (-0.04, -0.93, -0.22 - 0.30 * claw))
    cg.relax_hand(body.rig, "l", 1.2 + 0.9 * claw)
    swing = math.cos(2 * math.pi * (u - 0.12))
    cg.aim(body.rig, "upperarm_r", (-0.34, 0.42 + 0.30 * swing, -0.84))
    lower = _rot(X, -28.0 - 14.0 * swing) @ Vector((-0.24, 0.42 + 0.30 * swing, -0.84)).normalized()
    cg.aim(body.rig, "lowerarm_r", lower)
    cg.aim(body.rig, "hand_r", lower + Vector((0.0, 0.25 * swing, -0.1)))
    cg.relax_hand(body.rig, "r", 1.7)
    # Its head comes up out of the stoop, on him.
    body.bend("neck_01", X, -22.0 - 5.0 * fall)
    body.bend("head", X, -20.0)


def run(rig: bpy.types.Object, name: str = "Run-loop") -> bpy.types.Action:
    body = _measured(rig)
    action = key_cycle(body, name, RUN_FRAMES, run_pose)
    assert body.missed < 0.004, f"a foot missed its mark by {body.missed * 1000:.1f} mm"
    return action


# --- The crawl ---------------------------------------------------------------------

# When each comes down, and how long it bears its weight (of a cycle).
CRAWL_HANDS = {"l": 0.0, "r": 0.5}
CRAWL_KNEE = 0.56            # the good leg, with the far hand
CRAWL_HELD = 0.66
CRAWL_HIPS = 0.31            # its hips over the metal
PALM = 0.045                 # the wrist's joint over the floor, the hand laid flat


def _crawl_reach(u: float, lands: float, ahead: float) -> tuple[float, float, float]:
    """(f, lift 0..1, 0..1 through the reach or -1 while it bears): lands `ahead`,
    is passed over at the crawl's speed, and is thrown forward again."""
    v = (u - lands) % 1.0
    if v <= CRAWL_HELD:
        return ahead - CRAWL_STRIDE * v, 0.0, -1.0
    s = (v - CRAWL_HELD) / (1.0 - CRAWL_HELD)
    return ahead - CRAWL_STRIDE * CRAWL_HELD * (1.0 - smooth(s, 0.0, 0.92)), math.sin(math.pi * s) ** 0.7, s


def crawl_pose(body: Body, u: float) -> None:
    rig = body.rig
    sway = math.sin(2 * math.pi * (u - 0.08))
    drop = body.pelvis.z - CRAWL_HIPS
    p = Pelvis(f=-0.42, x=-0.07 + 0.016 * sway,          # its hips to the bad side: the good knee needs the room
               dz=-drop + 0.012 * math.cos(4 * math.pi * u), pitch=87.0,
               roll=0.0, yaw=6.0 * sway)
    body.set_pelvis(p)
    # A hollow back, the shoulders up between its elbows, turned after each hand.
    body.bend("spine_01", X, -4.0)
    body.bend("spine_03", X, 2.0)
    body.bend("spine_05", X, 3.0)
    body.bend("spine_02", Z, -5.0 * sway)
    body.bend("spine_04", Z, -7.0 * sway)
    # The good leg: drawn up beside it, knee out and down, and thrust back.
    lf, lift, _ = _crawl_reach(u, CRAWL_KNEE, -0.72)
    left = Foot(f=lf, x=-0.07, z=0.028 + 0.05 * lift, pitch=122.0, yaw=4.0, toes=20.0)
    # The bad one lies out straight behind and is dragged, jerked at each haul.
    right = Foot(f=-1.50 + 0.04 * math.sin(2 * math.pi * (u - 0.3)), x=0.02 + 0.02 * sway, z=0.05, pitch=152.0, yaw=-4.0, toes=174.0)
    for side, foot in (("l", left), ("r", right)):
        hip = rig.pose.bones[f"thigh_{side}"].head
        reach = (body.thigh[side] + body.shin[side]) * 0.99
        for _ in range(80):
            if (body.ankle_at(side, foot) - hip).length <= reach:
                break
            foot.f += 0.01
    body.set_leg("l", left, Vector((0.36, -1.0, 0.02)))
    body.set_leg("r", right, Vector((-0.8, 0.0, 0.05)))
    # Its long hands, one past the other; the elbows stand up beside its back.
    for side, sign in (("l", 1.0), ("r", -1.0)):
        f, lift, s = _crawl_reach(u, CRAWL_HANDS[side], 0.62)
        wrist = Vector((-0.045 + sign * (0.18 + 0.01 * lift), -f, PALM + 0.085 * lift))
        body.set_arm(side, wrist, Vector((sign * (0.30 - 0.28 * lift), 0.90, 0.35 + 0.5 * lift)),
                     Vector((sign * (0.10 - 0.18 * lift), -1.0, 0.14 - 0.44 * lift)), Vector((0.0, -0.45 * lift, -1.0)))
        cg.relax_hand(rig, side, 1.6 * lift)
    # Its face up, on him.
    body.bend("neck_01", X, -30.0)
    body.bend("neck_02", X, -14.0)
    body.bend("head", X, -22.0)


def crawl(rig: bpy.types.Object, name: str = "Crawl-loop") -> bpy.types.Action:
    body = _measured(rig)
    action = key_cycle(body, name, CRAWL_FRAMES, crawl_pose)
    assert body.missed < 0.004, f"a foot missed its mark by {body.missed * 1000:.1f} mm"
    print(f"  crawl: a hand fell short by {body.missed_hand * 1000:.1f} mm at most")
    return action


# --- The lurking stance ------------------------------------------------------------

def lurk_pose(body: Body, u: float) -> None:
    """Its weight on the good leg, the bad one behind on its toes, turned
    in; hunched, heaving two laboured breaths, swaying; a jolt through it."""
    breath = math.sin(2 * math.pi * 2 * u)
    jolt = bump(u, 0.63, 0.035)
    left = Foot(f=0.03, x=0.01, yaw=10.0)
    right = Foot(f=-0.24, x=0.03, z=0.006, pitch=ON_TOES, yaw=26.0, toes=-4.0)
    p = Pelvis(f=0.012 * math.sin(2 * math.pi * u + 1.0), x=0.04 + 0.014 * math.sin(2 * math.pi * u),
               pitch=9.0 + 1.0 * breath, roll=7.0 + 1.5 * math.sin(2 * math.pi * u), yaw=6.0)
    want = -0.018 + 0.004 * breath - 0.012 * jolt
    p.dz = min(want, body.highest_pelvis(p, "l", left), body.highest_pelvis(p, "r", right))
    body.set_pelvis(p)
    right = body.stiff("r", right, ON_TOES)
    body.bend("spine_01", X, 4.0)
    body.bend("spine_03", X, 7.0 + 2.0 * breath + 6.0 * jolt)
    body.bend("spine_05", X, 9.0 + 2.5 * breath)
    body.bend("spine_03", Y, 3.0)
    body.bend("spine_04", Z, -4.0 + 5.0 * jolt)
    body.set_leg("l", left, Vector((0.25, -1.0, 0.0)))
    body.set_leg("r", right, Vector((-0.1, -1.0, 0.0)))
    body.hang_arm("l", -0.10 + 0.03 * math.sin(2 * math.pi * u), 0.15, 12.0, 1.3)
    body.hang_arm("r", -0.22 + 0.03 * math.sin(2 * math.pi * u + 0.8) - 0.12 * jolt, 0.07, 20.0 + 15.0 * jolt, 1.6)
    body.bend("neck_01", X, 13.0 - 2.0 * breath + 8.0 * jolt)
    body.bend("head", X, 6.0)


def lurk(rig: bpy.types.Object, name: str = "Idle-loop") -> bpy.types.Action:
    body = _measured(rig)
    action = key_cycle(body, name, LURK_FRAMES, lurk_pose)
    assert body.missed < 0.004, f"a foot missed its mark by {body.missed * 1000:.1f} mm"
    return action
