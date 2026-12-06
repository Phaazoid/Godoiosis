# Aether Sky

**Status: a TEST BOARD, Claude-authored, for the dev to rework.** Board 6 of the test-board list
([#1688](https://github.com/Phaazoid/Godoiosis/issues/1688)), built 2026-12-06 for
[#1708](https://github.com/Phaazoid/Godoiosis/issues/1708). A bench for one rule, not a mission: no
encounters, no roster, no AI. File: `Scenarios/fixtures/AetherSky.tres`.

## What it is for

What an **Aetheric storm**'s air does to a cast. No other committed board has an Aetheric storm or
a Faint aurora (The Lodes has an Aurora).

What the code says, and what this board measured:

- **The storm adds aether to the air, and nothing else.** Faint aurora, Aurora and Aetheric storm
  put the air's aether at 15, 20 and 25: one, two and three steps above normal.
- **A step is +1 on a carving that draws aether from the air**, read at the caster's tile. A heal's
  amount takes it too. A carving that draws no aether is unchanged.
- **The storm is not a source**: it never makes a cast castable.
- **The storm does not empower**: only a vein or a vial does. Under the storm, Heal away from the
  vein is still plain Heal, with the air's bonus.

The design docs also describe a storm that boosts aura and makes aether conduction free. That is not
built, and this board does not add it: today the storm is the +3 and nothing more.

## Layout

21 by 9, stone floor, rock walls, the Day look, Aetheric storm, no wind.

```
 #####################
 #...................#
 #...................#
 #...................#
 #..e...e...e...Æ....#   a Bandit two tiles north of each damaging caster; the aether vein (15,4)
 #...................#
 #..I...D...C...Ar...#   Isaac, Dorian, Celest, Aldin with Rebecca beside him
 #...................#
 #####################
```

The vein is two tiles north of Aldin's start, out of his reach: one step puts him beside it, two
on it. No water and no fire anywhere.

## The cast

All existing units. The enemy has no AI, so you play both sides (Check board's one finding, a
DEGRADES).

| Unit | Carries | Measured carving | Why it is here |
|---|---|---|---|
| Isaac | FreezeRune (Freeze, Splash), Air Rune (Gust), **Lightning Tome** (Zap Cannon, Greater Fireball) | Freeze and Zap Cannon | both draw aether; the Tome was on no board |
| Dorian | Chainsword, Heal Rune (Heal), **Electric Rune** (Spark) | Spark | draws aether; keeps his Chainsword and Heal |
| Celest | Earth Rune (Rock Throw), Fire Rune (Fireball) | Fireball | **the control:** draws no aether |
| Aldin | Heal Rune (Heal) | Heal | draws aether; a heal's amount takes the bonus |
| Rebecca | Chainsword | (target) | starts at **10 of 20 HP** |
| 3 Bandits | Drill | (targets) | one two tiles north of Isaac, Dorian and Celest |

**Why Isaac carries the Tome.** The plan wanted a fifth caster for Zap Cannon. Zap Cannon's
elements are Fire, Air and Aether, and a caster may be short of them only by as many points as
it has wildcards (one, for every unit below). Only Isaac and Celest have that aura, and both already had a job here. The
others tried:

- Sophia (Earth aura only): "Needs aura in Fire or Air or Aether".
- Noemie (Air 1): "Needs 2 wildcards (have 1)".
- Dorian (Aether 5): "Needs 2 wildcards (have 1)".

So Isaac casts both Freeze and Zap Cannon from one station, and the board has four casters, not
five. Both shock casters keep a non-electric attack: Isaac's Freeze, Gust and Greater Fireball, and
Dorian's Chainsword and Heal.

## What to try

- **Freeze, then Zap Cannon, at Isaac's Bandit.** Both hit harder than they would under a clear sky;
  the readout's air line says "+3 here".
- **Spark with Dorian, Fireball with Celest.** Spark gains 3; Fireball does not change.
- **Heal Rebecca from Aldin's start tile:** plain Heal, 10 (7 under Clear). Then Restart, step onto
  the vein, and heal again: Greater Heal, 12, which overheals her from half health.
- **Switch the weather** on the Scenario page to Faint aurora, Aurora or Clear: each step comes off
  every number but Fireball's.

## What was measured (2026-12-06, headless)

Each row rebuilds the board under that sky (the saved file stays on the storm), then queues a real
cast through `SquadManager` (`try_queue_action`) and reads the resolved plan. "Air" is the air's
aether at the caster's tile (`BoardContext.air_at`); the readout is `TransmutationData.air_line`.
Every caster is at its start tile, aimed at its Bandit (Aldin at Rebecca, beside him).

**Damage (or heal) under four skies:**

| Carving | Clear (air —) | Faint aurora (15) | Aurora (20) | Aetheric storm (25) |
|---|---|---|---|---|
| Isaac, Freeze | 6 | 7 | 8 | 9 |
| Isaac, Zap Cannon | 9 | 10 | 11 | 12 |
| Dorian, Spark | 9 | 10 | 11 | 12 |
| Celest, Fireball | 7 | 7 | 7 | 7 |
| Aldin, Heal (on Rebecca) | 7 | 8 | 9 | 10 |

- **Every carving that draws aether gains exactly +1, +2, +3.** The readout agrees in every case
  ("Freeze +1 here", "Zap Cannon +3 here", "Heal +2 here"; nothing under Clear).
- **Fireball is flat**: it draws no aether, and its readout shows no air line under any sky.
- **No carving was "unchanged by the storm"** among the four that draw aether. Heal and Zap Cannon,
  the plan's doubtful two, are both scored.
- Freeze strikes three tiles north of Isaac, Zap Cannon five; both reach the Bandit. Spark and
  Fireball strike the Bandit's tile.

**Heal's four cases** (Rebecca at 10 of 20):

| Sky | Off the vein (start tile) | On the vein | Touching the vein |
|---|---|---|---|
| Clear | Heal 7 (10 → 17) | Greater Heal 9 (10 → 19) | Greater Heal 9 (10 → 19) |
| Aetheric storm | Heal 10 (10 → 20) | Greater Heal 12 (10 → 20, capped) | Greater Heal 12 (10 → 20, capped) |

The storm adds its +3 to whichever attack fires, and only the vein turns Heal into Greater Heal.
From half health, the storm's Greater Heal overheals by two.

**The storm is no source and no empowerment:**

- **No source.** Pressure Spray (given to Isaac for this check only, not on the saved board) was
  refused under Clear and under the storm alike: "Fizzles: needs a source of water within 1 tile".
  The storm adds no air step to it either; it draws no aether.
- **No empowerment.** At every start tile, under every sky, nothing is empowered and the plain
  carving fires (Freeze, not Hoarfrost; Fireball, not Fireburst; Heal, not Greater Heal). Only the
  vein empowers, and it does so under Clear exactly as under the storm.

**The board file.** Check board: no BLOCKS, one DEGRADES (Bandits not computer-controlled). Four
load-and-save passes wrote the same bytes. After a load: 8 units, the aether vein in place, the
weather Aetheric storm, and Rebecca at 10 HP.

**The picture.** The storm tints the board violet with falling motes; the board stays readable, and
the ambient card reads "Elemental aether — 25%, +3 (Aetheric Storm)".

## What was not checked

- **Nobody has played it by hand,** or watched the storm's look in motion (its discharges do not
  show in a still picture).
- **Isaac's Greater Fireball, Gust and Splash**, Dorian's Chainsword and Heal: not measured.
- **Spark or Zap Cannon on a Wet target**, or arcing through bodies: the room is dry and the Bandits
  stand apart.
- **The AI**, which is off.
- **Rebecca's wound across a mission start.** She keeps it across a load; nothing here started a
  mission (`begin_mission`).

## How it was built

The Vein board's scratch script, adapted: the game's own doors (paint, `VeinField.set_kind`,
spawn, `copy_for_grant` for the Lightning Tome and the Electric Rune, `UnitState.set_current_hp` for
Rebecca, all three marked `dev_edited`), the weather set to Aetheric storm, then
`ScenarioManager.save_scenario(name, null, true)`. Four load-and-save passes wrote the same bytes.
