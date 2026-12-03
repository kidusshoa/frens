"""
Animation sets for the other characters (Fren's own are in rig_fren.py).
Angles follow riglib's world-axis convention. Characters here rest with arms DOWN,
so for arms:  ("X", -d) swings forward/up,  ("Y", -d) on .L / ("Y", +d) on .R lifts out to the side.
Legs: ("X", -d) on a thigh swings it forward, ("X", +d) on a shin bends the knee.

Every function takes `s`, the character's style dict (see rig_characters.py):
  h            height in meters (scales hip movement)
  stride       walk thigh swing in degrees
  knee_sign    -1 for backward-bending (bird/robot) knees
  heavy        True = slower, weightier timing
  attack       "sword" | "claw" | "punch" | "shoot"
  weapon_arm   "R" or "L" (the arm that attacks / holds the weapon)
"""
import math
from riglib import Pose, keyed

TAU = math.tau


# ------------------------------------------------------------------ helpers
def leg(p, s, side, fwd, knee, foot=0.0):
    k = knee * s.get("knee_sign", 1)
    p.r("thigh." + side, "X", -fwd)
    p.r("shin." + side, "X", k)
    p.r("foot." + side, "X", (fwd - k) - foot)


def swing(p, side, deg):
    p.r("upper_arm." + side, "X", -deg)


def out(p, side, deg):
    p.r("upper_arm." + side, "Y", -deg if side == "L" else deg)


def elbow(p, side, deg):
    p.r("forearm." + side, "X", -deg)


def other(side):
    return "L" if side == "R" else "R"


# ------------------------------------------------------------------ biped set
def b_idle(s):
    def fn(f):
        w = math.sin(f / 60 * TAU)
        p = Pose()
        p.r("chest", "X", 2 * w).r("head", "X", -1.5 * w)
        out(p, "L", 2 + 2 * w)
        out(p, "R", 2 + 2 * w)
        p["hips_offset"] = (0, 0, 0.004 * s["h"] * w)
        return p
    return fn


def b_walk(s, n):
    def fn(f):
        ph = f / n * TAU
        w, c = math.sin(ph), math.cos(ph)
        a = s.get("stride", 25)
        p = Pose()
        leg(p, s, "L", a * w, max(0, -35 * c) + 5)
        leg(p, s, "R", -a * w, max(0, 35 * c) + 5)
        wa = s.get("weapon_arm", "R")
        swing(p, wa, 0.3 * a * w)                 # weapon arm swings less
        swing(p, other(wa), -0.8 * a * w)
        p.r("spine", "Z", 4 * w)
        p["hips_offset"] = (0, 0, s["h"] * (0.012 * abs(c) - 0.006))
        return p
    return fn


def b_run(s, n):
    def fn(f):
        ph = f / n * TAU
        w, c = math.sin(ph), math.cos(ph)
        a = s.get("stride", 25) * 1.7
        p = Pose()
        leg(p, s, "L", a * w, max(0, -65 * c) + 15)
        leg(p, s, "R", -a * w, max(0, 65 * c) + 15)
        wa = s.get("weapon_arm", "R")
        swing(p, wa, 0.4 * a * w)
        swing(p, other(wa), -0.9 * a * w)
        elbow(p, "L", 45)
        elbow(p, "R", 45)
        p.r("spine", "X", 12).r("spine", "Z", 7 * w).r("head", "X", -8)
        p["hips_offset"] = (0, 0, s["h"] * (0.025 * abs(w) - 0.015))
        return p
    return fn


def b_attack(s):
    kind, wa = s.get("attack", "punch"), s.get("weapon_arm", "R")
    rest = Pose()
    if kind == "sword":   # two-handed-feel overhead chop with the weapon arm
        wind = Pose()
        swing(wind, wa, 120)
        elbow(wind, wa, 30)
        wind.r("spine", "X", -8).r("spine", "Z", -15)
        hit = Pose()
        swing(hit, wa, 10)
        elbow(hit, wa, 5)
        hit.r("spine", "X", 22).r("spine", "Z", 20)
        leg(hit, s, other(wa), 25, 20)
        leg(hit, s, wa, -15, 10)
        hit["hips_offset"] = (0, 0, -0.03 * s["h"])
        return 30, keyed({0: rest, 10: wind, 17: hit, 22: hit, 30: rest})
    if kind == "claw":    # both arms rear up and rake down across
        wind = Pose()
        for sd in ("L", "R"):
            swing(wind, sd, 110)
            out(wind, sd, 25)
            elbow(wind, sd, 40)
        wind.r("spine", "X", -10).r("head", "X", -15)
        hit = Pose()
        for sd in ("L", "R"):
            swing(hit, sd, 20)
            out(hit, sd, -20)
        hit.r("spine", "X", 25).r("head", "X", 15)
        hit["hips_offset"] = (0, -0.04 * s["h"], -0.03 * s["h"])
        return 28, keyed({0: rest, 9: wind, 15: hit, 20: hit, 28: rest})
    if kind == "shoot":   # raise the gun arm and fire with a kick
        aim = Pose()
        swing(aim, wa, 45)
        aim.r("spine", "Z", -10 if wa == "R" else 10)
        kick = aim.copy()
        swing(kick, wa, 15)
        kick.r("chest", "X", -5)
        return 18, keyed({0: rest, 5: aim, 8: kick, 12: aim, 18: rest})
    # punch: wind the arm back, then drive it forward
    wind = Pose()
    swing(wind, wa, -45)
    elbow(wind, wa, 70)
    wind.r("spine", "Z", -20 if wa == "R" else 20)
    hit = Pose()
    swing(hit, wa, 85)
    elbow(hit, wa, 5)
    swing(hit, other(wa), -30)
    hit.r("spine", "Z", 25 if wa == "R" else -25).r("spine", "X", 10)
    return 30, keyed({0: rest, 10: wind, 16: hit, 21: hit, 30: rest})


