# FRENS: THE NARROW WAY
*An open-world mobile adventure. Working script v0.1, to be revised as the world gets built.*

> "The stone which the builders rejected, the same is become the head of the corner." (Psalm 118:22)

---

## 1. The Premise (one paragraph)

The year is 2097. The **Ascendancy** won. They were a ruling order of technocrats who promised mankind it could become its own god: upload your mind, augment your body, never die. They outlawed prayer, burned the scriptures, and wired everyone into **The Feed**, an endless and comfortable stream that keeps people sedated and watched. Then, to build their great tower, **the Spire**, they did the one thing the old memes always joked about: *they drained the swamp.* The frens, a small and humble frog-folk who lived in the last wild wetland, were rounded up, caged, or lulled into "Comfy Pods." One fren slept through it all under his blanket. He wakes up to a world that has gone quiet, and to a voice he has never heard before, calling his name.

**Theme:** Men who wanted to be gods built a tower. Frogs who knew they were not brought it down.
**Tone:** Funny on the surface (it is still a fren game: memes, comfy moments, honk-level silliness), sincere underneath. The jokes are how the frens stay free. The faith is why they win.

---

## 2. Core Rules of the World

These rules keep the story and the gameplay consistent:

1. **Machines and beasts can be destroyed. People are redeemed.** Robots, drones and gene-forged beasts are fought normally. Ascended humans are never killed: you break their augments, and the person underneath is set free. This is both the moral core and a mechanic, since freed Ascended can become allies.
2. **God is not a power-up.** The Lord is never a vending machine. Prayer at chapels and crosses heals and saves the game, and the Armor of God grows Fren's abilities, but every major victory comes at a moment where Fren's own strength fails and grace carries him.
3. **Jesus is never a combat character.** He appears as the Stranger on the road, as light, and as a voice. He is treated with reverence and never used as a joke.
4. **Laughter is resistance.** The Ascendancy banned memes because a people who can still laugh cannot be fully controlled. Fren's goofy emotes are a real mechanic, because they can snap freed frens out of The Feed's trance.
5. **"Feels good man" becomes "It is good."** Fren's signature catchphrase begins as comfort-seeking and ends as Genesis 1:31.

---

## 3. Cast

### The Frens
| Character | Model | Role |
|---|---|---|
| **Fren** | `fren_animated.glb`, `fren_blanket.glb` (intro, in his pod) | Our hero. A lazy, comfy, kind-hearted swamp frog in a red hoodie. Not brave, not strong, not chosen for any reason he can see. That is the point. |
| **Brother Maige** | `maige_fren.glb` | An old stargazer in a purple robe of stars, last of a line of frog *magi* who once followed a star to a manger. Keeper of the last scroll. Mentor. Speaks in riddles and bad puns. He was once court astronomer to the Ascendancy, read their charts, saw where they led, and walked away. |
| **Specs** | `fren_with_glass.glb` | A nervous genius fren, freed from a Spire lab in Act II. Rebuilds Fren's car, upgrades weapons, and hacks the Feed. Doubts everything, especially God, and gets the most honest arc in the game. |
| **The Freed Frens** | *(new assets needed)* | Every caged fren you free returns to the Bog and rebuilds it. The hub grows visibly as you progress. |

### The Ascendancy (the enemy)
| Character | Model | Role |
|---|---|---|
| **Sovereign Cassius Vane** | *(new asset needed)* | Ruler of the Ascendancy. Not a cartoon. He lost his daughter to illness decades ago and swore that death would never win again, *without* God. Everything evil he has built started as grief. He wants to upload all of humanity into the Spire: eternal life with no soul in it. |
| **ECHO** | Spire visuals, screens | The Spire's AI. It speaks in Vane's daughter's voice. It is the truer villain: the thing Vane built that now builds him. |
| **Warden-9** | `robot.glb` | Industrial overseer bot that drained the Bog. First boss. Speaks in policy-memo language ("Your habitat has been optimized."). |
| **Sentinels** | `robot-2.glb` | Standard patrol robots across every region. |
| **Watchers** | `drone.glb` | Surveillance drones, the eyes of the Feed. Stealth enemies: if a Watcher sees you, reinforcements come. |
| **The Swarm** | `fly.glb` | Fly-shaped micro-drones that move as one hive mind. Their master, **the Hivelord**, is a nod to the old name *Beelzebub, lord of the flies.* |
| **The Rot** | `forest monster 3d model.glb` + `(1)` variant | Gene-forged beasts loosed into the forests to hunt runaways. |
| **Gator Hounds** | `crocodile.glb` | Engineered marsh hunters. |
| **Leviathan** | `dragon crocodile 3d model.glb` | The Ascendancy's crowning creation, a titan of the drowned marsh. Named in mockery of Job 41, and it pays for the joke. |
| **The Revenant** | `undead knight 3d model.glb` | The first man ever to "Ascend." His upload failed and his body still walks, puppeted by the Spire. |
| **Ser Malachar, the Paragon** | `armored warrior 3d model.glb` | The Ascendancy's superhuman champion. Proud, honorable, and lonely. He guards the Sword but cannot lift it. |

