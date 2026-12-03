"""
Generate game/scenes/maps/rust_flats.tscn: the Rust Flats, east of Lowtown across the dead plain.
Fren drives here after Pip tells him the prisoners were trucked east.

  python3 tools/maps/rust_flats.py

Layout (480 x 480 m, the highway runs west -> east along z = 0):
  West edge (x -235)        the highway from Lowtown. Fren arrives in his car.
  The Flats                 rust-colored waste: wrecks, dead trees, Feed relay towers, a Swarm nest.
  Junction Town (x 0..70)   a ruined crossroads town with a wayside cross (prayer).
  The crash (x -80, z 110)  a downed aircraft south of the road, nested with the Swarm.
  Camp Mercy (x 140..210)   the Ascendancy's prison camp: fences, trucks, caged frens, and Specs.
"""
import json, os, sys
sys.path.insert(0, os.path.dirname(__file__))
from tscn import Scene, xform, color, vec2, vec3, q

HALF = 240
CHUNK = 80
s = Scene("RustFlats", "res://scripts/world/map.gd")

prop = s.script("res://scripts/world/static_prop.gd", "prop")
enemy = s.script("res://scripts/enemies/enemy.gd", "enemy")
cage = s.script("res://scripts/world/cage.gd", "cage")
npc = s.script("res://scripts/world/npc.gd", "npc")
pickup = s.script("res://scripts/world/pickup.gd", "pickup")
prayer = s.script("res://scripts/world/prayer_point.gd", "prayer")
flicker = s.script("res://scripts/world/flicker_light.gd", "flicker")
beat = s.script("res://scripts/world/story_beat.gd", "beat")
exit_script = s.script("res://scripts/world/map_exit.gd", "exit")
atmosphere = s.script("res://scripts/world/atmosphere.gd", "atmosphere")
player = s.scene("res://scenes/player.tscn", "player")


def lines_value(lines):
    return "[" + ", ".join("[%s, %s]" % (json.dumps(a), json.dumps(b)) for a, b in lines) + "]"


# --- Resources ---------------------------------------------------------------
s.sub_resource("FastNoiseLite", "ground_noise", frequency="0.05", fractal_octaves="5")
s.sub_resource("NoiseTexture2D", "ground_tex", width="512", height="512", seamless="true",
               noise='SubResource("ground_noise")')
s.sub_resource("StandardMaterial3D", "ground_mat", albedo_color=color(0.36, 0.22, 0.14),
               albedo_texture='SubResource("ground_tex")', roughness="1.0",
               uv1_scale=vec3(0.05, 0.05, 0.05), uv1_triplanar="true")
s.sub_resource("PlaneMesh", "ground_mesh", material='SubResource("ground_mat")', size=vec2(CHUNK, CHUNK))
s.sub_resource("BoxShape3D", "ground_shape", size=vec3(2 * HALF, 1, 2 * HALF))
s.sub_resource("BoxShape3D", "wall_shape", size=vec3(2 * HALF, 20, 2))
s.sub_resource("BoxShape3D", "highway_exit_shape", size=vec3(4, 8, 30))

# --- Root, atmosphere, ground, bounds ------------------------------------------
s.node("RustFlats", "Node3D", parent=None, script='ExtResource("root_script")', map_name=q("The Rust Flats"),
       map_size=str(2 * HALF))
s.node("Atmosphere", "Node3D", script=atmosphere,
       skyline="0.35", treeline="0.0", spire_bearing_deg="45.0", spire_height="0.3", cloud_cover="0.55",
       moon_direction=vec3(0.5, 0.45, -0.74), horizon_warm=color(0.78, 0.42, 0.18),
       horizon_sick=color(0.5, 0.36, 0.22), ambient_color=color(0.46, 0.38, 0.36),
       fog_color=color(0.2, 0.14, 0.1), fog_density="0.012", lightning_interval=vec2(9, 22))
g = s.node("Ground", "StaticBody3D")
N = 2 * HALF // CHUNK
for i in range(N):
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


