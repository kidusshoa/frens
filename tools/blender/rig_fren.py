"""
Rig and animate Fren, then export for Godot.

  /Applications/Blender.app/Contents/MacOS/Blender -b -P tools/blender/rig_fren.py -- \
      [--src game/assets/models/fren.glb] [--out game/assets/models/fren_animated.glb] \
      [--preview DIR]   # also renders a contact sheet of every animation
      [--costume pod|beanie|rain|scarf]   # another fren's outfit (see costumes.py)

Fren model facts (from measuring the T-pose mesh, Blender Z-up, Fren faces -Y):
  feet z 0-0.1 | legs 0.1-0.25 | shorts 0.25-0.4 | hoodie 0.4-0.9 | arms at z~0.78 | head 0.9-1.2

HOW POSES WORK
  Every rotation is written as (axis, degrees) around the WORLD axes, as if the bone
  were in the T-pose:
    X = left-right axis   -> pitch. Legs: negative = swing forward. Spine/head: positive = lean forward.
    Y = front-back axis   -> roll.  Left arm: positive = lower. Right arm: negative = lower.
    Z = up axis           -> yaw.   Left arm: negative = point forward. Right arm: positive = forward.
                                    Spine: positive = twist to Fren's left.
  Several rotations on one bone are applied in order. Children follow their parents (FK).
  The weapon hand is the RIGHT hand ("hand.R").
"""
import bpy, sys, os, math, argparse
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from riglib import Pose, keyed, load_mesh, build_armature, bind, bake_actions, export, render_preview

FPS = 30
ARM_DOWN = 68   # relaxed arms: degrees below the T-pose

# ------------------------------------------------------------------ skeleton
# name: (head, tail, parent)
BONES = {
    "hips":        ((0, 0, 0.32), (0, 0, 0.45), None),
    "spine":       ((0, 0, 0.45), (0, 0, 0.65), "hips"),
    "chest":       ((0, 0, 0.65), (0, 0, 0.88), "spine"),
    "head":        ((0, 0, 0.88), (0, 0, 1.20), "chest"),
    "shoulder.L":  ((0.08, 0, 0.80), (0.27, 0, 0.79), "chest"),
    "upper_arm.L": ((0.27, 0, 0.79), (0.50, 0, 0.78), "shoulder.L"),
    "forearm.L":   ((0.50, 0, 0.78), (0.69, 0, 0.77), "upper_arm.L"),
    "hand.L":      ((0.69, 0, 0.77), (0.80, 0, 0.77), "forearm.L"),
    "thigh.L":     ((0.12, 0, 0.32), (0.13, 0, 0.17), "hips"),
    "shin.L":      ((0.13, 0, 0.17), (0.13, 0, 0.07), "thigh.L"),
    "foot.L":      ((0.13, 0, 0.07), (0.16, -0.20, 0.02), "shin.L"),
}
BONES["root"] = ((0, 0, 0), (0, 0, 0.1), None)
BONES["hips"] = (BONES["hips"][0], BONES["hips"][1], "root")
for n, (h, t, p) in list(BONES.items()):          # mirror .L -> .R
    if n.endswith(".L"):
        BONES[n[:-2] + ".R"] = ((-h[0], h[1], h[2]), (-t[0], t[1], t[2]),
                                p[:-2] + ".R" if p and p.endswith(".L") else p)

def relaxed():
    p = Pose()
    p.r("upper_arm.L", "Y", ARM_DOWN).r("upper_arm.R", "Y", -ARM_DOWN)
    return p


def arm_swing(p, side, deg):
    """Swing a lowered arm forward (positive) / back (negative)."""
    p.r("upper_arm." + side, "X", -deg)


def elbow(p, side, deg):
    """Bend the elbow so the forearm comes forward."""
    p.r("forearm." + side, "Z", -deg if side == "L" else deg)


def leg(p, side, thigh_fwd, knee, foot=0.0):
    """thigh_fwd: swing forward deg; knee: bend deg.
    The foot automatically stays flat to the ground; foot = extra toes-up deg."""
    p.r("thigh." + side, "X", -thigh_fwd)
    p.r("shin." + side, "X", knee)
    p.r("foot." + side, "X", (thigh_fwd - knee) - foot)


