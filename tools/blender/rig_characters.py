"""
Rig and animate every character except Fren (see rig_fren.py).

  /Applications/Blender.app/Contents/MacOS/Blender -b -P tools/blender/rig_characters.py -- \
      [--only maige_fren robot] [--preview DIR]

Output: game/assets/models/<name>_animated.glb

HOW TO EDIT A CHARACTER
  Joint positions are in GRID UNITS read from a front + side render with a 10x10 grid
  (the same as tools/blender/preview grids): world = (gx * cell, gy * cell, cz + gz * cell).
    gx: + is the character's LEFT (image right in the front view)
    gy: - is the character's FRONT (image left in the side view)
    gz: + is up, 0 = middle of the model's height
  Animation angles live in rig_anims.py.
"""
import bpy, sys, os, argparse
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mathutils import Vector
from riglib import load_mesh, build_armature, bind, bake_actions, export, render_preview
import rig_anims as A

MODELS = "game/assets/models"


def mirror(j, cx=0.0):
    """Fill missing .R joints by mirroring .L across x = cx."""
    for k, v in list(j.items()):
        if k.endswith(".L") and k[:-2] + ".R" not in j:
            j[k[:-2] + ".R"] = (2 * cx - v[0], v[1], v[2])
    return j


def to_world(j, cell, cz):
    return {k: Vector((v[0] * cell, v[1] * cell, cz + v[2] * cell)) for k, v in j.items()}


def biped_bones(j, extra=()):
    """Joints -> bones named like Fren's (hips, spine, chest, head, upper_arm.L, ...)."""
    mid = j["pelvis"].lerp(j["chest"], 0.45)
    b = {"root": ((0, 0, 0), (0, 0, 0.1), None),
         "hips": (j["pelvis"], mid, "root"),
         "spine": (mid, j["chest"], "hips"),
         "chest": (j["chest"], j["neck"], "spine"),
         "head": (j["neck"], j["head_top"], "chest")}
    for sd in ("L", "R"):
        if "shoulder." + sd in j:
            sh = j["shoulder." + sd]
            b["shoulder." + sd] = (j["chest"].lerp(sh, 0.3), sh, "chest")
            b["upper_arm." + sd] = (sh, j["elbow." + sd], "shoulder." + sd)
            b["forearm." + sd] = (j["elbow." + sd], j["wrist." + sd], "upper_arm." + sd)
            b["hand." + sd] = (j["wrist." + sd], j["hand_tip." + sd], "forearm." + sd)
        if "hip." + sd in j:
            b["thigh." + sd] = (j["hip." + sd], j["knee." + sd], "hips")
            b["shin." + sd] = (j["knee." + sd], j["ankle." + sd], "thigh." + sd)
            b["foot." + sd] = (j["ankle." + sd], j["toe." + sd], "shin." + sd)
    for name, a, z, parent in extra:   # props held in hand: sword, staff
        b[name] = (j[a], j[z], parent)
    return {k: (tuple(h), tuple(t), p) for k, (h, t, p) in b.items()}


def quad_bones(j, tail_n=3):
    mid = j["pelvis"].lerp(j["chest"], 0.3)
    b = {"root": ((0, 0, 0), (0, 0, 0.1), None),
         "hips": (j["pelvis"], mid, "root"),
         "spine": (mid, j["chest"], "hips"),
         "neck": (j["chest"], j["neck"], "spine"),
         "head": (j["neck"], j["snout"], "neck")}
    prev, parent = j["pelvis"], "hips"
    for i in range(tail_n):
        nxt = j[f"tail{i + 1}"]
        b[f"tail{i + 1}"] = (prev, nxt, parent)
        prev, parent = nxt, f"tail{i + 1}"
    for sd in ("L", "R"):
        b["upper_arm." + sd] = (j["shoulder." + sd], j["elbow." + sd], "spine")
        b["forearm." + sd] = (j["elbow." + sd], j["wrist." + sd], "upper_arm." + sd)
        b["hand." + sd] = (j["wrist." + sd], j["ftoe." + sd], "forearm." + sd)
        b["thigh." + sd] = (j["hip." + sd], j["knee." + sd], "hips")
        b["shin." + sd] = (j["knee." + sd], j["ankle." + sd], "thigh." + sd)
        b["foot." + sd] = (j["ankle." + sd], j["btoe." + sd], "shin." + sd)
    return {k: (tuple(h), tuple(t), p) for k, (h, t, p) in b.items()}


