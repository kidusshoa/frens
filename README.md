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

## Lowtown (the first map)
Generated from `tools/maps/lowtown.py`, so edit positions there, then run `python3 tools/maps/lowtown.py`. Don't hand-edit the .tscn.
To rebuild the city models: `/Applications/Blender.app/Contents/MacOS/Blender -b -P tools/blender/make_city.py` (add `-- --only city_block_a` to rebuild one piece).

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
robot lasers, hurt, heal and pickup. Play one with `Sfx.play_at(node, "gun_handgun")` (`scripts/audio/sfx.gd`).
To change a sound, edit its recipe and re-run. To use recorded sounds instead, drop a `.wav` with the same name in that folder.

## Map screen
`scripts/ui/world_map.gd` (in `player.tscn`) shows a minimap in the corner and a full map on MAP.
The picture is a top-down snapshot of the level taken when the map loads, so new props show up automatically.
Each map's root sets **Map Size** (the square region in meters). Markers come from node groups:
`map_fren` (cages), `map_prayer`, `map_item` (pickups not yet taken) and `map_exit`.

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
| Sprint | RUN | Shift |
| Hide / sneak (enemies see less far) | HIDE | C |

## Combat rule of thumb
Machines are weak to guns. Beasts are weak to melee. Ascended humans can only be beaten with melee, and they are freed, never killed.
