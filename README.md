# Frens: The Narrow Way

Open-world mobile adventure, built in Godot 4.7 (Mobile renderer).

- Story: [docs/STORY.md](docs/STORY.md)
- Models and budgets: [docs/ASSETS.md](docs/ASSETS.md)

## Layout
```
assets/3d/            raw Meshy/Tripo models (huge, gitignored; keep a backup)
tools/blender/        optimize_glb.py (raw → mobile), preview.py, asset_targets.json
                      rig_fren.py (skeleton + all of Fren's animations), make_weapons.py
                      rig_characters.py + rig_anims.py (every other character), riglib.py (shared)
                      make_city.py (procedural city kit: ruined blocks, Comfy Pods, Feed screens, roads)
tools/maps/           lowtown.py (generates scenes/maps/lowtown.tscn), tscn.py (scene writer)
docs/art/             mood references: world_mood.png (sky/tone), accessories_sheet.png (item icons)
game/                 the Godot project (open game/project.godot)
  assets/models/      optimized models (generated; safe to delete and regenerate)
  scenes/player.tscn  Fren + camera + combat + touch UI
  assets/ui/items/    item icons cut from docs/art/accessories_sheet.png
  scenes/maps/        one scene per region: lowtown.tscn (start), bog.tscn, thornwood.tscn
  shaders/            storm_sky.gdshader (the dark-fantasy sky)
  scripts/            game code
```

## Adding a new model
1. Drop the raw `.glb` into `assets/3d/`.
2. Add an entry to `tools/blender/asset_targets.json`: output name, triangle budget, real height in meters, texture size.
3. Run:
   ```
   /Applications/Blender.app/Contents/MacOS/Blender -b -P tools/blender/optimize_glb.py -- --only <name>
   ```
4. In a map: add a `Node3D`, attach `scripts/world/static_prop.gd`, and set **Model**. For an enemy, add a `CharacterBody3D` with `scripts/enemies/enemy.gd`, then set **Model** and **Kind** (Machine, Beast or Ascended).

## Fren's animations
Made in code by `tools/blender/rig_fren.py`: idle, walk, run, jump, sword, shoot, fight, hide, sneak.
Each pose is a list of joint angles. Edit them, then rebuild and get a preview sheet:
```
/Applications/Blender.app/Contents/MacOS/Blender -b -P tools/blender/rig_fren.py -- --preview /tmp/fren
```

### Other frens' costumes
Caged and freed frens are Fren in other outfits, with all of his animations:
| Costume | Look | File |
|---|---|---|
| pod | off-white Comfy Pod uniform + the Feed's glowing visor | `fren_pod_animated.glb` |
| beanie | purple hoodie + mustard knit beanie | `fren_beanie_animated.glb` |
| rain | yellow raincoat + rain hat | `fren_rain_animated.glb` |
| scarf | teal hoodie + striped red scarf | `fren_scarf_animated.glb` |
```
/Applications/Blender.app/Contents/MacOS/Blender -b -P tools/blender/rig_fren.py -- --costume beanie
```
To add one, add an entry to `COSTUMES` in `tools/blender/costumes.py`. Each entry sets the hoodie and shorts colours and an accessory.
Build costumes one at a time: several Blender runs rendering previews at once can stall each other.

## Other characters' animations
`tools/blender/rig_characters.py` rigs every other character into `<name>_animated.glb`.
Each entry in its `CHARACTERS` table gives the joint positions, the style (sword, claw, shoot, punch, heavy) and the animation set from `rig_anims.py`:

| Set | Animations | Used by |
|---|---|---|
| biped | idle, walk, run, attack, hit, die (+ kneel for Ascended) | robot, robot_2, armored_warrior, undead_knight, forest_monster, forest_monster_2 |
| quad | idle, walk, run, attack (bite lunge), hit, die | crocodile, dragon_crocodile |
| maige | idle, walk, talk, bless | maige_fren |
| specs | idle, talk, cheer | fren_with_glass |
```
/Applications/Blender.app/Contents/MacOS/Blender -b -P tools/blender/rig_characters.py -- --only robot,crocodile --preview /tmp/rigs
```
In the game, `enemy.gd` plays these automatically. The blow lands at **Attack Hit Point** in the attack animation, and Ascended enemies kneel when freed.
`scripts/world/npc.gd` (Brother Maige, Specs, freed frens) loops idle, talks when Fren comes near, and cheers when a fren is freed.

## The world's look
Every map has one **Atmosphere** node (`scripts/world/atmosphere.gd`). It builds the storm sky, the moonlight, fog, glow and lightning.
Tune each region in the Inspector: horizon colors, cloud cover, fog, the distant **skyline** / **treeline**, and where the **Spire** stands on the horizon.

## Lowtown (the first map) and the Rust Flats
Lowtown is 320 x 320 m: Pod Row and the Pod Stacks (south), Main Street and the Plaza, the Market Quarter (west),
the Rail Yard and Depot with Fren's car (east), and the Floodgate road north to the Bog. The east highway leads to
**the Rust Flats** (480 x 480 m), but only by car.
Both maps are generated, so edit positions in `tools/maps/lowtown.py` or `tools/maps/rust_flats.py` and re-run that script
(`python3 tools/maps/lowtown.py`). Don't hand-edit the .tscn files.
To rebuild the city models: `/Applications/Blender.app/Contents/MacOS/Blender -b -P tools/blender/make_city.py` (add `-- --only city_block_a` to rebuild one piece).