# --- Spawns and arrival ------------------------------------------------------------
s.node("Default", "Marker3D", parent="Spawns", transform=xform(-222, 0.1, 0, -90))      # looking east
s.node("FromLowtown", "Marker3D", parent="Spawns", transform=xform(-222, 0.1, 0, -90))
s.node("Arrival", "Node", script=beat, flag=q("arrived_rust_flats"), delay="2.0", lines=lines_value([
    ["Fren", "So this is the Rust Flats. Nothing out here but wind and old wrecks."],
    ["Radio", "*kzzt* ...convoy nine arrived at Camp Mercy. All pods accounted for. Relocation is a gift... *kzzt*"],
    ["Fren", "Camp Mercy. Straight down the highway, then."],
    ["The Voice", "Keep the car close, Fren. The flats are wide, and the Swarm nests in the wrecks."],
]), after_toast=q("Drive east along the highway to Camp Mercy."))

# --- The highway, west to east -----------------------------------------------------
for x in range(-230, 240, 20):
    P("road_tile", x, 0, 90, parent="Streets", collision=False)
for z in (-20, -40, 20, 40):          # Junction Town's crossroad
    P("road_tile", 30, z, 0, parent="Streets", collision=False)
# Wrecks and debris along the road (things to steer around).
for x, z, r in ((-180, 6, 70), (-120, -7, 160), (-40, 8, 20), (90, -6, 110), (120, 5, 40)):
    P("car_van", x, z, r)
for x, z, r in ((-150, -3, 80), (-60, 4, 100), (100, 2, 60)):
    P("street_barrier", x, z, r)
for x, z in ((-200, 14), (-160, -16), (-100, 18), (-20, -18), (70, 16), (110, -18)):
    P("rubble_pile", x, z, x % 360)
for x, z, lit in ((-210, -8, "dead"), (-170, 8, "flicker"), (-110, -8, "dead"), (-60, 8, "dead"),
                  (12, -8, "on"), (48, 8, "on"), (100, -8, "flicker"), (140, 8, "on")):
    n = P("street_light", x, z, 0 if z < 0 else 180, parent="Lights")
    if lit != "dead":
        light = {"transform": xform(0, 5.6, 0), "light_color": color(1.0, 0.6, 0.3), "light_energy": "2.0",
                 "omni_range": "14.0", "shadow_enabled": "false"}
        if lit == "flicker":
            light["script"] = flicker
        s.node("Lamp", "OmniLight3D", parent=n, **light)

# --- The flats ---------------------------------------------------------------------
for x, z in ((-190, -70), (-150, 60), (-110, -120), (-70, 70), (-30, -90), (-200, 150), (60, 120), (90, -110),
             (-140, -190), (20, 190), (170, -170), (200, 120), (-60, -170), (130, 180)):
    P("dead_tree", x, z, (x + z) % 360, 1.2)
for x, z in ((-170, -40), (-90, 50), (-20, 120), (60, -60), (150, 100), (-130, 160), (40, -170)):
    P("rubble_pile", x, z, z % 360, 1.5)
P("antena_tower", -120, -80, 0, name="RelayTower")
P("antena_tower", 120, 110, 30, name="RelayTower")
P("antena_tower", 60, -150, 60, name="RelayTower")
P("abandoned_aircraft", -80, 110, 30, name="CrashedAircraft")
P("abandoned_helicopter", 150, -70, 200)
for x, z, r in ((-90, 92, 0), (-66, 96, 50), (-100, 120, 120)):
    P("wooden_crate_and_barrels", x, z, r)

# --- Junction Town ------------------------------------------------------------------
for model, x, z, r in (("abandoned_apartment", 10, -40, 0), ("abandoned_apartment_2", 52, -42, 0),
                       ("city_block_a", 8, 34, 180), ("city_block_c", 54, 36, 180),
                       ("city_block_d", -10, -18, 90), ("city_block_b", 72, 22, -90)):
    P(model, x, z, r, parent="Buildings")
for x, z, r in ((20, 14, 0), (42, -14, 0), (60, 12, 90)):
    P("broken_wall", x, z, r)
P("military_cargo", 38, 20, 30, name="AbandonedTruck")
s.node("WaysideCross", "Node3D", parent="Props", transform=xform(22, 0, 22, 180), script=prayer,
       model=s.model("antique_cross"))

