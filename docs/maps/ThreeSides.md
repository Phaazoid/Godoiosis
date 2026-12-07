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

All existing units. Enemy and Other are computer-controlled, both Rushdown; your squad has no AI.

| Side | Unit | Carries | MOV | HP |
|---|---|---|---|---|
| Enemy | Bandit (leader), Bandit, Bandit | Drill | 3 | 20 |
| Other | **Torv** (leader) | Kinetic Mace, Prosthetic, TorvLeg | 4 | 20 |
| Other | **Bram** | Springspear | 6 | 20 |
| Other | **Aster** | Carbine | 5 | 20 |
| You | Rebecca (leader) | Chainsword | 4 | 20 |
| You | Dorian | Chainsword, Heal Rune | 5 | 12 |
| You | Sara | Carbine | 5 | 20 |

Torv, Bram and Aster are player units given the Other side in the Unit Editor's way, so the board
holds them as snapshots (faction Other). Everyone else is a reference to their unit file.

**The Bandit squad is over its leader's capacity.** A Bandit's LDR buys a squad of one, so three
Bandits read "3/1". A loaded squad is allowed to be overfull (the load warns, Check board says
nothing), and if the Bandit leader falls, the successor's own capacity ejects the extra members.
Torv (room for 4) and Rebecca (room for 3) hold their squads legally.

## What to try

- **End your first turn without moving.** Enemy plays, then Other; watch them hit each other and
  leave you alone.
- **Wait them out**, then finish whichever side wins (Enemy, in both measured runs where you held back).
- **March north and join in** on round one or two: you fight both sides at once.
- **Rout one side only** and check the mission stays open until the other side is down too.

## What was measured (2026-12-07, headless)

Through the Play API, loading the saved file (`BoardBuilder.load_scenario`), with the Play API's
`end_turn` playing Enemy and Other. In the logs, a, b, c are the Bandits (a the leader), d Torv,
e Bram, f Aster.

**Run 1: you pass every turn.** Enemy and Other act in that order every round.

| Round | What happened |
|---|---|
| 1 | Enemy steps up and two Bandits hit Bram (10, 10): **Bram down**. Other: Torv and Aster hit the third Bandit (10, 8, it is at 2 HP); it counters Torv for 8. |
| 2 | Enemy: two Bandits hit Torv (10, 8): **Torv down**; the leader hits Aster for 10. Aster's shots hit two Bandits for 8 each (the 2-HP one goes **down**); the leader's counter downs **Aster**. **No Other unit is still standing.** |
| 3 | Enemy finishes Aster and Torv (they die); Bram bleeds out. |
| 4–5 | The two Bandits left (20 and 12 HP) walk south; the downed Bandit bleeds out. |
| 6 | First contact with you: a Bandit hits Sara for 10, and she counters for 12. |
| 7–9 | Sara, then Rebecca, are downed and killed; Rebecca's counter leaves a Bandit at 1 HP. |
| 10 | Dorian is downed: **DEFEAT**. |

**Run 2: you fight back** (each turn, every unit of yours attacks the first aim with a hostile in
it, from where it stands, and never moves). Rounds 1 to 6 are the same as run 1, since nothing is in
your reach until the Bandits arrive.

| Round | What happened |
|---|---|
| 7 | Sara shoots a Bandit (12): **down**. A Bandit downs Sara, then hits Rebecca for 10; she counters for 7 (it is at 5). |
| 8 | Rebecca's slash (7) downs the last Bandit: **VICTORY**. |

The Other side was gone from round 2, and the win waited until the last Bandit fell.

**A variant: your squad played by the game's own AI** (Rushdown), which walks north into the fight.

| Round | What happened |
|---|---|
| 1 | Your squad moves halfway up; Enemy and Other fight exactly as in run 1. |
| 2 | Your squad joins the fight against the Bandits; Rebecca and Dorian are downed. Torv's turn finishes a Bandit. |
| 3 | Sara downs the last standing Bandit: **no Enemy unit is still standing**, but Torv and Aster are, and the mission goes on. |
| 4–5 | Sara downs Torv, then trades blows with Aster. |
| 6 | Sara downs Aster: **VICTORY**, Sara alone at 2 HP. |

Every AI turn ended, in all three runs (no squad stuck).

**The board file.** Check board: no findings at all (no BLOCKS, and no "not computer-controlled"
finding, since both hostile sides are on AI). Four load-and-save passes wrote the same bytes. After a
load: 9 units, Torv, Bram and Aster on the Other side, AI on for Enemy and Other, every squad
Rushdown, the Day look and a clear sky.

**The pictures** (windowed, the real game). The start frames all three groups. On the first Enemy
turn a Bandit hits Bram; on the first Other turn Torv strikes a Bandit beside the downed Bram. The
numbers in the windowed run match the headless one.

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
