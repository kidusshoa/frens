"""
Generate game/scenes/maps/lowtown.tscn: the Prologue map, the old city under the Spire.

  python3 tools/maps/lowtown.py

Layout (north is -Z, the player walks south -> north):
  Pod Row (z 60..95)      Fren wakes in his Comfy Pod. Grandma's cross. Feed screens.
  Main Street (z 60..-20) ruined blocks, a Watcher overhead, a police van with the handgun.
  Cross street (z -30)    east: walled courtyard with a prayer cross. west: the Rot.
  The Plaza (z -38..-70)  prison truck + caged fren, Sentinels, Feed relay tower, helicopter (rifle).
  Checkpoint (z -78..-90) Ascendancy barrier and an Ascended Enforcer. North exit -> the Bog.
Edit positions here and re-run; the .tscn is generated, don't hand-edit it.
"""
import os, sys
sys.path.insert(0, os.path.dirname(__file__))
from tscn import Scene, xform, color, vec2, vec3, q

HALF = 100   # map is 200 x 200 m
s = Scene("Lowtown", "res://scripts/world/map.gd")

prop = s.script("res://scripts/world/static_prop.gd", "prop")
enemy = s.script("res://scripts/enemies/enemy.gd", "enemy")
cage = s.script("res://scripts/world/cage.gd", "cage")
npc = s.script("res://scripts/world/npc.gd", "npc")
pickup = s.script("res://scripts/world/pickup.gd", "pickup")
prayer = s.script("res://scripts/world/prayer_point.gd", "prayer")
flicker = s.script("res://scripts/world/flicker_light.gd", "flicker")
intro = s.script("res://scripts/world/intro.gd", "intro")
exit_script = s.script("res://scripts/world/map_exit.gd", "exit")
atmosphere = s.script("res://scripts/world/atmosphere.gd", "atmosphere")
player = s.scene("res://scenes/player.tscn", "player")

# --- Resources ---------------------------------------------------------------
s.sub_resource("FastNoiseLite", "ground_noise", frequency="0.08", fractal_octaves="4")
s.sub_resource("NoiseTexture2D", "ground_tex", width="512", height="512", seamless="true",
               noise='SubResource("ground_noise")')
s.sub_resource("StandardMaterial3D", "ground_mat", albedo_color=color(0.2, 0.2, 0.18),
               albedo_texture='SubResource("ground_tex")', roughness="1.0",
               uv1_scale=vec3(0.08, 0.08, 0.08), uv1_triplanar="true")
s.sub_resource("PlaneMesh", "ground_mesh", material='SubResource("ground_mat")', size=vec2(50, 50))
s.sub_resource("BoxShape3D", "ground_shape", size=vec3(2 * HALF, 1, 2 * HALF))
s.sub_resource("BoxShape3D", "wall_shape", size=vec3(2 * HALF, 20, 2))
s.sub_resource("BoxShape3D", "exit_shape", size=vec3(24, 8, 4))

# --- Root, atmosphere, ground, bounds ------------------------------------------
s.node("Lowtown", "Node3D", parent=None, script='ExtResource("root_script")', map_name=q("Lowtown"),
       map_size=str(2 * HALF))
s.node("Atmosphere", "Node3D", script=atmosphere,
       skyline="1.0", spire_bearing_deg="0.0", spire_height="0.42",
       moon_direction=vec3(-0.45, 0.5, -0.74), horizon_warm=color(0.66, 0.44, 0.22),
       fog_color=color(0.13, 0.13, 0.12), fog_density="0.016", lightning_interval=vec2(6, 16))
s.node("Intro", "Node", script=intro)
g = s.node("Ground", "StaticBody3D")
for i in range(4):          # chunks, so each light only touches nearby ground (mobile light limits)
    for j in range(4):
        s.node("Chunk", "MeshInstance3D", parent=g, mesh='SubResource("ground_mesh")',
               transform=xform(-75 + i * 50, 0, -75 + j * 50))
