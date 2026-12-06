# Vein Board

**Status: a TEST BOARD, Claude-authored, for the dev to rework.** Board 5 of the test-board list
([#1688](https://github.com/Phaazoid/Godoiosis/issues/1688)), built 2026-12-06 for
[#1703](https://github.com/Phaazoid/Godoiosis/issues/1703). A bench for one rule, not a mission: no
encounters, no roster, no AI. File: `Scenarios/fixtures/VeinBoard.tres`.

## What it is for

One vein per element, side by side: **Fire, Water, Earth, Air and Aether**. Water, Air and Aether
veins were on no committed board before this one. Lightning and Alkahest veins are left off: The
Lodes has alkahest, and Stormgate, The Glass Walk and The Long Dark have lightning.

- A caster standing **on a vein, or on a tile touching it**, is empowered in the vein's element. A
  carving that has an empowered form then fires the form instead.
- A vein is also **made of** something, which is present for a cast. Since
  [#1704](https://github.com/Phaazoid/Godoiosis/issues/1704) the water vein is made of mercury and
  water, so Marco's Pressure Spray can be cast on or beside it.
- Air and Aether come only from veins. Water also comes from open water, fire from anything alight,
  and salt (what Rock Throw draws on) from sandstone, which is both the stone floor and the rock
  walls. So the board has no water and no fire, every station is at least two tiles from the walls,
  and **the earth station stands on sand**, which holds no salt. Nowhere near a start tile is any
  element empowered, or any of these materials present, except the floor's own.

## Layout

31 by 11, stone floor, rock walls, the Day look, Clear, no wind. Stations are six tiles apart.

```
 ###############################
 #...........sssssss...........#
 #...........sssssss...........#
 #..e.....e..sssesss..e.....e..#   a Bandit two tiles north of each vein
 #...........sssssss...........#
 #..F.....W..sssEsss..A.....Æ..#   fire (3,5), water (9,5), earth (15,5), air (21,5), aether (27,5)
 #...........sssssss...........#
 #...........sssssss...........#
 #..C.....M..sssSsss..I.....Ar.#   Celest, Marco, Sophia, Isaac, Aldin with Rebecca beside him
 #...........sssssss...........#
 ###############################
```

`s` is sand (x 12 to 18, rows 1 to 9). Each caster starts three tiles south of its vein, out of its
reach, so the first cast from the start tile is the plain carving and one move reaches the vein. No
station distance was changed.

## The cast

All existing units. The enemy has no AI, so you play both sides (Check board's one finding, a
DEGRADES).

| Unit | Carries | Why it is here |
|---|---|---|
| Celest | Earth Rune (Rock Throw), Fire Rune (Fireball) | Fireball → Fireburst, at the fire vein |
| Marco | Water Rune (Pressure Spray, Splash) | Pressure Spray → Torrent, at the water vein |
| Sophia | Earth Rune (Rock Throw) | Rock Throw, at the earth vein (it has no form) |
| Isaac | FreezeRune (Freeze, Splash), Air Rune (Gust), **Twister Rune** (Twister) | Gust → Gale and Twister → Cyclone, at the air vein; Twister Rune was added for this board |
| Aldin | Heal Rune (Heal) | Heal → Greater Heal, at the aether vein |
| Rebecca | Chainsword | starts at **10 of 20 HP**, so Heal has a target on turn one |
| 5 Bandits | Drill | one two tiles north of each vein |

## What each carving's form needs

Printed from the carvings (`form_requires`, `empowering_elements`, `attack_block_reason`):

| Caster | Carving | Range | Form | Form needs | Blocked? |
|---|---|---|---|---|---|
| Celest | Fireball | exactly 2 | Fireburst | Fire | no |
| Marco | Pressure Spray | directional | Torrent | Water | no |
| Sophia | Rock Throw | exactly 2 | **none** | (empowered by Earth) | no |
| Isaac | Freeze | directional | Hoarfrost | Water | no |
| Isaac | Gust | 1 to 3 | Gale | Air | no |
| Isaac | Twister | exactly 2 | Cyclone | Air | no |
| Aldin | Heal | 0 to 2 | Greater Heal | Aether | no |

**Not reachable here: Hoarfrost.** It needs Water and Isaac's station is the air vein, so Freeze
fires plain at every spot. Marco's Splash, not measured, is blocked for him: "Needs 2 wildcards
(have 1)".

## The earth station: what the vein does

No carving has an Earth form, so the earth vein has no form to fire. It does two things, both
measured:

1. **It is made of salt, so it makes Rock Throw castable.** On the stone floor this shows nothing:
   sandstone lends salt, so Rock Throw cast from every spot with or without the vein. That is why
   the station stands on sand. On the sand, Rock Throw fizzles ("needs a source of salt within 1
   tile") at the start tile and two tiles off, and casts on the vein and beside it.
2. **It empowers Rock Throw by one damage.** From the vein, Rock Throw hit the Bandit for 10, its
   outcome marked empowered by Earth. With the vein removed (on stone, where it can still cast) the
   same throw did 9.

## What to try

- **Fireball from Celest's start tile:** the Bandit is out of reach. Step onto the fire vein: it
  fires as Fireburst, a plus of five tiles on the Bandit.
- **Spray from Marco's start tile:** it fizzles, "needs a source of water within 1 tile". Walk onto
  the water vein, or the tile south of it, and it casts as Torrent and soaks the Bandit.
- **Rock Throw from Sophia's start tile:** it fizzles for want of salt. From the earth vein it hits
  the Bandit for 10.
- **Gust from Isaac's start tile:** the Bandit is out of reach. On the air vein it fires as Gale and
  throws the Bandit two tiles north.
- **Twister on the air vein, aimed at the Bandit:** Cyclone, a 3x3 square centred on him.
- **Heal Rebecca from Aldin's start tile, then again from the aether vein** (after Restart): 7 and 9.

## What was measured (2026-12-06, headless)

Each row rebuilds the board with the caster spawned on that spot, then queues a real cast through
`SquadManager` (`try_queue_action`) and reads the resolved plan. "Touching" is the tile south of the
vein; "two off" is two tiles south of it. The aim is the Bandit's tile if the carving can reach it,
otherwise the reachable tile nearest it (Rebecca stands beside Aldin for Heal). The plain carving
does not reach the Bandit from the start tile or two off at any station but the water one, where it
cannot be cast, so these tables show what each form does, not plain against form on the same
target.

**Celest, Fireball** (range exactly 2):

| Spot | Fires | Aimed at | Result |
|---|---|---|---|
| start (3,8) | Fireball | (3,6), out of reach | 1 tile, nothing hit |
| on vein (3,5) | Fireburst | the Bandit (3,3) | 5 tiles, a plus: the Bandit takes 6 |
| touching (3,6) | Fireburst | (3,4) | 5 tiles, a plus reaching (3,3): the Bandit takes 6 |
| two off (3,7) | Fireball | (3,5), out of reach | 1 tile, nothing hit |

**Marco, Pressure Spray** (directional, aimed north at the Bandit):

| Spot | Fires | Result |
|---|---|---|
| start (9,8) | — | refused: "Fizzles: needs a source of water within 1 tile" |
| on vein (9,5) | Torrent | 2 tiles, (9,4) and (9,3), stops at the Bandit: 6 damage, Wet |
| touching (9,6) | Torrent | 3 tiles, (9,5) to (9,3): 6 damage, Wet |
| two off (9,7) | — | refused: the same fizzle |

Torrent's shape is Path Line 4 where Pressure Spray's is Path Line 3.

**Sophia, Rock Throw** (range exactly 2, on sand):

| Spot | Aimed at | Result |
|---|---|---|
| start (15,8) | (15,6) | refused: "Fizzles: needs a source of salt within 1 tile" |
| on vein (15,5) | the Bandit (15,3) | 10 damage, empowered by Earth |
| touching (15,6) | (15,4), empty | refused: "Nothing to hit on that cell" (it would cast: the salt fizzle is checked first and passed) |
| two off (15,7) | (15,5) | refused: the salt fizzle |

Measured beside it: the same station on stone, with the vein, gave the same four answers except
that start, touching and two off said "Nothing to hit" (salt present everywhere), and the vein hit
for 10. On stone with no vein, the vein tile hit for 9. On sand with no vein, all four fizzled.

**Isaac, Gust** (range 1 to 3):

| Spot | Fires | Aimed at | Result |
|---|---|---|---|
| start (21,8) | Gust | (21,5), out of reach | empty tile, nothing hit |
| on vein (21,5) | Gale | the Bandit (21,3) | shoved (21,3) → (21,1), 0 damage |
| touching (21,6) | Gale | the Bandit (21,3) | shoved (21,3) → (21,1), 0 damage |
| two off (21,7) | Gust | (21,4), out of reach | empty tile, nothing hit |

**Isaac, Twister** (range exactly 2):

| Spot | Fires | Aimed at | Result |
|---|---|---|---|
| start (21,8) | Twister | (21,6), out of reach | 5 tiles (a plus), nobody hit |
| on vein (21,5) | Cyclone | the Bandit (21,3) | 9 tiles, (20..22, 2..4): the Bandit takes 4 |
| touching (21,6) | Cyclone | (21,4) | 9 tiles, (20..22, 3..5): the Bandit takes 4 |
| two off (21,7) | Twister | (21,5), out of reach | 5 tiles, nobody hit |

**Aldin, Heal on Rebecca** (10 of 20 HP, standing beside him):

| Spot | Fires | Healed | HP |
|---|---|---|---|
| start (27,8) | Heal | 7 | 10 → 17 |
| on vein (27,5) | Greater Heal | 9 | 10 → 19 |
| touching (27,6) | Greater Heal | 9 | 10 → 19 |
| two off (27,7) | Heal | 7 | 10 → 17 |

**Also measured: Isaac's Freeze**, plain everywhere (Hoarfrost not reachable). A line of 3 tiles
north of Isaac, each left with Thin Frost gas. From the vein or touching it, the line reaches the
Bandit: 6 damage and Chilled. From the start or two off, it does not reach him.

**No stray sources.** At every start tile and every two-off tile, no element is empowered; the fire
station's start tile holds nothing alight and no sulfur (the fire vein's sulfur is present only on
and beside it).

**The board file.** Check board: no BLOCKS, one DEGRADES (Bandits not computer-controlled). Four
load-and-save passes wrote the same bytes. After a load: 11 units, all five veins in place, and
Rebecca at 10 HP (she is saved as a snapshot, so her wound survives an authored save).

## What the first draft got wrong

The first build (the same day) stopped before saving: Pressure Spray fizzled even ON the water vein,
because the vein was made of mercury alone, and Cyclone, aimed at the Bandit from the air vein, hit
the two rows behind him and missed him. Both were fixed in #1704 (the vein is made of mercury and
water; Cyclone, Hang Smoke, Stillness and Quickening land on Square 3, centred on the aimed tile).
The second build had three stations; the dev asked for one per element, which added fire and earth.
On plain stone the earth vein showed only its one point of damage, so the earth station got its sand.

## What was not checked

- **Nobody has played it by hand,** or looked at the forms' effects playing.
- **Hoarfrost**, which needs Isaac at the water vein.
- **Plain against form on the same target.** Plain Fireball, Gust and Twister cannot reach the
  Bandit from the spots where they fire plain; Pressure Spray cannot fire plain at all here.
- **Rock Throw from the tile touching the vein** against a target: it passes the salt check but has
  nothing in range to hit.
- **The AI**, which is off, and a vein under any other weather.
- **Rebecca's wound across a mission start.** She keeps it across a load; nothing here started a
  mission (`begin_mission`) to see whether deployment resets it.
- **The air vein reads faintly** on the stone floor
  ([#1706](https://github.com/Phaazoid/Godoiosis/issues/1706)); the other four are clear in the
  picture.

## How it was built

The Blizzard board's scratch script, adapted: the game's own doors (paint, `VeinField.set_kind`,
spawn, `copy_for_grant` for the Twister Rune, `UnitState.set_current_hp` for Rebecca, both marked
`dev_edited`), then `ScenarioManager.save_scenario(name, null, true)`. Four load-and-save passes wrote
the same bytes.