def b_hit(s):
    flinch = Pose()
    flinch.r("spine", "X", -12).r("head", "X", -15)
    out(flinch, "L", 15)
    out(flinch, "R", 15)
    flinch["hips_offset"] = (0, 0.03 * s["h"], 0)
    return keyed({0: Pose(), 3: flinch, 12: Pose()})


def b_die(s):
    stagger = Pose()
    stagger.r("spine", "X", -15)
    leg(stagger, s, "L", 20, 30)
    leg(stagger, s, "R", 10, 30)
    stagger["hips_offset"] = (0, 0, -0.05 * s["h"])
    down = Pose()
    down.r("hips", "X", -80)                     # topple backward
    out(down, "L", 60)
    out(down, "R", 60)
    leg(down, s, "L", 30, 10)
    leg(down, s, "R", 10, 20)
    down["hips_offset"] = (0, 0.1 * s["h"], -0.33 * s["h"])
    return keyed({0: Pose(), 10: stagger, 26: down, 36: down})


def b_kneel(s):
    """Ascended humans are freed, not killed: they kneel and lower the weapon."""
    wa = s.get("weapon_arm", "R")
    k = Pose()
    leg(k, s, other(wa), 85, 90)                 # front foot planted
    leg(k, s, wa, 15, 105)                       # knee on the ground
    k.r("spine", "X", 20).r("head", "X", 25)
    swing(k, wa, -20)                            # weapon down
    swing(k, other(wa), 40)
    elbow(k, other(wa), 40)                      # hand on knee
    k["hips_offset"] = (0, 0, -0.27 * s["h"])
    return keyed({0: Pose(), 15: k, 30: k})


def biped_set(s):
    heavy = s.get("heavy", False)
    wn, rn = (40, 28) if heavy else (32, 22)
    atk_n, atk = b_attack(s)
    anims = {
        "idle":   (60, True, b_idle(s)),
        "walk":   (wn, True, b_walk(s, wn)),
        "run":    (rn, True, b_run(s, rn)),
        "attack": (atk_n, False, atk),
        "hit":    (12, False, b_hit(s)),
        "die":    (36, False, b_die(s)),
    }
    if s.get("kneels"):
        anims["kneel"] = (30, False, b_kneel(s))
    return anims


# ------------------------------------------------------------------ Brother Maige
def maige_set(s):
    def walk(f):   # little waddle: hips roll, short steps under the robe
        ph = f / 36 * TAU
        w, c = math.sin(ph), math.cos(ph)
        p = Pose()
        leg(p, s, "L", 15 * w, max(0, -25 * c) + 5)
        leg(p, s, "R", -15 * w, max(0, 25 * c) + 5)
        p.r("hips", "Y", 5 * w).r("chest", "Y", -3 * w).r("head", "Y", -2 * w)
        swing(p, "R", -10 * w)
        p["hips_offset"] = (0, 0, s["h"] * 0.01 * abs(c))
        return p

    def talk(f):   # gestures with the free (right) hand, nods
        w = math.sin(f / 40 * TAU)
        p = Pose()
        swing(p, "R", 55 + 12 * w)
        out(p, "R", 10)
        elbow(p, "R", 45 + 15 * math.sin(f / 20 * TAU))
        p.r("head", "X", 4 * math.sin(f / 20 * TAU)).r("spine", "Z", 4 * w)
        return p

    bless = Pose()   # raises the staff high, keeping it upright
    swing(bless, "L", 70)
    elbow(bless, "L", 10)
    bless.r("staff", "X", 80)
    swing(bless, "R", 60)
    out(bless, "R", 30)
    bless.r("head", "X", -15).r("spine", "X", -5)
    return {
        "idle":  (60, True, b_idle(s)),
        "walk":  (36, True, walk),
        "talk":  (40, True, talk),
        "bless": (40, False, keyed({0: Pose(), 14: bless, 30: bless, 40: Pose()})),
    }


