"""
Generate game/scenes/maps/lowtown.tscn: the Prologue map, the old city under the Spire.

  python3 tools/maps/lowtown.py

Layout (north is -Z, the player walks south -> north):
  Pod Row (z 60..95)      Fren wakes in his Comfy Pod. Grandma's cross. Feed screens.
  Main Street (z 60..-20) ruined blocks, a Watcher overhead, a police van with the handgun.
  Cross street (z -30)    east: walled courtyard with a prayer cross. west: the Rot.
  The Plaza (z -38..-70)  prison truck + caged fren, Sentinels, Feed relay tower, helicopter (rifle).
  Checkpoint (z -78..-90) Ascendancy barrier and an Ascended Enforcer.
  Floodgate (z -95..-155) drained canal edge, the road north -> the Bog.
  Pod Stacks (z 100..155) endless rows of Comfy Pods behind Fren's own.
  Market Quarter (west, x -70..-150) dead market stalls, a wayside cross, a fren hung up as a warning.
  Rail Yard / Depot (east, x 70..150) the prison convoy's depot; Fren's car in a half-ruined garage.
  East highway (z -30) -> the Rust Flats. Too far to walk: only the car gets through.
Edit positions here and re-run; the .tscn is generated, don't hand-edit it.
"""
import os, sys
sys.path.insert(0, os.path.dirname(__file__))
from tscn import Scene, xform, color, vec2, vec3, q

HALF = 160   # map is 320 x 320 m
CHUNK = 64   # ground chunk size (5 x 5 chunks)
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
s.sub_resource("PlaneMesh", "ground_mesh", material='SubResource("ground_mat")', size=vec2(CHUNK, CHUNK))
s.sub_resource("BoxShape3D", "ground_shape", size=vec3(2 * HALF, 1, 2 * HALF))
s.sub_resource("BoxShape3D", "wall_shape", size=vec3(2 * HALF, 20, 2))
s.sub_resource("BoxShape3D", "exit_shape", size=vec3(24, 8, 4))
s.sub_resource("BoxShape3D", "highway_exit_shape", size=vec3(4, 8, 30))

# --- Root, atmosphere, ground, bounds ------------------------------------------
s.node("Lowtown", "Node3D", parent=None, script='ExtResource("root_script")', map_name=q("Lowtown"),
       map_size=str(2 * HALF))
s.node("Atmosphere", "Node3D", script=atmosphere,
       skyline="1.0", spire_bearing_deg="0.0", spire_height="0.42",
       moon_direction=vec3(-0.45, 0.5, -0.74), horizon_warm=color(0.66, 0.44, 0.22),
       fog_color=color(0.13, 0.13, 0.12), fog_density="0.016", lightning_interval=vec2(6, 16))
s.node("Intro", "Node", script=intro)
g = s.node("Ground", "StaticBody3D")
N = 2 * HALF // CHUNK
for i in range(N):          # chunks, so each light only touches nearby ground (mobile light limits)
    for j in range(N):
        s.node("Chunk", "MeshInstance3D", parent=g, mesh='SubResource("ground_mesh")',
               transform=xform(-HALF + CHUNK / 2 + i * CHUNK, 0, -HALF + CHUNK / 2 + j * CHUNK))
s.node("Shape", "CollisionShape3D", parent=g, transform=xform(0, -0.5, 0), shape='SubResource("ground_shape")')
b = s.node("Bounds", "StaticBody3D")
for x, z, r in ((0, -HALF, 0), (0, HALF, 0), (-HALF, 0, 90), (HALF, 0, 90)):
    s.node("Wall", "CollisionShape3D", parent=b, transform=xform(x, 10, z, r), shape='SubResource("wall_shape")')

for group in ("Spawns", "Streets", "Buildings", "Props", "Lights", "Items", "Frens", "Enemies", "Vehicles", "Exits"):
    s.node(group, "Node3D")


def P(model, x, z, rot=0.0, scale=1.0, parent="Props", collision=True, y=0.0, name=None):
    props = {"transform": xform(x, y, z, rot, scale), "script": prop, "model": s.model(model)}
    if not collision:
        props["collision"] = "false"
    return s.node(name or model.title().replace("_", ""), "Node3D", parent=parent, **props)


# --- Spawns ------------------------------------------------------------------------
FREN_POD = (6.8, 85)
s.node("Default", "Marker3D", parent="Spawns", transform=xform(FREN_POD[0], 0.1, 80.5))
s.node("FromBog", "Marker3D", parent="Spawns", transform=xform(0, 0.1, -148, 180))
s.node("FromRustFlats", "Marker3D", parent="Spawns", transform=xform(146, 0.1, -30, 90))   # looking west