s.node("Shape", "CollisionShape3D", parent=g, transform=xform(0, -0.5, 0), shape='SubResource("ground_shape")')
b = s.node("Bounds", "StaticBody3D")
for x, z, r in ((0, -HALF, 0), (0, HALF, 0), (-HALF, 0, 90), (HALF, 0, 90)):
    s.node("Wall", "CollisionShape3D", parent=b, transform=xform(x, 10, z, r), shape='SubResource("wall_shape")')

for group in ("Spawns", "Streets", "Buildings", "Props", "Lights", "Items", "Frens", "Enemies", "Exits"):
    s.node(group, "Node3D")


def P(model, x, z, rot=0.0, scale=1.0, parent="Props", collision=True, y=0.0, name=None):
    props = {"transform": xform(x, y, z, rot, scale), "script": prop, "model": s.model(model)}
    if not collision:
        props["collision"] = "false"
    return s.node(name or model.title().replace("_", ""), "Node3D", parent=parent, **props)


# --- Spawns ------------------------------------------------------------------------
FREN_POD = (6.8, 85)
s.node("Default", "Marker3D", parent="Spawns", transform=xform(FREN_POD[0], 0.1, 80.5))
s.node("FromBog", "Marker3D", parent="Spawns", transform=xform(0, 0.1, -88, 180))

# --- Streets ----------------------------------------------------------------------
for z in (50, 30, 10, -10, -50, -70, -90):          # Main Street, north-south
    P("road_tile", 0, z, parent="Streets", collision=False)
for x in (-40, -20, 0, 20, 40):                     # cross street (east-west) and Pod Row
    P("road_tile", x, -30, 90, parent="Streets", collision=False)
for x in (-20, 0, 20):
    P("road_tile", x, 70, 90, parent="Streets", collision=False)
for z in (50, 30, 10, -10):                         # sidewalks, curbs toward the road
    P("sidewalk_tile", -5.5, z, 0, parent="Streets", collision=False)
    P("sidewalk_tile", 5.5, z, 180, parent="Streets", collision=False)

# --- Buildings --------------------------------------------------------------------
# Pod Row: the Ascendancy's Comfy Pods, facing the street (north). Fren's pod is the
# bottom-left one of the middle block, which lands at x = +6.8 after turning around.
for x in (-24, 0, 24):
    P("comfy_pod_block", x, 88 if x else 90, 180, parent="Buildings")
P("fren_blanket", FREN_POD[0], 83.2, 160, collision=False)

# Main Street, west side faces east (+X), east side faces west (-X).
for model, z, depth in (("city_block_a", 45, 10), ("city_block_c", 24, 9), ("city_block_b", 7, 9),
                        ("city_block_d", -12, 12)):
    P(model, -(7.5 + depth / 2), z, 90, parent="Buildings")
for model, z, depth in (("city_block_d", 46, 12), ("city_block_b", 31, 9), ("city_block_a", 14, 10),
                        ("city_block_c", -10, 9)):
    P(model, 7.5 + depth / 2, z, -90, parent="Buildings")
# Second row and the plaza edges.
P("city_block_d", -38, 42, 90, parent="Buildings")
P("abandoned_apartment_2", -44, 6, 90, parent="Buildings")
P("city_block_b", -58, -36, 0, parent="Buildings")
P("abandoned_apartment", 42, 40, -90, parent="Buildings")
P("city_block_a", 44, 8, -90, parent="Buildings")
P("city_block_c", 58, -44, 180, parent="Buildings")
P("city_block_b", -40, -82, 30, parent="Buildings")
P("city_block_d", 36, -88, -20, parent="Buildings")
P("antena_tower", 34, -64, 0, parent="Buildings")
# Far backdrop beyond the bounds: silhouettes in the fog.
for model, x, z, r, sc in (("sky_craper", 55, -125, 0, 0.8), ("abandoned_apartment", -40, -128, 0, 1.3),
                           ("abandoned_apartment_2", -125, -20, 90, 1.4), ("abandoned_apartment", 125, 30, -90, 1.2),
                           ("city_block_b", -120, 70, 90, 2.0), ("city_block_a", 120, -70, -90, 1.6),
                           ("city_block_d", -40, 118, 180, 1.8), ("city_block_b", 45, 120, 180, 2.0),
                           ("sky_craper", -110, -110, 30, 0.6)):
    P(model, x, z, r, sc, parent="Buildings", collision=False, name="Backdrop")

