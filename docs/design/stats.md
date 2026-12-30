# Stats — The Canonical Vocabulary & Why Each Earns Its Slot

**Status: WORKING DESIGN (agreed direction, open forks flagged).** Decided 2026-06-20 with the developer + co-dev in a dedicated stats session. Replaces the *placeholder* stance the `Stats.gd` enum (`MHP/STR/LDR/WIL`) was standing in for — STR was a cliche we never actually chose; this doc derives the roster from what the game needs. Supersedes the wiki's `Stats Overview.docx` (random level-up growth — dead under Law #1) and the scattered Spd/Skill/CON assumptions in old data/tests. Pairs with [progression.md](progression.md) (where growth lives) and [philosophy.md](philosophy.md) (the axioms).

**Canon checked through #1377 (2026-10-21); #1455 (a severing hit lands before its strip) folded in 2026-10-24; #1480 stage 3 (the pass threads a copy of each target) folded in 2026-10-24; #1480 stage 4 (the actor reads its copy too) folded in 2026-10-25; #1480 stage 5 (paired states land on the copy, readouts after the pass read it) folded in 2026-10-25; #1534 (a paired state's numbers move to `StateRules` files) folded in 2026-11-05; #113 slice 1 (a condition can add Defence or movement) folded in 2026-12-29; #113 slice 2 (one can take movement to 0) the same day.**

## Core stance

