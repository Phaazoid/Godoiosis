# Wind and Gas

**Status: a TEST BOARD, Claude-authored, for the dev to rework.** Board 2 of the test-board list
([#1688](https://github.com/Phaazoid/Godoiosis/issues/1688)), built 2026-12-06 for
[#1695](https://github.com/Phaazoid/Godoiosis/issues/1695). A bench for one rule, not a mission: no
encounters, no roster, no AI. File: `Scenarios/fixtures/WindAndGas.tres`.

## What it is for

The wind is a rule since #1660: it drifts gas downwind each round, and a shove gains length going
with it and loses length going against it. Boards with wind existed, but none had authored gas, and
none was laid out to compare a shove with, against and across the wind.

| Wind | Gas drift per round | Shove lean |
|---|---|---|
| Breeze | 0 | 0 |
| Strong wind | 1 | 1 |
| Gale | 2 | 1 |

**A Breeze has no rule**, so the list's "Breeze copy" was dropped. This is one board under a Gale
blowing east; the Scenario page's Strength and Toward pickers change the wind on it live.

## Layout

17 by 17, stone floor, rock walls, the Day look, clear sky, Gale toward the east.

```
 #################
 #########TM.e....   row A (y=1): runs to the board's own edge
 #################
 #########TM.e...#   row B (y=3): ends at a wall
 #################
 #########TM.e.#.#   row C (y=5): a wall two tiles past the Bandit
 #################
 #...............#
 #...............#
 #.......e.......#
 #...............#
 #.....e.I.e.....#   Isaac, a Bandit two tiles off on each side
 #...............#
 #.......e.......#
 #...............#
 #.............TS#   Torv, Sophia
 #################
```

- **The drift rows** each open with Thick then Medium Smoke, and a Bandit three tiles downwind of
  the Thick cell. They differ only in what stops the gas.
- **The shove yard** has room for the longest shove in every direction.

## The cast

All existing units. The enemy has no AI, so you play both sides (Check board's one finding, a
DEGRADES).

| Unit | Carries | Why it is here |
|---|---|---|
| Isaac | FreezeRune (Freeze, Splash), Air Rune (Gust), **Twister Rune** | Gust shoves 2 at range 3; Twister was on no board |
| Torv | Kinetic Mace (Blowback shoves 1) | a 1-tile shove, which the wind can cancel |
| Sophia | Earth Rune (Rock Throw), **Smokescreen Rune** | lays smoke under a Bandit, so a body and its gas can be shoved together |
| 7 Bandits | Drill | three in the rows, four in the yard |

## What to try

- **End a turn** and watch the smoke in the three rows. It reaches the Bandits on round 1.
- **Gust each yard Bandit in turn** and read the preview: 3 tiles east, 1 west, 2 north and south.
- **Blowback a Bandit to the west** with Torv: authored 1, less the wind's 1.
- **Smokescreen a yard Bandit, then Gust it:** the smoke should fly with the body.
- **Change the wind** on Scenario: Strong wind drifts the smoke 1 a round and leans a shove the same
  1; Breeze and Calm do neither.

## What was measured (2026-12-06, headless)

**A real Gust, queued through `SquadManager` and read off the resolved plan.** Isaac at the yard's
centre, each Bandit two tiles away, Bandit weight 16, nothing held by weight in any case:

| Wind (toward east) | East, with it | West, against it | North | South |
|---|---|---|---|---|
| Gale | 3 tiles | 1 tile | 2 | 2 |
| Strong wind | 3 tiles | 1 tile | 2 | 2 |
| Calm | 2 tiles | 2 tiles | 2 | 2 |

**The smoke in each row,** from the Thick cell eastward, stepping the gas with no weather
(3 Thick, 2 Medium, 1 Thin, 0 none, `#` a wall; the Bandit stands on the fourth cell):

| Round | Row A, open edge | Row B, end wall | Row C, wall halfway |
|---|---|---|---|
| 0 | `32000000` | `3200000#` | `32000#0#` |
| 1 | `00321000` | `0032100#` | `00321#0#` |
| 2 | `00022210` | `0002221#` | `00022#0#` |
| 3 | `00001222` | `0000122#` | `00002#0#` |
| 4 | `00000011` | `0000001#` | `00001#0#` |
| 5 | `00000000` | `0000001#` | `00001#0#` |
| 6 | `00000000` | `0000000#` | `00000#0#` |

- **Row A:** the smoke blows off the board. It is gone a round before row B's.
- **Row B:** the smoke stops at the wall and thins there.
- **Row C:** the wall holds it two tiles past the Bandit, where it sits Medium, then Thin.

## What the first draft got wrong

- **The rows were fifteen tiles long**, and the smoke thinned to nothing around the tenth, so rows A
  and B looked the same. They are eight long now.
- **The yard was too shallow:** a wall sat one tile behind the north Bandit and directly behind the
  south one, so the north shove came out as 1 and the south as none.

## What was not checked

- **Nobody has played it by hand,** and nobody has seen the wind's look in motion on it.
- **Blowback, Twister and the Smokescreen-then-Gust line were not measured.** Only Gust was queued.
- **A diagonal wind,** and any direction but east.

## How it was built

The Gas Room's scratch script, adapted: the game's own doors, then
`ScenarioManager.save_scenario(name, null, true)`. Four load-and-Update passes wrote the same bytes.
