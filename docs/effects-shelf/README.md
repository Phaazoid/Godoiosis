# Effects shelf

**Looks that were mocked, liked, and not used.** Need an effect for something? Look here before drawing a new one.

- **"Could suit" is Claude's guess** unless it says (dev). Nothing here is a ruling.
- **None of this is in the game.** Clips are recordings of mocks, so colours, speed and size can all change.
- **Using one:** delete its entry in the PR that ships it. **Passing on a mock someone liked:** add it here, with a clip under about 300 KB and its code if there is any.

## Auras around a unit

Seen in the real game. The first three were set aside for a use by the dev on 2026-12-25; the rest are free. Code: [the shader](source/unit-auras.gdshader.txt) and [how it was wired in](source/unit-auras-wiring.diff) for the first four. The other three were never kept as code.

| **Echoing outline** | **Dark shroud** | **Rising light** |
|---|---|---|
| ![Echoing outline](clips/game-echoing-outline.webp) | ![Dark shroud](clips/game-dark-shroud.webp) | ![Rising light](clips/game-rising-light.webp) |
| Rings of the unit's own shape travel outward.<br>**Could suit:** **a buff** (dev) | A ragged dark shell with a bright edge.<br>**Could suit:** **a shadow shield** (dev), for shadow alchemy | Hoops of light climb the body.<br>**Could suit:** **a regular shield** (dev) |

| **Echo with a glow** | **Flame tongues** | **Heartbeat rim** |
|---|---|---|
| ![Echo with a glow](clips/game-echo-with-a-glow.webp) | ![Flame tongues](clips/game-flame-tongues.webp) | ![Heartbeat rim](clips/game-heartbeat-rim.webp) |
| The echoing outline over a deep glow. The easiest of the four to see on every board.<br>**Could suit:** a stronger buff, a boss | Small flames along the top of the unit.<br>**Could suit:** burning, a fire weapon being readied | One bright outline that throbs. At rest it can look like "selected".<br>**Could suit:** a warning, a marked target |

| **Halo and embers** |
|---|
| ![Halo and embers](clips/game-halo-and-embers.webp) |
| A soft glow with sparks rising. It read as "blessed".<br>**Could suit:** healing, a blessing |

## Things that happen to a unit

Browser sketches drawn for Crisis. [Open the page](https://claude.ai/artifact/28g15Eu7uUWq7mR7BY7cjX) to change the colour, ground and unit, or open [the file](source/crisis-sketches.html) in a browser. Number 8, Heartbeat veins, is in the game: it is how a unit in Crisis looks ([#1094](https://github.com/Phaazoid/Godoiosis/issues/1094)).

| **1. Lit from inside** | **2. Lifted** | **3. Everyone before them** |
|---|---|---|
| ![1. Lit from inside](clips/sketch-lit-from-inside.webp) | ![2. Lifted](clips/sketch-lifted.webp) | ![3. Everyone before them](clips/sketch-everyone-before-them.webp) |
| The lines of the body and the eyes light up.<br>**Could suit:** an empowered cast, a rune awakening | The unit leaves the ground and the ground comes up with it.<br>**Could suit:** a big cast, a levitation effect | Past selves flicker in behind the unit.<br>**Could suit:** an inherited ability, a squad buff |

| **4. The wrong shadow** | **5. Blackout** | **6. Boiling over** |
|---|---|---|
| ![4. The wrong shadow](clips/sketch-the-wrong-shadow.webp) | ![5. Blackout](clips/sketch-blackout.webp) | ![6. Boiling over](clips/sketch-boiling-over.webp) |
| Something much larger stands behind the unit.<br>**Could suit:** a summon, a possession, a boss | Only a dark shape and burning eyes are left.<br>**Could suit:** stealth, a shadow form | Shaking, steaming, cracking the ground.<br>**Could suit:** overheating, rage, a charge-up |

| **7. Scribbled rage** | **9. Cracked open** | **10. Soul coming loose** |
|---|---|---|
| ![7. Scribbled rage](clips/sketch-scribbled-rage.webp) | ![9. Cracked open](clips/sketch-cracked-open.webp) | ![10. Soul coming loose](clips/sketch-soul-coming-loose.webp) |
| Pen strokes that never hold still.<br>**Could suit:** rage, confusion, a curse | The body has split and light leaks out.<br>**Could suit:** petrified, about to burst, armour broken | The soul keeps pulling free and snapping back.<br>**Could suit:** dying, a soul drain |

| **11. On strings** | **12. Coming apart** |
|---|---|
| ![11. On strings](clips/sketch-on-strings.webp) | ![12. Coming apart](clips/sketch-coming-apart.webp) |
| The body is limp and something else holds it up.<br>**Could suit:** mind control, a puppet | The unit blows away like ash, then pulls itself together.<br>**Could suit:** teleporting, death, a vanish |

## Lightning

From the ball lightning mock ([#1308](https://github.com/Phaazoid/Godoiosis/issues/1308)); the globe is the one in the game. The code for these was not kept. Both orbs were slow as drawn (about 4 ms a frame for six), so a build needs a cheaper way.

| **Spark** | **Crawler** | **Leap** |
|---|---|---|
| ![Spark](clips/game-spark-orb.webp) | ![Crawler](clips/game-crawler.webp) | ![Leap](clips/game-orb-leap.webp) |
| Glides, stops, then darts.<br>**Could suit:** a homing spell, a lightning familiar | Runs along the lines between tiles.<br>**Could suit:** electricity travelling through ground or metal | An orb ends by jumping up into the sky as a bolt. Eight frames, left to right.<br>**Could suit:** a big lightning finish |

## Gas and heat

Looks passed over for ozone and heat haze ([#1538](https://github.com/Phaazoid/Godoiosis/issues/1538), [#1460](https://github.com/Phaazoid/Godoiosis/issues/1460)). [Heat haze sketches](source/heat-haze-sketches.html), as a file to open in a browser.

| **Low bank** | **Mirage** | **Pixel rows** |
|---|---|---|
| ![Low bank](clips/game-low-bank.webp) | ![Mirage](clips/game-mirage.webp) | ![Pixel rows](clips/game-pixel-rows.webp) |
| Knee-high puffs of cloud.<br>**Could suit:** poison, a fog bank | The whole view swims. Units are hard to recognise in it.<br>**Could suit:** an illusion, confusion | Whole rows of pixels slide sideways, like an old console.<br>**Could suit:** teleporting, a dream, a glitch |

| **Baked ground** | **Low puffs** |
|---|---|
| ![Baked ground](clips/haze-baked-ground.webp) | ![Low puffs](clips/haze-low-puffs.webp) |
| The tiles look dried out and cracked.<br>**Could suit:** drought, scorched ground | A small puff per level, kept at foot height.<br>**Could suit:** dust, spores |

## Ground and walls

From the ice mock ([#1630](https://github.com/Phaazoid/Godoiosis/issues/1630)) and the stage-edge mock ([#877](https://github.com/Phaazoid/Godoiosis/issues/877), closed as not needed). Stills; the code was not kept.

| **Painted ice** | **Ice shelf** | **Energy wall** |
|---|---|---|
| ![Painted ice](clips/game-painted-ice.webp) | ![Ice shelf](clips/game-ice-shelf.webp) | ![Energy wall](clips/game-energy-wall.webp) |
| Solid pale ice with a blue outline.<br>**Could suit:** magic ice, crystal ground | A raised slab with a jagged lip.<br>**Could suit:** an ice wall or platform. Frozen tiles are ruled flat, so not those | A see-through wall with a bright rail along the top.<br>**Could suit:** a barrier spell, a locked area |
