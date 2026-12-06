# Blizzard Board

**Status: a TEST BOARD, Claude-authored, for the dev to rework.** Board 4 of the test-board list
([#1688](https://github.com/Phaazoid/Godoiosis/issues/1688)), built 2026-12-06 for
[#1699](https://github.com/Phaazoid/Godoiosis/issues/1699). A bench for one rule, not a mission: no
encounters, no roster, no AI. File: `Scenarios/fixtures/BlizzardBoard.tres`.

## What it is for

A blizzard does three things, and this board shows each:

- **It chills units**, at the end of their own side's turn.
- **It strikes the ground with ice** at each round's end (#1660), which freezes water. Ice is dry
  ground, so a river becomes a road.
- **It cools the air**, which weakens a fire carving.

What the three snows' rules files say:

| Weather | Units at their turn end | Ground strike | Fire in the air |
|---|---|---|---|
| Light snow | nothing | none | -10 |
| Snow | nothing | ice, from the end of round 3 | -20 |
| Blizzard | Chilled | ice, from the end of round 1 | -30 |

Blizzard and Snow were on no board. This is one board under a Blizzard; the Scenario page's weather
picker switches to the other two live.

## Layout

15 by 13, stone floor, rock walls, the Day look, Blizzard, no wind.

```
 ###############
 #.............#
 #...e.....e...#   two Bandits on the far bank
 #.............#
 #.............#
 #~~~~~~~~~~~~~#   shallow water
 #≈≈≈≈≈≈≈≈≈≈≈≈≈#   deep water: the only barrier
 #~~~~~~e~~~~~~#   shallow water, a Bandit standing in it
 #.............#
 #...e.....e...#   two Bandits on the near bank
 #.............#
 #....I.C.M....#   Isaac, Celest, Marco
 ###############
```

The shallows can be waded. Only the deep row in the middle stops a crossing, and only until it
freezes.

## The cast

All existing units. The enemy has no AI, so you play both sides (Check board's one finding, a
DEGRADES).

| Unit | Carries | Why it is here |
|---|---|---|
| Celest | Earth Rune (Rock Throw), Fire Rune (Fireball), **Fire Wall Rune**, **Eruption Rune** | the fire caster; both added runes were on no board, and she can cast both |
| Isaac | FreezeRune (Freeze, Splash), Air Rune (Gust) | ice on a Wet unit is Deep Chill |
| Marco | Water Rune (Pressure Spray) | wets a target |
| 5 Bandits | Drill | two on each bank, one in the shallows |

## What to try

- **Try to walk to the far bank on turn 1.** You cannot. End the round and try again.
- **Fireball a near-bank Bandit on turn 1**, then the other one after the enemy's turn has ended:
  the second is Chilled, so it takes Temperature Shock.
- **Fireball a frozen river tile:** it melts, and gives off gas. The next round's end freezes it
  again.
- **Spray a Chilled Bandit with Marco:** Chilled should keep Wet off it.
- **Freeze a Wet Bandit with Isaac** (wet one with Marco on turn 1, before it is Chilled): Deep
  Chill.
- **Switch to Snow** on Scenario: nobody is Chilled and the river holds until the end of round 3.
  **Light snow:** it never freezes.

## What was measured (2026-12-06, headless)

**The river and the crossing,** through `TurnBoundary.end_round`, with the mission clock advanced
after each as the game does:

| Sky | After round 1 | After round 2 | After round 3 |
|---|---|---|---|
| Blizzard | all 39 tiles frozen, far bank reachable | frozen | frozen |
| Snow | open, no way across | open, no way across | all 39 frozen, far bank reachable |
| Light snow | open | open | open |
| Clear | open | open | open |

**The Bandit in the shallows** is unharmed by the freeze. Before it, the game counts it as standing
in water; after, it does not.

**Chilled:** under a Blizzard every unit gained Chilled at the end of its own side's first turn.
Chilled is Dexterity -1, with 2 turns on its clock; the sky did not re-add it or reset the clock in
the three rounds stepped, though no turn start was run, so the clock never ticked down.
Isaac's Dexterity went from 5 to 4, and **his move range did not shrink** (20 tiles before; 21
after, the extra one being ice). Under Snow, Light snow and Clear, nobody was Chilled.

**A real Fireball, queued through `SquadManager`** at a near-bank Bandit two tiles off:

| Sky | Air's fire, steps from normal | Damage |
|---|---|---|
| Clear | 0 | 7 |
| Light snow | -1 | 6 |
| Snow | -2 | 5 |
| Blizzard | -2 | 5 |
| Blizzard, target Chilled | -2 | 10 (Temperature Shock: +5, Chilled off, Wet on) |

- **A Blizzard cools a Fireball no more than Snow does.** Its -30 takes the air's fire to nothing,
  which is two steps below normal, the same two as Snow's -20.
- Temperature Shock also released Essence and Heat haze, both Medium, on the target's tile.

**A Fireball aimed at an empty frozen tile** was accepted, removed the ice from that one tile and
released Essence and Heat haze, both Medium. The next round's end froze it again.

## What was not checked

- **Nobody has played it by hand,** and nobody has seen the blizzard or the ice in motion on it.
- **Only Fireball was queued.** Fire Wall, Eruption, Freeze, Deep Chill and water on a Chilled unit
  are unmeasured.
- **Melting the ice under a unit.** The code has a rule for a body held up only by the ice; nothing
  here stood on deep ice when it melted.
- **What Dexterity -1 costs.** Isaac's move range did not change; nothing else Dexterity feeds was
  looked at, and no other unit was measured.
- **Chilled's clock running down across real turn starts**, and whether the sky re-chills a unit
  once it wears off.

## How it was built

The Rain board's scratch script, adapted: the game's own doors, then
`ScenarioManager.save_scenario(name, null, true)`. Four load-and-Update passes wrote the same bytes.