# --- Street clutter ---------------------------------------------------------------
for x, z, r in ((-8, 40, 0), (7.5, 4, 40), (-20, -36, 10), (15, -70, 70), (-30, 62, 0), (30, 58, 120),
                (-16, -64, 0), (24, 70, 30)):
    P("rubble_pile", x, z, r)
for x, z, r in ((3, 35, 20), (-2, -16, -10), (-9, -78, 0), (-6, -78, 0), (6, -78, 0), (9, -78, 0), (-12, 60, 80)):
    P("street_barrier", x, z, r)
P("car_van", -2.5, 20, 25, name="PoliceVan")
P("car_van", 2.5, -38, -70)
P("car_van", -9, -44, 15)
P("abandoned_helicopter", -24, -60, 35)
P("military_cargo", 6, -46, 90, name="PrisonTruck")
P("stage_checkpoint", 0, -84, 0, name="Checkpoint")
for x, z in ((-6, 58), (20, -48), (-26, -26)):
    P("wooden_crate_and_barrels", x, z, 30)
for x, z in ((-18, 72), (20, 64), (31, -8), (-40, -68), (-52, 20)):
    P("dead_tree", x, z, x * 7 % 360)

# Feed screens with the Ascendancy's slogans (the text sits on the screen, Label3D).
SCREENS = (
    (-11, 63, 15, "YOU'LL OWN NOTHING.\nYOU'LL FEEL NOTHING.\nFEELS GOOD, MAN."),
    (9.5, 22, -25, "STAY COMFY.\nSTAY CONNECTED.\nSTAY IN YOUR POD."),
    (-15, -42, 30, "PRAYER IS A SYMPTOM.\nREPORT IT."),
    (15, -58, -15, "THE SPIRE\nLOVES YOU."),
    (-10, -86, 10, "SWAMP DRAINED: 100%\nHAVE A NICE DAY."),
)
for x, z, r, text in SCREENS:
    n = P("feed_screen", x, z, r, name="FeedScreen")
    s.node("Slogan", "Label3D", parent=n, transform=xform(0, 6.8, 0.25), text=q(text), font_size="96",
           pixel_size="0.0045", modulate=color(0.75, 1.0, 0.95), outline_size="0", line_spacing="-8.0")
    s.node("Glow", "OmniLight3D", parent=n, transform=xform(0, 6.5, 2.5), light_color=color(0.3, 0.9, 0.85),
           light_energy="1.2", omni_range="12.0")

# Street lights: most are dead, a few still burn (some flicker).
for x, z, lit in ((-6.8, 55, "on"), (6.8, 35, "dead"), (-6.8, 15, "flicker"), (6.8, -5, "on"),
                  (-6.8, -25, "flicker"), (12, -40, "on"), (-12, -66, "on"), (6.8, -76, "flicker")):
    n = P("street_light", x, z, 90 if x < 0 else -90, parent="Lights")
    if lit != "dead":
        light = {"transform": xform(0, 5.6, 0), "light_color": color(1.0, 0.62, 0.3), "light_energy": "2.0",
                 "omni_range": "13.0", "shadow_enabled": "false"}
        if lit == "flicker":
            light["script"] = flicker
        s.node("Lamp", "OmniLight3D", parent=n, **light)

# --- Prayer courtyard (east of Main Street, open to the cross street) ------------
for x, z, r in ((25, -3, 0), (31, -3, 0), (35, -9, 90), (35, -15, 90), (22, -9, 90)):
    P("broken_wall", x, z, r)
s.node("PrayerCross", "Node3D", parent="Props", transform=xform(29, 0, -12, 180), script=prayer,
       model=s.model("antique_cross"))