# ------------------------------------------------------------------ the cast
CHARACTERS = {
    "maige_fren": dict(          # Brother Maige: staff in LEFT hand, free right hand
        grid=(0.143, 0.65), kind="biped", anims="maige",
        style=dict(h=1.3, weapon_arm="L"),
        joints=mirror({
            "pelvis": (0, 0, -2.4), "chest": (0, 0, -0.6), "neck": (0, 0, 0), "head_top": (0, 0, 4.0),
            "shoulder.R": (-1.7, 0, -0.7), "elbow.R": (-2.9, -0.4, -2.0), "wrist.R": (-3.4, -0.6, -2.9), "hand_tip.R": (-3.6, -0.6, -3.4),
            "shoulder.L": (1.7, 0, -0.7), "elbow.L": (2.5, -1.2, -1.7), "wrist.L": (3.0, -2.0, -1.4), "hand_tip.L": (3.2, -2.2, -1.3),
            "hip.L": (1.0, 0, -2.8), "knee.L": (1.4, -0.3, -3.6), "ankle.L": (1.7, -0.3, -4.2), "toe.L": (2.0, -1.2, -4.4),
            "staff_bottom": (3.3, -2.2, -4.4), "staff_top": (3.6, -2.4, 2.2),
        }),
        extra=[("staff", "staff_bottom", "staff_top", "hand.L")],
    ),
    "fren_with_glass": dict(     # Specs: sits cross-legged with a controller (no leg bones)
        grid=(0.132, 0.60), kind="biped", anims="specs",
        style=dict(h=1.2),
        joints=mirror({
            "pelvis": (0, 0.3, -3.0), "chest": (0, 0.3, 0.2), "neck": (0, 0, 0.9), "head_top": (0, 0, 4.6),
            "shoulder.L": (2.3, 0.3, 0.0), "elbow.L": (2.3, -1.0, -1.8), "wrist.L": (1.0, -3.0, -1.6), "hand_tip.L": (0.5, -3.4, -1.6),
        }),
    ),
    "robot": dict(               # Warden-9: heavy mech, rigid metal parts, punches
        grid=(0.44, 2.0), kind="biped", anims="biped", rigid=True,
        style=dict(h=4.0, heavy=True, stride=20, attack="punch", weapon_arm="R"),
        joints=mirror({
            "pelvis": (0, 0, -1.1), "chest": (0, 0, 1.6), "neck": (0, 0, 2.3), "head_top": (0, 0, 3.4),
            "shoulder.L": (2.0, 0, 2.0), "elbow.L": (2.8, 0, 0.2), "wrist.L": (3.0, -0.3, -1.0), "hand_tip.L": (3.1, -0.5, -2.3),
            "hip.L": (1.3, 0, -0.9), "knee.L": (1.6, -0.6, -2.2), "ankle.L": (1.6, 0.2, -3.9), "toe.L": (1.6, -1.2, -4.4),
        }),
    ),
    "robot_2": dict(             # Sentinel: modelled facing sideways -> turned; bird-like knees; arm cannon
        grid=(0.242, 1.1), kind="biped", anims="biped", rigid=True, rotate_z=-90,
        style=dict(h=2.2, stride=22, knee_sign=-1, attack="shoot", weapon_arm="R"),
        joints=mirror({
            "pelvis": (0, 0, -0.6), "chest": (0, 0, 1.5), "neck": (0, 0, 2.4), "head_top": (0, 0, 3.6),
            "shoulder.R": (-1.8, 0, 2.0), "elbow.R": (-3.0, -0.5, 0.4), "wrist.R": (-3.4, -1.2, -0.2), "hand_tip.R": (-3.4, -2.0, -0.8),
            "shoulder.L": (1.8, 0, 2.0), "elbow.L": (3.0, 0, 0.4), "wrist.L": (3.3, 0, -0.6), "hand_tip.L": (3.3, 0, -1.4),
            "hip.L": (1.0, 0, -0.8), "knee.L": (1.2, 1.3, -2.4), "ankle.L": (1.2, 0.4, -3.9), "toe.L": (1.2, -1.0, -4.3),
        }),
    ),
    "armored_warrior": dict(     # Ascended / Ser Malachar: greatsword in RIGHT hand, kneels when freed
        grid=(0.306, 1.1), kind="biped", anims="biped", static_below=0.12,
        style=dict(h=2.2, stride=22, attack="sword", weapon_arm="R", kneels=True),
        joints={
            "pelvis": (1.0, 0, -1.2), "chest": (1.0, 0, 1.0), "neck": (0.9, 0, 2.0), "head_top": (0.8, 0, 3.4),
            "shoulder.R": (-0.2, 0, 1.4), "elbow.R": (-0.6, -0.4, 0.2), "wrist.R": (-1.1, -1.2, -0.5), "hand_tip.R": (-1.3, -1.4, -0.6),
            "shoulder.L": (2.2, 0, 1.5), "elbow.L": (2.7, -0.6, 0.6), "wrist.L": (2.6, -1.3, 0.4), "hand_tip.L": (2.6, -1.7, 0.3),
            "hip.R": (0.4, 0, -1.4), "knee.R": (-0.1, -0.3, -2.2), "ankle.R": (-0.1, 0, -2.9), "toe.R": (-0.2, -0.6, -3.2),
            "hip.L": (1.8, 0, -1.4), "knee.L": (2.5, -0.2, -2.2), "ankle.L": (2.9, 0, -2.9), "toe.L": (3.0, -0.6, -3.2),
            "sword_hilt": (-1.1, -1.2, -0.5), "sword_tip": (-4.4, -3.5, -1.4),
        },
        extra=[("sword", "sword_hilt", "sword_tip", "hand.R")],
    ),
    "undead_knight": dict(       # The Revenant: greatsword in RIGHT hand, kneels when freed
        grid=(0.367, 1.2), kind="biped", anims="biped", static_below=0.12,
        style=dict(h=2.4, stride=20, heavy=True, attack="sword", weapon_arm="R", kneels=True),
        joints={
            "pelvis": (1.4, 0, -1.0), "chest": (1.4, 0, 0.8), "neck": (1.3, 0, 1.8), "head_top": (1.3, 0, 3.0),
            "shoulder.R": (0.2, 0, 1.2), "elbow.R": (-0.2, -0.4, 0.2), "wrist.R": (-0.7, -1.0, -0.4), "hand_tip.R": (-0.9, -1.2, -0.5),
            "shoulder.L": (2.4, 0, 1.3), "elbow.L": (2.9, -0.5, 0.5), "wrist.L": (2.7, -1.2, 0.4), "hand_tip.L": (2.6, -1.5, 0.3),
            "hip.R": (0.7, 0, -1.4), "knee.R": (0.3, -0.3, -2.2), "ankle.R": (0.3, 0, -2.8), "toe.R": (0.3, -0.6, -3.1),
            "hip.L": (2.2, 0, -1.4), "knee.L": (3.0, -0.2, -2.2), "ankle.L": (3.2, 0, -2.8), "toe.L": (3.3, -0.6, -3.1),
            "sword_hilt": (-0.7, -1.0, -0.4), "sword_tip": (-4.4, -3.0, -1.8),
        },
        extra=[("sword", "sword_hilt", "sword_tip", "hand.R")],
    ),
    "forest_monster": dict(      # The Rot: hunched, long clawed arms
        grid=(0.279, 1.25), kind="biped", anims="biped", static_below=0.14,
        style=dict(h=2.5, stride=24, attack="claw"),
        joints=mirror({
            "pelvis": (0, 0.5, -0.6), "chest": (0, -0.5, 1.6), "neck": (0, -1.5, 1.4), "head_top": (0, -3.4, 0.6),
            "shoulder.L": (1.6, -0.5, 1.2), "elbow.L": (3.0, -0.6, 0.0), "wrist.L": (3.8, -1.0, -1.5), "hand_tip.L": (4.2, -1.2, -2.4),
            "hip.L": (0.9, 0.3, -0.9), "knee.L": (1.3, -0.4, -2.2), "ankle.L": (1.6, 0.6, -3.5), "toe.L": (1.8, -0.6, -4.0),
        }),
    ),
    "forest_monster_2": dict(    # Mother Rot: squat giant
        grid=(0.778, 3.0), kind="biped", anims="biped", static_below=0.18,
        style=dict(h=6.0, heavy=True, stride=16, attack="claw"),
        joints=mirror({
            "pelvis": (0, 0.8, -1.6), "chest": (0, -0.4, 0.8), "neck": (0, -1.0, 0.8), "head_top": (0, -3.4, 0.2),
            "shoulder.L": (2.4, -0.3, 0.4), "elbow.L": (3.6, -0.6, -1.0), "wrist.L": (3.6, -2.0, -2.6), "hand_tip.L": (3.4, -2.4, -3.4),
            "hip.L": (1.2, 0.4, -1.8), "knee.L": (1.6, -0.6, -2.6), "ankle.L": (1.4, 0.4, -3.5), "toe.L": (1.4, -0.6, -3.7),
        }),
    ),
    "crocodile": dict(           # Gator Hound
        grid=(0.56, 0.4), kind="quad", anims="quad",
        style=dict(h=0.8, length=5.1, tail_bones=3),
        joints=mirror({
            "pelvis": (0, 1.0, 0.2), "chest": (0, -1.5, 0.2), "neck": (0, -2.6, 0.1), "snout": (0, -4.5, -0.1),
            "tail1": (0, 2.4, 0.0), "tail2": (0, 3.6, -0.3), "tail3": (0, 4.5, -0.4),
            "shoulder.L": (0.5, -1.4, 0.0), "elbow.L": (0.9, -1.5, -0.4), "wrist.L": (1.0, -1.6, -0.7), "ftoe.L": (1.0, -2.0, -0.7),
            "hip.L": (0.5, 1.0, 0.0), "knee.L": (0.9, 1.2, -0.4), "ankle.L": (1.0, 0.9, -0.7), "btoe.L": (1.0, 0.6, -0.7),
        }),
    ),
    "dragon_crocodile": dict(    # Leviathan
        grid=(1.929, 4.0), kind="quad", anims="quad",
        style=dict(h=8.0, length=17.5, heavy=True, tail_bones=3),
        joints=mirror({
            "pelvis": (1.1, 1.8, 0.3), "chest": (1.1, -1.6, 0.4), "neck": (1.1, -2.8, 0.5), "snout": (1.1, -4.5, -0.2),
            "tail1": (0.3, 3.0, 0.0), "tail2": (-1.5, 3.8, -0.5), "tail3": (-3.4, 4.3, -1.0),
            "shoulder.L": (2.0, -1.6, 0.0), "elbow.L": (2.5, -1.6, -1.0), "wrist.L": (2.7, -1.8, -1.9), "ftoe.L": (2.7, -2.3, -2.0),
            "hip.L": (2.0, 1.8, 0.0), "knee.L": (2.5, 1.0, -1.0), "ankle.L": (2.7, 1.6, -1.9), "btoe.L": (2.7, 1.2, -2.0),
        }, cx=1.1),
    ),
}