# ------------------------------------------------------------------ animations
# Each animation: (frames, loop, function(frame) -> Pose)
def a_idle(f):
    s = math.sin(f / 60 * math.tau)
    p = relaxed()
    p.r("chest", "X", 2 * s).r("head", "X", -1.5 * s)
    p.r("upper_arm.L", "Y", 2 * s).r("upper_arm.R", "Y", -2 * s)
    p["hips_offset"] = (0, 0, 0.004 * s)
    return p


def a_walk(f):
    ph = f / 30 * math.tau
    s, c = math.sin(ph), math.cos(ph)
    p = relaxed()
    leg(p, "L", 25 * s, max(0, -35 * c) + 5)
    leg(p, "R", -25 * s, max(0, 35 * c) + 5)
    arm_swing(p, "L", -22 * s)
    arm_swing(p, "R", 22 * s)
    elbow(p, "L", 15)
    elbow(p, "R", 15)
    p.r("spine", "Z", 5 * s).r("chest", "X", 3)
    p["hips_offset"] = (0, 0, 0.012 * abs(math.cos(ph)) - 0.006)
    return p


def a_run(f):
    ph = f / 20 * math.tau
    s, c = math.sin(ph), math.cos(ph)
    p = relaxed()
    leg(p, "L", 45 * s, max(0, -70 * c) + 15, foot=-10 * s)
    leg(p, "R", -45 * s, max(0, 70 * c) + 15, foot=10 * s)
    arm_swing(p, "L", -40 * s)
    arm_swing(p, "R", 40 * s)
    elbow(p, "L", 75)
    elbow(p, "R", 75)
    p.r("spine", "X", 12).r("spine", "Z", 8 * s).r("head", "X", -8)
    p["hips_offset"] = (0, 0, 0.03 * abs(math.sin(ph)) - 0.015)
    return p


def _jump_keys():
    stand = relaxed()
    load = relaxed()
    for s in ("L", "R"):
        leg(load, s, 35, 60)
    load.r("spine", "X", 15)
    arm_swing(load, "L", -35)
    arm_swing(load, "R", -35)
    load["hips_offset"] = (0, 0, -0.06)
    push = Pose()
    push.r("upper_arm.L", "Y", -45).r("upper_arm.R", "Y", 45)   # arms up
    for s in ("L", "R"):
        leg(push, s, 0, 0, foot=-30)
    push["hips_offset"] = (0, 0, 0.01)
    tuck = Pose()
    tuck.r("upper_arm.L", "Y", 20).r("upper_arm.R", "Y", -20)
    for s in ("L", "R"):
        leg(tuck, s, 55, 80, foot=-20)
    tuck.r("spine", "X", 8)
    return {0: stand, 4: load, 8: push, 14: tuck, 20: tuck}


def _sword_keys():
    ready = relaxed()
    arm_swing(ready, "R", 25)
    elbow(ready, "R", 30)
    wind = Pose()
    wind.r("upper_arm.L", "Y", ARM_DOWN)
    wind.r("upper_arm.R", "Y", 70).r("upper_arm.R", "X", 25)    # raised up and back
    elbow(wind, "R", 60)
    wind.r("spine", "Z", -25).r("chest", "X", -5)
    strike = Pose()
    strike.r("upper_arm.L", "Y", ARM_DOWN)
    strike.r("upper_arm.R", "Z", 95).r("upper_arm.R", "Y", -35)  # down, forward and across
    elbow(strike, "R", 5)
    strike.r("spine", "Z", 30).r("spine", "X", 15)
    leg(strike, "R", 25, 20)
    leg(strike, "L", -15, 10)
    strike["hips_offset"] = (0, 0, -0.02)
    return {0: ready, 6: wind, 10: strike, 14: strike, 22: ready}


def _shoot_keys():
    aim = relaxed()
    aim["upper_arm.R"] = [("Z", 88)]                 # right arm straight forward
    aim.r("spine", "Z", -10).r("head", "Z", 8)
    kick = Pose({k: list(v) for k, v in aim.items()})
    kick.r("upper_arm.R", "X", -18)                  # recoil up
    kick.r("chest", "X", -4).r("head", "X", -4)
    return {0: aim, 2: kick, 6: aim, 12: aim}


