# Crisis and Limbs

**Status: a TEST BOARD, Claude-authored, for the dev to rework.** Board 8 of the test-board list
([#1688](https://github.com/Phaazoid/Godoiosis/issues/1688)), built 2026-12-07 for
[#1714](https://github.com/Phaazoid/Godoiosis/issues/1714). A bench for one set of rules, not a
mission: no encounters, no roster, no objectives. File: `Scenarios/fixtures/CrisisAndLimbs.tres`.

## What it is for

Crisis, Wounded, limb loss and prosthetics in a fight. Before this board, Crisis was on one unit
(The Champions' Yard) and no board was built round limbs.

The rules, as the code has them (`LethalityRules`, `UnitInstance`; canon in
`docs/design/will-and-death.md`):

- **A would-be-fatal hit** sets off Crisis if the unit holds the Crisis ability (the Berserker job)
  and is not Wounded. Crisis means back up at 5 HP, +5 STR/DEX/PER for 3 turns from its next turn
  start, and no second chance: the next would-be-down kills.
  - Otherwise the unit goes DOWNED and is now Wounded.
  - A hit more than 10 past the HP left kills outright.
  - A downed body dies when its clock runs out unrescued.
- **A blow of 10 or more takes a limb** (8 or more once Wounded), on any rung the unit survives. The
  order: weapon (right) arm, off (left) leg, off arm, weapon leg. Natural limbs go first; a
  prosthetic only once no natural limb is left.
- **A lost limb:**
  - STR is the mean of the two arms, DEX the mean of the two legs.
  - A missing arm stops carrying a rescue (and two-handed weapons; see *Not checked*).
  - Two empty legs pin MOV to 1.
  - Each lost limb also costs 1 from the unit's highest aura pool.
- **The queue preview names all of it before the pass:** the rung (CRISIS, DOWNED, KILLED) and the
  limb a hit takes.

## Layout

29 by 10, grass, rock walls, the Day look, a clear sky, no wind. Five stations left to right. At each,
you hit first (preview, then execute), and the enemy (AI on, **Hold**: it attacks what it already
reaches and never moves) hits back on its turn.

```
 #############################
 #...........................#
 #.........................K.#   K  the 1-HP Bandit (station 5)
 #A.b....f..w...m..t.........#
 #..DB...R..r......S.......H.#
 #..............N......1x.z..#
 #........................0..#
 #...........................#
 #...........................#
 #############################
   1 Crisis  2 Wounded 3 Prosthetic 4+5 Maimed / Down and dying
```

| Station | Enemy | You |
|---|---|---|
| 1 Crisis | **b** a Bandit with the Berserker job, 4 HP; **B** a Bandit | **D** Dorian, Berserker, 5 HP; **A** Aster |
| 2 Wounded | **f** a fresh Bandit; **w** a Wounded Bandit (same unit, same 20 HP) | **R** Ross; **r** Rebecca |
| 3 Prosthetic | **m** Marco, only his prosthetic left arm left; **t** Torv | **S** Bram; **N** Noemie |
| 4 Maimed | none | **1** Sophia, no right arm; **0** Isaac, no legs |
| 5 Down and dying | **K** a Bandit at 1 HP | **x** Celest, downed, clock 1; **z** Aldin, downed, clock 3; **H** Sara |

Isaac (no legs) stands beside Aldin and is station 5's rescuer. Sophia (one arm) stands beside
Celest, so her refused rescue sits next to the body it would have saved.

## The cast, and why each was picked

No unit wears armour, so every blow is the attack's raw number (measured from each unit's fired
attack, then confirmed by the preview).

| Role | Unit | Blow | Why |
|---|---|---|---|
| Your Berserker | Dorian (Chainsword), 5/12 HP | 7 | A Bandit's 10 is a would-be-down with 5 past his HP: Crisis, not a kill. |
| Enemy Berserker | Bandit, 4/20 HP | | Dorian's 7 is 3 past its HP: Crisis. |
| Second hit on it | Aster (Carbine, range 2) | 8 | Any hit kills a unit in Crisis. |
| The 8-blows | Ross (Drill), Rebecca (Chainsword) | 8, 8 | Under 10, at or over 8: only the Wounded twin loses a limb. Ross also has Iron Will (blows on him capped at 6), so the fresh twin's 10 counter takes nothing from him. |
| The 10+ blows | Bram (Springspear) on Torv, Noemie (Carbine) on Marco | 12, 11 | Limb-sized and survivable on 20 HP. |
| The overkill | Sara (Carbine) on a 1-HP Bandit | 12 | 11 past its HP: KILLED, not DOWNED. |
| One arm | Sophia (Earth Rune) | | Her STR shows the halving (5 → 3), and she can't carry a rescue. |
| No legs | Isaac (Freeze Rune) | | MOV 1, DEX 0, still has both arms, so he can rescue. |
| Prosthetics | Marco, Torv | | The only units with prosthetics (Marco's left arm; Torv's right arm and left leg). |
| Downed | Celest, Aldin | | Clocks 1 and 3. |

**Marco and Torv are on the enemy side** so that your preview, not the AI's, names the limb their
hit takes. Everyone whose state was edited (HP, job, limbs, Wounded, downed clock, side) is saved as a
snapshot; the rest (Aster, Ross, Rebecca, Bram, Noemie, Sara and the plain Bandits) are references.

## Differences from the plan

- **The overkill target is at 1 HP, not 2.** The biggest blow in existing kit is 12; at 2 HP that is
  10 past, which is still DOWNED (the rule is *more than* 10). At 1 HP, Sara's 12 is 11 past.
- **Marco and Torv are enemies,** so you preview their limb loss (the plan did not say which side).
- **Stations 4 and 5 share their ground** (see Layout), and **station 4 has no enemy**: its point is
  what the maimed units can and can't do.
- **The station order is the plan's,** but the 8-blow is dealt by Ross and Rebecca, and the
  Berserker's second hit by Aster, because Bram, Sara and Noemie are the only blows of 10+ besides
  the Bandits' and Torv's, and each was needed elsewhere.

## What was measured (2026-12-07, headless)

Through the Play API, loading the saved file (`BoardBuilder.load_scenario`). Every hit was queued
through `SquadManager` (the Play API's verbs), the plan read from the resolver, then executed, then
the live bodies compared. The enemy turn was stepped the Play API's own way (`AIController.plan_squad`
per squad, then `execute`), so its plan could be read before it ran.

**At every station, the preview's rung, HP and limb matched what execution did. That held on your
turn and on the enemy's.**

### Round 1, your turn

| Station | Hit | Preview | Execution |
|---|---|---|---|
| 1 | Dorian → enemy Berserker (4 HP), 7 | **CRISIS**, HP 5 | Crisis, stands at 5 |
| 1 | Aster → it, 8 | **KILLED** (its counter skipped) | dies |
| 2 | Ross → **fresh** twin, 8 | 20 → 12, **no limb**; counter 6 on Ross (Iron Will) | the same |
| 2 | Rebecca → **Wounded** twin, 8 | 20 → 12, **right arm**; counter 8 | the same; the twin's STR 7 → 4, can't carry |
| 3 | Bram → Torv, 12 | 20 → 8, **left arm** (natural, though the rotation starts at his prosthetic right arm) | the same; Torv's STR 7 → 4 |
| 3 | Noemie → Marco, 11 | 20 → 9, **left arm** (his prosthetic, the last limb he had) | the same; see *Marco's prosthetic* below |
| 3 | Torv's counter → Bram | 7, no limb (he swings with one arm) | the same |
| 4 | Sophia → rescue Celest | refused: "Sophia is missing an arm and cannot carry anyone." | |
| 4 | Isaac's moves | 3 cells (MOV 1) | |
| 5 | Isaac → rescue Aldin | queued | Aldin stands, at 1 HP, still Wounded |
| 5 | Sara → the 1-HP Bandit, 12 | **KILLED** (not DOWNED) | dies |

### Round 1, the enemy's turn (Hold)

| Enemy plan | Preview | Execution |
|---|---|---|
| Bandit → Dorian, 10 | **CRISIS**, **right arm**; Dorian counters 7 | Crisis at 5 HP, right arm gone, Dorian's STR 1 → 1, can't carry |
| fresh twin → Ross, 10 | 6 (Iron Will), no limb | the same |
| Wounded twin → Rebecca, 8 | no limb (she is fresh); her counter 8 takes its **left leg** (the rotation's second slot) | the same; its MOV 3 → 2 |
| Torv → Bram, 7 | Bram shoved; **Noemie counters Marco for 11: DOWNED** | the same |

Celest (clock 1, unrescued) **died at the end of round 1**.

The counter in the last row is not a bug. The AI's regroup put Marco and Torv into one squad, and a
counter answers the attacking **party**: Bram was shoved out of reach, so Noemie (his squadmate)
answered the first member she could reach, Marco.

### The follow-up rounds (you pass)

| Round | What happened |
|---|---|
| 2, your turn start | **Dorian's surge lands:** STR 1 → 6, DEX 8 → 13, PER 7 → 12, MOV 5 → 6 (+5 each; MOV moves with DEX). |
| 2, enemy | The Bandit hits Dorian again, 10: preview **KILLED**, and he dies. **A second down is death.** Ross's counter downs the fresh twin; the Wounded twin downs Rebecca. |
| 3, enemy | The Wounded twin hits the downed Rebecca: preview KILLED, and she dies (any damaging hit finishes a downed body). Station 1's Bandit has nobody left in reach and Burrows. |
| 4, enemy | Marco, downed on round 1's enemy turn with a fresh clock of 3, **bleeds out** at the end of round 4. |

### Marco's prosthetic

What the known TODO in `UnitInstance.sever_next_limb` does today: the slot goes EMPTY and the fitting
lets go of the item. **The Prosthetic stays in Marco's inventory** as a plain carried item (an
installed prosthetic is already an inventory item; the slot only pointed at it). Nothing drops and
nothing is lost. All four of Marco's slots read EMPTY and his STR goes 4 → 0 (his DEX was already 0).

**A side effect worth knowing:** the limb's aura cost (−1 from the highest pool) emptied his Water
aura, so **his Water Rune came off in the same hit** ("Nothing channels -- Needs aura in Water"). He
had no weapon in hand afterwards.

### The board file

- Check board: no findings at all (no BLOCKS, no DEGRADES).
- Four load-and-save passes wrote the same bytes.
- After a load every station is intact:
  - HP and Wounded;
  - limbs, and the prosthetic links (Marco's arm and Torv's arm and leg name their carried items);
  - the downed clocks 1 and 3;
  - both Berserker jobs;
  - Hold on every enemy squad, AI on for Enemy, the Day look, a clear sky.

**The pictures** (windowed, the real game, before any turn):
- The board at the start.
- The info card's limb row on Sophia (RA red), Isaac (LL and RL red) and Marco (LA his prosthetic, the other three red).
- Station 1's queue: Dorian's row with the Crisis mark (4→5), Aster's with the skull (5→0).
- Bram's row on Torv, with the severed-limb icon (20→8).

## What to try

- **Station 1:** queue Dorian, then Aster, on the enemy Berserker and read the queue: CRISIS, then
  KILLED. End the turn: Dorian enters Crisis. Next turn, look at his stats (the surge).
- **Station 2:** hit each twin with the same 8. Only the Wounded one's row names a limb.
- **Station 3:** hit Torv. The row says *left arm*, not his prosthetic right. Hit Marco: his last
  arm goes, and so does his rune.
- **Station 4:** open Sophia's and Isaac's info cards (the limb row). Try to rescue Celest with
  Sophia; try to move Isaac.
- **Station 5:** rescue Aldin with Isaac, or Celest (she dies at the end of this round if nobody
  does). Aim Sara at the 1-HP Bandit and read KILLED.

## What was not checked

- **Nobody has played it by hand.**
- **The two-handed lock.** No existing weapon is two-handed, so a missing arm's two-handed block
  cannot be shown with existing content.
- **Drowning**, a separate state, on other boards.
- **Whether the AI's choice of whom to hit is good**, only what it chose.
- **Prosthetics on any unit but Torv and Marco.**
- **A Crisis entry from a blow under 10.** Dorian's entry also costs his arm, because the Bandit's
  blow is 10.

## How it was built

A scratch script, adapted from the earlier test boards. It goes through the game's own doors:
`BoardGrid.paint`, `game.spawn_unit`, `Unit.change_faction`, `Unit.set_sole_job`, `Unit.set_current_hp`,
`Unit.force_down` plus `Unit.restore_lifecycle` for the clocks, the Unit Editor's limb write (a slot
swapped, no aura cost), `SquadManager.join_squad` and the squad's archetype. Then
`ScenarioManager.save_scenario(name, null, true)`. Every edited unit is marked `dev_edited`, as the
Unit Editor marks it. Reach was checked with the Play API's `legal_targets` before the final save.