# --- Streets ----------------------------------------------------------------------
for z in (50, 30, 10, -10, -50, -70, -90, -110, -130, -150):   # Main Street, north-south
    P("road_tile", 0, z, parent="Streets", collision=False)
for x in range(-140, 160, 20):                      # cross street (east-west): the highway east, the market west
    P("road_tile", x, -30, 90, parent="Streets", collision=False)
for x in (-20, 0, 20):
    P("road_tile", x, 70, 90, parent="Streets", collision=False)
for z in (50, 30, 10, -10):                         # sidewalks, curbs toward the road
    P("sidewalk_tile", -5.5, z, 0, parent="Streets", collision=False)
    P("sidewalk_tile", 5.5, z, 180, parent="Streets", collision=False)

for z in (-10, 10, 30, -50):                        # market lane
    P("road_tile", -100, z, parent="Streets", collision=False)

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
for model, x, z, r, sc in (("sky_craper", 75, -185, 0, 0.8), ("abandoned_apartment", -60, -188, 0, 1.3),
                           ("abandoned_apartment_2", -185, -20, 90, 1.4), ("abandoned_apartment", 185, 60, -90, 1.2),
                           ("city_block_b", -180, 90, 90, 2.0), ("city_block_a", 185, -100, -90, 1.6),
                           ("city_block_d", -60, 180, 180, 1.8), ("city_block_b", 65, 182, 180, 2.0),
                           ("sky_craper", -170, -170, 30, 0.6), ("city_block_c", 180, 150, -90, 2.0)):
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
    (-96, 48, 180, "BUY NOTHING.\nNEED NOTHING.\nTHE SPIRE PROVIDES."),
    (100, -26, 0, "TRANSIT SUSPENDED.\nYOU ARE ALREADY WHERE\nYOU NEED TO BE."),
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
                  (-6.8, -25, "flicker"), (12, -40, "on"), (-12, -66, "on"), (6.8, -76, "flicker"),
                  (-60, -24, "on"), (-95, 20, "flicker"), (-106, -20, "on"), (-118, -36, "dead"),
                  (60, -36, "dead"), (92, -24, "on"), (118, -26, "flicker"), (140, -24, "on"),
                  (-6.8, -112, "flicker"), (6.8, -140, "dead"), (-6.8, 104, "on"), (6.8, 128, "flicker")):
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

# --- Pod Stacks (south): rows and rows of Comfy Pods, all of them empty now ---------
for z, r in ((112, 0), (136, 180)):
    for x in (-60, -36, -12, 12, 36, 60):
        P("comfy_pod_block", x, z, r, parent="Buildings")
for x, z in ((-24, 124), (30, 150), (-50, 150)):
    P("rubble_pile", x, z, x * 3 % 360)

# --- Floodgate (north of the checkpoint): the drained canal, the road to the Bog ----------
for x, z, r in ((-14, -104, 0), (14, -104, 0), (-20, -122, 90), (20, -128, 90), (-8, -140, 20), (10, -146, -15)):
    P("broken_wall", x, z, r)
for x, z in ((-34, -118), (36, -130), (-48, -146), (52, -110)):
    P("forest_swamp_patch", x, z, x * 5 % 360, 2.0, collision=False)
for x, z in ((-26, -100), (28, -112), (-40, -136), (44, -150), (-12, -126)):
    P("dead_tree", x, z, z * 7 % 360)
P("rubble_pile", 6, -118, 40)
P("street_barrier", -3, -154, 0)
P("street_barrier", 4, -154, 10)

# --- Market Quarter (west) -----------------------------------------------------------------
for model, x, z, r in (("city_block_a", -134, 22, 90), ("city_block_c", -134, -6, 90), ("city_block_d", -134, -54, 90),
                       ("city_block_b", -70, 26, -90), ("abandoned_apartment_2", -76, -64, -90),
                       ("city_block_a", -104, 56, 180), ("city_block_c", -108, -84, 0)):
    P(model, x, z, r, parent="Buildings")
for x, z, r in ((-90, 12, 90), (-112, 18, -90), (-90, -12, 90), (-112, -14, -90)):
    P("rustic_wooden_hut", x, z, r, 0.8, name="MarketStall")
for x, z, r in ((-92, 2, 10), (-110, 4, 40), (-94, 30, 0), (-108, -40, 80), (-92, -52, 15)):
    P("wooden_crate_and_barrels", x, z, r)
for x, z, r in ((-96, -22, 30), (-106, 36, 0), (-88, 40, 60)):
    P("old_wooden_crate", x, z, r)
for x, z, r in ((-120, -36, 90), (-120, -24, 90), (-80, 40, 0)):
    P("old_wooden_fence", x, z, r)
P("car_van", -98, 44, 70)
P("dead_tree", -118, 40, 50)
s.node("WaysideCross", "Node3D", parent="Props", transform=xform(-122, 0, -30, 90), script=prayer,
       model=s.model("antique_cross"))