SCREENS = (
    (-196, -12, 0, "WELCOME TO THE RUST FLATS.\nRELOCATION IS A GIFT."),
    (40, -22, 0, "THE FLATS ARE SAFE.\nDO NOT LOOK AT THE CAMP."),
    (134, 14, 180, "CAMP MERCY\nYOU ARE BEING HELPED."),
)
for x, z, r, text in SCREENS:
    n = P("feed_screen", x, z, r, name="FeedScreen")
    s.node("Slogan", "Label3D", parent=n, transform=xform(0, 6.8, 0.25), text=q(text), font_size="96",
           pixel_size="0.0045", modulate=color(0.75, 1.0, 0.95), outline_size="0", line_spacing="-8.0")
    s.node("Glow", "OmniLight3D", parent=n, transform=xform(0, 6.5, 2.5), light_color=color(0.3, 0.9, 0.85),
           light_energy="1.2", omni_range="12.0")

# --- Camp Mercy ---------------------------------------------------------------------
P("stage_checkpoint", 150, 0, 90, name="CampGate")
for z in range(-50, 51, 6):           # the fence line, open at the gate
    if abs(z) > 8:
        P("street_barrier", 150, z, 90, name="CampFence")
for x in range(156, 222, 6):
    P("street_barrier", x, -50, 0, name="CampFence")
    P("street_barrier", x, 50, 0, name="CampFence")
for x, z, r in ((170, -30, 0), (182, -30, 0), (194, -30, 0), (200, 30, 90)):
    P("military_cargo", x, z, r, name="ConvoyTruck")
for x, z, r in ((176, 34, 0), (206, -12, 80), (166, 10, 40)):
    P("wooden_crate_and_barrels", x, z, r)
for x, z in ((168, -14), (186, 14), (204, 12)):
    n = P("street_light", x, z, 0, parent="Lights")
    s.node("Lamp", "OmniLight3D", parent=n, transform=xform(0, 5.6, 0), light_color=color(0.9, 0.3, 0.25),
           light_energy="2.2", omni_range="14.0", shadow_enabled="false")

CAGE_LINES = {
    "pod": [["Bean", "The truck... the Feed said it was a vacation."],
            ["Bean", "Then the gate closed behind us. Thank you, fren."]],
    "beanie": [["Toad", "I kept count of the trucks. Nine. Every one of them full."],
               ["Toad", "Get the others out. I'll keep watch."]],
    "rain": [["Puddle", "Is it raining? I haven't felt rain in so long."]],
    "scarf": [["Wren", "They said the Spire loves us. Love doesn't need a cage."]],
}
SPECS_LINES = [
    ["Specs", "Careful with that cage, it's... oh. Oh! You actually got it open."],
    ["Fren", "Who are you?"],
    ["Specs", "They call me Specs. I used to fix the Feed's relays, before I asked one question too many."],
    ["Specs", "The Feed isn't just screens, fren. Every relay tower out here sings to the Spire. That's what keeps everyone asleep."],
    ["Fren", "Then we stop the towers."],
    ["Specs", "Not with a dagger, you won't. Get these frens home first. Then come find me. I've got ideas."],
]
for name, fid, disp, x, z, costume, lines in (
        ("GateCage", "flats_fren_1", "Bean, by the camp gate", 160, 18, "pod", CAGE_LINES["pod"]),
        ("TruckCage", "flats_fren_2", "Toad, in the truck yard", 186, -20, "beanie", CAGE_LINES["beanie"]),
        ("YardCage", "flats_fren_3", "Puddle, in the yard", 196, 22, "rain", CAGE_LINES["rain"]),
        ("WreckCage", "flats_fren_4", "Wren, at the crash site", -72, 100, "scarf", CAGE_LINES["scarf"]),
        ("LabCage", "specs", "Specs", 212, 0, "with_glass", SPECS_LINES)):
    extra = {"story_flag": q("met_specs")} if fid == "specs" else {}
    c = s.node(name, "Node3D", parent="Frens", transform=xform(x, 0, z), script=cage, fren_id=q(fid),
               display_name=q(disp), free_radius="5.0", freed_lines=lines_value(lines), **extra)
    s.node("Cage", "Node3D", parent=c, transform=xform(0, 0, 0, 0, 1.5), script=prop, model=s.model("frog_nest"))
    s.node("Prisoner", "Node3D", parent=c, script=npc, model=s.model("fren_%s_animated" % costume), collision="false",
           visible="false")

