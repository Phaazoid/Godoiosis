# Three Sides

**Status: a TEST BOARD, Claude-authored, for the dev to rework.** Board 7 of the test-board list
([#1688](https://github.com/Phaazoid/Godoiosis/issues/1688)), built 2026-12-07 for
[#1712](https://github.com/Phaazoid/Godoiosis/issues/1712). A bench for one rule, not a mission: no
encounters, no roster, no objectives. File: `Scenarios/fixtures/ThreeSides.tres`.

## What it is for

Turn order, AI target choice and the rout win with **three hostile sides**: you, Enemy and Other.
Since [#1710](https://github.com/Phaazoid/Godoiosis/issues/1710), Other fights every side but itself
and Neutral. This is the first committed board with an Other unit on it.

What the code says, and what this board measured:

- **Turn order is Player, then Enemy, then Other,** every round.
- **Each AI attacks whoever is hostile to it,** by its usual scoring. Nothing makes an AI prefer you
  over the third side.
- **A rout is won only when every Enemy and every Other unit is down.** You lose if your side is
  wiped, as always.

The question it answers: **do the two hostile sides fight each other, or do both come for you?**
Measured: they fight each other. On turn one both go for the other side and neither touches yours.

## Layout

17 by 13, grass, rock walls, the Day look, a clear sky, no wind.

```
 #################
 #...............#
 #....EEE.OOO....#   Enemy (x 5-7) and Other (x 9-11), one empty column apart
 #...............#
 #...............#
 #...............#
 #...............#
 #...............#
 #...............#
 #...............#
 #...............#
 #......PPP......#   your squad, south, out of both sides' reach on turn one
 #################
```

Each leader stands in the middle of its row. The hostile groups are close because a Bandit moves
3: one column apart is the widest gap at which every Bandit can reach an Other unit on turn one.

Turn-one reach, as `ThreatField` reads it from the start (how many units of the other side each
unit could strike this turn):

| Side | Reaches the other hostile side | Reaches you |
|---|---|---|
| Enemy | each Bandit: 1 | 0 |
| Other | Torv 1, Bram 3, Aster 2 | 0 |

## The cast

All existing units. Enemy and Other are computer-controlled, all Rushdown; your squad has no AI.

| Side | Unit | Carries | MOV | HP |
|---|---|---|---|---|
| Enemy | three Bandits, **each its own one-unit squad** | Drill | 3 | 20 |
| Other | **Torv** (leader) | Kinetic Mace, Prosthetic, TorvLeg | 4 | 20 |
| Other | **Bram** | Springspear | 6 | 20 |
| Other | **Aster** | Carbine | 5 | 20 |
| You | Rebecca (leader) | Chainsword | 4 | 20 |
| You | Dorian | Chainsword, Heal Rune | 5 | 12 |
| You | Sara | Carbine | 5 | 20 |

Torv, Bram and Aster are player units given the Other side in the Unit Editor's way, so the board
holds them as snapshots (faction Other). Everyone else is a reference to their unit file. A solo
Bandit wears no squad ring; Torv (room for 4) and Rebecca (room for 3) lead their squads of three
legally.

## Differences from the plan

- **The Enemy side is three solo Bandits, not one squad of three** (the dev's pick, 2026-12-07). A
  Bandit's leadership allows a squad of one, so three Bandits in one squad were over capacity ("3/1").
- **The two hostile groups stand one column apart**, not across the whole top: a Bandit moves 3, and
  this is the widest gap at which every Bandit reaches an Other unit on turn one.

**A finding: Check board does not flag a squad larger than its leader's leadership allows.** The
first build of this board had the three Bandits in one squad. Loading it only pushed a warning
("over capacity (3/1), grandfathered"), and Check board reported nothing. A board saved that way
plays with an overfull squad until its leader falls.

## What to try

- **End your first turn without moving.** Enemy plays, then Other; watch them hit each other and
  leave you alone.
- **Wait them out**, then finish whichever side wins (Enemy, in both measured runs).
- **March north and join in** on round one or two: you fight both sides at once.
- **Rout one side only** and check the mission stays open until the other side is down too.

## What was measured (2026-12-07, headless)

Through the Play API, loading the saved file (`BoardBuilder.load_scenario`), with the Play API's
`end_turn` playing Enemy and Other. In the logs, a, b, c are the Bandits (at x 6, 5 and 7), d Torv,
e Bram, f Aster.

**Run 1: you pass every turn** (10 rounds). Enemy and Other act in that order every round.

| Round | What happened |
|---|---|
| 1 | Enemy: one Bandit hits Bram for 10 (he counters for 9), a second downs him. Other: Torv and Aster hit the second Bandit (10, 8: it is at 2 HP); it counters Torv for 8. |
| 2 | Enemy: a Bandit hits Aster for 10; a Bandit kills Bram; the 2-HP Bandit hits Torv for 8, Torv's counter downs it, and Aster kills it. Other: Torv hits a Bandit for 10 and shoves it; Aster reloads. |
| 3 | Two Bandits down Aster; Torv downs the 1-HP Bandit. One Bandit (20 HP) against Torv (4 HP). |
| 4 | The last Bandit downs Torv. **No Other unit is still standing.** |
| 5–7 | It kills Torv; Aster and the downed Bandit bleed out; the Bandit walks south. |
| 8–9 | It downs Sara (her Carbine does not counter an adjacent blow). |
| 10 | It hits Rebecca for 10; she counters for 7 (it is at 13). **No result after 10 rounds.** |

**Run 2: you fight back** (each turn, every unit of yours attacks the first aim with a hostile in
it, from where it stands, and never moves). Rounds 1 to 10 are the same as run 1: nothing is in
reach until the Bandit arrives, and then the script finds no aim for Sara at the adjacent Bandit.

| Round | What happened |
|---|---|
| 11 | Rebecca slashes the Bandit (7). It downs her, steps over and hits Dorian for 10; his counter (7) downs it: **VICTORY**, Dorian alone at 2 HP. |

The Other side was gone from round 4, and the win waited until the last Bandit fell. Every AI turn
ended, in both runs (no squad stuck).

**The board file.** Check board: no findings at all (no BLOCKS, and no "not computer-controlled"
finding, since both hostile sides are on AI). The load gives no squad warning. Four load-and-save
passes wrote the same bytes. After a load: 9 units, three solo Bandit squads, Torv, Bram and Aster on
the Other side, AI on for Enemy and Other, every squad Rushdown, the Day look and a clear sky.

**The pictures** (windowed, the real game). The start frames all three groups. The mid-fight
pictures (a Bandit hitting Bram on the first Enemy turn, Torv striking a Bandit on the first Other
turn) were taken on the first build, with the Bandits in one squad; their numbers matched that
build's headless run.

## What was not checked

- **Nobody has played it by hand.**
- **Objectives other than a rout** with three sides: capture, extract, a protected unit.
- **An Ally beside an Other.**
- **Whether the AI's choice between two hostile sides is a good one**, only what it chose.
- **Other moves and attacks on the same pass as the Bandits.** They act on separate turns.

## How it was built

A scratch script, adapted from the earlier test boards: the game's own doors (`BoardGrid.paint`,
`game.spawn_unit`, `Unit.change_faction` with `dev_edited` for the three Other units,
`SquadManager.join_squad`, the squad's archetype, `AIController.set_ai_factions`), the look, weather
and wind set on `ScenarioManager`, then `ScenarioManager.save_scenario(name, null, true)`. The
distances were tuned by reading `ThreatField` from each side before saving.