# --- Rail Yard and Depot (east) ---------------------------------------------------------------
for x, z, r in ((80, -52, 0), (88, -52, 0), (96, -52, 0), (80, -68, 0), (88, -68, 0), (112, -62, 90),
                (126, -54, 90), (132, -72, 20)):
    P("military_cargo", x, z, r, name="ConvoyTruck")
for model, x, z, r in (("city_block_d", 84, 20, 180), ("city_block_b", 132, 28, 180), ("abandoned_apartment", 140, -100, 0),
                       ("city_block_a", 72, -96, 0), ("city_block_c", 104, 42, 180)):
    P(model, x, z, r, parent="Buildings")
# The garage: three broken walls, open to the east. Fren's car waits inside.
for x, z, r in ((112, -7, 0), (112, -21, 0), (106.5, -14, 90)):
    P("broken_wall", x, z, r, name="GarageWall")
for x, z, r in ((96, -4, 20), (122, -2, 0), (100, -84, 60), (140, -46, 10)):
    P("wooden_crate_and_barrels", x, z, r)
for x, z, r in ((76, -40, 90), (76, -20, 90), (145, -42, 70), (145, -18, 110)):
    P("street_barrier", x, z, r)
for x, z in ((90, -36), (118, -38), (130, 0)):
    P("rubble_pile", x, z, x % 360)
P("antena_tower", 128, -88, 0)
n = P("wooden_signpost", 138, -38, -90, name="HighwaySign")
s.node("Sign", "Label3D", parent=n, transform=xform(0, 2.6, 0.2), text=q("EAST HIGHWAY\nTHE RUST FLATS  >"),
       font_size="64", pixel_size="0.006", modulate=color(0.95, 0.85, 0.6), outline_size="12", billboard="1")
s.node("FrenCar", None, parent="Vehicles", instance=s.scene("res://scenes/vehicles/fren_car.tscn", "car"),
       transform=xform(114, 0.4, -14, 90))

# --- Items ---------------------------------------------------------------------------
ITEMS = (
    ("cross", 4.6, 80.0, None),
    ("herbs", -3, 64, None), ("herbs", 18, -44, None), ("herbs", -12, -70, None), ("herbs", 30, -20, None),
    ("handgun", -5.5, 17, "rusty_handgun"), ("bullets", -5.5, 14.5, None),
    ("bullets", 3, -22, None), ("bullets", -6, -62, None),
    ("rifle", -18, -55, "sniper_rifle"), ("shells", -21, -52, None),
    ("herbs", -90, 20, None), ("bullets", -115, 6, None), ("shells", -104, -42, None),
    ("bullets", 100, -36, None), ("herbs", 128, -8, None), ("shells", 84, -60, None),
    ("herbs", 30, 104, None), ("herbs", -18, -128, None),
)
for item, x, z, model in ITEMS:
    props = {"transform": xform(x, 0, z), "script": pickup, "item": q(item)}
    if model:
        props["model"] = s.model(model)
    s.node(item.title().replace("_", ""), "Node3D", parent="Items", **props)

# --- Caged frens ----------------------------------------------------------------------
# Each caged fren wears a different costume (tools/blender/costumes.py). The truck's prisoner
# still wears the Comfy Pod uniform and the Feed visor.
# What each says when freed (the dialogue box). Pip, in the truck, sends Fren east.
LINES = {
    "pod": [["Pip", "You... you're awake? Nobody wakes up."],
            ["Fren", "The Feed went quiet. Where is everyone?"],
            ["Pip", "Trucks. Every night. They load the pods and drive them east, out to the Rust Flats."],
            ["Pip", "There's a camp out there. Hundreds of us, in cages, plugged into the Feed."],
            ["Fren", "The Rust Flats? That's days of walking across nothing."],
            ["Pip", "So don't walk. There's an old car in the depot, east past the rail yard. Nobody's touched it in years."],
            ["The Voice", "Go east, Fren. They are waiting for you."]],
    "beanie": [["Moss", "Shh! The Sentinels walk the same loop every night."],
               ["Moss", "Stay out of their sight and they never look twice. Crouch with HIDE and they barely see you at all."],
               ["Moss", "But if you shoot, the whole street hears it."]],
    "rain": [["Drizzle", "The relay tower talks to the Spire. When lightning hits it, the Feed stutters."],
             ["Drizzle", "That's when I can think. Like now. Thank you, fren."]],
    "scarf": [["Ash", "They hung this cage in the market so everyone would see."],
              ["Ash", "Nobody looked. Nobody ever looks up from the Feed."],
              ["Ash", "There's an old wayside cross at the end of the market. Pray there, fren. It helps."]],
}


