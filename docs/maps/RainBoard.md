# Rain Board

**Status: a TEST BOARD, Claude-authored, for the dev to rework.** Board 3 of the test-board list
([#1688](https://github.com/Phaazoid/Godoiosis/issues/1688)), built 2026-12-06 for
[#1697](https://github.com/Phaazoid/Godoiosis/issues/1697). A bench for one rule, not a mission: no
encounters, no roster, no AI. File: `Scenarios/fixtures/RainBoard.tres`.

## What it is for

Rain does two things, and this board shows each on its own:

- **It wets units**, at the end of their own side's turn.
- **It strikes the ground with water** at each round's end (#1660), which douses fire and slakes
  quicklime. Each releases Thick steam.

| Weather | Wets units | Strikes the ground | Vapor (rules file value) |
|---|---|---|---|
| Light rain | yes | no | +5 |
| Rain | yes | yes | +10 |
| Heavy rain | yes | yes | +15 |
| Thunderstorm | yes | yes | +15 |

**Heavy rain, Rain and Thunderstorm share their rules.** Heavy rain was on no board, but the
contrast worth seeing is Light rain, which wets and never strikes. The Scenario page's weather
picker switches it on this board live, so there is no copy.

**The ground strike is a one-time show.** After round 1 the authored fire and quicklime are gone, so
the board carries grass to light and limestone to calcine, to make more.

## Layout

15 by 13, the Day look, Heavy rain, no wind.

```
 ###############
 #.F.F.F.#Q.Q.Q#   F fire on stone        Q quicklime on limestone
 #...e...#..e..#   a Bandit under the middle one of each row
 #.......#.....#
 #.............#
 #..eee........#   the shock line: three Bandits side by side
 #.............#
 #.....~~~.....#   a pond (shallow water): a Bandit in the middle,
 #...e~~e~~e...#   one on each bank touching the water
 #.....~~~.....#
 #,,,,,,,LLLLLL#   , grass                L limestone
 #,,,,I.C.MLLLL#   Isaac, Celest, Marco
 ###############
```

## The cast

All existing units. The enemy has no AI, so you play both sides (Check board's one finding, a
DEGRADES).

| Unit | Carries | Why it is here |
|---|---|---|
| Isaac | FreezeRune (Freeze, Splash), Air Rune (Gust), **Electric Rune** (Spark), **Scald Rune** (Scald) | the shock user, with other attacks beside it; Scald was on no board |
| Celest | Earth Rune (Rock Throw), Fire Rune (Fireball) | lights grass, calcines limestone, dries a Wet unit |
| Marco | Water Rune (Pressure Spray) | wets a target on turn 1, before the sky does |
| 8 Bandits | Drill | two by the rows, three in the line, three at the pond |

Marco's Water Rune also holds Splash, which he cannot cast (it needs two wildcards and he has one).
That is his file as it stands, not this board's doing.

## What to try

- **End the round** and watch the top rows: six tiles turn to steam, and the steam spreads onto the
  Bandit under each row.
- **Spark the shock line on turn 1, then again after the enemy's turn ends.** Dry, it hits one
  Bandit. Wet, the current runs through all three.
- **Spark the Bandit in the pond.** Dry, it alone is hit, though the current runs through the whole
  pond. Wet, both bank Bandits are hit too.
- **Use Marco's Pressure Spray on the line first**, then Spark it in the same turn: the same chain
  without waiting for the rain.
- **Fireball a Wet Bandit:** half damage, and it dries.
- **Light the grass with Celest** and end the round: the rain puts it out before it spreads.
- **Fireball the limestone**, to make quicklime for the next round's rain.
- **Switch to Light rain or Clear** on Scenario and end a round: the fire and quicklime stay, and a
  grass fire spreads.

## What was measured (2026-12-06, headless)

**One round's end under each sky,** through `TurnBoundary.end_round`, with one grass tile lit by
hand beforehand:

| Sky | Fire on stone (3) | Quicklime (3) | The lit grass tile |
|---|---|---|---|
| Heavy rain | all out after round 1 | all gone after round 1 | out after round 1, never spread, Thick steam on it |
| Light rain | still burning after 3 rounds | still there | spread to 3 neighbours in round 1, burnt out after round 3 |
| Clear | still burning after 3 rounds | still there | the same as Light rain |

**The steam under Heavy rain,** the west room's rows from x=1 to x=7 (3 Thick, 2 Medium, 1 Thin; the
fires were on the first row's 2nd, 4th and 6th tiles; the Bandit stands on the second row's 4th):

| After round | Fire row | Row below | Two below |
|---|---|---|---|
| 1 | `2323232` | `0202020` | `0000000` |
| 2 | `2222222` | `1212121` | `0101010` |
| 3 | `1212121` | `1111111` | `0101010` |

The quicklime room reads the same. **Each row's Bandit took 2 from steam at the end of rounds 2 and
3** (20 HP to 16). Under Light rain and Clear neither was touched.

**Who is Wet:** under Heavy rain and Light rain every unit gained Wet at the end of its own side's
first turn, and kept it. Under Clear, nobody.

**A real Spark, queued through `SquadManager` and read off the resolved plan** (base damage 6, range
exactly 2):

| Aimed at | Targets dry | Targets Wet |
|---|---|---|
| The line's end Bandit | 1 hit, 6 | 3 hits, 11 each |
| The line's middle Bandit | 1 hit, 6 | 3 hits, 11 each |
| The pond's Bandit | 1 hit, 6 (the current covers all 11 pond tiles) | 3 hits, 11 each (both banks) |
| A bank Bandit | 1 hit, 6 | 2 hits, 11 each (it and the pond's; the far bank is out of reach) |

- **Wet adds 5** (Electrocuted).
- **The current runs only between tiles that touch:** a Wet body, or open water. Three hops is its
  reach.

## What the first draft got wrong

- **The shock line had a gap between each Bandit**, and the bank Bandits stood a tile back from the
  water. The current does not jump a dry tile, so Wet showed only the +5. They stand touching now.

## What was not checked

- **Nobody has played it by hand,** and nobody has seen the rain or the steam in motion on it.
- **Scald, Fireball on a Wet unit, Pressure Spray then Spark, and Fireball on limestone were not
  measured.** Only Spark was queued.
- **A real mission start.** A unit standing in open water when a mission begins is made Wet
  (#1653); the builder's board had the pond Bandit dry, and whether picking this board from Mission
  Select wets it at once was not looked at.
- **Rain and Thunderstorm,** which share Heavy rain's rules file values but were not run.

## How it was built

The Gas Room's scratch script, adapted: the game's own doors (the fire and quicklime through
`TerrainStateManager.apply`, the door the dev brush uses), then
`ScenarioManager.save_scenario(name, null, true)`. Four load-and-Update passes wrote the same bytes,
and the fire and quicklime were there after a load.
