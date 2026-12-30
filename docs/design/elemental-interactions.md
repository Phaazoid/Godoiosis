# Elemental Interactions — Idea Bank

**Status: BRAINSTORM, now being curated (v2 — 2026-06-16).** Content pool for the combinatrix: elements, states, what states *do*, reactions, and the flavor layers around them. The *architecture* that executes all of this is locked in [elemental-system.md](elemental-system.md) — every entry here is just data that plugs into the resolver as an `ElementalReaction` or a `State` effect. If an idea fights an E-invariant there, the invariant wins.

**Curation doctrine (cross-stamped from the 2026-07-11 co-dev ratification of the transmutation doctrine — Stop 5, which owns the verdict): EFFECTS-FIRST, TOOLS-FIRST.** Start from *effects we actually want in the game* and give them to units as **tools** (weapons, abilities, runes a unit can actually wield) — do **not** try to lock down every combination up front. The bank below is a menu, not a to-do list: an entry earns implementation by being a wanted effect with a unit that wants it, never by completing a matrix row. (Same shape as the jobs build-to-test verdict: put things in players' hands, systematize later.)

**Ground rules:** everything deterministic (Law #1 — no "chance to"; "20%" becomes a flat/scaled number). Everything should reward **ordering** and **alchemist + mechanist squad synergy** (combos replace crits). Lean hard into the **old-alchemy + steampunk** identity: *in this world the discredited science is the true physics.* **Vocabulary (dev ruling 2026-07-07): the element/sigil is AIR, never WIND** — matches `Elemental.Element` and the primary quartet Earth/Air/Fire/Water (+Aether/Alkahest); "wind" is free for *attack/flavor names* (e.g. the Wind Blast reaction below).

**Tags:** ★ strong candidate · ⚗ experimental · ⚗⚗ far-future / gate-hard · ◆ from the wiki (de-randomized) · 🔗 wants the tile-state or EoT layer first *(both exist now: tile states since 2026-06-28, the end-of-turn pass in `TurnBoundary`; only a unit damage-over-time still needs its own tick, [elemental-system.md](elemental-system.md) → *Deferred layers*)*.

**Canon checked through #1339 (2026-10-20); #1335's smoke folded in 2026-10-22; #1332's blown gas the same day; #1423's meltwater the same day; #1331's scald the same day; #1427's heat haze folded in 2026-10-23; #1509's drawn weather ruled and #1508's locked Dry Field folded in 2026-10-27, and #1509 built the same day; #1506's ice ring folded in 2026-11-07; #1621 slice 1's Blow Dry recipe folded in 2026-11-11; #1660's sky strike and Blizzard's chill the same day; #1653's start-of-battle soak folded in 2026-11-11; #1660 slice 2's wind (gas drifts, a shove leans) folded in 2026-11-12; #1701's snow lying from before turn one folded in 2026-12-06; #1308's ball lightning (a look) folded in 2026-12-26; #113's first three attack-given conditions folded in 2026-12-29; #113 slice 2 (Rooted and Staggered) the same day.** *Thermal batch shipped 2026-08-12 (dev picks in chat): FIRE×WET QuickDry, ICE→CHILLED (−1 DEX, paired StatEffect clock), ICE×WET Deep Chill, FIRE×CHILLED Temperature Shock, the Blow Dry utility carving, WATER douses fire tiles (BURNING/BLAZE then; #890 retired BLAZE, and one douse now covers a fire on any ground), FIRE ignites GRASS (and TALL_GRASS since #891, which spreads to corners as well as sides), and `Terrain.Kind.DIRT` as the non-flammable ground. Rows below tagged **[BUILT]** where the shipped form differs, the note says how.*

---

## Design axioms (the guardrails ideas must respect)

Distilled from playtesting-the-imagination. New ideas get checked against these.

1. **Combos strip and reposition; they never *permanently* delete player investment.** No melting a customized prosthetic, no destroying authored gear. States are battle-scoped (per the spec) — a disable lasts the fight, not forever. The rage-quit test: "would I restart the level over this?" → if yes, it's a boss tool or it's cut.
2. **The lethal/ultimate combos are boss-side and telegraphed.** Players don't one-shot bosses; bosses threaten *players*. Law #2 means any execute-tier threat is *seen assembling* and can be disrupted.
3. **Counter-denial is powerful → it's gated.** Turning off an enemy's counter before an alpha strike is huge (counters are core — see [squad-system.md](squad-system.md) C1–C7). It should take real setup, never a cheap single hit.
4. **Repositioning the enemy is a first-class payoff.** Positioning is the heart of the tactics; shoving, pulling, launching, and yanking units out of formation are *wins*, not side effects.
5. **Prefer strong-but-survivable over instant-death.** A devastating, *counterable* state beats a delete button. Every strong line wants a visible counter (GROUNDED vs shock, AIR/AETHER vs vapor, cleanse vs debuff).

---

## Curation — keep / maybe / rework

### ✅ Probably include (liked / called out)
- The **old-alchemy lean** as the spine of flavor: **Tria Prima**, **the four humours**, **the seven planetary metals**, the seven operations — deep cuts welcome.
- **Vitriol** as the single corrosion+toxin element (absorbs the old POISON/ACID — see Rework). **PARTLY BUILT 2026-09-06 (#97): `Elemental.Element.CORROSION` exists and a Vial of Vitriol is authored, but both are INERT — no reaction, no paired State, no terrain source. It arrived because the Chemical Spitter needed an element to be tagged with, not because the toxin design landed; the absorb-POISON/ACID half is still this bank entry.**
- **Motion & repositioning**: magnetism hauling armor-wearers, gusts blasting units back, **Telesma** (renamed force) for kinetic shoves. Positioning payoff.
- **Vision / command-range denial**: smokescreen that cuts a leader's cohesion (COH) range and shreds squad cohesion.
- **Counter-denial (gated)**: STAGGERED (big SOUND; built from an AIR burst, [#113](https://github.com/Phaazoid/Godoiosis/issues/113)), FROZEN, or shocking conductive-armor → can't counter.
- **AIRBORNE** — and it's applied by *weapons* too (the kinetic mace), not just elements. Combos with AIR/EARTH.
- **Aether** as a versatile medium: a *status-cleaner* (a prestidigitation cantrip) **and** action-at-a-distance combo carrier.
- **Azoth** & **Galvanic** revive — *pick up a downed unit at a heavy Will cost* *(Will retired by #1174 — the cost needs a new currency)* (alchemic vs mechanist flavors).
- **Coagula** (lock a state on) — love the concept/name; the element-tie is open (see Rework).
- **Sympathetic link** (correspondence) — bind two units, mirror effects.
- **Transmutation of tile/unit states** — promoted to a *core* alchemist verb, not a wild swing.
- **Phlogiston** (must-include; too good a word) and **weather / map-wide atmospheres** (expanded below).
- **The Council of Paracelsus** boss — see Boss concepts.

### 🤔 Maybe (on the bench, unmentioned)
- Steampunk machine line: STEAM/PRESSURE→OVERPRESSURE, Boiler Cascade, Leyden capacitor, clockwork OVERWOUND. (Mechanist depth — keep warm.)
- Second-wave elements: LIGHT, DARK/VOID, SOUND (though SOUND earns its keep via counter-denial), CALORIC heat-flow.
- Exotic: BLOOD/frenzy, PLANT/entangle, SAND/DUST, MAGMA, TEMPO/TIME (⚗ action-economy minefield).
- Pool states not yet featured: BRITTLE, MARKED, REVEALED, SCALDED, CALCINED, MESMERIZED, PUTREFIED.

### ♻️ Rework · rename · sweep aside
- **VRIL → renamed.** Great concept (alchemic synthesis of force), bad name (co-opted by occult-Nazi mythology). Working rename: **Telesma**; alternatives on the naming bench. It also **absorbs GRAVITY's** repositioning role.
- **Alkahest "melt the prosthetic" → cut.** Violates Axiom 1. Alkahest survives only as an *environmental* solvent (dissolve walls/cover/barrels/sealed doors) and a *temporary* state-strip — and even that leans boss/rare. No permanent gear loss.
- **AMALGAMATED → temporary.** A battle-scoped *malfunction* (a metal limb fouls for the fight), never destruction. Explicitly non-permanent.
- **SUBLIMED → de-lethalized.** Not "vaporize a person to death." Now a control/vulnerability state (destabilized; can't counter; AIR/AETHER hit it hard and reposition it) — survivable, with the counter you liked.
- **Magnum Opus → boss-side.** No player boss-one-shots (Axiom 2). The transmutation finisher becomes the dread the **Council of Paracelsus** brings *to* the player.
- **Galvanic "reanimate the dead / puppet a corpse" → ⚗⚗ far-future.** Too many questions (which deaths? enemies?), technically gnarly. Keep only the downed-pickup revive.
- **POISON + ACID → merged into VITRIOL.** One corrosive/toxic alchemical element; it sets CORRODED (armor/aura/flesh stripped + lingering decay).
- **Salt-as-state-lock → reconsider the tie.** Keep **Coagula** as the lock mechanic and keep **Salt** in the Tria Prima (body/fixity/desiccation), but the lock isn't *intuitively* salt. (And "Salt" as a serious element name needs strong icons/lore to land — flagged, not fatal.)

---

## Core elements (curated roster)

### Classical core
| Element | Identity | Sets |
|---|---|---|
| ★ FIRE | burn, melt, dry, ignite | BURNING; clears WET/FROZEN |
| ★ WATER | soak, douse, flood, conduct | WET / CONDUCTIVE |
| ★ SHOCK | electrocute, chain, fry machines | SHOCKED; chains on CONDUCTIVE |
| ★ ICE | freeze, chill, embrittle | CHILLED → FROZEN |
| ★ AIR | push, disperse, fan flames | AIRBORNE; clears atmospheres |
| ★ EARTH | crush, wall, root, quake | ROOTED; shatters BRITTLE |

### Alchemical
| Element | Lineage | Identity / sets |
|---|---|---|
| ★ AETHER / QUINTESSENCE | the fifth element, heavenly medium | permeates: **cleanses** friendly states (prestidigitation) **and** carries reactions across gaps/cover (AETHERIC) |
| ★ AZOTH | the mercurial animating spirit; universal medicine | master catalyst — re-fires reactions; the alchemic *shock-back-to-life* (downed revive) |
| ★ VITRIOL | the green acid; "descend into the earth" | corrosion + toxin (absorbs old POISON/ACID) → CORRODED + lingering decay |
| ★ PHLOGISTON | the disproven fire-substance | saturates with latent fire — PHLOGISTICATED releases violently on any heat/spark |
| ★ TELESMA *(renamed Vril)* | the consummated force of the Emerald Tablet | synthesized kinetic force — shove/hurl/launch, overcharges machines; *un-typed* (no element resist). Absorbs gravity's repositioning |
| AURA | everyday alchemical charge | buffs/marks — EMPOWERED (ally) / MARKED (enemy) |
| SULFUR (🜍, soul) | tria prima — combustibility | the will-to-burn: primes/intensifies fire; SULFUROUS |
| MERCURY (☿, spirit) | tria prima — volatility, metallicity | quicksilver: fluid + amalgamates metal (temporary malfunction); MERCURIAL |
| SALT (🜔, body) | tria prima — fixity | desiccates (anti-WET); the fixative behind **Coagula** |
| ⚗ CALORIC | the self-repelling heat-fluid | heat *flows* hot→cold: warms/chills neighbors; heat-sink |

*(Sulfur, mercury and salt exist in code as Deep Alchemy **substances**, not elements — `Resources/Substances/`, [deep-alchemy.md](deep-alchemy.md).)*

### Steampunk (🤔 mechanist machine-line)
| Force | Identity / sets |
|---|---|
| STEAM / PRESSURE | builds PRESSURIZED → bursts as OVERPRESSURE (scald + AoE) |
| MAGNETO | attract/repel metal — hauls FERROUS units, disarms, slams |
| GALVANIC | reanimating current — downed revive; overcharge vs metal |
| VACUUM / PNEUMATIC | no air — snuff fire, suffocate, implode-pull |
| ⚗ CLOCKWORK | governed motion — OVERWOUND (act now, SEIZED next) |

### Exotic (⚗ swing big, cut freely)
BLOOD (leech/frenzy) · PLANT (entangle/regrow) · SAND·DUST (abrade/blind/bog) · MAGMA (FIRE+EARTH child) · LIGHT (blind/reveal/anti-dark) · DARK·VOID (drain aura) · SOUND (stagger/shatter) · TEMPO·TIME (haste/slow — *action-economy minefield*).

---

## Core states & what they do

Deterministic only. `S` setup · `P` payoff/control · `i` instant · `e` EoT 🔗.

| State | Role | Does (deterministic) |
|---|---|---|
| ★ WET | S,i | **[BUILT — sources 2026-09-10, #884]** +SHOCK / −FIRE damage, and it CONDUCTS. Sourced by a WATER hit *and* by water itself: wading through it, being thrown into it, or standing in it when a battle begins ([#1653](https://github.com/Phaazoid/Godoiosis/issues/1653), `TurnBoundary.battle_begins`) (`RulesService.wets_in`; shallow and deep alike); and, at the end of the unit's own turn, by medium or thick steam ([#508](https://github.com/Phaazoid/Godoiosis/issues/508)) and by rain ([#1260](https://github.com/Phaazoid/Godoiosis/issues/1260)), through `TileHitAction.soaks`. **Never beside CHILLED, which wins in both orders ([#1092](https://github.com/Phaazoid/Godoiosis/issues/1092))** — see the CHILLED row. ⚗ −1 move unbuilt |
| ~~★ CONDUCTIVE~~ | — | **FOLDED INTO WET, NOT BUILT ([#884](https://github.com/Phaazoid/Godoiosis/issues/884), 2026-09-10).** The conductor set is *a water tile (unless FROZEN) or a WET unit*, so a second state with its own source to author would be a duplicate seam for a fact WET already carries (Law #4). It comes back only if something must conduct while dry — FERROUS armour is the candidate, and it would join `Conduction.conducts` as a clause rather than as a state |
| ★ STONE ARMOR | P,i | **[BUILT 2026-12-29, [#113](https://github.com/Phaazoid/Godoiosis/issues/113)]** friendly: +2 Defence for 3 turns (+4 from the empowered cast). A BLUNT attack that deals damage breaks it, after it has counted against that hit |
| ★ AQUA RING | P,i | **[BUILT 2026-12-29, [#113](https://github.com/Phaazoid/Godoiosis/issues/113)]** friendly: SLASH attacks do no damage for 3 turns, a revved Chainsword's included; a fall still hurts. The cast is water, so it leaves its holder WET too, on purpose |
| ★ WIND WALKER | P,i | **[BUILT 2026-12-29, [#113](https://github.com/Phaazoid/Godoiosis/issues/113)]** friendly: +1 movement (+3 empowered), no clock. The holder's next executed walk spends it; a cancelled order, a Hold or a shove does not |
| ★ OILED | S,e | FIRE → big bonus + BURNING; ⚗ knockback travels +1 |
| ★ BURNING | P,e🔗 | loses fixed HP each activation; spreads to flammable; doused by WATER/ICE |
| ★ CHILLED | P,i | **[BUILT 2026-08-12]** shipped as **−1 DEX for the victim's next activation** (a paired `StatEffect` is the clock; ice on a WET target doubles it — see the ICE table). Sourced by an ICE hit and, since [#1660](https://github.com/Phaazoid/Godoiosis/issues/1660), by a Blizzard at the end of the unit's own turn (`TileHitAction.soaks`, rain's seam). The −move-and-2nd-cold-hit→FROZEN escalation stays on the bench: unit-side FROZEN isn't built. **EXCLUDES WET, and wins in both orders ([#1092](https://github.com/Phaazoid/Godoiosis/issues/1092), dev 2026-09-22):** a Chilled unit is not wetted by a WATER hit, a ford, a shove into water or a melt's sinking, and CHILLED arriving on a Wet unit strips the WET whether or not a reaction consumes it. One declared rule, `Elemental.OVERRIDES`, asked wherever a unit gains a state — the reaction fold judges it on what the hit LEAVES, so WATER+FIRE on a Chilled unit (Temperature Shock ending the chill) still wets it, and since [#1423](https://github.com/Phaazoid/Godoiosis/issues/1423) Temperature Shock's own meltwater wets it too. Shock needs no special case: live water under a Chilled unit still carries the current to it, while on dry ground it relays nothing and Electrocuted! (which needs WET) cannot fire. Pre-rule saves holding both load as-is |
| ★ FROZEN | P,i | can't move **or counter** next activation; +EARTH/SOUND (shatter); FIRE → WET. *Gate behind CHILLED→FROZEN*. **Its look is pre-ruled (dev, 2026-09-23): a block of ice AROUND the unit** — Chilled already wears the frost sheen (#358), so encasement is what reads as the next step. #1506 has since built one encasement, for a downed body the ice holds: `FrozenInIce`'s ring of glass crystals (`presentation-effects.md` → *A body the ice holds is drawn frozen INTO it*), the natural piece to reuse |
| ★ SHOCKED | S/P,i | +next SHOCK; relays chains while adjacent |
| ★ AIRBORNE | P,i | launched — can't counter, +EARTH (slam); AIR/EARTH **reposition** it. *Also from the kinetic mace (weapon-applied)* |
| BRITTLE | P,i | +EARTH/SOUND/impact; can shatter (esp. vs FROZEN) |
| CORRODED | P,e🔗 | armor/aura/flesh stripped — +all damage + lingering decay. *Set by VITRIOL.* Universal amplifier — watch power |
| BLEEDING | P,e🔗 | loses HP, extra if it moved (punishes repositioning) |
| ★ STAGGERED | P,i | **[BUILT 2026-12-29, [#113](https://github.com/Phaazoid/Godoiosis/issues/113), as a carving's condition]** can't counter, until its next turn starts. Thunderclap gives it to everyone within a tile of the caster, allies and the caster included, for no damage. Only the one holding it is stopped; its squadmates still counter. *The other sources (big SOUND, heavy impact, Overload) are still ideas* |
| ★ ROOTED | P,i | **[BUILT 2026-12-29, [#113](https://github.com/Phaazoid/Godoiosis/issues/113), as a carving's condition]** can't walk, until the end of its next turn or until a hit that deals damage; it still attacks and counters, and a shove moves it without freeing it. Stone Shackles gives it to one adjacent unit, for no damage. *PLANT, mud and a trap that roots are still ideas* |
| BLINDED / SMOKED | P,i/e | −attack range **and −leader cohesion (COH) range** — wrecks squad cohesion, not a dodge stat. *(For smoke the dev ruled one payload only, [#508](https://github.com/Phaazoid/Godoiosis/issues/508) ruling 6, 2026-09-29: a leader in thick smoke loses COH range — not a line-of-sight block, not counter denial.)* *(BUILT [#1335](https://github.com/Phaazoid/Godoiosis/issues/1335), 2026-10-22, with the threshold moved to MEDIUM: a unit standing in medium or thick smoke holds Smoked, −2 COH, for as long as it stands there, so a leader in the cloud holds its squad closer. deep-alchemy.md → What is built.)* |
| GROUNDED | P,i | **immune to SHOCK reactions** — the designed shock counter. **[BUILT as an ability, not a state — #89 2026-07-25, #90 2026-07-29]:** Shock Insulation (`Abilities.Id.INSULATED_SHOCK`, worn via the Insulated Weave) erases SHOCK from any hit on its holder, so no shock reaction fires; the damage still lands and DEF answers it (#424) |
| MAGNETIZED / FERROUS | S,i | metal — attracts shock/magnet; haulable; splashes adjacent metal |
| EMPOWERED | P,i | **friendly** — next attack +X (friendly-combo payoff) |
| MARKED | S,i | next hit on it (by anyone) +X — focus-fire setup |
| AMALGAMATED | P,i | *temporary* metal malfunction — a fouled limb for the fight (**never destroyed**) |
| SUBLIMED | P,i | destabilized to vapor — can't counter; AIR/AETHER hit hard & disperse/reposition it. *Survivable, not lethal* |
| COAGULATED | P,i | its states are **locked on** (can't be removed/consumed); body fixed in place |
| REVEALED / DRY | P | anti-smoke (can't hide) / anti-WET (blocks one soak) |
| 🤔 SCALDED · CALCINED · PUTREFIED · MESMERIZED | — | steam-burn / burnt-brittle-dry / rotting DoT / hypnotized (acts last, no counter). *(The steam-burn shipped as end-of-turn damage, not a state, [#1331](https://github.com/Phaazoid/Godoiosis/issues/1331).)* |

### Conditions an attack gives *([#113](https://github.com/Phaazoid/Godoiosis/issues/113), two slices, 2026-12-29)*

An attack may name a state to put on whoever it hits (`AttackData.applies_state`), beside whatever its element does. The numbers are the dev's to tune on the Air & gas page, one file per state. The rules they share:

- **It is one system with Chilled.** A condition is a State with a `StateRules` file, and its clock and strength live on the paired `StatEffect`.
- **Casting again restarts the clock and keeps the larger strength.** It never stacks.
- **A source keeps it up.** Stone Armor and Aqua Ring go back to full turns when the holder walks on or beside a source of earth or water, at any step of the walk, and don't count down on a turn that starts beside one. "A source" is the same question that empowers a cast.
- **What breaks a condition is a hit that deals damage by its kind,** even if Defence takes all of it. The condition still counts against that hit.
- **A friendly condition is cast on allies or yourself**, and it does not break its target's Overwatch ([standing-reactions.md](standing-reactions.md)).
- **A bad one is an attack like any other**: it lands on friend or enemy, and breaks a watch it hits.
- **Rooted beats every movement bonus.** Movement reads 0, below the usual floor of 1, and the holder's Wind Walker waits unspent. A Group Move leaves a Rooted member where it stands, still bound by the leader's reach; a Rooted leader can't lead one.
- **Staggered is judged on the plan**, so a Thunderclap earlier in the queue already stops the counters it caught.
- **When each ends:** a clock runs out as the holder's turn starts, so Staggered lasts through the enemy's whole turn when you catch yourself. Rooted's runs out as that turn ENDS (`StateRules.ends_with_turn`), or the holder would be free before it could miss a walk.

---

## Reaction catalog

Grouped by incoming element. Reactions **stack** (E8): one hit can fire several.

### FIRE
| × state | reaction | effect |
|---|---|---|
| ◆ WET | QuickDry | **[BUILT 2026-08-12]** ×0.5 dmg, remove WET (`fire_wet_quickdry.tres`) — and the **Blow Dry** carving (damageless, `hits_allies`; `Break(F, A) + Push(F)` since 2026-10-12 and `Push(F)` since #1621, so it delivers free HEAT, which this reaction answers to as well and which lights no grass) exists purely to deliver it to friends. The tile→STEAM half is **[BUILT 2026-10-19, #1329]**: the dried water rises as THIN steam on the cell the unit was hit on, a wisp that never soaks, so Blow Dry still dries |
| ★ OILED | Conflagration | ++dmg, apply BURNING, *keep* OILED (non-consume) |
| ◆ FROZEN | Thermal Shock | +dmg, FROZEN → WET |
| CHILLED | ~~Thaw~~ **Temperature Shock** | **[BUILT 2026-08-12]** +5 dmg AND remove CHILLED (`fire_chilled_temp_shock.tres`) — the dev upgraded the bench's plain thaw: going from extreme cold to heat is painful. NB it fires on Blow Dry too (a damageless hit still carries its element — #126 ruling; Blow Dry carries HEAT, which this reaction lists since 2026-10-12), so blow-drying a chilled ally hurts them. Designed, not a bug. **The meltwater wets the unit since [#1423](https://github.com/Phaazoid/Godoiosis/issues/1423) (2026-10-22, its equation's `W2`):** the thawed unit comes out WET, so a second fire or heat hit is a QuickDry, a shock an Electrocuted! and ice a Deep Chill. The thawing hit itself never dries it (reactions match the pre-hit states, E8). Blow Dry on a chilled ally now leaves them wet, and a second Blow Dry dries them. **Its heat lands as medium heat haze on the unit's cell since [#1427](https://github.com/Phaazoid/Godoiosis/issues/1427) (2026-10-23, the equation's `2F`), beside the essence:** a gas that warms the air a carving draws on there and touches no unit ([deep-alchemy.md](deep-alchemy.md) → What is built) |
| BLEEDING | Cauterize | +dmg now, remove BLEEDING (tradeoff) |
| SULFUROUS | Brimstone | ++AoE (the will-to-burn ignites) |
| PHLOGISTICATED | Phlogistic Release | huge burst, consume (powder-barrel on a person) |

### WATER
| × state | reaction | effect |
|---|---|---|
| BURNING | Douse | −dmg, BURNING → WET |
| ⚗ OILED | Slick Spread | spread OILED to adjacent (water carries oil) 🔗 |
| SHOCKED | Conduct | +dmg, arc to adjacent (live water) |
| *(applies WET)* | | **[BUILT 2026-06-19, #28]** `water_sets_wet.tres`; never to a CHILLED unit ([#1092](https://github.com/Phaazoid/Godoiosis/issues/1092)). *(CONDUCTIVE folded into WET, #884.)* |

### SHOCK
| × state | reaction | effect |
|---|---|---|
| ◆★ WET | Electrocuted | **[BUILT 2026-06-19]** ++dmg (`shock_wet_electrocute.tres`). **The unit stays WET since 2026-10-11** (c3potheds@ and Phaazoid@: the water conducts and is not used up, see [deep-alchemy.md](deep-alchemy.md) → *What is built*); how a unit dries off is a balance question for later |
| ★ *(water or a wet body)* | Chain Lightning | **[BUILT 2026-09-10, #884]** the current FLOODS from whatever conductor the shot touched, orthogonally, `Conduction.SHOCK_ARC_RANGE` cells, through water (unless FROZEN) and through WET units, which RELAY. Everything standing in it is caught and resolves as an ordinary volley member — so each wet victim electrocutes on its own row. **It does not check tags**: allies and a shooter standing in the water are caught. **Nor `targets`** (dev, 2026-09-28, [#1135](https://github.com/Phaazoid/Godoiosis/issues/1135)): a MAP-only shock hits no unit itself, but the water it lights still catches whoever is in it — a soaked body on the aimed cell included, since a wet body conducts wherever it stands. Not a per-attack field: the reach is a game constant, since arcing through water is a property of electricity. That line held when #900 made the LOOK per-attack: an attack may author what its shock looks like (a shared `EffectLook`) and may not author how far it travels. FERROUS is the unbuilt half |
| FERROUS / **conductive armor** | Overload | ++dmg, **STAGGERED** (can't counter — the gated counter-denial) |
| ⚗ OILED | Spark | small dmg, apply BURNING (sparks light it) |
| MAGNETIZED | Arc Magnet | +dmg, pull 1 tile |
| GROUNDED | *(nullified)* | no reaction — counterplay. **[BUILT as Shock Insulation — see the GROUNDED state row]** |

### ICE
| × state | reaction | effect |
|---|---|---|
| *(any unit)* | Chill | **[BUILT 2026-08-12]** apply CHILLED at its default clock (`ice_sets_chilled.tres`) — every ICE hit chills |
| ★ WET | ~~Flash Freeze~~ **Deep Chill** | **[BUILT 2026-08-12]** +5 dmg, consume WET, CHILLED lasts twice as long (`ice_wet_deep_chill.tres`, the longest authored clock wins across fired reactions). Flash-Freeze-to-FROZEN stays on the bench with unit-FROZEN |
| ◆ CHILLED | Frozen | CHILLED → FROZEN |
| BURNING | Quench | −dmg, BURNING → WET |
| ~~CONDUCTIVE~~ | ~~Insulate~~ | ~~remove CONDUCTIVE~~ *(CONDUCTIVE folded into WET, #884; ICE on a WET unit is Deep Chill, which consumes the WET, and CHILLED keeps WET off, #1092)* |

### AIR
| × state | reaction | effect |
|---|---|---|
| *(any unit)* | Wind Blast | **shove the unit back** — repositioning (Axiom 4). *("Wind" survives here as an attack name — the sanctioned use.)* *(The shove shipped as the **Gust** carving, `Push(A2)`, knockback 2, damageless — an authored shove on the attack, not a reaction.)* |
| AIRBORNE | Gale | launch further / fling into a hazard 🔗 |
| BURNING | Backdraft | spread BURNING to adjacent, +dmg 🔗 |
| SMOKED/STEAM/vapor | Disperse | clear the atmosphere. *(BUILT [#1335](https://github.com/Phaazoid/Godoiosis/issues/1335), 2026-10-22: an AIR hit removes every gas on the cells it strikes, previewed (`Disperse.tres`, the first reaction in the air). Since [#1332](https://github.com/Phaazoid/Godoiosis/issues/1332), 2026-10-22, an AIR hit that SHOVES blows the gas as far as it shoves instead, away from the caster, and disperses only gas with no room to move. Since [#1638](https://github.com/Phaazoid/Godoiosis/issues/1638), 2026-11-08, gas it carries past the board's edge leaves the board.)* |
| SUBLIMED | Scatter | ++dmg (tear the vapor apart) |

### EARTH
| × state | reaction | effect |
|---|---|---|
| ★ FROZEN / BRITTLE | Shatter | ++dmg (the freeze→shatter execute) |
| AIRBORNE | Slam | ++dmg, ground them hard |
| *(applies ROOTED; raises walls; WET-tile → mud)* | | 🔗 |

### MAGNETO / TELESMA (motion)
| × state | reaction | effect |
|---|---|---|
| ★ MAGNETO × FERROUS/prosthetic | Haul | **drag the armored unit** toward/away; ⚗ disarm (yank the weapon) |
| MAGNETO × MAGNETIZED | Collision | slam two metal units together |
| ★ TELESMA × cluster | Concussion | force AoE shove — scatter or gather a whole squad |
| TELESMA × single | Hurl | knockback/pull; can apply AIRBORNE |

### AETHER / AZOTH / VITRIOL / SOUND
| in | × state | reaction | effect |
|---|---|---|---|
| ★ AETHER | friendly state | Cleanse | strip negative states (prestidigitation cantrip) |
| ★ AETHER | distant stated unit | Conduction | complete a combo **at range** (no adjacency) |
| ⚗ AZOTH | any matching state | Quintessence | re-fire the matching reaction stack once more (busted, fun) |
| AZOTH/GALVANIC | downed ally | Revive | pick them up — **heavy Will cost** *(Will retired, #1174 — needs a new cost)* ([will-and-death.md](will-and-death.md)) |
| VITRIOL | armored/metal | Corrode | CORRODED + −target offense |
| VITRIOL | WET | Dilute | −dmg (watered down) |
| SOUND | FROZEN/BRITTLE/CORRODED | Shatter | ++dmg |
| SOUND | *(any, if strong enough)* | Stagger | STAGGERED — gated counter-denial |

---

## Featured threads (the mechanics we loved)

Concise riffs on the ✅ items; they lean on states/reactions above.

- **Motion & repositioning.** Wind Blast (the AIR shove), MAGNETO Haul (drag armor — the heavier/more-metal, the better it grabs), TELESMA Concussion (scatter *or* gather a squad), EARTH Slam, AIRBORNE launches. Pull a scattered enemy line into one tile, then one AoE combo; or fling their leader out of cohesion range to fracture the squad *(built in effect: a shove that leaves a member out of contact splits the squad, #151, previewed since #367)*. Positioning *is* the damage.
- **Vision & command denial.** Smoke/fog on the enemy **leader** collapses their cohesion (COH) range — their squad can't stay tethered and scatters into solo units (cohesion attack, straight at [squad-system.md](squad-system.md)). The non-lethal way to break a squad.
- **Counter-denial (gated).** STAGGERED (a big enough SOUND hit), FROZEN, or Overload (SHOCK into conductive armor) → the target can't counter. Then the squad alpha-strikes freely. Strong → always behind a setup beat, never one cheap hit (Axiom 3).
- **Transmutation (core alchemist verb).** Alchemists convert tile/unit states as a *baseline* ability: WET→ICE (instant bridge / freeze a swimmer), FIRE→STEAM, STONE→SAND, mud↔dust. Battlefield reshaping, not a wild swing. *(FIRE→STEAM is BUILT as gas, #508: fire or heat on open water boils it to medium steam (`Boils.tres`), a douse leaves thick steam, and Dried Off thin, #1329.)*
- **Revive (heavy Will).** Downed ally pickup: **Azoth** (alchemic — "shock them back to life" with aura) or **Galvanic** (mechanist — a jolt). Costs a big chunk of Will; *(Will retired by #1174 — the cost needs a new currency)* ties straight into the stakes ladder. *Reanimating the actually-dead is ⚗⚗ far-future.*
- **Sympathetic link.** Bind two units (correspondence — "as above, so below"); a state or a share of damage mirrors between them. Combo delivery at range; or a sacrifice/share-the-pain tool.

---

## Stacked & chain combos (combomaxing — endorsed)

- **★ The signature squad combo — BUILT 2026-09-10 ([#884](https://github.com/Phaazoid/Godoiosis/issues/884)):** Alchemist WATER (WET) → Mechanist SHOCK = Electrocuted *and* the current arcing across every soaked enemy, resolved in ONE pass so the queue shows it before Execute. The terrain now opens it too — walking a squad through a river soaks them just as well as a carving does, which makes the hero interaction something a level can set up rather than something only a two-alchemist party can.
- **Freeze → Shatter:** ICE→CHILLED, ICE→FROZEN, EARTH/SOUND→Shatter. Three telegraphed beats, execute-tier payoff.
- **Soak → Oil → Spark:** flood WET tiles, spread OILED on the water, a *tiny* SHOCK ignites the whole conductive slick. Two alchemists + one cheap trigger = area denial.
- **Stagger → Alpha:** SOUND staggers (no counter) → the squad unloads safely. Counter-denial as combo enabler.
- **Gather → Delete:** TELESMA Concussion pulls a scattered squad into one tile → one AoE combo lands on the whole cluster (Axiom 4 feeding the crescendo).
- **Cascade:** a reaction's `add_states` feeds the next reaction in the same chain (FIRE→BURNING-cloud, then AIR→Backdraft spreads it). Authored cascades = depth.

---

## Solo (non-combinatrix) effects ◆

Always-on modifiers, no second state needed: SMOKE/STEAM → −command & −attack range · FIRE → +vs unarmored · SHOCK → +vs metal/prosthesis (mechanist tax) · ICE/WATER → −move · AIR → 1-tile shove on hit. *(Ruled since: smoke's one payload is a leader's COH range (#508 ruling 6) and steam's one effect was WET (#508 ruling 9, superseded by #1331: medium and thick steam also scald at the end of a unit's turn); the AIR shove shipped as the Gust carving.)*

## Terrain & terrain-as-target ("attack the map")

*(Attacking the map is BUILT: an attack's `targets` is UNIT, MAP or BOTH, and deposits go through the cell-effect channel — [terrain.md](terrain.md) → *"Attack the map"*.)*

Actions targeting *tiles*: Drill/EARTH break boulders (open paths, leave rubble Cover) · FIRE burn brambles (remove Cover, BURNING field + SMOKE) · EARTH raise a destructible wall · WATER flood low ground (WET web; **freeze → walkable ICE bridge** ◆ — *the freeze is BUILT: `Frozen.tres`, walkable, permanent since 2026-08-12, entry cost 1 (#1223); fire or heat melts it back to water (`Melt.tres`), drowning whoever stands on it (#922) and leaving essence and heat haze over the thaw (#1324, #1427); flooding is unbuilt*) · Powder Barrel ◆ (chain-explode; WET → inert) · Landmine ◆ · ⚗ conductive rails · ⚗ fixed-path lava/rivers (de-randomized "moving terrain").

---

## Alchemy deep cuts — workshop

The flavor frameworks behind the elements. Deterministic, lore-first.

### The Tria Prima (Paracelsus)
Soul / Spirit / Body = **Sulfur / Mercury / Salt** (above). The lens: every alchemical effect leans toward one principle — *combustion* (Sulfur), *volatility/flow* (Mercury), *fixity* (Salt). Their rhythm is **Solve et Coagula** — *dissolve* (make a state mobile, spread it across a cluster) then *coagulate* (lock it on). The signature two-beat of alchemist play. (Open: is "Salt" the right name for the locking principle, or does Coagula stand alone with better dressing?)

### The seven operations (reaction/ability verbs)
Calcination (burn → ash/brittle) · Dissolution (Solve — make mobile) · Separation (split a stack / cleave a squad) · Conjunction (fuse two states into a stronger one) · Fermentation (a "ripening" DoT that pays off later 🔗) · Distillation (extract/purify — steam, cleanse) · Coagulation (Coagula — fix/lock). Good names for rune/ability families.

### The four humours (a temperament axis)
Classical medicine as a deterministic debuff/temperament wheel. Each humour ties to a core element, so *what hits you nudges your humour*:
| Humour | Element / quality | State effect |
|---|---|---|
| Sanguine (blood) | Air · hot+moist | frenzy — +offense, −guard (or must-advance). Risky buff |
| Choleric (yellow bile) | Fire · hot+dry | wrath — +fire dealt & taken; can't be slowed/calmed |
| Phlegmatic (phlegm) | Water · cold+moist | sluggish — −move/−initiative; WET-prone |
| Melancholic (black bile) | Earth · cold+dry | drained — −offense; decay-prone (Nigredo-adjacent) |
Opposed pairs (Sanguine↔Melancholic, Choleric↔Phlegmatic) → a deterministic rock-paper-scissors. ⚗ A unit's *innate temperament* could be an identity trait (fits no-leveling identity stats in [progression.md](progression.md)); alchemist "medicine" = rebalancing humours = healing.

### The seven planetary metals (the mechanist's element system)
Prosthetic / weapon material as a build choice with elemental affinities — the metal mirror of the alchemist's elements. Ties to prosthetics in [progression.md](progression.md), and the Lead→Gold ladder *is* the alchemical refinement metaphor for upgrading.
| Metal · planet | Trait | Affinity / vuln |
|---|---|---|
| Lead · Saturn | heavy, base, dense | tough but slow ("saturnine"); poor conductor → **shock-resistant**. Cheap baseline |
| Iron · Mars | martial | +physical; conducts shock (shock-bait); rusts (VITRIOL-vuln) |
| Tin · Jupiter | light, "jovial" | fast but BRITTLE-prone |
| Copper · Venus | conductive, lovely | shock chains *hard* through it; patinas over time |
| Quicksilver · Mercury | liquid, volatile | transmutation-friendly; amalgam-prone (temporary fouling) |
| Silver · Luna | pure, reflective | anti-DARK / reflects LIGHT; noble-but-attainable |
| Gold · Sol | noble, incorruptible | **immune to VITRIOL/corrosion**; top tier; only *Aqua Regia* bites it; costly (economy hook) |

---

## Weather & atmosphere — a subsystem

Weather = a **map-wide atmosphere layer**, authored per location (sometimes dynamic), fully deterministic and telegraphed. It's how a *place* gets an elemental identity. It (a) sets a baseline tile-state tendency, (b) biases which reactions dominate — the map's "elemental meta," (c) fires periodic events on a known cadence (Law #2 — you see the rhythm), (d) modifies vision/movement, (e) interacts with terrain.

> **Ruled 2026-10-27 ([#1509](https://github.com/Phaazoid/Godoiosis/issues/1509)): a map may offer several weathers, one drawn when the mission starts** and shown on the pre-mission screen before the player commits, so it stays telegraphed and play is deterministic from there. A map may also stay locked to one: The Dry Field is locked to Ashfall and Prolog to none ([#1508](https://github.com/Phaazoid/Godoiosis/issues/1508)). **Built the same day**, as a general change to board authoring: a board's set is `ScenarioData.weather_odds` (weathers with authored weights, empty meaning locked), and a restart keeps the draw. No board offers a set yet.

| Weather | Baseline / meta | Periodic event | Notes |
|---|---|---|---|
| ★ Rain / Downpour | tiles trend WET; FIRE suppressed | BURNING extinguishes over time | **shock meta** — the springspear's dream |
| ★ Thunderstorm | rain + charged sky | telegraphed **lightning strike** every N turns on the most-exposed / most-metal unit in the open | punishes lone metal units; rewards cover & huddling |
| ★ Fog / Mist | global **−vision & −COH** | — | map-wide smokescreen; squads must huddle; ranged weak; ambush map |
| Drought / Harsh Sun | tiles trend DRY; FIRE spreads & lingers | WET evaporates fast | **fire meta**; overheats boilers (steampunk) |
| Blizzard / Cold Snap | global CHILL accrual | exposed units slow → freeze | water freezes to ice bridges; FIRE weak; shelter matters |
| Sandstorm / Ashfall | −vision + movement bog | abrasion chip (VITRIOL-lite) to the unsheltered | desert / volcanic locations |
| ★ Aetheric Storm / Aurora | boosts aura/alchemy; **AETHER Conduction is free** | combos chain wildly across the field | the high-magic climax map; favors alchemists |
| Miasma / Vitriolic Smog | toxic air | VITRIOL DoT to the unsheltered + −vision | cursed ground / **industrial pollution** (steampunk!) |
| Doldrums / Dead Air | no wind | atmospheres never disperse — gas/smoke **lingers & spreads** | gas-combo map |
| Tempest / High Winds | constant AIR | shoves units, disperses all atmospheres | anti-gas; positioning chaos |

> **BUILT, in part ([#1260](https://github.com/Phaazoid/Godoiosis/issues/1260), 2026-10-08):** Light Rain, Rain, Heavy Rain and Thunderstorm exist as a board's weather, authored per board *(since [#1509](https://github.com/Phaazoid/Godoiosis/issues/1509) a board may instead offer a set, one drawn at mission start; nothing rolls after that)*. Their one RULE is the soak -- WET at the end of a unit's own turn ([elemental-system.md](elemental-system.md)) -- so the *shock meta* is real; the rest of the Rain and Thunderstorm rows (fire suppressed, burning extinguished, the telegraphed strike on the most-exposed unit) is not built, and the storm's lightning is a LOOK that never lands on a cell. The table stays the menu; [#277](https://github.com/Phaazoid/Godoiosis/issues/277) owns the rest, and the strike itself is [#1271](https://github.com/Phaazoid/Godoiosis/issues/1271) (open: marked tiles struck at the end of the turn). *(Since [#1660](https://github.com/Phaazoid/Godoiosis/issues/1660), 2026-11-11: Rain, Heavy Rain and Thunderstorm strike every tile's ground with WATER at each round's end, through the terrain reactions, so a fire is doused into steam and quicklime slakes. "Burning extinguishes" is built, at the round's end rather than over time; Light Rain strikes nothing. `WeatherRules.ground`, tuned on Project → Weather.)*
>
> **[#1285](https://github.com/Phaazoid/Godoiosis/issues/1285) (2026-10-09):** Mist, Fog and Thick Fog exist as LOOKS with no rule at all -- the Fog / Mist row above (less vision and cohesion range) is unbuilt, and thick fog may swallow a unit visually before any sight rule backs it (dev: *"Full look, rules later"*).
>
> **[#1298](https://github.com/Phaazoid/Godoiosis/issues/1298) (2026-10-10):** The ★ Aetheric Storm / Aurora row is built as three LOOKS with no rule at all -- Faint Aurora, Aurora and Aetheric Storm: glowing curtains on the ground, an aurora light, rising motes, and for the storm the thunderstorm's off-board strike with an AETHER corona. The row's rule (a boosted aura, free AETHER Conduction) is unbuilt and waits on the alchemy layer (dev: *"Looks only"*). *(The per-board air reading such a rule could ride exists since 2026-10-16, [#1324](https://github.com/Phaazoid/Godoiosis/issues/1324); ball lightning is built too, looks only: [#1308](https://github.com/Phaazoid/Godoiosis/issues/1308), 2026-12-26.)* How it looks is [presentation-effects.md](presentation-effects.md) → *Weather: aurora*.
>
> **[#1302](https://github.com/Phaazoid/Godoiosis/issues/1302) (2026-10-10):** The Sandstorm / Ashfall row is built as six LOOKS with no rule at all -- Dust, Sandstorm and Dust Wall, and Light Ashfall, Ashfall and Ash Storm: blowing grit and dust clouds that follow the board's wind, sand and soot on the ground, falling ash and rising embers. The row's rules (less sight, slow going, abrasion on the unsheltered) are unbuilt (dev: *"Looks only"*). How they look is [presentation-effects.md](presentation-effects.md) → *Weather: sand and ash*.
>
> **[#1286](https://github.com/Phaazoid/Godoiosis/issues/1286) (2026-10-10):** The wind exists as a LOOK with no rule at all, and as a second board axis rather than a row of this table: a board names a strength (Calm, Breeze, Strong Wind, Gale) and a direction beside its weather, and every weather, gas cloud and plant drifts with it. The Tempest / High Winds row above (shoving units, dispersing atmospheres) and the Doldrums row are unbuilt (an AIR hit clearing gas is built by #1335, and one that shoves blowing it by #1332; the wind moves no gas); a Gale is the Tempest's look before its rule (dev: *"Looks only, rules later"*). *(Since [#1660](https://github.com/Phaazoid/Godoiosis/issues/1660), 2026-11-12, the wind has two rules, each strength's `WindRules` file: gas drifts downwind a set number of tiles each round, and a shove going with the wind goes that many tiles further, one against it that many shorter. Neither is the Tempest row: no wind SHOVES a unit that nothing hit, and none disperses gas, it carries it. Those, and the Doldrums, stay unbuilt.)*
>
> **[#1269](https://github.com/Phaazoid/Godoiosis/issues/1269) (2026-10-09):** Light Snow, Snow and Blizzard exist as LOOKS with no rule at all -- the Blizzard row above (Chill accrual, freezing, ice bridges, weak fire) is unbuilt. Snow settling on units and their frost breath are drawn before any Chilled rule backs them (dev: *"Full look, rules later"*). *(Since [#1660](https://github.com/Phaazoid/Godoiosis/issues/1660), 2026-11-11: Snow strikes every tile's ground with ICE from the end of round 3 and Blizzard from the first, so water freezes into ice bridges *(since [#1701](https://github.com/Phaazoid/Godoiosis/issues/1701), 2026-12-06, all three snows from before turn one: any snow means the water is already ice when a mission starts)*; a Blizzard chills a unit at the end of its own turn (dev: *"Blizzard should chill, and rain should soak"*). Chill ACCRUAL toward frozen and weak fire are still unbuilt.)*

**Integration hooks:**
- **Asymmetry as identity:** rain favors the mechanist's shock; aetheric storms favor the alchemist; heat punishes boilers. A location can tilt the alchemist↔mechanist balance.
- **Terrain coupling:** rain fills low ground → water tiles; drought dries rivers; cold freezes them; wind walks fire across a field.
- **⚗ Dynamic weather:** a front rolls in on a telegraphed schedule (storm arrives turn 5) — a *temporal* axis to plan around; the map's meta shifts mid-fight.
- **⚗ Induced weather:** a powerful alchemist (or the Council) *summons* localized weather — an aetheric storm as a boss phase; or a player ultimate that calls rain to arm a shock plan.
- **Dramaturgy:** weather escalates with the story beat — the final clash under a breaking aetheric storm.

*Open thread for the dev:* you mentioned planned Iosis locations — naming a few would let us tailor weather identities to them (e.g. which is the rain-soaked foundry, which is the aetheric high-temple, which is the smog-choked undercity) instead of designing weather in the abstract. *(Answered in draft: [level-concepts.md](level-concepts.md) → Cross-cutting notes, "Weather = location identity".)*

---

## Boss concepts that turn the system on the player

### ★ The Council of Paracelsus
Peak alchemists — named for the father of the Tria Prima. The dread mechanic, built from the player's own toys:
- **They squad at extreme range.** Their cohesion (COH) range is enormous, so they never need to cluster — defeating the normal "shatter their formation" answer. They feel omnipresent.
- **They assemble the Magnum Opus across the battlefield** via AETHER Conduction: Nigredo → Albedo → Citrinitas → Rubedo on a chosen player unit, threatening **Transmutation** (removal). 
- **But it's telegraphed (Law #2 / Axiom 2):** the ritual visibly builds, stage by stage, over several turns. The player disrupts it — break line-of-sight, kill or displace a council member, **Aether-cleanse a stage off the victim**, or interrupt before Rubedo. The scariest thing in the game is something done *to* you that you can see coming and must race to stop.
- ⚗ Flavor: each councillor embodies a principle (Sulfur / Mercury / Salt) or an Opus color — kill order and which stage they own becomes the puzzle.

(Other boss seeds: an **Exact-Lethal** machine that forces Crisis Mode — see [will-and-death.md](will-and-death.md); *Crisis is an equipped ability since #158, firing only for a unit armed with it and not Wounded (#1174), so it is forced only on units that carry it*; an **Intimidator** that drains Will at range, moot since #1174 retired Will.)

---

## Naming bench — the synthesized-force element

VRIL's concept is a keeper; the name has to go. Working pick **Telesma**; alternates:
- **★ Telesma** — the Emerald Tablet's word for the consummated power/force ("its *telesma* is here entire"); the root of *talisman*. Deeply alchemical, no baggage.
- **Impetus** — the medieval/scholastic theory of motion (the force that *sustains* movement). Most legible.
- **Pneuma** — Stoic vital breath / active principle; bridges to steampunk *pneumatics*. Double meaning.
- **Vis Viva** — Leibniz's "living force," the historical ancestor of kinetic energy. Literally "force of motion."

---

## Shortlist to prototype first

Connects to [elemental-system.md](elemental-system.md) §First build target:
1. ~~**WET → SHOCK → Electrocuted**~~ (the spine validator) — **BUILT 2026-06-19 (#28).**
2. ~~**CONDUCTIVE chain**~~ (stacking + AoE arc → the signature squad combo) — **BUILT 2026-09-10 ([#884](https://github.com/Phaazoid/Godoiosis/issues/884))**, and *without* a CONDUCTIVE state: the conductor is water or a wet body, which is the same chain with one fewer thing to author. Both spine validators are now real, so the next unbuilt one on this list is (3).
3. **OILED → FIRE → Conflagration** (non-consume + state-applies-state).
4. **CHILLED → FROZEN → Shatter** (multi-beat control + the EARTH line).
5. ~~**GROUNDED nullifier**~~ (counterplay reads through the resolver/preview) — **BUILT as an ability, not a state** (#89 2026-07-25, #90 2026-07-29): Shock Insulation erases SHOCK from any hit on its holder, so no shock reaction fires and the queue shows none; the damage still lands and DEF answers it (#424).

Cross-refs: [elemental-system.md](elemental-system.md) (the architecture this feeds), [progression.md](progression.md) (mechanist/alchemist, prosthesis & metals), [squad-system.md](squad-system.md) (counters + ordering the combos ride on), [will-and-death.md](will-and-death.md) (rescue, Wounded and Crisis; boss seeds — the Will-cost revive went with Will, #1174).
