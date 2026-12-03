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
game/                 the Godot project (open game/project.godot)
  assets/models/      optimized models (generated; safe to delete and regenerate)
  scenes/player.tscn  Fren + camera + combat + touch UI
  scenes/maps/        one scene per region (bog.tscn, thornwood.tscn, ...)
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

## Controls
| Action | Touch | Keyboard |
|---|---|---|
| Move | left-side stick | WASD |
| Look | drag on the right side | mouse drag |
| Jump / double jump | JUMP | Space |
| Attack | HIT | J |
| Fists → blade → gun | SWAP | Q |
| Third-person ↔ POV | VIEW | V |
| Emote (frees caged frens) | EMOTE | E |
| Sprint | RUN | Shift |
| Hide / sneak (enemies see less far) | HIDE | C |

## Combat rule of thumb
Machines are weak to guns. Beasts are weak to melee. Ascended humans can only be beaten with melee, and they are freed, never killed.
