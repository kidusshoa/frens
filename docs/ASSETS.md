# Asset Plan

## Audit of `assets/3d/` (67 models, 8.5 GB)

| Problem | Detail | Fix |
|---|---|---|
| **Way too many polygons** | Every model is 0.6M–5M triangles. A mobile scene budget is ~150–300k *total* on screen. | Decimate in Blender to the targets below (`tools/blender/optimize_glb.py`). |
| **No rigs, no animations** | All characters are static meshes. | Auto-rig: Meshy/Tripo built-in rigging, or Mixamo for humanoids. Frogs have odd proportions, so test `fren.glb` first. |
| **Arbitrary scale** | Tripo models fit a 1.0 m box, the others a 1.9 m box. | The optimizer rescales each model to a real height (table below). |
| **Huge textures** | 3 textures per model, up to 50 MB embedded. | Downscale to 1024 px (hero models) or 512 px (props). |
| **Too big for git** | Most files >100 MB, which is over GitHub's hard limit. | Raw sources are gitignored. Only optimized models go into the Godot project. |

## Mobile budgets
- Hero (Fren): **≤ 15k tris**, 1024 px textures
- Bosses: **≤ 20k tris**, 1024 px
- Regular enemies / NPC frens: **≤ 8k tris**, 1024 px
- Buildings: **≤ 10k tris**, 1024 px
- Props / foliage (repeated many times): **≤ 1.5–4k tris**, 512 px

## Model → Story role

| Model | Role | Region | Target tris | Height (m) | Needs rig |
|---|---|---|---|---|---|
| fren | **Fren (hero)** | all | 15000 | 1.2 | ✅ |
| fren_blanket | Fren intro / sleeping | Bog | 6000 | 0.8 | — |
| maige_fren | Brother Maige | Bog hub | 8000 | 1.3 | ✅ |
| fren_with_glass | Specs | Rust Flats → hub | 8000 | 1.2 | ✅ |
| fren_car | Fren's car | Rust Flats | 10000 | 1.6 | — |
| robot | Warden-9 (boss) | Bog | 20000 | 4.0 | ✅ |
| robot-2 | Sentinel enemy | all | 8000 | 2.2 | ✅ |
| drone | Watcher enemy | all | 3000 | 0.8 | — (code-animated) |
| fly | Swarm micro-drone | Rust Flats | 1500 | 0.4 | — (code-animated) |
| forest monster | The Rot (enemy) | Thornwood | 8000 | 2.5 | ✅ |
| forest monster (1) | Mother Rot (boss) | Thornwood | 20000 | 6.0 | ✅ |
| crocodile | Gator Hound | Drowned Marsh | 6000 | 0.8 | ✅ |
| dragon crocodile | Leviathan (boss) | Drowned Marsh | 20000 | 8.0 | ✅ |
| undead knight | The Revenant (boss) | Old Parish | 15000 | 2.4 | ✅ |
| armored warrior | Ser Malachar | High Places | 15000 | 2.2 | ✅ |
| ancient magic sword | Sword-in-the-rock pickup (Sword of the Spirit scene) | High Places | 3000 | 1.2 | — |
| ancient dagger | Dagger pickup (fused to a rock base) | — | 1500 | 0.4 | — |
| rusty handgun | Handgun pickup (fused to a rock base) | — | 2000 | 0.3 | — |
| sniper rifle | Weapon | — | 3000 | 1.2 | — |
| coin | Lilycoin pickup | all | 300 | 0.3 | — |
| ancient treasure chest | Loot chest | all | 3000 | 0.8 | — |
| stage-checkpoint | Ascendancy control node | all | 4000 | 3.0 | — |
| rustic wooden hut | Fren's home / hub huts | Bog | 6000 | 4.0 | — |
| swamp pond | Bog water | Bog | 4000 | 0.5 | — |
| forest swamp patch | Bog ground detail | Bog | 4000 | 0.6 | — |
| lily_pad | Lily pads | Bog | 800 | 0.2 | — |
| frog-nest | **Fren cage** (hanging iron cage; captive frens are freed from these) | all | 3000 | 1.5 | — |
| mushroom | Maige's grove | Bog | 4000 | 3.0 | — |
| wooden bridge / -2 | Bridges | Bog, Marsh | 4000 | 1.5 | — |
| old wooden fence | Fences | Bog | 1500 | 1.2 | — |
| wood | Logs / firewood | Bog | 1500 | 0.6 | — |
| land | Ground chunk | — | 4000 | 2.0 | — |
| ancient mossy tree | Big trees | Thornwood | 6000 | 10.0 | — |
| dead-tree | Dead trees | Thornwood, Flats | 4000 | 7.0 | — |
| thorny bush | Bushes | Thornwood | 1500 | 1.2 | — |
| hanging vine branch | Vines | Thornwood | 1500 | 3.0 | — |
| decaying tree log | Logs | Thornwood | 2000 | 0.8 | — |
| forest campsite | Emmaus campfire | Thornwood | 6000 | 2.0 | — |
| wooden signpost | Signposts (and fake hologram signs) | Thornwood | 1000 | 2.0 | — |
| abandoned apartment / -2 | Ruined blocks | Rust Flats | 10000 | 20.0 | — |
| highway and asphalt | Road pieces | Rust Flats, Spire | 3000 | 2.0 | — |
| street_light | Street lights | Rust Flats, Spire | 1000 | 6.0 | — |
| car-van | Wrecked van | Rust Flats | 4000 | 2.2 | — |
| abandoned helicopter | Wreck | Rust Flats | 6000 | 3.5 | — |
| abandoned aircraft | Shield of Faith wreck | Rust Flats | 8000 | 6.0 | — |
| military_cargo | Ascendancy prison truck (scenery) | all | 3000 | 2.6 | — |
| antena-tower | Feed relay towers | Rust Flats | 4000 | 30.0 | — |
| wooden crate and barrels | Props | all | 2000 | 1.2 | — |
| old wooden crate | Props / breakable | all | 1000 | 0.8 | — |
| old chapel | Prayer point | Old Parish | 8000 | 8.0 | — |
| abandoned church | Main parish church | Old Parish | 10000 | 14.0 | — |
| cemetery gate | Valley of Dry Bones gate | Old Parish | 4000 | 4.0 | — |
| antique cross | Wayside cross (prayer point) | all | 1500 | 2.5 | — |
| ancient celtic cross | Grave / prayer point | Old Parish | 2000 | 3.0 | — |
| ancient stone fountain | Living water fountain | Old Parish | 5000 | 2.5 | — |
| stone tower house | Parish buildings | Old Parish | 8000 | 10.0 | — |
| ruined stone path | Paths | Old Parish | 2000 | 0.3 | — |
| abandoned wooden boat | Wreck | Marsh | 4000 | 1.5 | — |
| boat | Player boat | Marsh | 5000 | 1.5 | — |
| rocky cliff | Cliffs | Marsh, High Places | 5000 | 12.0 | — |
| mossy rock formation | Rocks | Marsh, High Places | 3000 | 3.0 | — |
| ancient stone portal | The Narrow Gate | High Places | 5000 | 5.0 | — |
| golden bee altar | Samson riddle shrine | High Places | 4000 | 2.0 | — |
| sky_craper | The Spire | Spire | 12000 | 120.0 | — |
| laser-hall | Spire interior gauntlet | Spire | 8000 | 6.0 | — |