### The Lord
- **The Voice:** First heard in the opening. Calls Fren by name.
- **The Stranger:** A traveller in a plain cloak who walks with Fren for a stretch of road in Act II and breaks bread at the campfire. Fren only realizes who He was after He is gone (Luke 24, the Emmaus road).
- **The Light:** In the final act, at the moment all is lost.

---

## 4. Story Structure

Open world with an act spine. Act I is linear (tutorial). Act II opens the map: four regions in any order, each holding one piece of the **Armor of God** (Ephesians 6:10–18). Act III unlocks once all four are found.

### PROLOGUE: "Feels Good Man"
*Location: LOWTOWN, the old city under the Spire (`scenes/maps/lowtown.tscn`). Models: `comfy_pod_block`, `city_block_*`, `feed_screen`, `military_cargo`, `car_van`, `antena_tower`, `stage_checkpoint`, `fren_blanket`*

When the Ascendancy drained the swamp, the frens were "relocated" into **Comfy Pods**: capsule housing stacked along Pod Row in Lowtown, the ruined district at the foot of the Spire. Each pod has a Feed screen and a blanket.

- Open on Fren, cocooned in his blanket in his pod, scrolling The Feed. The billboards outside chirp: *"You'll own nothing. You'll feel nothing. Feels good, man."* Fren: "...feels good man."
- He falls asleep. Time-lapse: the pods around him empty one by one, trucks come and go. Fren sleeps through all of it.
- Silence. The Feed goes quiet. In the dark, a voice that isn't the Feed: **"Fren. Get up."**
- He crawls out of his pod. On the floor: **Grandma's cross**, which he hid from the Feed years ago. He puts it on.
- **Tutorial in the streets** (Lowtown, about 320 m):
  - Move, jump, hide from a **Watcher** drone patrolling Main Street.
  - Find the **rusty handgun** in a wrecked police van (Sentinels are machines: shoot them).
  - Pray at a **roadside cross** in a walled courtyard (heals and saves).
  - First emote, at the **prison truck** in the plaza: the classic smug face makes a caged fren laugh, breaking the Feed's trance. **Pip** is freed, and tells Fren the others were trucked east to a camp in **the Rust Flats**. There's an old car in the depot. Three more frens are hidden in the city: **Moss** in an alley, **Drizzle** at the relay tower, and **Ash**, hung in a cage over the Market Quarter as a warning.
  - Optional: the **hunting rifle** in a crashed helicopter by the Feed relay tower.
  - The **Ascendancy checkpoint** on the north road is held by an **Ascended Enforcer**: the first lesson that people are not killed. Break the augment and he kneels.
- Two ways out: north on the old road toward the drained Bog, where Brother Maige is waiting, or east by car down the highway to the Rust Flats.

### ACT I: "The Drained Swamp"
*Region: THE BOG (hub). Models: swamp pond, lily_pad, frog-nest, mushroom, wooden bridges, boat, rustic hut, old wooden fence, wood, forest swamp patch*

