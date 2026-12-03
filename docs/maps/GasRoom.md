# The Gas Room

**Status: a TEST BOARD, Claude-authored, for the dev to rework.** Board 1 of the test-board list
([#1688](https://github.com/Phaazoid/Godoiosis/issues/1688)), built 2026-12-03 for
[#1693](https://github.com/Phaazoid/Godoiosis/issues/1693). It is a bench for one rule, not a
mission: no encounters, no roster, no AI. File: `Scenarios/fixtures/GasRoom.tres`.

## What it is for

No committed board had any authored gas. This one lays every gas that has a rules file, at every
level, so these can be looked at without first making the gas in play:

- what each level of a gas does to a body standing in it;
- what each level does to the air a carving cast from that cell draws on;
- how long a gas holds, and how far it spreads.

## Layout

13 by 10, stone floor, rock walls, the Day look, clear sky, no wind.

```
 #############
 #T#T#T#T#T#T#   y=1  Thick
 #M#M#M#M#M#M#   y=2  Medium, and a Bandit standing in it
 #t#t#t#t#t#t#   y=3  Thin
 #.#.#.#.#.#.#
 #.#.#.#.#.#.#
 #.#.#.#.#.#.#
 #...........#   the yard
 #C.I.R.A.S..#   Celest, Isaac, Rebecca, Aldin, Sophia
 #############
  1 2 3 4 5 6
```

| Lane | Gas | What its rules file says |
|---|---|---|
| 1 | Steam | Wets from Medium; scalds 2 at Medium and 3 at Thick |
| 2 | Smoke | Smoked (-2 COH) while standing in Medium or Thick |
| 3 | Frost | vapor and elemental aether down 5% a level |
| 4 | Ozone | heat down 10% a level |
| 5 | Essence | elemental aether up 5% a level |
| 6 | Heat haze | heat up 10% a level; holds one round, the others two |

Poison and Sulfur have no rules file, so they are not on the board.

## The cast

All existing units. The enemy has no AI, so you play both sides (Check board reports that as its
one finding, a DEGRADES).

| Unit | Carries | Why it is here |
|---|---|---|
| Celest | Earth Rune (Rock Throw), Fire Rune (Fireball) | a fire cast from Heat haze and from Ozone |
| Isaac | FreezeRune (Freeze, Splash), Air Rune (Gust), **Hang Smoke Rune** | a frost cast from Frost and Essence; Hang Smoke on a lane |
| Rebecca | Chainsword | a body with no carving, to stand in Steam and Smoke |
| Aldin | Heal Rune | to heal a scald |
| Sophia | Earth Rune (Rock Throw), **Smokescreen Rune** | makes smoke in the open yard |
| 6 Bandits | Drill | one in each lane's Medium cell |

The two runes in bold were on no board before this one. Smokescreen went to Sophia because it needs
aura in Air or Earth, which Aldin does not have.

## What to try

- **Lane 1:** end a turn and watch the Bandit take the scald. Walk Rebecca into Thin (nothing), then
  Thick (3).
- **Lane 2:** the Bandit is Smoked from the start. Step a unit into Thin and it is not.
- **Lanes 3 to 6:** click a gas cell for the tile card's air reading, then cast from inside it.
  Fireball from Thick Heat haze against Fireball from Thick Ozone is the widest gap on the board.
- **The yard:** Smokescreen makes Medium smoke on a plus shape; Hang Smoke holds a gas in place.
- **Reset** brings the gas back. The tile brush's Step Gas steps the gas without ending a turn.

## What was measured (2026-12-03, headless)

Gas level down each lane, north to south, stepping the gas with no weather
(3 Thick, 2 Medium, 1 Thin, 0 none):

| Round | Steam, Smoke, Frost, Ozone, Essence | Heat haze |
|---|---|---|
| 0 | 3 2 1 0 0 0 | 3 2 1 0 0 0 |
| 1 | 3 2 1 0 0 0 | 2 2 1 0 0 0 |
| 2 | 2 2 1 0 0 0 | 1 1 1 0 0 0 |
| 3 | 2 2 1 0 0 0 | gone |
| 4 | 1 1 1 0 0 0 | 0 |

- **The gas never leaves its three cells.** Thick raises a neighbour only to Medium, Medium only to
  Thin, and Thin does not spread, so the gradient laid is as far as that gas reaches. This is why the
  Bandits stand IN the gas: the first draft stood them two cells south and nothing ever reached them.
- **The three levels stay clean for two rounds** (one for Heat haze).

The air at each gas cell (`BoardContext.air_at`), against a normal air of heat 20%, elemental
aether 10%, vapor 5%:

| Lane | Thick | Medium | Thin |
|---|---|---|---|
| Frost | aether 0, vapor 0 | aether 0, vapor 0 | aether 5, vapor 0 |
| Ozone | heat 0 | heat 0 | heat 10 |
| Essence | aether 25 | aether 20 | aether 15 |
| Heat haze | heat 50 | heat 40 | heat 30 |

## What was not checked

- **Nobody has played it by hand.** The numbers above are the rules' own answers and a stepped gas
  field, not a fight.
- **Whether any carving's result visibly changes with the air.** The air readings move; no cast was
  fired to see what that does to damage or a fizzle.
- **The scald and the Smoked state on a real unit over a real turn.** They are read from the rules
  file's answers (`GasRules.scald_at`, `GasRules.states_while_standing`).

## How it was built

By a scratch script through the game's own doors (`BoardGrid.paint`, `GasField.set_level`,
`game.spawn_unit`, `Unit.add_item` with `copy_for_grant`), saved with
`ScenarioManager.save_scenario(name, null, true)`. Four load-and-Update passes wrote the same bytes.