# ------------------------------------------------------------------ Specs (seated)
def specs_set(s):
    def game(f):   # thumbs mashing the controller, head bobbing to music
        p = Pose()
        for sd, ph in (("L", 0.0), ("R", 0.5)):
            p.r("forearm." + sd, "X", 4 * math.sin((f / 8 + ph) * TAU))
        p.r("head", "X", 3 * math.sin(f / 15 * TAU)).r("spine", "Z", 2 * math.sin(f / 60 * TAU))
        return p

    def talk(f):   # looks up and waves
        p = Pose()
        p.r("head", "Z", 20).r("head", "X", -8)   # his arms are fused to the round body:
        swing(p, "R", 35)                          # keep moves small or the hoodie tears
        out(p, "R", 10)
        p.r("forearm.R", "Y", 20 * math.sin(f / 15 * TAU))
        return p

    def cheer(f):  # both arms up, bouncing
        w = abs(math.sin(f / 20 * TAU))
        p = Pose()
        for sd in ("L", "R"):
            swing(p, sd, 50 + 10 * w)
            out(p, sd, 15)
        p.r("head", "X", -10)
        p["hips_offset"] = (0, 0, s["h"] * 0.03 * w)
        return p

    return {"idle": (60, True, game), "talk": (60, True, talk), "cheer": (40, True, cheer)}


# ------------------------------------------------------------------ quadrupeds
QUAD_LEGS = {"FL": ("upper_arm.L", "forearm.L", "hand.L"), "FR": ("upper_arm.R", "forearm.R", "hand.R"),
             "BL": ("thigh.L", "shin.L", "foot.L"), "BR": ("thigh.R", "shin.R", "foot.R")}


def qleg(p, leg_id, fwd, knee):
    a, b, c = QUAD_LEGS[leg_id]
    p.r(a, "X", -fwd)
    p.r(b, "X", knee)
    p.r(c, "X", fwd - knee)


def tail(p, s, deg, phase=0.0, f=0.0, n=60):
    for i in range(s.get("tail_bones", 3)):
        p.r(f"tail{i + 1}", "Z", deg * math.sin((f / n + phase + i * 0.15) * TAU))


def q_idle(s):
    def fn(f):
        w = math.sin(f / 60 * TAU)
        p = Pose()
        p.r("spine", "X", 1.5 * w).r("head", "X", 3 * w)
        tail(p, s, 6, f=f, n=60)
        return p
    return fn


def q_gait(s, n, amp, sway):
    def fn(f):
        ph = f / n * TAU
        p = Pose()
        for leg_id, off in (("FL", 0), ("BR", 0), ("FR", math.pi), ("BL", math.pi)):
            w, c = math.sin(ph + off), math.cos(ph + off)
            qleg(p, leg_id, amp * w, max(0, -40 * c))
        p.r("spine", "Z", sway * math.sin(ph)).r("neck", "Z", -sway * 0.8 * math.sin(ph))
        tail(p, s, sway * 1.6, f=f, n=n)
        p["hips_offset"] = (0, 0, s["h"] * 0.02 * abs(math.sin(ph)))
        return p
    return fn


def q_attack(s):
    crouch = Pose()
    crouch.r("spine", "X", 6).r("head", "X", 15)
    qleg(crouch, "FL", -10, 20)
    qleg(crouch, "FR", -10, 20)
    crouch["hips_offset"] = (0, 0.05 * s["length"], -0.05 * s["h"])
    bite = Pose()
    bite.r("head", "X", -25).r("neck", "X", -10).r("spine", "X", -5)
    qleg(bite, "FL", 30, 10)
    qleg(bite, "FR", 30, 10)
    bite["hips_offset"] = (0, -0.12 * s["length"], 0)
    snap = bite.copy()
    snap["head"] = [("X", 15)]
    return 26, keyed({0: Pose(), 8: crouch, 13: bite, 16: snap, 26: Pose()})


def q_hit(s):
    f = Pose()
    f.r("head", "X", -20).r("spine", "Z", 10)
    tail(f, s, 15)
    return keyed({0: Pose(), 3: f, 12: Pose()})


def q_die(s):
    down = Pose()
    down.r("hips", "Y", 85)   # rolls onto its side
    for leg_id in QUAD_LEGS:
        qleg(down, leg_id, 20, 30)
    down.r("head", "X", 20)
    down["hips_offset"] = (0, 0, -0.25 * s["h"])
    return keyed({0: Pose(), 8: q_hit(s)(3), 24: down, 34: down})


def quad_set(s):
    heavy = s.get("heavy", False)
    wn, rn = (48, 30) if heavy else (36, 20)
    atk_n, atk = q_attack(s)
    return {
        "idle":   (60, True, q_idle(s)),
        "walk":   (wn, True, q_gait(s, wn, 22, 5)),
        "run":    (rn, True, q_gait(s, rn, 38, 9)),
        "attack": (atk_n, False, atk),
        "hit":    (12, False, q_hit(s)),
        "die":    (34, False, q_die(s)),
    }