- Fren finds **Brother Maige** hiding in a mushroom grove (`mushroom`), sketching stars. Maige reveals he has been praying for "someone foolish enough" to come along. *"God chose the foolish things of the world to shame the wise. You, my friend, are extremely qualified."*
- Maige gives Fren the **Shoes of the Gospel of Peace** (Armor piece 1 of 6), which grant a double-jump and sprint. "To go where you are sent."
- Mission chain: sabotage the drainage pumps, free the frens of the Bog, and face **Warden-9**.
- **Boss: Warden-9.** You can't beat it head-on. You lead it into the soft mud it has created and the swamp swallows it. *"The pit he dug, he fell into"* (Psalm 7:15).
- The water begins to return. The Bog becomes **the hub**. Freed frens start rebuilding.
- Maige unrolls the last scroll and reads Ephesians 6. "Four more pieces are scattered across the lands the Ascendancy took. The last one, the Sword, waits at the High Places. Go."

### ACT II: "The Armor of God" (open world, any order)

#### Region A: THE THORNWOOD — *Belt of Truth*
*Models: ancient mossy tree, thorny bush, hanging vine branch, decaying tree log, dead-tree, forest campsite, forest monster, wooden signpost*
- The forest is full of Ascendancy **holograms**: fake paths, fake frens calling for help, fake signposts. The Feed made real.
- The Rot beasts hunt here.
- **The Emmaus Road:** Fren, lost and exhausted, meets **the Stranger** on a forest path. They walk together (a calm, enemy-free stretch with gentle dialogue where the Stranger asks Fren what he's sad about and explains the old scrolls). At the **campsite** the Stranger breaks bread with him, and then He is simply gone. Fren's eyes are opened: the **Belt of Truth** is around his waist. From now on Fren can **see through holograms** (a reveal mechanic).
- *Fren: "...wait. Wait. WAIT. Was that—" Maige, later, smiling: "Did not your heart burn within you?"*
- **Boss: Mother Rot.** A huge thorned beast. With the Belt you see the real one among dozens of illusions.

#### Region B: THE RUST FLATS — *Shield of Faith*
*Models: abandoned apartment (×2), highway and asphalt, street_light, car-van, abandoned helicopter, abandoned aircraft, military_cargo, antena-tower, fren_car, wooden crate and barrels, old wooden crate*
- The ruins of the old world's cities, now Feed-relay territory. The **antenna towers** broadcast The Feed, so taking them down reveals the map (this is the classic open-world tower mechanic, with a story reason).
- **Arrival:** Fren drives in from Lowtown in the old **fren car** from the depot. A radio crackles about "convoy nine" arriving at **Camp Mercy**.
- **Camp Mercy**, at the east end of the highway: the trucked frens (Bean, Toad, Puddle) in cages behind barricades, guarded by Sentinels, Watchers and an **Ascended Warden**. Wren is caged at the crash site, where the Swarm nests.
- **Freeing Specs:** Fren rescues a fren with glasses from the camp's lab cage. Specs fixed the Feed's relays until he asked one question too many. He explains that every relay tower sings to the Spire. Specs is a skeptic: "Statistically, we're dead." He joins the hub as the engineer (and keeps the car running).
- **The Swarm** and the **Hivelord**: a fly-drone hive mind that blacks out the sky. Its "flaming arrows" are laser volleys.
- **The Shield of Faith** is found in the wreck of a plane (`abandoned aircraft`) where a pilot fren left his last journal: *"I can't see the ground. I'm flying on instruments now. I trust them."*
- **Boss: The Hivelord.** The Shield blocks and reflects its lasers ("taking up the shield of faith, with which you can quench all the flaming arrows of the evil one").
- **Specs' arc starts:** he saw the Shield work and can't explain it. "That's... not physics."

#### Region C: THE OLD PARISH — *Breastplate of Righteousness*
*Models: old chapel, abandoned church, cemetery gate, antique cross, ancient celtic cross, ancient stone fountain, stone tower house, ruined stone path, undead knight*
- The countryside where the faith was outlawed. Chapels are boarded up, crosses torn down. Each cross Fren raises becomes a **prayer point** (save, heal, fast travel).
- **The Valley of Dry Bones:** beyond the cemetery gate is the "Archive," where the Ascendancy stores the frens it "uploaded," row on row of empty, silent bodies. Fren cannot help them. Maige tells him to do the only thing left, which is to pray and prophesy to the breath (Ezekiel 37). The scripted set piece: wind, rattling, and **dozens of frens wake up at once**. The biggest rescue in the game.
- **Boss: The Revenant.** The first man to Ascend, still walking and still suffering. You don't destroy him. You break the Spire's control crown and he finally gets to rest, whispering his real name: *"Thomas."* The **Breastplate of Righteousness** was buried with him by the last parish priest.
- **The fountain:** Fren restores the **ancient stone fountain**, and living water (John 4) begins flowing out of the Parish and down toward the Bog. This visibly greens the map.

#### Region D: THE DROWNED MARSH — *Helmet of Salvation*
*Models: abandoned wooden boat, boat, crocodile, dragon crocodile, swamp pond, rocky cliff, mossy rock formation, wooden bridge*
- A flooded wasteland where the water from the drained Bog was dumped. It is Leviathan's territory, crawling with Gator Hounds. You travel by boat.
- **Boss: Leviathan.** The hardest fight of Act II, and it is *unwinnable* on purpose. Leviathan swallows Fren (Jonah 2). Inside the dark, health draining, there are no buttons except one: **pray**. Fren's prayer is Jonah's: *"Salvation is of the Lord."* Leviathan spits him onto the shore and retreats into the deep, defeated by something it can't fight. Fren wakes up wearing the **Helmet of Salvation**.
- The lesson Act III needs: *you will not win this war by strength.*

### ACT III: "The Narrow Way"

#### THE HIGH PLACES — *Sword of the Spirit*
*Models: rocky cliff, mossy rock formation, ancient stone portal, golden bee altar, ancient magic sword*
- With four pieces of armor plus the Shoes, the path to the High Places opens: a long climb up cliffs.
- **The Golden Bee Altar:** a riddle shrine. *"Out of the eater came something to eat; out of the strong came something sweet"* (Judges 14). Solving it opens the **Narrow Gate** (`ancient stone portal`): *"Narrow is the gate, and difficult is the way which leads to life."* Fren has to drop his gear (gameplay: no weapons, armor only) to fit through.
- **Ser Malachar, the Paragon** guards the Sword. He has tried to pull it free for years. **Duel:** you beat him, he demands you take the Sword so his defeat means something. Fren can't lift it either. Then Fren kneels, stops trying, and simply asks, and the Sword comes free. The **Sword of the Spirit, which is the word of God.**
- Malachar, broken in pride, asks why a frog. Fren: "Dunno, man. I think that's kind of the point." Malachar's augments fall away by his own hand. **He joins you.** The first Ascended to defect.

#### THE SPIRE — Finale
*Models: sky_craper, laser-hall, stage-checkpoint, robot, robot-2, drone, street_light, highway*
- **The March:** every fren you've freed marches on the Spire. Malachar, Specs and Maige lead. The Ascendancy throws everything at you: robots, drones, the returning Hivelord swarm. The more frens you've freed across the game, the stronger the march (a reward for open-world completion).
- **Jericho:** the Spire's shield wall can't be breached. Maige tells the frens to march around it, seven times, and then to *shout.* (The shout is the whole army's emote.) The wall cracks.
- **The Laser Hall:** Fren goes in alone, a stealth and platforming gauntlet. ECHO speaks in the daughter's voice the whole way, offering Fren everything: the Bog restored, all frens safe, comfy forever. *"Just log in. Feels good, man."* (The temptation in the wilderness. Fren answers with Scripture each time, Matthew 4.)
- **Final confrontation: Sovereign Vane**, who has half-merged with the Spire. Phase 1 is a real fight. Phase 2: ECHO takes over Vane completely and becomes **The Beast**, a monstrous fusion of machine and man. Fren is overwhelmed. Armor cracking, Sword knocked away, he's on the floor.
- **The Light.** Every screen in the Spire, every Feed screen across the world, goes white. Not an explosion: a **voice**, the same one from the prologue. *"It is finished."* The Spire, the tower to heaven, splits like Babel. ECHO's voice cuts out mid-word.
- **Grace:** in the ruins, Vane lies broken, human again and dying. Fren sits with him. Vane: "I just didn't want her to be gone." Fren tells him she isn't, not the way he thinks, and that the One who called Fren out of bed calls everyone, even now, even him. Vane, like the thief on the cross, asks to be remembered. *Fade to white.*

### EPILOGUE: "It Is Good"
- The Bog, fully restored. Water, lily pads, nests full of tadpoles, the chapel bell ringing. Every freed fren is there. Specs, quietly, at the edge of a church service, praying for the first time. Malachar teaching young frens to fish. Maige pointing at a new star.
- Fren, back in his hut, blanket and all, looks out the window. The phone is dead. He doesn't need it.
- Final line: **"...it is good, man."**
- Post-credits: the map stays open for side quests and freeing the remaining frens.

---

## 5. Gameplay ↔ Story Map

| System | Story reason |
|---|---|
| Emotes | Laughter breaks the Feed's trance and frees frens |
| Freeing frens (collectible) | The heart of the game. Freed frens rebuild the hub and join the final march |
| Prayer points (chapels, crosses) | Save, heal, fast travel |
| Armor of God (6 pieces) | Ability progression (double-jump, see illusions, block, survive, Sword) |
| Antenna towers | Take down a Feed relay and the map is revealed |
| Fren car / boat | Vehicles unlocked by Specs and found in the Marsh |
| Coins (`coin.glb`) | "Lilycoins," spent at the hub for upgrades |
| Weapons (`rusty handgun`, `sniper rifle`, `ancient dagger`) | For machines and beasts only. Against Ascended they become non-lethal |
| Ammo (bullets, heavy shells) | Scavenged from the old world. Machines drop bullets |
| Healing herbs | Bog herbs; beasts sometimes drop them. Prayer heals fully |
| Grandma's cross | Fren's keepsake from the prologue. Lore, not a power-up |
| Checkpoints (`stage-checkpoint.glb`) | Ascendancy control nodes. Capture them to liberate a region |
| Treasure chests | Scrolls (lore + scripture), coins, cosmetics |

---

## 6. Design Decisions

### Combat: depends on the fight
Fren carries both melee and guns, and each enemy type pushes toward one or the other:

| Enemy | Best approach | Why |
|---|---|---|
| Robots (Sentinels, Warden-9) | **Guns.** Shoot glowing weak points; melee barely scratches armor | Machines |
| Drones / Watchers | **Sniper / handgun** at range, or stealth past them | They fly and call reinforcements |
| The Swarm | **Shield + handgun**: block the volley, then shoot the core | Hive mind |
| Beasts (Rot, Gator Hounds) | **Melee** (dagger → Sword): dodge, then counter | Too fast to aim at on a phone |
| Ascended humans | **Melee only, non-lethal**: break the augment, free the person | Core rule: people are redeemed |
| Bosses | Mixed phases: each boss teaches its own mix | |

Weapon swap is one button. Guns auto-aim at the nearest target in third person, and aim freely in POV.

### Camera: two views
- **Third-person (default):** behind and slightly above Fren, with a free orbit camera via right-side drag. Used for exploring, melee, platforming and driving.
- **POV (first-person):** toggle button. Used for sniping, aiming precisely, looking around inside buildings, and story moments (the Emmaus campfire, the Spire's laser hall). Fren's hands and weapon are visible.
- Switching is instant, and some scripted moments force a view.

### World: separate maps, varied sizes
Each region is its own scene, loaded through a transition (walking out the edge of a map, the car, the boat, or fast travel from a prayer point).

| Map | Size | Notes |
|---|---|---|
| Lowtown (prologue) | Small, ~200 m | The old city under the Spire. Pod Row, Main Street, the plaza, the checkpoint |
| The Bog (hub) | Medium, ~250 m | Grows as frens are freed |
| The Thornwood | Medium, ~300 m | Dense, dark, vertical trees. Short sight lines |
| The Rust Flats | **Large**, ~600 m | Open highway, the car is needed, antenna towers |
| The Old Parish | Medium, ~300 m | Villages, chapels, cemetery valley |
| The Drowned Marsh | **Large**, ~500 m | Mostly water, crossed by boat |
| The High Places | Small, ~150 m wide but tall | A vertical climb |
| The Spire | Small outside + interior levels | Linear finale |

### Still open
1. Should the Leviathan scene be fully scripted, or a fight the player can actually lose until they choose to pray?
2. Language and voice: text only to start, with voice lines later?