def _fight_keys():
    def guard():
        g = Pose()
        g.r("upper_arm.L", "Y", 45).r("upper_arm.L", "X", -55)
        g.r("upper_arm.R", "Y", -45).r("upper_arm.R", "X", -55)
        elbow(g, "L", 100)
        elbow(g, "R", 100)
        g.r("spine", "X", 8)
        leg(g, "L", 15, 20)
        leg(g, "R", -10, 15)
        g["hips_offset"] = (0, 0, -0.015)
        return g
    jab = guard()
    jab["upper_arm.L"] = [("Z", -88)]                # left jab straight out
    jab["forearm.L"] = []
    jab.r("spine", "Z", -20)
    hook = guard()
    hook["upper_arm.R"] = [("Z", 75), ("Y", -10)]    # right hook
    hook["forearm.R"] = [("Z", 55)]
    hook.r("spine", "Z", 35)
    return {0: guard(), 5: jab, 9: guard(), 15: hook, 19: hook, 26: guard()}


def _crouch_pose(step=0.0, breathe=0.0):
    p = Pose()
    p.r("upper_arm.L", "Y", 70).r("upper_arm.L", "X", -25)
    p.r("upper_arm.R", "Y", -70).r("upper_arm.R", "X", -25)
    elbow(p, "L", 50)
    elbow(p, "R", 50)
    p.r("spine", "X", 22 + breathe).r("head", "X", -18)
    leg(p, "L", 50 + step, 92 - step * 0.5)
    leg(p, "R", 50 - step, 92 + step * 0.5)
    p["hips_offset"] = (0, 0, -0.085)
    return p


def a_hide(f):
    return _crouch_pose(breathe=1.5 * math.sin(f / 40 * math.tau))


def a_sneak(f):
    return _crouch_pose(step=18 * math.sin(f / 32 * math.tau))


def _drive_pose(turn=0.0, f=0):
    """Sitting in the car, hands on the wheel. turn: -1 (right) .. +1 (left)."""
    rumble = math.sin(f / 10 * math.tau)          # the engine shakes him a little
    p = relaxed()
    for s in ("L", "R"):
        leg(p, s, 82, 78)                         # thighs on the seat, shins down to the pedals
    for s in ("L", "R"):
        arm_swing(p, s, 50)                       # reach forward to the wheel
        elbow(p, s, 45)
    p.r("upper_arm.L", "Z", -18).r("upper_arm.R", "Z", 18)   # hands in, together on the wheel
    # Turning the wheel: one hand rises as the other drops, the body leans into the turn.
    p.r("upper_arm.L", "X", -20 * turn).r("upper_arm.R", "X", 20 * turn)
    p.r("spine", "Z", 14 * turn).r("spine", "Y", -12 * turn).r("head", "Z", 20 * turn)
    p.r("chest", "X", 6 + 0.8 * rumble).r("head", "X", -6)
    p["hips_offset"] = (0, 0, 0.003 * rumble)
    return p


ANIMS = {
    # name: (frame count, loop, pose function)
    "idle":   (60, True, a_idle),
    "walk":   (30, True, a_walk),
    "run":    (20, True, a_run),
    "jump":   (20, False, keyed(_jump_keys())),
    "sword":  (22, False, keyed(_sword_keys())),
    "shoot":  (12, False, keyed(_shoot_keys())),
    "fight":  (26, False, keyed(_fight_keys())),
    "hide":   (40, True, a_hide),
    "sneak":  (32, True, a_sneak),
    "drive":       (40, True, lambda f: _drive_pose(0.0, f)),
    "drive_left":  (40, True, lambda f: _drive_pose(1.0, f)),
    "drive_right": (40, True, lambda f: _drive_pose(-1.0, f)),
}


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", default="game/assets/models/fren.glb")
    ap.add_argument("--out", default="game/assets/models/fren_animated.glb")
    ap.add_argument("--preview", default="")
    ap.add_argument("--costume", default="")
    a = ap.parse_args(argv)

    mesh = load_mesh(a.src)
    mesh.name = "Fren"
    acc = None
    if a.costume:
        import costumes
        acc = costumes.apply(mesh, a.costume)
        if a.out.endswith("/fren_animated.glb"):
            a.out = a.out.replace("fren_animated", "fren_%s_animated" % a.costume)
    arm = build_armature(BONES, "FrenRig")
    bind(mesh, arm, BONES)
    if acc:
        costumes.attach(mesh, acc, a.costume)
    bake_actions(arm, ANIMS)
    if a.preview:
        render_preview(arm, mesh, ANIMS, a.preview, "fren_" + a.costume if a.costume else "fren")
    export(mesh, arm, a.out)


main()