# --- Items ---------------------------------------------------------------------------
for item, x, z in (("herbs", -200, 10), ("bullets", -120, 12), ("shells", -84, 104), ("herbs", -60, 90),
                   ("herbs", 24, 10), ("bullets", 44, -8), ("shells", 60, 30), ("bullets", 126, -60),
                   ("herbs", 140, 20), ("bullets", 176, 0), ("herbs", 200, -40), ("shells", 112, 100)):
    s.node(item.title(), "Node3D", parent="Items", transform=xform(x, 0, z), script=pickup, item=q(item))

# --- Enemies ----------------------------------------------------------------------------
SENTINEL = dict(display_name=q("Sentinel"), kind="0", model=s.model("robot_2_animated"), max_hp="60", speed="2.5",
                ranged="true", attack_damage="6", attack_cooldown="1.5", patrol_radius="10.0", fov_deg="130.0")
WATCHER = dict(display_name=q("Watcher"), kind="0", model=s.model("drone"), max_hp="30", speed="3.5",
               ranged="true", flies="true", attack_damage="4", attack_cooldown="2.0", patrol_radius="18.0",
               fov_deg="220.0", sight_range="22.0")
SWARM = dict(display_name=q("Swarm"), kind="0", model=s.model("fly"), max_hp="12", speed="5.5", flies="true",
             attack_range="1.0", attack_damage="3", attack_cooldown="0.8", patrol_radius="6.0", fov_deg="360.0",
             sight_range="14.0", drop_chance="0.25", leash="35.0")
for name, x, y, z, rot, stats in (
        ("Watcher", -150, 6, 0, 90, WATCHER), ("Watcher", 30, 6, 0, 0, WATCHER),
        ("Sentinel", 14, 0, -6, 90, SENTINEL), ("Sentinel", 50, 0, 6, -90, SENTINEL),
        ("Swarm", -84, 2.5, 106, 0, SWARM), ("Swarm", -76, 3, 112, 0, SWARM), ("Swarm", -90, 2, 114, 0, SWARM),
        ("Swarm", 118, 2.5, 104, 0, SWARM), ("Swarm", 124, 3, 98, 0, SWARM),
        ("Sentinel", 140, 0, -14, 90, SENTINEL), ("Sentinel", 140, 0, 14, 90, SENTINEL),
        ("Sentinel", 178, 0, -6, 180, SENTINEL), ("Sentinel", 198, 0, 4, 0, SENTINEL),
        ("Watcher", 180, 7, 20, 0, WATCHER), ("Watcher", 200, 7, -24, 0, WATCHER)):
    s.node(name, "CharacterBody3D", parent="Enemies", transform=xform(x, y, z, rot), script=enemy, **stats)
s.node("Warden", "CharacterBody3D", parent="Enemies", transform=xform(206, 0, 0, -90), script=enemy,
       display_name=q("Ascended Warden"), kind="2", model=s.model("armored_warrior_animated"), max_hp="100",
       speed="3.2", attack_damage="14", patrol_radius="0.0", leash="30.0")

# --- Exit west, back to Lowtown (car only) --------------------------------------------------
e = s.node("ToLowtown", "Area3D", parent="Exits", transform=xform(-(HALF - 3), 4, 0), script=exit_script,
           target_map=q("res://scenes/maps/lowtown.tscn"), target_spawn=q("FromRustFlats"), needs_vehicle="true",
           on_foot_message=q("Lowtown is too far to walk. Take the car."))
s.node("Shape", "CollisionShape3D", parent=e, shape='SubResource("highway_exit_shape")')

s.node("Player", None, instance=player, transform=xform(-222, 0.1, 0))

s.write(os.path.join(os.path.dirname(__file__), "../../game/scenes/maps/rust_flats.tscn"))