# --- Items ---------------------------------------------------------------------------
ITEMS = (
    ("cross", 4.6, 80.0, None),
    ("herbs", -3, 64, None), ("herbs", 18, -44, None), ("herbs", -12, -70, None), ("herbs", 30, -20, None),
    ("handgun", -5.5, 17, "rusty_handgun"), ("bullets", -5.5, 14.5, None),
    ("bullets", 3, -22, None), ("bullets", -6, -62, None),
    ("rifle", -18, -55, "sniper_rifle"), ("shells", -21, -52, None),
)
for item, x, z, model in ITEMS:
    props = {"transform": xform(x, 0, z), "script": pickup, "item": q(item)}
    if model:
        props["model"] = s.model(model)
    s.node(item.title().replace("_", ""), "Node3D", parent="Items", **props)

# --- Caged frens ----------------------------------------------------------------------
# Each caged fren wears a different costume (tools/blender/costumes.py). The truck's prisoner
# still wears the Comfy Pod uniform and the Feed visor.
for name, fid, disp, x, z, costume in (
        ("TruckCage", "lowtown_fren_1", "a fren from the prison truck", 6, -41.5, "pod"),
        ("AlleyCage", "lowtown_fren_2", "a fren hiding in the alley", -11, 13.3, "beanie"),
        ("RelayCage", "lowtown_fren_3", "a fren chained at the relay", 22, -54, "rain")):
    c = s.node(name, "Node3D", parent="Frens", transform=xform(x, 0, z), script=cage, fren_id=q(fid),
               display_name=q(disp), free_radius="5.0")
    s.node("Cage", "Node3D", parent=c, transform=xform(0, 0, 0, 0, 1.5), script=prop, model=s.model("frog_nest"))
    s.node("Prisoner", "Node3D", parent=c, script=npc, model=s.model("fren_%s_animated" % costume), collision="false",
           visible="false")

# --- Enemies ----------------------------------------------------------------------------
SENTINEL = dict(display_name=q("Sentinel"), kind="0", model=s.model("robot_2_animated"), max_hp="60", speed="2.5",
                ranged="true", attack_damage="6", attack_cooldown="1.5")
WATCHER = dict(display_name=q("Watcher"), kind="0", model=s.model("drone"), max_hp="30", speed="3.5",
               ranged="true", flies="true", attack_damage="4", attack_cooldown="2.0")
for name, x, y, z, stats in (("Watcher", 0, 5, 30, WATCHER), ("Sentinel", -2, 0, -6, SENTINEL),
                             ("Sentinel", -6, 0, -52, SENTINEL), ("Sentinel", 12, 0, -57, SENTINEL),
                             ("Watcher", 4, 6, -62, WATCHER)):
    s.node(name, "CharacterBody3D", parent="Enemies", transform=xform(x, y, z), script=enemy, **stats)
s.node("TheRot", "CharacterBody3D", parent="Enemies", transform=xform(-36, 0, -32, 90), script=enemy,
       display_name=q("The Rot"), kind="1", model=s.model("forest_monster_animated"), max_hp="70", speed="4.0",
       attack_damage="12")
s.node("Enforcer", "CharacterBody3D", parent="Enemies", transform=xform(0, 0, -89), script=enemy,
       display_name=q("Ascended Enforcer"), kind="2", model=s.model("armored_warrior_animated"), max_hp="80",
       speed="3.0", attack_damage="12")

# --- Exit north to the Bog --------------------------------------------------------------
e = s.node("ToBog", "Area3D", parent="Exits", transform=xform(0, 4, -(HALF - 3)), script=exit_script,
           target_map=q("res://scenes/maps/bog.tscn"), target_spawn=q("FromLowtown"))
s.node("Shape", "CollisionShape3D", parent=e, shape='SubResource("exit_shape")')

s.node("Player", None, instance=player, transform=xform(FREN_POD[0], 0.1, 80.5))

s.write(os.path.join(os.path.dirname(__file__), "../../game/scenes/maps/lowtown.tscn"))