- **Stats are fixed identity, not a growth axis.** A unit *is* its statline — its role and feel. The "becoming a better warrior" arc lives in horizontal systems (proficiency, runes, gear, relationships) + player mastery, never in climbing numbers. Honors *go wide, not tall* (philosophy Axiom 5).
- **Innate, but changeable — never grindable.** Stats are innate baselines that move *only* through **authored** events (story beats) or **elective-with-cost** choices (jobs, prosthetics). They never rise from XP or repetition.
- **Bounded drift band.** Authored/elective changes stay *smaller than the innate spread between units* — a story beat nudges a unit *within* their identity, never rewrites it (a low-STR scholar never story-bumps into the squad's top bruiser). **Prosthetics are the one sanctioned larger lever**, and they pay for it with the aura tradeoff (see [progression.md](progression.md)).

## The anti-grind rubric (the lens)

*Why* the stance above holds — an elaboration of philosophy Axioms 5–6, forged in this session. Every reward/progression choice in the game should pass these.

- **G1 — Intrinsic fun first.** The activity must be fun *in itself*; the reward is seasoning, never the reason. Cardinal sin: the game paying you to do something un-fun.
- **G2 — Pull, not push.** Optional content is entered out of *curiosity*, never *obligation*. Obligation has two banned faces: "too weak to continue" (power-gating) **and** "must, to play optimally/completely" (the completionist tax).
- **G3 — No challenge-erasing power.** Growth that trivializes the game poisons its own well. Reconciled by *content evolving to meet the toolkit*: difficulty rises with your widening options, so you always feel more capable and the game never goes slack.
- **G4 — The sandbox is the center of gravity.** The elemental combinatrix — combos, experimentation, novel scenarios — is the chief pleasure; everything funnels toward it.
- **The fused law:** *every reward must point at the fun.* A reward that bribes you toward tedium, or **away** from the sandbox, is the bug — repetitive or not.

## The bar — what earns a number its slot as a stat

A number is a stat only if it has **teeth** — it must do at least one of:

1. **Gate access** — a threshold to wield a weapon or unlock a property (DEX-gated double-hit; STR-gated heavy-hitter).
2. **Drive sandbox physics** — feed the elemental/terrain interactions (Weight → what can shove you: air burst, water jet, kinetic mace, rolling dirt).

**Scaling and story-synergy are bonuses that ride on stats that already pass — never the sole reason one exists.** "It's traditional" earns nothing. A pure "more = better for everyone" stat is suspect unless it has HP's universal-survivability excuse.

## The roster

Three structural classes *(third added 2026-07-05, audit A3)*:

- **Input stats** (STR, DEX, PER, CON *— adopted 2026-07-06*) — scalar feeds for scaling / gates / physics. *"How good are you at X."*

**The band doctrine (2026-07-06; co-dev ratified 2026-07-11; in code #55 2026-07-14 — `Stats.gd` band helpers, defaults land on the 0-rung so pre-CON content is numerically unchanged):** every input stat casts a **small, coarse, bounded shadow** on a capacity/readout — **DEX→MOV** (`Stats.dex_mov_band`; MOV's owner doc is [weight.md](weight.md) since #1176), **CON→MHP** (extremes ≤4–5 apart, all else equal), **PER→LDR** (small; fixed inputs mean no runaway budget), ~~**STR→carry**~~ (the parked slot, CLOSED by [#1176](https://github.com/Phaazoid/Godoiosis/issues/1176) on 2026-10-01: weight slows movement through its own bands and there is no carry limit, so STR casts no band of its own). Bands are never grindable — inputs are fixed. *Co-dev rider:* the coarseness is a feature, not a compromise — **non-linear rewards and a jagged difficulty curve are design goals** (struggle → new powerup → easy → advance → struggle again beats smooth scaling; if everything calibrates exactly, nothing ever feels easy *or* hard). Don't smooth band thresholds into per-point scaling.
- **Capacity stats** (HP, LDR; WIL was one until it retired, #1174) — a pool you spend or allocate. *"How much of X you manage."* Their depth lives in the **build-and-spend flow**, not the raw number — which is how they avoid the "more = better" cliche.
- **Channel stats** (per-element **AURA** ×5 — off the `Stats.Stat` enum; its own map + affinity set on `UnitInstance`) — *"how deep can you reach into element X."* Gates + scales transmutation channeling (anchor + wildcards since 2026-08-10: aura in one of the carving's elements, deficits covered by the rune's +1 or spare temper aura). The **one sanctioned growth number**: grown within genetic affinities, scarce and event-sized, **taxed −1 per lost limb** (highest pool first). Data model: [alchemy-kit.md](alchemy-kit.md) → *Aura*.

| Layer | Contents |
|---|---|
| **Base statline** (innate, authored, echoes the portrait) | HP · STR · DEX · PER · CON · LDR · COH · BLD |
| **Derived** (computed, never authored) | Weight (**BLD + everything carried**, since 2026-10-01 — [weight.md](weight.md)) · DEF (gear, the tile's cover, and conditions) |
| **Effective** | base → limb-slot substitution (STR/DEX only, BUILT #56) → job nudges → temporary modifiers → ± gear (`UnitState.get_effective_stat`, which `Unit` forwards — see *One chain, one layer* below) |
| **Channel** (off-enum, per-element) | AURA ×5 (+ the hidden Alkahest — never displayed; Isaac reads as aura in all) |
| **Cut** | *(none — CON adopted 2026-07-06, see below)* |
| **Parked** | *(none — STR↔carry closed by [#1176](https://github.com/Phaazoid/Godoiosis/issues/1176), 2026-10-01: no carry limit, and weight slows movement on its own)* |

### One chain, one layer *(#106, 2026-07-28)*

The effective-stat chain has five stages and its last one — **gear** — lives on the transient side,
because gear is what the unit is *wearing*, not what it *is*. `UnitInstance` therefore holds only
the first four and **cannot see the finished number**. *(Since #112 temporary effects live on the transient side too, so `UnitInstance` holds the first THREE — base, limb, jobs — and `UnitState.get_body_stat` adds the effects.)* The transient side is `UnitState` since #1480 (2026-10-24): `Unit` owns one as `state` and forwards every question below to it.

**Every derivation off a stat must therefore live on `UnitState`, or take the finished value as a
parameter.** A derivation that calls `get_effective_stat` from inside `UnitInstance` is rebuilding
the chain one stage short, silently.

| derivation | where | how it gets the finished stat |
|---|---|---|
| MOV | `UnitInstance.get_mov(effective_dex, weight)` | passed (DEX 2026-07-27; the finished weight since #1176) |
| max HP | `UnitInstance.get_max_hp(effective_con)` | passed (#106) |
| effective LDR | `UnitState.get_effective_ldr()` | reads directly — both terms are effective stats, so it has no business a layer down |
| DEF | `UnitState.get_effective_def()` | reads directly |

This is Design law #4 in its layer-boundary form: *if you can't reach the existing answer from where
you're standing, take it as a parameter — don't rebuild it locally.* It cost real bugs before it was
written down — a `+CON` armour moved DEF but never crossed an MHP band, the LDR readout contradicted
its own tooltip, and because `set_current_hp` clamps against max HP, **every scenario save/load of an
armoured unit silently shed the band's worth of HP**.

Consequences that are now doctrine:

- **Writing HP goes through `UnitState.set_current_hp(value)`** (forwarded by `Unit`). `UnitInstance.set_current_hp(value, max_hp)`
  takes the ceiling rather than deriving it; nothing outside `UnitInstance` should call that form.
- **A stat change never raises current HP** — it only pulls it down if the new max is below it
  (`UnitState.reclamp_hp`). Removing a `+CON` armour costs you the surplus; re-wearing does not give it back.
- **Max HP never drops below 1**, so a re-clamp can never reach the `<= 0` that emits `died()`. *(A content constraint, not enforced in code.)*
  Only `take_damage` may end a unit; a bookkeeping recalculation may not.

### Temporary stats — one seam *(#112, 2026-07-28)*

Anything that moves a stat for a while is a **`StatEffect`**: a named source carrying an additive
modifier dict and a duration in the owner's turns. The Crisis surge is one; tonics and
transmutation buffs will be. They live on the transient side, `UnitState.stat_effects` (battle-scoped, never saved). *(Never carried across a mission, but since #87 the mid-battle snapshot does save them, with their countdowns.)*

**One enumeration of contributors, not one bag of numbers.** A source that is *derivable from state
that already exists* is never stored — worn armour is read live off `worn_armor`, and terrain would
be read off the cell. Only effects with a life of their own get stored. That is what makes
add/remove symmetric: you **retire a source**, never subtract a delta. The Crisis surge used to be
a hand-balanced `+5`/`−5` pair and had already gone permanent once.

**Expiry ticks at the owning faction's turn start**, so a 3-turn effect covers three of *that
unit's* turns, not three passes of everyone.

**Stacking is additive.** A source that imposed a *cap* rather than a delta is unsupported and would
need its own decision.

#### Forced unequip

Gates read temporary effects, so **gear you stop qualifying for comes off immediately** — the buff
lapses, or a debuff drops you under the floor, and the piece returns to inventory unworn. Carrying
armour you can only wear while buffed is legal but fragile; debuffing an enemy out of their own kit
is a real tactic. A maim fires the same check, since limb loss moves STR/DEX.

**Excluding gear from gates is what keeps this from cascading.** Because no gate reads gear,
stripping one piece can never change another piece's answer — so the sweep is a **single pass**
with no fixed-point loop and no termination question. Folding gates into `get_effective_stat`
would silently turn it into a cascade.

Everything that follows a stat change runs in one place (`UnitState.settle`), in this order:
**enforce gates → re-clamp HP**, and then the live `Unit` emits `stats_changed`. The order is
load-bearing — stripping armour moves CON, which moves max HP. The doors that move a temporary stat
(`apply_stat_effect`, `remove_stat_effects_from`, and the element-state doors that pair a state with
its effect) live on `UnitState` and settle themselves since #1480 stage 5, so the resolve pass's copy
of a body settles exactly as the live body does; `Unit` forwards to them and adds the signal.

The gate step carries a **second, parallel clause** since [#157](https://github.com/Phaazoid/Godoiosis/issues/157)
(2026-08-10): the equipped rune's channel gate (`EquippableData.can_equip` — read from **aura +
affinity**, a different input than the body, still never gear), so a maim's aura tax strips a
dead rune in the same single no-cascade pass that strips under-gated armour. Since
[#744](https://github.com/Phaazoid/Godoiosis/issues/744) both clauses are **derived** — each kind
overrides `can_equip_reason` and the base computes the boolean from it — so the sweep that strips
gear and the sentence that explains why can never disagree about a piece. The sweep runs on every
stat settle, so both reasons build their string only on the refusal branch. Deliberately a
sibling check, **not** a new clause inside `stat_minimums`/`stat_maximums` — folding it in would
be a second answer to "what disqualifies worn gear" wearing one name. Doctrine:
[alchemy-kit.md](alchemy-kit.md) → *Runes — the inscribable container* (its **Channeling** paragraph).

**`stats_changed` is for readouts only.** *"May this be queued?"* is a question about the
**projected** stat, not the live one, and belongs to `SquadPlanValidator`
([#113](https://github.com/Phaazoid/Godoiosis/issues/113)); answering it in a signal listener would
put Law #2 one race away from breaking.

#### The readout

A source with a name is a source the UI can explain. The inspect panel itemizes every contributor
to an input stat in chain order — *Limbs −2 · Jobs +1 · Steady Tonic +3 (2 turns) · Bulwark Plate
+1* *(the gear stage is one line PER SOURCE, the worn piece and each fitted mod's `stat_modifiers` (#74), read off `Unit.gear_terms`, the very terms the stat sums; until [#1410](https://github.com/Phaazoid/Godoiosis/issues/1410) it was one line crediting the whole gear delta to the armour)* — and tints the value yellow while any temporary source is contributing, the same signal the
DEF row already uses for terrain cover: **this number will move on its own.** Sources are listed
even when they cancel out, because a +2 tonic against a −2 armour tax nets zero *right now* and
costs 2 the moment it lapses.

#### Mid-pass changes: the pass threads every body it touches, the actor's included *(verified 2026-07-29; corrected 2026-10-24, [#1455](https://github.com/Phaazoid/Godoiosis/issues/1455); the target side threaded 2026-10-24, [#1480](https://github.com/Phaazoid/Godoiosis/issues/1480) stage 3; the actor side 2026-10-25, stage 4; paired states and the readouts 2026-10-25, stage 5)*

Two body changes land mid-pass today. The first is a lost limb's settle: a limb carries STR or DEX,
so losing one can strip armour gated on them (and a CON piece takes max HP with it), a rune the aura tax leaves dry, or a severed
prosthetic's mods. It never strips a weapon. **Since [#1174](https://github.com/Phaazoid/Godoiosis/issues/1174)
that limb can go from a STANDING unit with orders still queued**: a watch shot mid-walk, then its
swing. `tests/flow/test_limb_loss_mid_pass.gd` drives that sequence end to end. The second is a
**paired state's effect**: a hit that chills a unit gives it CHILLED's DEX shift, and a hit that thaws
it takes the shift away (`Elemental.paired_stat_mods`, authored per state in `Resources/StateRules/` since #1534; SMOKED's COH has no carving to land it yet).

- **The severing hit lands on the body it was struck at.** `Unit.take_damage` lands the damage first
  and takes the limb after (dev ruling, #1455: *"They keep their bonuses until after the hit that
  would remove them finishes."*). Before #1455 the strip ran first, so a CON piece's max HP was gone
  before the hit landed and the unit could die on a blow the preview said it survived.
- **The pass threads a planned COPY of every body it hits** (`UnitState.copy()`, #1480 stage 3).
  `PlanResolver._Hypo` makes the copy on the first write, and `PlanResolver.state_of(unit, hypo)`
  reads it, or the live body for a unit the pass has not touched. The severing hit runs the same
  `UnitState.lose_next_limb()` on the copy that execution runs live, so every later read of that
  TARGET in the pass sees the strip: a second hit meets the stripped DEF, a heal clamps at the
  stripped max HP, a would-be-down asks the stripped kit for Crisis, and the end-of-turn burn asks
  the stripped Insulation. So does the severing hit's own re-clamp, when a stripped CON piece takes
  max HP below what the hit left. `tests/law/test_strip_threads_through_the_pass.gd` pins all five.
- **The ACTOR reads its copy too** (#1480 stage 4). Every stat-derived number is still frozen at plan
  time (`AttackAction.execute` is pure playback, R3), and the pass now computes it off
  `state_of(actor, hypo)`: the base damage, the kind, elements and shove the hit delivers, the DEF a
  revved Chainsword ignores, the counter and a Taunt's pull, a watch's fireability and a carving's
  fizzle. So a unit that lost an arm earlier in its own pass swings and counters at the STR it has
  left, in preview and execution alike. That is live on shipped content: the rotation takes an arm
  first, and an arm carries STR. The supercharge spend draws on the copy's own tank (`_Hypo.charges`
  is gone). `tests/flow/test_the_maimed_actor_swings_at_its_reduced_strength.gd` pins the counter
  and the swing.
- **A pass reads no live body past the doors.** `Unit.state` is sealed while
  `SquadManager._resolve_actions` runs: a read past `state_of`/`_hypo_for` counts on
  `Unit.seal_breaks` and logs with its backtrace, without changing the answer.
  `tests/law/test_a_pass_reads_no_live_body.gd` walks every saved board's real passes (AI turns, a
  queued aim's plan, hovers) and refuses a break; `test_a_pass_writes_no_live_body.gd` refuses a
  live write (R2) over the same walk.
- **A paired state lands on the copy with its effect** (#1480 stage 5). The pass lands a hit's states
  through the live body's own doors (`UnitState.remove_element_state`/`add_element_state`), after the
  blow, in `AttackAction.land`'s order. So a later hit or counter in the same pass scales off the
  chilled DEX, a thaw restores it, and a chill that drops DEX under a piece's gate strips it on the
  copy, the row showing the re-clamp. Live on shipped content: shipped attacks blend DEX, and the
  ice reactions chill. `tests/law/test_paired_states_thread_through_the_pass.gd` pins all four.
- **A readout drawn after the pass reads the plan's copy** (#1480 stage 5). `ResolvedPlan.hypo` keeps
  the copies, and `PlanResolver.state_of(unit, plan.hypo)` answers for whatever the plan changes: the
  health bar outlines the sockets above the planned max HP, and a hit's armour line names the piece
  stamped when its DEF was judged (`ResolvedOutcome.worn_armor`). A readout of what the unit is NOW
  (its state icons, its card) still reads the live body.

A queued ACTION that applies an effect (a transmutation buffing an ally, a tonic) would land on the
copy through the same doors, so the threading is built: one order's stat change would reach a later
order's damage with no resolver work. The payload is **BUILT 2026-12-29**
([#113](https://github.com/Phaazoid/Godoiosis/issues/113)): an attack names a state in
`AttackData.applies_state`, and Stone Armor cast on an ally already counts against a counter later in
the same plan. A plain stat buff on an input stat (a tonic) still has no order that gives it.

A stat can also never **gate** what gets queued, and that is structural rather than unbuilt
*(2026-07-29)*. No `actor_block_reason` override reads an effective stat, and `SquadPlanValidator`
reads none; the only stat that gates planning at all is MOV, via `RulesService`'s reachable-cell
query. And `OrderExecutor` resolves **moves first** — before attacks, counters and every
side-channel verb — so a buff applied by any order cannot raise a mover's MOV in the same turn. It
hasn't happened yet when the move runs. Don't file that as a bug; it's the phase order working.
Wind Walker is built on it: the movement is for the holder's NEXT turn, so it has no clock and lasts
until a walk uses it.

**A condition can also stop walking outright** (Rooted, [#113](https://github.com/Phaazoid/Godoiosis/issues/113), 2026-12-29). `get_mov` then answers 0,
under the floor of 1 and over every bonus, and the move order refuses with a reason. That refusal reads
the held state, not a stat.

### Per-stat job

- **HP** — survivability. The one sanctioned "everyone wants more."
- **STR / Heft** — gates + scales heavy & signature weapons. Story: the bruiser. *(It used to "help anchor against shoves"; the dev ruled that line a mistaken recording on 2026-10-01 — Weight alone resists a shove, [weight.md](weight.md).)*
- **DEX / Finesse** — gates + scales fast/precise weapons (double-hit). Story: the duelist/scout.
- **PER / Perception** — sight & reveal (the *only* honest hidden-info channel — philosophy Axiom 4); weapon range bands; reveals enemy jobs ([jobs.md](jobs.md)); small LDR band. Story: the watchful one.

*(As built, 2026-10-21: STR and DEX scale weapon attacks through each attack's blend, but no weapon has a stat GATE and nothing tracks one; PER's only reader is its LDR band, and the job reveal is the open placeholder [#69](https://github.com/Phaazoid/Godoiosis/issues/69).)*
- **CON / Constitution** *(adopted 2026-07-06)* — gates + scales defensive gear; small MHP band. *(No longer a term of Weight — see the retraction below.)* Story: the unbreakable one.
- **LDR / Leadership** — a **squad-capacity budget** (see [squad-system.md](squad-system.md)). Continuous, not binary — some units are simply better leaders.
- **WIL / Will** — **RETIRED 2026-10-01 ([#1174](https://github.com/Phaazoid/Godoiosis/issues/1174))**: it was the death-ladder pool, and nothing reads it now that limbs go to big blows and Crisis gates on Wounded ([will-and-death.md](will-and-death.md)). **Tombstoned the same day:** `Stats.Stat.WIL` keeps its int, since the enum is append-only and persisted, and sits in `Stats.RETIRED` beside `GEAR_EXCLUDED`. It is off `STAT_DEFAULTS`, so every surface that lists stats drops it, and both loaders (`UnitInstance.initialize`, `ScenarioUnitEntry.apply_unit_state`) erase the key from files written before the retirement.
- **COH / Cohesion** *(added 2026-08-06, [#142](https://github.com/Phaazoid/Godoiosis/issues/142))* — **squad leash length**: how far a squadmate may stand from its leader, in **path distance over terrain the member can traverse** ([#151](https://github.com/Phaazoid/Godoiosis/issues/151), same day — walls block cohesion; it was Manhattan for a few hours). Default 4 (3 → 4 with the metric swap: path ≥ Manhattan always, so the same number is a strictly tighter leash), read off the **leader only** ([squad-system.md](squad-system.md) I6). Still fully decoupled from LDR — #63's call stands; LDR buys capacity, COH buys reach. **Its structural class is an OPEN QUESTION** — it is not an input stat (feeds nothing, casts no band) and not a capacity stat (nothing spends it), but a flat per-unit reach, the first of its kind on the enum. It was made a stat rather than a bespoke field so job `stat_nudges`, `StatEffect`s and gear modifiers all reach it through the one existing pipeline instead of a second one. **No content uses that yet** — no job nudges COH, no gear moves it; today it is a number the dev tools can edit.
- **BLD / Build** *(added 2026-10-01, [#120](https://github.com/Phaazoid/Godoiosis/issues/120))* — the body's own mass, authored per character on the same scale as `Item.weight` (default 10), on the dev-tools Weights page beside every item's weight. It feeds nothing directly: it is the body term of **Weight** (below), which is what the rules read. Its structural class is COH's open question again — not an input stat (it scales and gates nothing), not a capacity — and it earns its slot on the *drive sandbox physics* half of the bar. Made a stat rather than a bespoke field (dev, 2026-10-01) so every door the stat list has carries it, and so a job or a temporary effect can lighten or burden a body.
- **Weight** *(derived)* — **the body (BLD) plus every item carried** since 2026-10-01 ([#120](https://github.com/Phaazoid/Godoiosis/issues/120)); it was gear-only from 2026-07-27, when CON was struck out as its body term. Read through **bands** (`Stats.weight_band`), never as a raw number. Readers, all built: **fall damage** (+1 per level per band), **shove distance** (−1 tile per band from all sources, read off the target) and **MOV** (−1 tile per band, before the leg throttle — [#1176](https://github.com/Phaazoid/Godoiosis/issues/1176)). Gear's mass has one home, `Item.weight` — no piece may name BLD in its `stat_modifiers`. **Owner doc: [weight.md](weight.md)** — the model, the rulings and the telemetry that sized it.
- **DEF** *(derived: gear, cover, conditions)* — damage mitigation; never on the statline. **A third term since [#113](https://github.com/Phaazoid/Godoiosis/issues/113) (2026-12-29): a condition may add Defence** (Stone Armor, +2 or +4), the `states` part of `def_breakdown`, kind-blind like Cover and pierced by the same Chainsword. **Applied in combat since [#84](https://github.com/Phaazoid/Godoiosis/issues/84) (2026-07-23):** `PlanResolver` subtracts the target's `armor DEF + terrain Cover` flat — after elemental scaling, before the 0-floor, with Iron Will still the last clamp. Before #84 it was a display-only readout the resolver never read. **Both terms are live since 2026-07-24** — the Cover term, stubbed at 0 through Rev and Pummel, was filled in by the Drill's Burrow ([terrain.md](terrain.md)); the two are summed in one shared place, `RulesService.def_breakdown`, which the inspect panel reads too. A **revved Chainsword** attacker pierces it entirely ([weapons.md](weapons.md)). **Since [#424](https://github.com/Phaazoid/Godoiosis/issues/424) (2026-09-06) the armour term answers to the hit's damage KIND** — `AttackData.Kind` (blunt / slash / pierce / fire / shock / cold / corrosion; NONE by rule for heals and utility attacks) is AUTHORED on every attack and carving, a fitted mod may replace it, and a piece's `ArmorData.covered_kinds` lists the kinds its DEF applies to (empty = all, the storage default, so every pre-#424 piece behaved identically until swept). `RulesService.def_against` layers that gate on `def_breakdown`, so the panel's standing readout and the resolver's subtraction stay one composition; Cover and the brace bonus are kind-blind. The 2026-07-29 "fire and shock ignore armour" idea landed as *plate covers the physical three and a fireball goes straight through it* — content in the one mitigation stage, not a bypass mechanism. A revved Chainsword still zeroes the whole sum. Open by ruling: a per-kind DEF *table* (*"too early to make a call"*); the list is its subset.

### CON — ADOPTED 2026-07-06 (mini-grill, post-JOBS; the reconsideration below resolved)

The 2026-06-20 cut is reversed **with teeth this time** — scaling alone still isn't teeth, so CON earns its slot by:

1. ~~**Physics:** CON is the **body term of derived Weight** (pushability/swim).~~ **RETRACTED 2026-07-27 (dev): this was drift, not doctrine.** Weight was always meant to be derived purely from gear carried; CON adding body mass was never intended and had been built. It is now removed from the calculation. If a stat ever influences carry it is **STR** (capacity — more strength lets you carry more before a penalty), never CON adding mass. *(STR-as-carry was closed by #1176: STR has no carry role.)* *(Weight gained a body term again on 2026-10-01 — as **BLD**, its own authored stat, never CON; this retraction stands. [weight.md](weight.md).)* Consequence to own honestly: CON's adoption case rested on three teeth and this was the first of them. The remaining two (**gate** + **scaling**, plus the MHP band) are what CON now stands on — still enough to clear the bar the 2026-06-20 cut set, but the physics claim is gone and should not be quietly reinstated.
2. **Gate:** CON gates **heavy armor** exactly the way STR gates heavy weapons.
3. **Scaling rides on top:** CON scales defensive-gear bonuses — as a **multiplier with no base**. Naked CON grants zero DEF, so the **DEF-is-gear-only stance survives intact** (no innate tanky-person number). **AMENDED 2026-07-24 (dev, [#89](https://github.com/Phaazoid/Godoiosis/issues/89)):** a piece may ALSO carry an un-scaled `flat_def` term on top of the scaled one. Rationale — a CON *gate* plus CON *scaling* double-dips the same stat, so a gated piece should be able to pay out on a term that doesn't. **The original rule still governs the scaled half**: CON 0 zeroes it completely and only the flat term survives, so "multiplier with no base" is amended in scope, not repealed. Naked units still have zero DEF (the term lives on gear, not the body).
4. **Band:** CON casts a small **MHP band** (extremes ≤4–5 MHP apart — placeholder; the CON analogue of DEX→MOV).

Riders: **0-damage hits are legal** *(the min-1 chip rule was REVERSED at the 2026-07-11 co-dev pass)* — damage floors at 0, never below, and a 0-damage hit still **counts as a hit** (it consumes one-use defensive reactions/passives and triggers on-hit effects). That's the point: baiting an enemy's single-use defensive skill with your weak unit's 0-damage poke, then swinging the real hitter, is intended skill expression. The out-stat fear min-1 guarded against doesn't apply here — flat stat spreads (fixed identity + bounded drift) mean nobody gets out-statted into can't-scratch land by design; if a matchup ever zeroes out wholesale, that's a content bug, not a rules patch. Law #2: the preview shows the 0 honestly. **CON is NOT limb-slotted** — it's the torso/constitution stat; prosthetic *plating* may buff it (honors the 2026-07-04 prosthetics rider) but no limb averages it. Status-resistance still routes through **gear/runes**, never CON. Code: **append-only into `Stats.Stat`** + the `.tres` data-migration sharp edge applies. **Landed in #55 (2026-07-14):** enum + defaults + missing-key fallback (absent stats read `STAT_DEFAULTS`, never 0), the 0-damage floor pinned as a Law guard (`tests/law/test_damage_floor.gd` — incl. 0-damage-still-hits and 0-damage-kills-downed), Weight + DEF×CON seams (`Stats.armor_def`, `ArmorData` fixture, heavy-armor gate stub), and all 55 saved `base_stats` dicts migrated to carry CON explicitly.

> **AMENDED 2026-08-08 ([#126](https://github.com/Phaazoid/Godoiosis/issues/126)) — the rider's "0-damage kills a downed unit" half is REPEALED; everything else above stands.** A hit that deals nothing no longer finishes a body, because that rule was the thing keeping downed units unpushable: `PlanResolver`'s knockback stage (`_knockback_landing` since #259) skips a `KILLED` target, so every attempt to *reposition* a body executed it instead. **The counts-as-a-hit half is untouched** — states, deposits and on-hit effects still fire on a 0-damage hit, and the bait-out play the rider exists for is unaffected. Two consequences to own: an attack whose damage is fully absorbed by DEF also stops finishing a body (the bounded form of "don't make downed enemies unkillable" — an ordinary swing still executes one; *since #1002 a HEALED body survives a hit smaller than its HP*), and the ladder is keyed on the damage NUMBER, not on the attack, because `LethalityRules.predict`'s two callers both hold the number and neither holds the attack (Law #2 for free). See [will-and-death.md](will-and-death.md) → fork 3.
>
> **Its counterpart, same ticket: `AttackData.deals_no_damage` — a pure-utility attack, where SCALING is suppressed.** Without it a damageless attack is barely authorable: a carving's damage is `power + aura summed over its sigils` and `can_channel` *requires* aura in the temper element, so the alchemist who can fire an AIR carving is exactly the one whose aura sneaks damage into it; one layer over, a `power = 0` weapon attack still collects the family's stat blend (per attack since #485). Dev's rule (2026-08-08): *scaling only scales attacks that do damage.* Read at the two `base_damage` implementations (`TransmutationData`, `WeaponInstance`) so the inspect readout and the resolver agree, and **deliberately not clamped in the resolver** — an elemental reaction's `damage_bonus` is not part of the original attack and stays real, which is why a Quickened fire carving gusted into a WET body still electrocutes it. Mutually exclusive with `heals`: two booleans over one three-state question (damages / heals / neither), declared rather than consolidated, since `heals` has 8 production readers. *(Since Deep Alchemy Phase 2, 2026-10-11, a carving's damage is power + aura over the elements it DELIVERS, once each, and the shock comes from a recipe that delivers lightning rather than from Quickening; the rule is unchanged.)*

> **Reconsideration raised (2026-06-26, scratchpad — reopens this cut, NOT re-added):** the dev floated **CON as a defensive *scaling* stat** — the defensive counterpart to the offensive scalars (STR/DEX/PER), scaling **defensive bonuses** on weapons that use it + armor/gear. That's a *different* job than the survivability/carry roles cut above (HP/Weight own those), so it might clear the teeth bar on "scales gear/defensive properties" the way STR/DEX scale offence. **Tensions to resolve before it enters the roster:** (1) DEF is currently **gear-only / derived**, never on the statline — a CON-scaled DEF reintroduces a defensive *unit* number the gear-only stance deliberately avoided; (2) scaling alone isn't teeth ("scaling rides on stats that already pass"). Needs a stats-session / co-dev decision — flagged, not adopted.
>
> **Third vote + declared intent (2026-07-05):** the dev states *"I want to include it as a scaling stat for defensive gear"* — after the scratchpad vote (2026-06-26) and the prosthetics rider (2026-07-04 grill: prosthetic parts wanting CON-style buffs). Still gated on a **grill session**, because the thing CON would scale — **defensive gear** — is itself not thoroughly outlined (the DEF-gear-only stance, gear stat-cost tradeoffs, the block thread in [weapons.md](weapons.md), Cover's DEF bonus in [terrain.md](terrain.md) all touch it). **Queued: a CON + defensive-gear grill.** If adopted: append-only into `Stats.Stat`.

## Identity: where it lives

- **The soul is in the story layer** — portrait, personality, dialogue. That frees the *mechanical* layer to lean loadout-heavy without characters going soulless.
- **Synergy clause:** mechanics echo the story (burly portrait → heavy-hitter).
- **Two layers:** *intrinsic stats* fix the unit's sandbox role (pushable/immovable, far-seeing, what they gate into); *loadout* carries the bulk of mechanical identity. **Leaning loadout-heavy.**

## Stats × weapons — the scaling contract

The fixed-stat stance risks locking each unit to one weapon type. Resolved *without* free re-scaling:

- **Scaling is constrained** — customization only nudges a weapon ~10% off its **native** stat.
- **Archetype weapons break those bounds** — e.g. a DEX-leaning special mace exists beyond what you could ever edit a standard mace into. Fantasy freedom comes from **archetypes spanning the stat spread**, not from re-pointing scaling. (See [weapons.md](weapons.md)'s flexible↔signature spectrum.)
- Net: a unit's statline genuinely decides which weapons are *effective* for them, yet no weapon fantasy is locked behind a single statline. Homogenization is prevented by the constraint; forced-pairing by the archetypes.

## Stats × gear

- **DEF is never authored on the unit.** It comes from gear, and from two things that are not the statline: a condition the unit holds for now (Stone Armor, [#113](https://github.com/Phaazoid/Godoiosis/issues/113), 2026-12-29), and, since 2026-07-24, **terrain Cover** contributes a flat DEF term to whoever stands on it (Burrow, [#84](https://github.com/Phaazoid/Godoiosis/issues/84); [terrain.md](terrain.md)). That doesn't reopen the gear-only stance — Cover belongs to the *tile*, not the statline, and stays flat rather than CON-scaled. All three terms are summed in exactly one place, `RulesService.def_breakdown` (`{armor, cover, states, total}`), which the resolver's mitigation stage and the inspect panel's DEF readout both call; the panel tints the number when a temporary term is contributing and itemizes the math on hover. **Because DEF is entirely "bonus" DEF, a revved Chainsword's `ignores_def()` zeroes the whole sum**, armor and cover alike. **And since [#424](https://github.com/Phaazoid/Godoiosis/issues/424) (2026-09-06) the armour term is gated by damage KIND** — `ArmorData.covered_kinds` through `RulesService.def_against`, layered on this breakdown; Cover is not gated.
- **Gear carries stat-cost tradeoffs** — plate gives DEF but −DEX/−PER, so equipping is a genuine decision, not a strict upgrade (no full plate on a DEX-rapier fencer). **BUILT 2026-07-24 ([#89](https://github.com/Phaazoid/Godoiosis/issues/89)):** `ArmorData.stat_modifiers`, derived live off the worn piece. Because DEX casts a MOV band, a tax can reach *derived* readouts — and the band's coarseness means the same armor costs a DEX-6 unit a point of MOV while being **free** for a DEX-5 one *(through DEX alone; since #1176 the piece's mass can also cost a tile through the weight band)*. That jaggedness is the goal, not a rounding artifact.
- **Wear gates are two-sided (2026-07-24, [#89](https://github.com/Phaazoid/Godoiosis/issues/89)).** #55's single `con_requirement` generalized into `stat_minimums`/`stat_maximums`: a piece can demand a floor on one stat *and* a ceiling on another (a braced rig only a slow unit can move in). **Gates read the BODY — base → limb → jobs → temporary effects — and never gear** (amended 2026-07-28, [#112](https://github.com/Phaazoid/Godoiosis/issues/112); it read *pre-gear* until then). Excluding gear stops a piece's own −DEX from unlocking a DEX-*ceiling* piece, which would make equip legality depend on swap order. Including temporary effects is the newer half: **a tonic can qualify you for armour, and losing it takes the armour off** — see *Forced unequip* below. **[#74](https://github.com/Phaazoid/Godoiosis/issues/74) (2026-08-23) put a second gear-shaped source in that stage** (a fitted mod's `stat_modifiers`) and it must stay just as unreadable by any gate: The gate pass has two clauses — armour's, reading `get_body_stat`, and the equipped rune's, reading aura off the instance — and neither touching gear is exactly what keeps the strip a single pass with no cascade and no termination question. **[#742](https://github.com/Phaazoid/Godoiosis/issues/742) split that pass into a JUDGEMENT and a STRIP** (`UnitState.gear_failing_gates` / `strip_gear`, with `_enforce_gear_gates` the two composed), because the job picker has to ask what a body it does not yet have would take off — one reading of the gates, so the warning and the change can never name different pieces. Pinned by `test_a_mod_granting_con_does_not_open_an_armor_wear_gate`.
- **Targeted elemental immunity is an ABILITY, and gear is its intended source** — BUILT 2026-07-24 ([#89](https://github.com/Phaazoid/Godoiosis/issues/89)) as `ArmorData.immune_elements`, **reworked onto the ability chassis 2026-07-29 ([#90](https://github.com/Phaazoid/Godoiosis/issues/90))**: the armor-specific field and its `blocks_element()` reader are **gone**, and the Insulated Weave now grants `Abilities.Id.INSULATED_SHOCK` like any other passive. Still honors [alchemy-kit.md](alchemy-kit.md)'s "no catch-all RES stat, specific gear instead" — immunity, never a percentage. It no longer honors [job-ideas.md](job-ideas.md)'s old fence keeping immunity out of jobs, because that fence was **repealed** in the same pass: any source the chassis knows can confer it. A blocked element is **erased from the incoming hit**, so nothing keyed on it can fire — **and that is ALL insulation does since [#424](https://github.com/Phaazoid/Godoiosis/issues/424) (dev, 2026-09-05)**: the damage lands as an ordinary hit of its kind for DEF to answer, so a Zap Cannon into the Weave still deals its whole number and simply never shocks. The 2026-07-24 rule that a carving whose damage IS the element was *turned aside entirely* — never arrived, no shove, no on-hit, could not finish a downed wearer — is **REPEALED**; immunity to the *damage* is spelled as DEF covering that kind (a high DEF listing SHOCK alone). The Weave stays effect-only at DEF 0 — *"rubber armor doesn't stop stabbings."*
  - **AMENDED for the GROUND by [#892](https://github.com/Phaazoid/Godoiosis/issues/892) (2026-09-11), and the amendment is narrower than it reads.** *Strip the effect, let DEF answer the damage* governs a **delivered hit** — something carrying a kind, resolved through `PlanResolver`, that `RulesService.def_against` gets a look at. **The end-of-turn tile burn is none of those**: `TileHitAction.make` sets the damage directly, there is no `damage_kind` on it and DEF never sees it. So there is no second half to offer on the ground, and fire insulation stops the burn **outright** — `RulesService.occupant_damage_for`, the per-unit layer over `Terrain.occupant_damage`, asked by BOTH the queue's forecast and the end-of-turn pass so the two cannot disagree (Law #2). Nothing about a delivered fire hit changed. First content: the **Asbestos Shroud** (FIRE), which also lists FIRE in `covered_kinds` — the first authored piece whose DEF covers a non-physical kind.
  - **A consequence of the strip worth knowing before it is reported as a bug: a reaction that was HELPING the target goes with the rest.** `fire_wet_quickdry.tres` gives a WET target `damage_mult = 0.5`, so a soaked fire-insulated unit takes **more** from a fireball than a soaked unarmoured one. That is the one-rule model working rather than a defect; DEF covering FIRE narrows the gap without closing it. Pinned in `tests/elemental/test_insulation.gd` so it reads as a decision.
  - **`Unit.is_immune_to()` is the declared composition point** — the role `RulesService.def_breakdown` plays for DEF, and adopted for the same reason DEF learned the hard way. Any UNIT-level immunity readout (a status icon, an inspect row) asks it and never re-derives from gear. It maps element → ability id through `Abilities.INSULATION` and then asks the kit, so `PlanResolver` needed **zero** changes when the source underneath it was replaced wholesale. *The 2026-09-03 "alchemic wards" idea COLLAPSED at the #424 grill (2026-09-06): once DEF applies per kind, an inscribed ward is armour with a DEF row covering FIRE, and a channeled one is a temporary DEF term in this breakdown — heir [#799](https://github.com/Phaazoid/Godoiosis/issues/799). No new mechanism, and no need for the word "ward".*
- **Effective stat = base → limb substitution → job nudge → temporary effects → gear.** *(The temporary-effect stage landed 2026-07-28, [#112](https://github.com/Phaazoid/Godoiosis/issues/112) — see* One chain, one layer *above.)* The code splits `get_effective_stat` from `get_base_stat`; the limb-slot layer (STR/DEX only) landed in #56 (2026-07-15), the job-nudge layer in #58 (2026-07-16, [jobs.md](jobs.md)) — a unit sums `stat_nudges` across every job it holds, not just one — and **the gear stage finally landed 2026-07-24** ([#89](https://github.com/Phaazoid/Godoiosis/issues/89)), written down since #56 but unbuilt until armor with a stat tax became real content. **That stage has TWO sources since [#74](https://github.com/Phaazoid/Godoiosis/issues/74) (2026-08-23)** — the worn piece, and `WeaponModData.stat_modifiers` on a fitted mod, summed over `UnitState._mod_sources()` (the equipped weapon plus every installed prosthetic, deduped because one prosthetic can be both). A mod contributes at GEAR and never at the limb stage `built_in_stat` feeds: the walk is proficiency-gated and `active_space_count` needs a `Unit`, which `UnitInstance.limb_stat` has no way to ask for — and doctrinally, `built_in_stat` is what the prosthetic IS while a mod is what is bolted to it. Gear is derived live on `UnitState`, never written into stored state. *(The stored bag this clause used to warn against, `UnitInstance.stat_modifiers`, was DELETED by #112 on 2026-07-28 — the Crisis surge that owned it is a `StatEffect` on the transient side (`UnitState`) now, per* Temporary stats *above. The reason outlives the field: armor routed through stored modifiers would survive a save as `worn_armor` but silently lose its tax.)* **THAT STAGE IS ASKABLE HYPOTHETICALLY SINCE [#745](https://github.com/Phaazoid/Godoiosis/issues/745) (2026-09-05)** — `_gear_modifier` split into a walk that takes the gear, so `Unit.previewed_stat(stat, candidate)` and the live read share ONE function and the number a player is shown before deciding is the number they get. **DEF needed its own substitution**, because it is a SECOND walk reading both the worn piece and the CON that piece's own `stat_modifiers` move — judging a candidate plate against the *old* plate's CON is the failure that shape prevents, and `tests/stats/test_previewed_stats.gd` catches it by equipping the thing for real and comparing rather than by hand-computing an expectation. The armour hover (`ArmorData.mechanical_text`) asks that same pair since [#1410](https://github.com/Phaazoid/Godoiosis/issues/1410); it used to read live CON, the worn plate's included. **THE JOB STAGE IS ASKABLE THE SAME WAY SINCE [#742](https://github.com/Phaazoid/Godoiosis/issues/742) (2026-09-05)**, one stage lower and by a different mechanism: `Unit.with_jobs` lends the unit a hypothetical job list *and takes off the gear the resulting body cannot hold*, then asks the ordinary live functions. Explicit arguments were right for gear because a candidate item is not the unit's yet; a job list is state the unit already owns, and the wear gates read that state through `get_body_stat` — so the alternative is a parallel spelling of every gate, and a preview that can disagree with the change it previews is worse than a swap. **Weight is the one answer that forks on provenance**: a piece arriving from the stash adds its mass, one already carried and merely equipped moves nothing. **What a candidate DISPLACES is the equip doors' own answer since [#1453](https://github.com/Phaazoid/Godoiosis/issues/1453) (2026-10-23)**: `Item.equip_slot()`, so a carried vial or conduit displaces nothing, and a candidate for the hand is substituted through `_mod_sources` with it in hand, so an installed prosthetic keeps paying whatever is held. **No ceiling/clamp stage** — #58's job-ceiling clamp (and the `get_stat_before_ceiling` preview it needed) was descoped 2026-07-20 (#61, [jobs.md](jobs.md) *Parked*) along with the rest of the certify/trio machinery.

## Open forks

- ~~**Move/Speed**~~ — **derivation RESOLVED 2026-07-06 (jobs grill): MOV = main-job base + DEX band modifier** ([jobs.md](jobs.md); the job base was parked by #61, so every unit uses the flat `JOBLESS_MOV_BASE`). No SPD stat, ever; no innate per-unit MOV on the statline. (Ghost `SPD` retired 2026-07-07: the last fixture swept; scenario `.tres` were verified already clean — the audit's `.tres` claim was stale.) **The Weight×MOV coarse-threshold step from the CON mini-grill was UNWIRED 2026-07-27** — it had never once fired in play (every unit sat at CON 5 with weight-0 gear, under a threshold of 8), and it was removed rather than tuned so that re-introducing encumbrance is a deliberate decision instead of a number nudge. **That decision was taken by [#1176](https://github.com/Phaazoid/Godoiosis/issues/1176) (dev, 2026-10-01): MOV = base + DEX band − the WEIGHT band, then the leg throttle** — the same bands shoves and falls read, on TOTAL weight (the body counts, not only the load), with no hard carry limit. Owner doc: [weight.md](weight.md).
- ~~**STR ↔ inventory weight / carry limits**~~ — **CLOSED by [#1176](https://github.com/Phaazoid/Godoiosis/issues/1176) (dev, 2026-10-01): STR has no carry role.** Encumbrance returned as the weight BAND slowing movement, read on total weight, and the dev ruled out a hard carry limit — so STR-as-capacity, the named shape while this was parked, was not taken. Weight alone resists a shove (#120) and Weight alone slows a walk; STR stays a weapon stat. [weight.md](weight.md).
- ~~**Will**~~ — per-unit vs. squad-pooled. **Moot: Will retired 2026-10-01 (#1174).** See [will-and-death.md](will-and-death.md).
- ~~**Squad range** tuning~~ — **BUILT 2026-07-14, feel-tested + CLOSED 2026-07-16** (static range 3 + `MEMBER_LDR_COST = 2` capacity budget — see [squad-system.md](squad-system.md) banner; [#63](https://github.com/Phaazoid/Godoiosis/issues/63)). **Became the per-unit `COH` stat 2026-08-06 ([#142](https://github.com/Phaazoid/Godoiosis/issues/142))** — `Squad.SQUAD_RANGE` deleted, default moved to `STAT_DEFAULTS[COH]`.
- ~~**Jobs**~~ — **RATIFIED 2026-07-06, own doc: [jobs.md](jobs.md)** (LDR — and WIL until #1174 retired it — take the big job influence; input stats ±1–2; ceilings-not-prereqs clamping *effective* stats; MOV ownership — *ceilings and the job MOV base were parked by #61, [jobs.md](jobs.md) → Parked*).

Cross-refs: [progression.md](progression.md), [squad-system.md](squad-system.md), [will-and-death.md](will-and-death.md), [weapons.md](weapons.md), [philosophy.md](philosophy.md), `../../CLAUDE.md` (laws). Code: `Classes/core/Stats.gd`.