ANIM_SETS = {"biped": A.biped_set, "maige": A.maige_set, "specs": A.specs_set, "quad": A.quad_set}


def rig(name, cfg, preview_dir):
    cell, cz = cfg["grid"]
    joints = to_world(cfg["joints"], cell, cz)
    mesh = load_mesh(f"{MODELS}/{name}.glb", cfg.get("rotate_z", 0))
    mesh.name = name
    if cfg["kind"] == "quad":
        bones = quad_bones(joints, cfg["style"].get("tail_bones", 3))
    else:
        bones = biped_bones(joints, cfg.get("extra", ()))
    arm = build_armature(bones, name + "_rig")
    bind(mesh, arm, bones, rigid=cfg.get("rigid", False), static_below=cfg.get("static_below"),
         feet=("foot.L", "foot.R", "shin.L", "shin.R"), feet_radius=cfg["style"]["h"] * 0.07)
    anims = ANIM_SETS[cfg["anims"]](cfg["style"])
    bake_actions(arm, anims)
    if preview_dir:
        render_preview(arm, mesh, anims, preview_dir, name, tile=160)
    export(mesh, arm, f"{MODELS}/{name}_animated.glb")


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", nargs="*")
    ap.add_argument("--preview", default="")
    a = ap.parse_args(argv)
    for name, cfg in CHARACTERS.items():
        if a.only and name not in a.only:
            continue
        print(f"[rig] ===== {name}")
        rig(name, cfg, a.preview)


main()
