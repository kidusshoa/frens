# Frens: The Narrow Way

Open-world mobile adventure, built in Godot 4.7 (Mobile renderer).

- Story: [docs/STORY.md](docs/STORY.md)
- Models and budgets: [docs/ASSETS.md](docs/ASSETS.md)

## Layout
```
assets/3d/            raw Meshy/Tripo models (huge, gitignored; keep a backup)
tools/blender/        optimize_glb.py (raw → mobile), preview.py, asset_targets.json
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

## Controls
| Action | Touch | Keyboard |
|---|---|---|
| Move | left-side stick | WASD |
| Look | drag on the right side | mouse drag |
| Jump / double jump | JUMP | Space |
| Attack | HIT | J |
| Melee ↔ gun | SWAP | Q |
| Third-person ↔ POV | VIEW | V |
| Emote (frees caged frens) | EMOTE | E |
| Sprint | RUN | Shift |

## Combat rule of thumb
Machines are weak to guns. Beasts are weak to melee. Ascended humans can only be beaten with melee, and they are freed, never killed.