## Missing assets (generate next)
**Characters**
- Sovereign Cassius Vane (human, regal, partly augmented). Also a "Beast" form for phase 2
- The Stranger (plain robed traveller, face softly lit or hooded. Keep it reverent)
- 4–6 generic fren variants for freed frens (different hats, colors, a granny fren, a tadpole kid)
- Ascended soldier (regular human-augmented enemy, the non-lethal "redeemable" type)

**Hand-held weapons**: the generated dagger, sword and handgun are fused to rock bases, so Fren
currently holds simple placeholders from `tools/blender/make_weapons.py`. Generate isolated versions
("single object, no base, no ground") to replace them.

**World**
- Swamp drainage pump (Act I objective)
- Comfy Pod (Feed sedation pod frens are trapped in)
- Hologram signpost / hologram fren (can be a shader on existing models)
- Archive pods (Valley of Dry Bones)
- Spire shield wall section (Jericho)
- Armor of God pieces as pickups: shoes, belt, breastplate, shield, helmet
- Tileable ground textures (mud, grass, asphalt, stone) instead of `land.glb` for terrain

**Tip for Meshy/Tripo:** ask for "low poly, game-ready, mobile" and pick the lowest-poly export option. Use **A-pose / T-pose** for anything that needs a rig.

## ⚠️ Pepe likeness
Pepe the Frog is owned by Matt Furie, who has enforced the copyright (e.g., the 2019 Infowars settlement). Before publishing to the App Store or Play Store, make Fren an **original frog design** (own face shape, eyes, outfit). The name "Fren" and the meme spirit are fine.

## Procedural city kit (`tools/blender/make_city.py`)
Built from boxes with flat-colored materials (no textures). Front faces Godot +Z.
| Model | Size | Use |
|---|---|---|
| `city_block_a` / `_b` / `_c` / `_d` | 14x10 m, 5 floors / 9x9 m, 7 floors / 18x9 m, 2 floors / 12x12 m, 4 floors | Ruined concrete blocks with broken corners, boarded or Feed-lit windows, moss and rebar |
| `comfy_pod_block` | 17 m wide, 3 levels | Ascendancy capsule housing. Fren's pod is bottom-left (dark window) |
| `feed_screen` | 6.8 m wide, 9 m tall | Billboard. Slogan text is a Label3D at (0, 6.8, 0.25) |
| `rubble_pile`, `broken_wall`, `street_barrier` | | Street clutter and cover |
| `road_tile`, `sidewalk_tile` | 20 m long | Street surface (no collision needed) |

## Item icons
`game/assets/ui/items/*.png` are cut from `docs/art/accessories_sheet.png` (256 px each):
dagger, rune_sword, handgun, rifle, bullets, shells, herbs, cross.
