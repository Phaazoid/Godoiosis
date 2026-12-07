# Mineral Ground

**Status: a TEST BOARD, Claude-authored, for the dev to rework.** Board 9 of the test-board list
([#1688](https://github.com/Phaazoid/Godoiosis/issues/1688)), and the last, built 2026-12-07 for
[#1716](https://github.com/Phaazoid/Godoiosis/issues/1716). A bench for one set of rules, not a
mission: no encounters, no roster, no objectives. File: `Scenarios/fixtures/MineralGround.tres`.

## What it is for

The seven mineral ground reactions in one room. Bake, corrode and roast were on no known board; the
Lime Kiln and the Glass Walk cover calcine, slake and fuse.

The rules (`Resources/TerrainReactions/`, gated by each tile's `made_of` column; executable spec
`tests/terrain/test_mineral_reactions.gd`):

| Reaction | Ground (`made_of`) | Hit | Result |
|---|---|---|---|
| Calcines | limestone | fire | quicklime, thin smoke |
| Slakes | any tile holding quicklime | water | quicklime removed, thick steam |
| Bakes | clay soil (alumina) | fire | brick |
| Fuses | sand (silica) | shock | thunderstone |
| Corrodes | chalky soil (chalk) | corrosion (vitriol) | gypsum |
| Fizzes | limestone | corrosion | gypsum, thin smoke |
| Roasts | cinnabar | fire | quicksilver, thin smoke |

Each fires on a **hit** of its element, once: a tile already holding the state does not react again.
The one way back is slaking, which removes quicklime, so the tile can calcine again.

## Layout

26 by 9, a stone floor (`stone_floor`) with rock walls, the Day look, a clear sky, no wind. Six 3 by 3
patches of the mineral grounds (atlas source 2 of `TestTiles.tres`), each with a Bandit on its middle
tile as a target. No AI: the Bandits never act. Your four casters stand in the gaps between patches.

```
 ##########################
 #........................#
 #........................#
 #.sss.ccc.lll.kkk.nnn.qqq#
 #.sBsDcBcRlBlCkBk.nBnIqBq#
 #.sss.ccc.lll.kkk.nnn.qqq#
 #........................#
 #........................#
 ##########################
```

`s` sand, `c` chalky soil, `l` limestone, `k` clay soil, `n` cinnabar, `q` limestone with quicklime
laid on all nine cells. `B` a Bandit. `D` Dorian, `R` Rebecca, `C` Celest, `I` Isaac.

## The cast, and why

Every caster is an existing unit; the gear is existing gear, granted the Unit Editor's way.

| Caster | Stands | Hits | Why this caster |
|---|---|---|---|
| **Dorian**, granted the **Electric Rune** | between sand and chalk | Spark on the sand (range 2) | Spark needs aether or fire aura: Dorian has aether 5. |
| **Rebecca**, granted the **Chemical Spitter** | between chalk and limestone | Spray west on the chalk; Spray east on the limestone (fizz) | Spray is directional and covers four cells; from the gap it reaches either neighbour. Anyone can wield it. |
| **Celest**, her own **Fire Rune** in hand | between limestone and clay | Fireball on the limestone; Fireball on the clay | Fireball fires at exactly range 2, so the gap reaches both centres. Only Celest and Isaac have fire aura. |
| **Isaac**, granted the **Fire** and **Water Runes** | between cinnabar and the quicklime patch | Splash east on the quicklime; Fireball on the cinnabar; Fireball on the slaked quicklime patch | Only Isaac can fire Splash: the others lack the aura ("Needs 2 wildcards"). He swaps runes between turns. |

## Differences from the plan

- **Four casters, not one per patch, and the patch order changed.** Only Celest and Isaac can fire
  Fireball and only Isaac can fire Splash, so each caster stands in a gap between the two patches
  it works on and fires one per turn. The order is sand, chalk, limestone, clay, cinnabar,
  limestone-with-quicklime (the plan's was limestone, quicklime, clay, sand, chalk, cinnabar).
- **26 by 9**, not about 25 by 9.
- **Check board has one DEGRADES finding, no BLOCKS:** "6 ENEMY units on this board, but ENEMY is
  not computer-controlled". That is the plan's own choice (the Bandits are targets only).

## What was measured (2026-12-07, headless)

Through the Play API, loading the saved file. Every hit was queued through `SquadManager` (the Play
API's verbs), its planned tile changes read from the preview, then executed. The tile states and
gas of every cell were compared before and after.

**Every hit landed exactly the tile states its preview named, on exactly those cells.**

| Round | Hit | Preview's tile changes | Landed |
|---|---|---|---|
| 1 | Dorian, Spark on the sand | (3,4) thunderstone, ozone, heat haze | **Fuses:** (3,4) THUNDERSTONE, thin ozone, thin heat haze |
| 1 | Rebecca, Spray west on the chalk | gypsum on (8,4) (7,3) (7,4) (7,5) | **Corrodes:** those four cells GYPSUM, no gas |
| 1 | Celest, Fireball on the limestone | (11,4) quicklime, smoke | **Calcines:** (11,4) QUICKLIME, thin smoke |
| 1 | Isaac, Splash east on the quicklime patch | steam on (22,3–5) (23,3–5) | **Slakes:** those six cells lose QUICKLIME and gain thick steam; the column at x 24 keeps its quicklime |
| 2 | Dorian, Spark on the sand **again** | ozone, heat haze; no state | no state change (the gas is the Spark's own) |
| 2 | Rebecca, Spray east on the limestone | gypsum and smoke on (10,4) (11,3) (11,4) (11,5) | **Fizzes:** those four GYPSUM, thin smoke. (11,4) now holds QUICKLIME and GYPSUM together |
| 2 | Celest, Fireball on the clay | (15,4) brick | **Bakes:** (15,4) BRICK, no gas |
| 2 | Isaac, Fireball on the cinnabar | (19,4) quicksilver, smoke | **Roasts:** (19,4) QUICKSILVER, thin smoke |
| 3 | Rebecca, Spray on the chalk **again** | none | nothing |
| 3 | Celest, Fireball on the limestone **again** (quicklime and gypsum) | none | nothing |
| 3 | Isaac, Fireball on the **slaked** cell (23,4) | (23,4) quicklime, smoke, steam | **Calcines again:** QUICKLIME, thin smoke; the steam is the Bandit's Wet boiling off |
| 4 | Celest, Fireball on the clay **again** | none | nothing |
| 4 | Isaac, Fireball on the cinnabar **again** | none | nothing |

So **a second hit reacts only where the rules say**: the slaked cell calcines again; brick, gypsum,
quicksilver, thunderstone and held quicklime do not.

**The gas afterwards:**
- The thick steam spreads over the floor beside the quicklime patch and thins over three rounds.
- The ozone spreads across the sand patch.
- The smoke thins.
- No gas reached another patch's reaction.

**The board file:**
- Check board: no BLOCKS, the one DEGRADES above.
- Four load-and-save passes wrote the same bytes.
- After a load:
  - all six grounds read their `made_of` (silica, chalk, limestone, alumina, cinnabar, limestone);
  - the quicklime is on all nine cells of the last patch;
  - every caster carries and holds its gear.

## How it looks (2026-12-07, the real game, windowed)

The same hits queued in the running game. Every state landed on the same cells as the headless
run.

- **At the start, the six grounds read apart.** Each has its own colour and pattern: sand, chalky soil,
  limestone, clay, cinnabar, and the quicklime patch. The closest pair is the chalky soil and the
  quicklime patch: both are pale with flecks, but the patterns differ.
- **Thunderstone, gypsum and brick read clearly:** a glassy blue blob, white crystals, a brick wall mark.
- **Quicksilver is a small silver puddle,** mostly hidden under the Bandit standing on it.
- **Quicklime's white-and-orange flecks are faint** on pale limestone.
- **A cell holding quicklime AND gypsum shows only the gypsum.** The crystal covers the flecks; the
  tile card names both.
- **A slaked cell looks exactly like plain limestone,** which is right: nothing is left on it.
- **While the smoke and steam last, they hide the ground marks under them.**

## What to try

- **Spark the sand twice.** The first hit fuses it; the second only adds the Spark's gas.
- **Spray the chalk, then turn and spray the limestone.** One corrodes, the other fizzes.
- **Fireball the limestone,** then spray it: the same cell holds quicklime and gypsum.
- **Splash the quicklime patch,** then Fireball a slaked cell next turn: it calcines again. A cell
  still holding quicklime does not.
- **Fireball the clay and the cinnabar,** and open the tile cards.

## What was not checked

- **Nobody has played it by hand.**
- **Rain or other weather on these grounds.**
- **The AI using them** (it never seeks them, #117).
- **Quicksilver feeding a carving** (nothing shipped asks for it), and the thunderstone's lightning
  being drawn by an Extract.

## How it was built

A scratch script through the game's own doors:
- `BoardGrid.paint` for the floor and the grounds;
- the tile brush's STATE door (`TerrainStateManager.apply`) for the quicklime;
- `game.spawn_unit`;
- the Unit Editor's grant (`add_item` of `copy_for_grant`, then equip).

Then `ScenarioManager.save_scenario(name, null, true)`. Reach was read with the Play API's
`legal_targets` before the hits were chosen.