## Speech
- **Conversations** (story): `Game.talk([["Pip", "..."], ["Fren", "..."]])`, then `await Game.dialogue_finished`.
  A box at the bottom shows the speaker's name and types the text out. The game pauses; a tap (or E / F / Enter / Space)
  shows the rest of the line, the next tap goes on. Box: `scripts/ui/dialogue_box.gd`; speaker colors are set there.
- **Speech bubbles** over heads, for lines said in passing: `Bark.say(node, "text", height, "enemy" | "fren" | "npc")`.
  Enemies call out when they spot Fren, lose him, or give up. Freed frens thank him.
- Where the lines live: a cage's **Freed Lines** (what that fren says when freed; Pip's sends Fren east), an Npc's **Lines**
  (TALK with the USE button), `story_beat.gd` (a conversation the first time Fren enters a map), and `intro.gd` (the prologue).
- Short notices (pickups, hints) are queued, so each stays up long enough to read.

## Enemies
One script (`scripts/enemies/enemy.gd`) runs a small state machine:
**patrol** around home → **alert** "!" when Fren is seen → **chase** → **search** "?" where he was last seen → **return** home.
- They only see Fren in front of them (**Fov Deg**), within **Sight Range** (much less when he hides), and never through walls.
- Gunshots (and the car horn) are heard: calm enemies nearby walk over to look.
- They path around buildings on a navigation mesh that each map bakes from its colliders when it loads (`map.gd`).
- They speed up and turn smoothly, and the walk and run animations play at the speed they actually move.
- **Patrol Radius** (0 = stands guard) and **Leash** (how far from home they will chase) are set per enemy in the Inspector.

## Driving
`scripts/world/vehicle.gd` (`scenes/vehicles/fren_car.tscn`). Walk up to the car and press **USE** (the gold button, or F) to DRIVE.
Fren hops into the seat and sits at the wheel. His `drive`, `drive_left` and `drive_right` animations (in `rig_fren.py`)
follow the steering, and he leans with the car. The seat is the car's **Seat Offset**. The stick drives (gas, brake/reverse, steer). JUMP is the handbrake for tight turns, HIT is the horn, and USE (when slow) is GET OUT.
Machines and beasts get hurt when the car hits them. The Ascended are people, so the car just stops.
A map exit with **Needs Vehicle** only lets the car through. Drive through any exit and the car comes along to the next map.

## Items
Defined in `scripts/items/items.gd`; Fren's counts live in `Game.inventory`.
To place one in a map, add a `Node3D` with `scripts/world/pickup.gd`, then pick the **Item** (and optionally a **Model** to show under the floating icon).
| Item | Use |
|---|---|
| Ancient Dagger | Melee (start) |
| Sword of the Spirit | Melee, replaces the dagger (Act III) |
| Rusty Handgun | Uses bullets. Auto-aims in third person |
| Hunting Rifle | Uses heavy shells. Long range, slow, heavy hits |
| Bullets / Heavy Shells | Ammo. Machines drop bullets |
| Healing Herbs | +35 HP (HERB button / H). Beasts drop them |
| Grandma's Cross | Keepsake from the prologue |

## Health and falling
- Fren's health bar is at the top left. A hit flashes the screen edges red, and they pulse when health is low.
- Hurt enemies show a bar over their heads. For Ascended enemies the bar is cyan: their augment, not their life.
- When Fren falls, the screen fades and he gets up in the same map with full health and 3 seconds of protection.
  He gets up at the last prayer cross or freed fren, otherwise where he entered the map. The map is not reloaded.

## Sound
Sound effects are synthesized by `python3 tools/audio/make_sfx.py` into `game/assets/audio/sfx/`:
footsteps (4 variants), handgun, rifle, empty click, sword swing, punch swing, hits on flesh and metal,
robot lasers, hurt, heal, pickup, the car engine (a seamless loop) and the horn. Play one with `Sfx.play_at(node, "gun_handgun")` (`scripts/audio/sfx.gd`).
To change a sound, edit its recipe and re-run. To use recorded sounds instead, drop a `.wav` with the same name in that folder.

## Map screen
`scripts/ui/world_map.gd` (in `player.tscn`) shows a minimap in the corner and a full map on MAP.
The picture is a top-down snapshot of the level taken when the map loads, so new props show up automatically.
Each map's root sets **Map Size** (the square region in meters). Markers come from node groups:
`map_fren` (cages), `map_prayer`, `map_item` (pickups not yet taken), `map_exit` and `vehicle` (parked cars).

Prayer points (`scripts/world/prayer_point.gd`) heal fully. If Fren falls, he gets up at the last one he used in that map.

## Controls
| Action | Touch | Keyboard |
|---|---|---|
| Move | left-side stick | WASD |
| Look | drag on the right side | mouse drag |
| Jump / double jump | JUMP | Space |
| Attack | HIT | J |
| Eat a healing herb | HERB | H |
| Region map (pauses) | MAP | M / Tab |
| Fists → blade → gun | SWAP | Q |
| Third-person ↔ POV | VIEW | V |
| Emote (frees caged frens) | EMOTE | E |
| Talk / drive / get out | USE (gold, appears when needed) | F |
| Next line of a conversation | tap anywhere | E / F / Enter / Space |
| Sprint | RUN | Shift |
| Hide / sneak (enemies see less far) | HIDE | C |

## Combat rule of thumb
Machines are weak to guns. Beasts are weak to melee. Ascended humans can only be beaten with melee, and they are freed, never killed.
