# Rune Bench

**Status: a TEST BOARD, Claude-authored, for the dev to rework.** The kit pass of the test-board list
([#1688](https://github.com/Phaazoid/Godoiosis/issues/1688)), built 2026-12-07 for
[#1718](https://github.com/Phaazoid/Godoiosis/issues/1718). A bench, not a mission: no encounters, no
roster, no objectives. File: `Scenarios/fixtures/RuneBench.tres`.

**Since 2026-12-07 (later the same day), `woosh.tres` is retired**: it was a third copy of Gust. Noemie's copy is now named Wind Rune, so the bench holds 19 rune files' carvings. The tables below were measured with it named `woosh`; nothing it does changed.

**Since 2026-12-29 ([#113](https://github.com/Phaazoid/Godoiosis/issues/113)) the south-west corner tries conditions**: five new runes on your side and three enemies to test them against. See *The conditions corner*. The measured tables below are from before it, and it was not re-measured; its five runes are not in the enemy's hands.

## What it is for

Two halves on one board (the dev's ruling, 2026-12-07):

- **Your side:** the casts no other board had. The **Salve Rune**, the **Stone Shards Rune**, and a
  unit with the **Water Walker** job.
- **The enemy side:** the AI holding **every rune file** in `Resources/RuneVariants/`, all 20 when built (19 since `woosh` was retired), to see
  which carvings the AI actually casts. **Tank** and **Scout** ride on two enemies.

The question the plan expected to answer: do carvings that deal no damage ever win the AI's scoring?
**Measured: they do.** Every rune was cast. The one carving never cast is Zap Cannon, which loses to
its own rune-mate Greater Fireball every time.

## Layout

22 by 14, grass with a stone band along the north, rock walls, the Day look, a clear sky, no wind.

```
 ######################
 #....................#
 #........eeee..eee...#   Balanced squad (x 9-12); Rushdown squad led by Sara (x 15-17)
 #...............ee...#
 #....................#
 #....................#
 #...........e........#   Aldin, Salve (12,6)
 #......Fe.AT:e.......#
 #......Ve*SD:e*......#   you: Aster (10,7), Torv (11,7), Sophia (10,8), Dorian (11,8)
 #......R.e..e........#   Rebecca (7,9), the Water Walker; Marco (9,9)
 #.....~~~~ee.........#   deep pool, x 6-9, rows 10-11
 #.....~~~~**......ee.#   second Rushdown squad (x 18-19)
 #.................e..#
 ######################
```

`e` an enemy caster (the two Hold squads stand round your block; the coordinates are in the cast
table). `F` the fire vein, `V` the earth vein, `*` scorched ground, `:` essence gas, `~` deep water.

**The sources.** Seven carvings need something within one tile of the caster:

| Carving | Needs | Source on this board |
|---|---|---|
| Rock Throw | salt | earth vein (7,8) |
| Eruption | sulfur | fire vein (7,7) |
| Hang Smoke, Smokescreen, Stone Shards | ash | SCORCHED ground at (9,8), (10,11), (11,11), (14,8) |
| Pressure Spray | water | the pool |
| Salve | essence | essence gas, laid thick at (12,7) and (12,8) |

Every other carving "works anywhere". **Salve's source is the one that does not last by itself:**
essence exists only as a gas, and no tile, vein or weather makes it. The laid gas spreads and thins,
but the fight kept adding more (casts in rounds 3 and 4 laid fresh essence), so the enemy's Salve
never fizzled in six rounds. By round 6 every essence cell was thin.

## The conditions corner

A second squad of yours, "Conditions", stands on the grass west of the pool. A third, "Shackles and Thunder", stands on the stone north of the two sparring enemies. Every unit in these tables has 60 max HP.

| Unit | At | Holds | Casts |
|---|---|---|---|
| Isaac (leader) | (4,9) | Aqua Ring Rune | Aqua Ring: no slash damage, 3 turns; also leaves the target Wet |
| Bram | (2,9) | Stone Armor Rune | Stone Armor: +2 Defence, 3 turns; +4 beside rock |
| Noemie | (3,10) | Wind Walker Rune | Wind Walker: +1 movement until the next walk; +3 beside an air source |
| Rebecca, enemy, Hold | (2,5) | Chainsword | her slash, for Aqua Ring |
| Torv, enemy, Hold | (4,5) | Kinetic Mace | his blunt hit, for breaking Stone Armor |

**The sources.** Rock: the west wall, x 0, so stand at x 1. Water: the pool, so stand at (5,10) or (5,11). Air: a vein at (3,12).

**Stone Armor needs earth it can break where the caster stands.** Grass, tall grass, mud and limestone work. On bare stone floors, sand, clay, chalk and water it fizzles.

**Shackles and Thunder**

| Unit | At | Holds | Casts |
|---|---|---|---|
| Isaac (leader) | (3,3) | Thunderclap Rune | Thunderclap: Staggered on everyone within a tile, himself and allies too. Aim it any way; the burst is the same |
| Rebecca | (4,3) | Chainsword | the blow that draws counters |
| Sophia | (5,4) | Stone Shackles Rune | Stone Shackles: Rooted on one unit beside her |
| Aster ("Sparring Rifle"), enemy, Rushdown | (7,4) | Carbine | shoots at exactly 2 tiles, so she has to walk |

**An enemy that can't reach you.** Walk Sophia to (6,4) and shackle the Sparring Rifle. On the enemy's turn it stays at (7,4) and has nobody at 2 tiles, so it does nothing. The enemies further east can still reach Sophia.

**A Rooted squadmate.** Walk Sophia to (5,3), shackle Rebecca and end the turn. Next turn her Move row is greyed, and Isaac's Group Move leaves her behind.

**Counters, with and without the clap.** Walk Rebecca to (3,5) and hit the Sparring Blade: Blade and Mace both counter. Undo, walk Isaac to (1,4), clap, then the same hit: only the Mace counters. **Keep the clap away from Rebecca's own counters**: anyone it catches can't counter through the whole enemy turn, Isaac included.

**Stone Shackles needs the same earth as Stone Armor**, under the caster or one tile away. It works on the stone's edge, beside the grass, and fizzles further in. **Thunderclap works on every ground.**

## The cast, and why

Existing units and runes only, granted the Unit Editor's way (carried, then held). **The AI fires
only the rune in hand**: nothing in `Classes/ai/` switches gear. So each rune is held by its own enemy
caster, and the board repeats unit files (five Isaacs, five Celests, four Aldins, five Noemies). A
caster keeps its own kit too, unheld.

**Who can channel what.** Aura decides it (`TransmutationData.channel_block_reason`):

- Isaac channels every carving.
- Celest channels most of them.
- Bram and Sophia have earth; Ross a little earth.
- Noemie has air; Aldin and Dorian have aether.
- Marco, Sara and Aster have water.
- Torv, Rebecca and the Bandit have none.

**You** (no AI). Max HP raised to 150 on all five, the lever that keeps six rounds alive. Torv starts
at 120 of 150 so the Salve has someone to heal.

| Unit | Holds | Why |
|---|---|---|
| Torv (leader) | Kinetic Mace | a plain fighter; Salve's target |
| Aster | Carbine | a plain fighter |
| Dorian | **Salve Rune** (granted) | aether 5; essence gas beside him |
| Sophia | **Stone Shards Rune** (granted) | earth 2; scorched ground beside her |
| Rebecca, job **Water Walker** | Chainsword | on the pool's bank |

**Enemy** (AI on). Five squads. Each Hold caster stands two tiles from one of your units, so it has
a target without moving.

| Squad | Archetype | Member | Holds | Fires |
|---|---|---|---|---|
| West | **Hold** | Marco (9,9) (leader, job **Tank**) | Water Rune (his own) | Pressure Spray (Splash too) |
| | | Ross (8,8) | Earth Rune | Rock Throw |
| | | Bram (8,7) | Eruption Rune | Eruption |
| | | Ross (10,10) | Hang Smoke Rune | Hang Smoke |
| | | Noemie (11,10) | Smokescreen Rune | Smokescreen |
| East | **Hold** | Bram (13,8) (leader, starts 10/20) | Stone Shards Rune | Stone Shards |
| | | Aldin (13,7) (starts 8/15) | Heal Rune (`Heal2.tres`, his own) | Heal |
| | | Aldin (12,6) | Salve Rune | Salve |
| | | Noemie (12,9) | Air Rune | Gust |
| North | **Balanced** | Celest (10,2) (leader) | Fire Rune (her own) | Fireball |
| | | Isaac (11,2) | Lightning Tome | Zap Cannon, Greater Fireball |
| | | Aldin (9,2) | Electric Rune | Spark |
| | | Noemie (12,2) | Twister Rune | Twister |
| North-east | **Rushdown** | Sara (16,2) (leader, job **Scout**) | Carbine | (no rune) |
| | | Isaac (17,2) | Scald Rune | Scald |
| | | Isaac (15,2) | FreezeRune | Freeze, Splash |
| | | Celest (16,3) | Fire Wall Rune | Fire Wall |
| | | Celest (17,3) | Quickening Rune (shown as "Conflagration Rune") | Conflagration |
| South-east | **Rushdown** | Isaac (18,11) (leader) | Wind Rune | Gust |
| | | Noemie (19,11) | Wind Rune (a second copy; was `woosh`) | Gust |
| | | Celest (18,12) | Stillness Rune | Stillness |

Two enemies start hurt so the healers have something to do from round 1.

**Two rune files looked like placeholders,** reported rather than dropped:

- **`woosh.tres`** is a third copy of Gust. It has the same carving, temper and weight as the Wind
  Rune and the Air Rune, and a lower-case name. It is on the board and was cast. **Retired 2026-12-07:**
  the file is deleted, and every copy and roster entry is now the Wind Rune.
- **`Quickening Rune.tres`** is named "Conflagration Rune" in game. It works.

## Differences from the plan

- **Five enemy squads, not three or four.** Twenty casters need that many leaders: the most any
  leader here can lead is five (Marco, Sara).
- **Every rune is held, not just carried.** The AI never changes what is in hand, so a rune carried
  but not held could never be cast. The plan said "carrying"; holding is what makes the question
  answerable.
- **The lever is your max HP (150), not lower enemy damage.** No existing knob lowers a carving's
  damage without changing the caster's aura, which decides what it can channel at all.
- **22 by 14**, not about 20 by 14.

## What was measured (2026-12-07, headless)

Through the Play API, loading the saved file. Deterministic: two runs gave identical tables.

### Your half

Queued through `SquadManager` (the Play API's verbs), previewed, then executed.

| Order | Preview | Landed |
|---|---|---|
| Sophia, **Stone Shards** at Ross (8,8) | 6 to Ross | Ross 20 → 14 |
| Dorian, **Salve** on Torv (11,7) | heals Dorian 0, Aster 0, Torv +9 (Plus shape) | Torv 120 → 129; the two at full health unchanged |
| Ross's counter (Rock Throw) on Sophia | 9 | 9 |
| Bram's counter (Eruption) on Aster | 9 | 9, and (10,7) burns |
| Rebecca, **Water Walker**, (7,9) → (7,12) across the deep pool | a legal move | she arrives at (7,12), 150 HP |

Going round the pool is 7 moves and Rebecca has 5, so she crossed it. Her move list includes the
deep cells. In the real game she stands on the water at (7,10) (picture 2).

### The AI half: you pass for six rounds

Before each enemy turn, for every enemy caster:
- its attack's block reason;
- its fizzle reason where it stands;
- which of your units it could strike this turn (`ThreatField`), or for a heal, which allies were hurt.

Then the turn's orders (`squad_action_queued`) and their hits.

**No enemy carving was ever blocked or fizzled.** Every "no cast" below had a fireable attack.

| Rune (caster) | Cast | Rounds not cast, and why | What it did |
|---|---|---|---|
| Water Rune (Marco) | Pressure Spray ×3 | R2: Rebecca in reach, not chosen; R5–6: Marco down | 6 to Rebecca, then to Sophia; Wet |
| Earth Rune (Ross) | Rock Throw ×5 | R6: down | 9 to Rebecca every time |
| Eruption Rune (Bram) | Eruption ×4 | R5–6: down | 9, 9, 5, 5; sets the target's tile burning (steam, smoke) |
| Hang Smoke Rune (Ross) | Hang Smoke ×6 | none | 0 damage; Still marks on the pool beside Rebecca |
| Smokescreen Rune (Noemie) | Smokescreen ×6 | none | 0 damage; smoke over your block; later on its own Marco too |
| Stone Shards Rune (Bram) | Stone Shards ×4 | R5: no one in reach (Guard instead); R6: down | 6 to Dorian every time |
| Heal Rune (Aldin) | Heal ×5 | R3: hurt allies in reach, Guard instead | +7, +3, +8, +8, +8 |
| Salve Rune (Aldin) | Salve ×6 | none | heals up to 5 on each unit in its Plus (2 to 5 units, itself included) |
| Air Rune (Noemie) | Gust ×6 | none | 0 damage; shoves (Sophia shoved a tile in R2) |
| Fire Rune (Celest) | Fireball ×6 | none | 3 to 11; from R3 it also hits its own side |
| Lightning Tome (Isaac) | **Greater Fireball ×5, Zap Cannon never** | R4: Guard instead | 8, 5, 14, 5, 5 |
| Electric Rune (Aldin) | Spark ×2 | R1: no one in reach (Guard); R4–6: down | 10 each on Aster, Torv, Dorian (each lost a limb), then 9 each |
| Twister Rune (Noemie) | Twister ×5 | R3: Guard instead | 4 to each of 3 or 4; from R4 also its own side |
| Scald Rune (Isaac) | Scald ×4 | R1: no reach; R2: Torv in reach, moved instead | 5 each |
| FreezeRune (Isaac) | **Freeze ×2, Splash ×1** | R1: no reach; R5–6: down | Freeze 6 to three, two of them its own side (Chilled); Splash 0 |
| Fire Wall Rune (Celest) | Fire Wall ×5 | R1: no reach | 2 to 4; a line of burning tiles |
| Quickening Rune (Celest) | Conflagration ×5 | R1: no reach | 0 damage; marks 5 to 8 units, both sides |
| Wind Rune (Isaac) | Gust ×5 | R1: no reach | 0 damage; shoves |
| woosh, now a Wind Rune copy (Noemie) | Gust ×5 | R1: no reach | 0 damage; shoves |
| Stillness Rune (Celest) | Stillness ×5 | R1: no reach | 0 damage; marks 1 to 7 units, both sides |

**Never cast:**
- **No rune.** All 20 were cast at least twice (19 files since `woosh` was retired).
- **One carving: Zap Cannon** (Lightning Tome). It was fireable, with your units in reach, on every
  turn Isaac lived. The AI chose Greater Fireball, the same rune's other carving, every time. That is
  "fireable but outscored", by its own rune-mate.

**How the six rounds went.**
- Torv was downed in round 4 and died in round 5; the other four of your units were still standing
  after six.
- Your units still **counter** while passing. Between those counters and the enemy's own area hits,
  the enemy lost Marco, Ross (Earth), Bram (Eruption), Aldin (Spark), Sara, Isaac (Freeze) and Noemie
  (`woosh`). Bram (Stone Shards) and Celest (Fire Wall) ended the six rounds downed.
- **Tank and Scout:** both are passive stat jobs. Marco held as a Tank leader and Sara ran as a Scout
  leader; nothing more to see.

## The pictures (2026-12-07, the real game, windowed)

1. **The start:** the stone band north with two squads, the pool south-west, and the middle cluster:
   - the essence gas (pink clouds);
   - the fire vein (red flames);
   - the scorched tiles (dark blots).
2. **The Water Walker** standing on the deep pool at (7,10).
3. **The enemy's first turn, mid-playback:** queued casts as crossed-sword badges with dashed lines
   to their targets; Hang Smoke's marks tint the pool.

**One finding, plainly:** at 150 max HP your units' health bars draw **one pip per HP**, so they stand
as tall green towers over the units and hide them. It is the lever's side effect; a lower HP keeps the
bars small but loses the six rounds.

## What to try

- **Stone Shards from Sophia** at Ross, Marco or the Ross at (10,10): all at range 2 from her tile.
- **Salve with Dorian** on Torv: the Plus heals Torv and anyone full is unchanged.
- **Walk Rebecca across the pool**: (7,9) to (7,12) in one move.
- **End the turn and watch**: every rune casts within two rounds.

- **Conditions:** cast Stone Armor on Isaac and read his Defence, then let Torv's mace hit him: the armor counts, then breaks. Cast Wind Walker on Bram, end the turn, and walk him to (1,10): his next cast is the +4 armor.

## What was not checked

- **Nobody has played it by hand.**
- **Whether the AI's choices are good:** the table says only what it chose. Its casts hit its own side
  often (Fireball, Twister, Freeze, Smokescreen, and the marks of Conflagration and Stillness). The
  AI only refuses a cast that would *fell* an ally.
- **Why Marco skipped round 2** (Rebecca in reach, a move only) and **why Scald moved instead of
  casting in round 2.** Both are "fireable, a target in reach, not chosen". This was not traced into
  the scorer.
- **The AI on a real mission,** and weather on any of this.

## How it was built

A scratch script through the game's own doors:
- `BoardGrid.paint` for the floor, walls and pool;
- `VeinField.set_kind` for the two veins;
- the tile brush's STATE door (`TerrainStateManager.apply`) for the scorched ground;
- the gas brush's door (`GasField.set_level`) for the essence;
- `game.spawn_unit`, then the Unit Editor's grant and hold, its stat write for max HP, and
  `set_sole_job` for the three jobs.

Then `ScenarioManager.save_scenario(name, null, true)`.

The conditions corner was added the same way on 2026-12-29: load, spawn, grant, hold, one vein, save. Saving again wrote the same bytes, and Check board had nothing to say.

As first built:
- **Check board:** no findings at all.
- **Four load-and-save passes** wrote the same bytes.
- **After a load:** 26 units, every caster holding its rune, the jobs, the archetypes, both veins, the
  four scorched cells and the essence gas.
