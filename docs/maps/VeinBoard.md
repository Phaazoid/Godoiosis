# Vein Board

**Status: a TEST BOARD, Claude-authored, for the dev to rework.** Board 5 of the test-board list
([#1688](https://github.com/Phaazoid/Godoiosis/issues/1688)), built 2026-12-06 for
[#1703](https://github.com/Phaazoid/Godoiosis/issues/1703). A bench for one rule, not a mission: no
encounters, no roster, no AI. File: `Scenarios/fixtures/VeinBoard.tres`.

## What it is for

Empowered forms from the three vein kinds no other committed board has: **Water, Air and Aether**.
(The Lodes has fire, earth and alkahest; Stormgate, The Glass Walk and The Long Dark have lightning.)

- A caster standing **on a vein, or on a tile touching it**, is empowered in the vein's element. A
  carving that has an empowered form then fires the form instead.
- Air and Aether come only from veins. Water also comes from open water, earth from rock (the walls)
  and fire from anything alight. So the board has no water and no fire, and every station is at
  least two tiles from the walls: the only empowerment anywhere is a vein's.
- A vein is also **made of** something, which makes that substance present for a cast. Since
  [#1704](https://github.com/Phaazoid/Godoiosis/issues/1704) the water vein is made of mercury and
  water, so Marco's Pressure Spray, which draws three Water, can be cast on or beside it.

## Layout

19 by 11, stone floor, rock walls, the Day look, Clear, no wind.

```
 ###################
 #.................#
 #.................#
 #..e.....e.....e..#   a Bandit two tiles north of each vein
 #.................#
 #..W.....A.....Æ..#   water vein (3,5), air vein (9,5), aether vein (15,5)
 #.................#
 #.................#
 #..M.....I.....Ar.#   Marco, Isaac, Aldin, with Rebecca beside him
 #.................#
 ###################
```

Each caster starts three tiles south of its vein, out of its reach, so the first cast from the start
tile is the plain carving and one move reaches the vein. No distance was changed from the plan.

## The cast

All existing units. The enemy has no AI, so you play both sides (Check board's one finding, a
DEGRADES).

| Unit | Carries | Why it is here |
|---|---|---|
| Marco | Water Rune (Pressure Spray, Splash) | Pressure Spray → Torrent, at the water vein |
| Isaac | FreezeRune (Freeze, Splash), Air Rune (Gust), **Twister Rune** (Twister) | Gust → Gale and Twister → Cyclone, at the air vein; Twister Rune was added for this board |
| Aldin | Heal Rune (Heal) | Heal → Greater Heal, at the aether vein |
| Rebecca | Chainsword | starts at **10 of 20 HP**, so Heal has a target on turn one |
| 3 Bandits | Drill | one two tiles north of each vein |

## What each carving's form needs

Printed from the carvings (`form_requires`, `empowering_elements`, `attack_block_reason`):

| Caster | Carving | Range | Form | Form needs | Blocked? |
|---|---|---|---|---|---|
| Marco | Pressure Spray | directional | Torrent | Water | no |
| Isaac | Freeze | directional | Hoarfrost | Water | no |
| Isaac | Gust | 1 to 3 | Gale | Air | no |
| Isaac | Twister | exactly 2 | Cyclone | Air | no |
| Aldin | Heal | 0 to 2 | Greater Heal | Aether | no |

**Not reachable here: Hoarfrost.** It needs Water and Isaac's station is the air vein, so Freeze
fires plain at every spot (its numbers are under *Also measured*). Marco's Splash, not one of the
five, is blocked for him: "Needs 2 wildcards (have 1)".

## What to try

- **Spray from the start tile with Marco:** it fizzles, "needs a source of water within 1 tile".
  Walk onto the water vein, or the tile south of it, and it casts as Torrent and soaks the Bandit.
- **Gust from the start tile:** the Bandit is out of reach. Step onto the air vein and it fires as
  Gale and throws the Bandit two tiles north.
- **Twister on the air vein, aimed at the Bandit:** Cyclone, a 3x3 square centred on him.
- **Heal Rebecca from the start tile, then again from the aether vein** (after Restart): 7 and 9.
- **Freeze from the air vein:** plain Freeze. Walk Isaac to the water vein to see Hoarfrost (not
  measured).

## What was measured (2026-12-06, headless)

Each row rebuilds the board with the caster spawned on that spot, then queues a real cast through
`SquadManager` (`try_queue_action`) and reads the resolved plan. "Touching" is the tile south of the
vein; "two off" is two tiles south of it. The aim is the Bandit's tile if the carving can reach it,
otherwise the reachable tile nearest it (Rebecca stands beside Aldin for Heal).

**Marco, Pressure Spray** (directional, aimed north at the Bandit):

| Spot | Fires | Result |
|---|---|---|
| start (3,8) | — | refused: "Fizzles: needs a source of water within 1 tile" |
| on vein (3,5) | Torrent | 2 tiles, (3,4) and (3,3), stops at the Bandit: 6 damage, Wet |
| touching (3,6) | Torrent | 3 tiles, (3,5) to (3,3): 6 damage, Wet |
| two off (3,7) | — | refused: the same fizzle |

The plain carving never casts on this board (no water anywhere else), so there is no plain-vs-form
pair to compare. Torrent's shape is Path Line 4 where Pressure Spray's is Path Line 3.

**Isaac, Gust** (range 1 to 3):

| Spot | Fires | Aimed at | Result |
|---|---|---|---|
| start (9,8) | Gust | (9,5), the Bandit is out of reach | empty tile, nothing hit |
| on vein (9,5) | Gale | the Bandit (9,3) | shoved (9,3) → (9,1), 0 damage |
| touching (9,6) | Gale | the Bandit (9,3) | shoved (9,3) → (9,1), 0 damage |
| two off (9,7) | Gust | (9,4), the Bandit is out of reach | empty tile, nothing hit |

**Isaac, Twister** (range exactly 2):

| Spot | Fires | Aimed at | Result |
|---|---|---|---|
| start (9,8) | Twister | (9,6), out of reach | 5 tiles (a plus), nobody hit |
| on vein (9,5) | Cyclone | the Bandit (9,3) | 9 tiles, (8..10, 2..4): the Bandit takes 4 |
| touching (9,6) | Cyclone | (9,4) | 9 tiles, (8..10, 3..5): the Bandit takes 4 |
| two off (9,7) | Twister | (9,5), out of reach | 5 tiles, nobody hit |

The form changes the shape only: plain Twister's plus also does 4 to a Bandit it reaches (measured
for #1704, not on this board).

**Aldin, Heal on Rebecca** (10 of 20 HP, standing beside him):

| Spot | Fires | Healed | HP |
|---|---|---|---|
| start (15,8) | Heal | 7 | 10 → 17 |
| on vein (15,5) | Greater Heal | 9 | 10 → 19 |
| touching (15,6) | Greater Heal | 9 | 10 → 19 |
| two off (15,7) | Heal | 7 | 10 → 17 |

**Also measured: Isaac's Freeze**, plain everywhere (Hoarfrost not reachable). A line of 3 tiles
north of Isaac, each left with Thin Frost gas. From the vein or touching it, the line reaches the
Bandit: 6 damage and Chilled. From the start or two off, it does not reach him.

**The board file.** Check board: no BLOCKS, one DEGRADES (Bandits not computer-controlled). Four
load-and-save passes wrote the same bytes. After a load: 7 units, the three veins in place, and
Rebecca at 10 HP (she is saved as a snapshot, so her wound survives an authored save).

## What the first draft got wrong

The first build (the same day) stopped before saving: Pressure Spray fizzled even ON the water vein,
because the vein was made of mercury alone, and Cyclone, aimed at the Bandit from the air vein, hit
the two rows behind him and missed him. Both were fixed in #1704 (the vein is made of mercury and
water; Cyclone, Hang Smoke, Stillness and Quickening land on Square 3, centred on the aimed tile),
and this board was built after it.

## What was not checked

- **Nobody has played it by hand,** or looked at the forms' effects playing.
- **Hoarfrost**, which needs Isaac at the water vein.
- **Gust against Gale on the same target.** Plain Gust cannot reach the Bandit from either spot it
  fires from; a three-tile Gust at him was not measured.
- **The AI**, which is off, and a vein under any other weather.
- **Rebecca's wound across a mission start.** She keeps it across a load; nothing here started a
  mission (`begin_mission`) to see whether deployment resets it.
- **The air vein reads faintly** on the stone floor in the picture taken for the PR; the water and
  aether veins are clear.

## How it was built

The Blizzard board's scratch script, adapted: the game's own doors (paint, `VeinField.set_kind`,
spawn, `copy_for_grant` for the Twister Rune, `UnitState.set_current_hp` for Rebecca, both marked
`dev_edited`), then `ScenarioManager.save_scenario(name, null, true)`. Four load-and-save passes wrote
the same bytes.