def lines_value(lines):
    import json
    return "[" + ", ".join("[%s, %s]" % (json.dumps(a), json.dumps(b)) for a, b in lines) + "]"


for name, fid, disp, x, z, costume in (
        ("TruckCage", "lowtown_fren_1", "Pip, from the prison truck", 6, -41.5, "pod"),
        ("AlleyCage", "lowtown_fren_2", "Moss, hiding in the alley", -11, 13.3, "beanie"),
        ("RelayCage", "lowtown_fren_3", "Drizzle, chained at the relay", 22, -54, "rain"),
        ("MarketCage", "lowtown_fren_4", "Ash, hung in the market", -100, 0, "scarf")):
    extra = {"story_flag": q("heard_rust_flats")} if costume == "pod" else {}
    c = s.node(name, "Node3D", parent="Frens", transform=xform(x, 0, z), script=cage, fren_id=q(fid),
               display_name=q(disp), free_radius="5.0", freed_lines=lines_value(LINES[costume]), **extra)
    s.node("Cage", "Node3D", parent=c, transform=xform(0, 0, 0, 0, 1.5), script=prop, model=s.model("frog_nest"))
    s.node("Prisoner", "Node3D", parent=c, script=npc, model=s.model("fren_%s_animated" % costume), collision="false",
           visible="false")

# --- Enemies ----------------------------------------------------------------------------
SENTINEL = dict(display_name=q("Sentinel"), kind="0", model=s.model("robot_2_animated"), max_hp="60", speed="2.5",
                ranged="true", attack_damage="6", attack_cooldown="1.5", patrol_radius="10.0", fov_deg="130.0")
WATCHER = dict(display_name=q("Watcher"), kind="0", model=s.model("drone"), max_hp="30", speed="3.5",
               ranged="true", flies="true", attack_damage="4", attack_cooldown="2.0", patrol_radius="16.0",
               fov_deg="220.0", sight_range="20.0")
ROT = dict(display_name=q("The Rot"), kind="1", model=s.model("forest_monster_animated"), max_hp="70", speed="4.0",
           attack_damage="12", patrol_radius="10.0", walk_speed_ratio="0.35")
for name, x, y, z, rot, stats in (
        ("Watcher", 0, 5, 30, 0, WATCHER), ("Sentinel", -2, 0, -6, 180, SENTINEL),
        ("Sentinel", -6, 0, -52, 0, SENTINEL), ("Sentinel", 12, 0, -57, 90, SENTINEL), ("Watcher", 4, 6, -62, 0, WATCHER),
        ("TheRot", -36, 0, -32, 90, ROT),
        # Market Quarter
        ("Sentinel", -96, 0, -30, 90, SENTINEL), ("Watcher", -100, 6, 16, 0, WATCHER), ("TheRot", -116, 0, 30, 180, ROT),
        # Rail Yard and Depot
        ("Sentinel", 90, 0, -42, -90, SENTINEL), ("Sentinel", 124, 0, -40, 180, SENTINEL),
        ("Sentinel", 104, 0, -2, 90, SENTINEL), ("Watcher", 116, 6, -28, 0, WATCHER),
        # Floodgate
        ("Sentinel", 6, 0, -122, 0, SENTINEL), ("TheRot", -30, 0, -140, 90, ROT)):
    s.node(name, "CharacterBody3D", parent="Enemies", transform=xform(x, y, z, rot), script=enemy, **stats)
s.node("Enforcer", "CharacterBody3D", parent="Enemies", transform=xform(0, 0, -89), script=enemy,
       display_name=q("Ascended Enforcer"), kind="2", model=s.model("armored_warrior_animated"), max_hp="80",
       speed="3.0", attack_damage="12", patrol_radius="0.0", leash="30.0")

# --- Exit east: the highway to the Rust Flats (car only) ---------------------------------
e = s.node("ToRustFlats", "Area3D", parent="Exits", transform=xform(HALF - 3, 4, -30), script=exit_script,
           target_map=q("res://scenes/maps/rust_flats.tscn"), target_spawn=q("FromLowtown"), needs_vehicle="true")
s.node("Shape", "CollisionShape3D", parent=e, shape='SubResource("highway_exit_shape")')

# --- Exit north to the Bog --------------------------------------------------------------
e = s.node("ToBog", "Area3D", parent="Exits", transform=xform(0, 4, -(HALF - 3)), script=exit_script,
           target_map=q("res://scenes/maps/bog.tscn"), target_spawn=q("FromLowtown"))
s.node("Shape", "CollisionShape3D", parent=e, shape='SubResource("exit_shape")')

s.node("Player", None, instance=player, transform=xform(FREN_POD[0], 0.1, 80.5))

s.write(os.path.join(os.path.dirname(__file__), "../../game/scenes/maps/lowtown.tscn"))
