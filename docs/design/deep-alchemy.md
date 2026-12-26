# Deep Alchemy

**Status**: Brainstorm, proposal by c3potheds@, based on recollections of various conversations with Phaazoid@ over the years and notes taken during and between those conversations.

This document proposes a refinement to and evolution of elemental systems, interactions, and alchemy described in [alchemy-kit.md], [elemental-interactions.md], and [elemental-system.md].

## Philosophy

The underlying principles motivating this system are:

1. There is **order** to the world. The physical, material properties of the world of Iosis are, underneath everything, a deterministic, well-ordered system, devoid of randomness and mystery. This is thematically resonant with other documentation that calls for determinism in the game more broadly, and potentially philosophically resonant with the story and themes.
  - **The law of equivalent exchange** holds that no elemental matter is created or destroyed, only composed and decomposed. Transmutations and reactions, like real-world chemical equations, must balance the input and output ingredients.
  - We do not necessarily aspire to have a fully consistent theory of physics that would describe the mundane world as holistically as modern science, but we do want to explain the game's systems.
2. The player may not know the underlying order, but that order is **discoverable** through experimentation and familiarity with the game's systems. We should not front-load the full theory of alchemy to hapless new players, but tantalize them with its mysteries and the prospect of learning more powerful or useful combinations and applications.
  - The player may experiment with combinations of runes to discover new effects. This might be best done between missions, or the game might inspire the player to try combinations they hadn't thought of by showing NPC units using novel transmutations as the game progresses.
  - Implicitly encourage community between players; players seeking to discover more about the depths of the systems may seek out wikis, YouTube videos, streamers, forums, etc., or be motivated to contribute to such media when they discover things for themselves.
3. It **adds up to normality**. The systems should end up being reasonably intuitive to those familiar with sword-and-sorcery worlds with elemental magic, though people with prior knowledge of ideas from chemistry, alchemy, or Hermetic mysticism might have inspiration for where to explore the systems and discover its hidden depths.
  - The basic attack transmutations may look like a good old fashioned fireball spell. The player should be able to engage with the game comfortably without having to fully uncover the theory of alchemy.
  - Natural and familiar systems, from the water cycle to the physics of fire, should be representable in Iosis alchemy, though more complicated chemistry, metallurgy, and physics may diverge between the real world and the fictional Iosis world.
  - The alchemical systems should fit neatly into the turn-based game world.

## Theory of matter

In Iosis, all matter is composed of five elements:

- Earth (`E`)
- Water (`W`)
- Air (`A`)
- Fire (`F`)
- Aether (`Q`)
  - (the "Q" stands for _quintessence_)

In addition, all of these elements are descended from a "_prima materia_" called **alkahest**, which plays a major role in the story, but is at the start of the game unknown to the player characters.

## Alchemical formulae

All substances are composed of these elements, which are expressible as formulae like `AE`. 

Write the formula for a substance as a string in the regular language `([QFAWE][0-9]*)+`. By convention, formulae will be written in _alchemical order_, `Q < F < A < W < E`. For now, assume there is no internal structure of molecules, besides the constituent parts.

Some more complicated formulae can be written, rather than in alchemical order, as a `*`-separated composition of simpler formulae to clearly show the component parts. For example, a metal like silver is understood as metal + sulfur + mercury, and can be written as `QE * FE * WE` instead of the alchemical order `QFWE3`.

### Theory of reactions

Reactions are formulae written as `{inputs} -> {outputs}`.

The inputs and outputs are written as the sum of components delimited by a `+` operator, and with optional numerical coefficients as prefixes to formulae for substances expressing the proportions that participate in the reaction.

For example, a simple reaction of free elemental water into mundane diatomic water is `2W -> W2`. This formula means "two water atoms form into a diatomic `W2`.

By convention, the components on both sides of the equation are listed in lexical alchemical order. If there are multiple inputs or outputs, they are
arranged with the "lightest" first and "heaviest" last.

**Immediate** reactions resolve right away. Any input ingredients that satisfy the transmutation in the game are exhausted.
**Slow** reactions occur at the end of a player's turn. They can be scaled by
a coefficient that determines the rate that ingredients are consumed. For example, a "rusting" reaction that slowly oxidizes a metal may progress bit by bit as a metal item is exposed to "vital air" (oxygen), but not all at once at the end of a turn, just progress by a little bit.

#### Natural reactions

The game world of Iosis is represented as a grid and time progresses in "turns".

Every atomic substance (`Q`, `F`, `A`, `W`, `E`) reacts immediately with any other atomic substance to create a diatomic substance. Because of this, one never encounters natural atomic matter, except for the elemental "Fire" representing heat from the sun, which provides most of the free energy to the world's natural cycles.

- `A + A -> A2`
- `A + W -> AW`
- etc

The _water cycle_ can be modelled with:

- **Evaporation**: `F + A2 + W2 -> 2AW + F` (heat + air + water -> vapor + heat)
  - Ambient heat and air turn liquid water into water vapor
- **Condensation**: `Q + AW -> QAW` (cold + vapor -> cloud)
  - Aether exists at higher concentrations in the upper atmosphere, and reacts with vapor to make a "cloud" substance
- **Precipitation**: `2QAW -> 2QW + A2` (cloud -> ice + air)
  - Clouds at high enough concentrations will induce precipitation of ice crystals, which fall as snowflakes
- **Melting**: `2QW + F -> Q2 + F + W2` (ice + heat -> essence + heat + water)
  - The process of melting ice produces trace amounts of "essence", which has a healing effect. In-lore, this explains a modest healing effect of ice packs, and in-game ice packs can be used as a salve, but doing so consumes and melts the ice
  - Snowflakes typically melt before hitting the ground and arrive as raindrops

#### Transmutations

An alchemist, performing a transmutation, channels alkahest captured in runestone into inducing an artificial reaction.

Runes are geometrical patterns carved into runestone; the hand-wavey in-universe game logic is that the geometries of the runes harmonize and resonate with the structure of an element or some substantial operation, and can be composed to produce various effects.

Each element has a corresponding rune and is written as that element's formula. Elemental runes can be combined to match more complicated substances.

By themselves, these formula runes do nothing. They must be composed with _action_ runes to induce effects on the world. In lore, the action rune affects the world in an area circumscribed by a transmutation circle, drawn from runestone to conduct alkahest.

`Break` composes with two formula runes and, when triggered, decomposes the substance that the combined formula matches into the two components.

A simple example: `Break(F, A)` would induce the transmutation `FA -> F + A`, breaking vital air into elemental fire and elemental air. This specific transmutation is frequently used as parts of fire attacks, because of the aftereffects from the natural reaction `2F -> F2` which creates diatomic fire, the substance of flame. This substance in turn has the effect of applying fire damage to any units or otherwise susceptible objects it comes into contact with, before dispelling, dissolved as elemental fire that radiates as heat.

`Bind` composes with two formula runes and, when triggered, artificially fuses the substances, if present in the area affected by the transmutation, into the composed formula.

A simple example: `Bind(FW, FW)` would take steam (`FW`) which normally doesn't naturally react with itself, and fuse it into `F2W2`, an unstable substance that would naturally decompose into more stable substances like `F2` (flame), `FW` (back to steam), and `W2` (water). This transmutation would not be very useful; it would create a substance that would decay immediately back into steam, momentarily creating flame (which can inflict fire damage) and water (which would make objects it comes into contact with "wet"), but otherwise mostly ending up reconstituting as steam as the natural `F2 + W2 -> 2FW` reaction that turns fire and water into steam is applied. Many possible formulae are like this, creating unnatural substances that immediately break down, but this can be exploited by savvy players that figure out the alchemy system.

In addition to `Break` and `Bind` runes, alchemists can use `Push` and `Pull` runes to apply physical forces to substances. `Push` and `Pull` runes compose with one formula rune and exert a directional force on any substance matching that formula inside the transmutation circle.

A common use of `Push` is `Push(A2)`, which moves all the air in the target tile away from the transmutation circle. The moving air carries along sufficiently light units (based on unit weight and strength of the `Push` transmutation). *(As built, [#1637](https://github.com/Phaazoid/Godoiosis/issues/1637), 2026-11-09: how far a carving carries stays authored on the carving, and the Attack Editor flags one that shoves without pushing the air: see "Verbs never move geometry" under Phase 2.)*

A common use of `Pull` is to concentrate material in order to follow up with a `Break` or `Bind` to induce a stronger reaction. For example, not much vital air `FA` is converted if `Break(F, A)` is applied alone, but if first `FA` is also gathered from surrounding tiles into the area of the circle with a `Pull(FA)` rune, there is more material available to convert into `F2` to produce the intended fire effects; if you also include a `Bind(F, F)` rune, you can induce complete combustion, converting all of the elemental `F` into `F2` rather than relying on natural reactions which would also create some `FA` or other byproducts.

A progression to illustrate how more complex runes can get progressively more
effective:
- `Break(F, A)`: `FA -> F + A`. Breaks vital air into elemental fire and air.
  - Immediate natural reactions follow:
    - `F + A -> FA`: fuses elemental fire and air back into vital air (oxygen)
    - `F + F -> F2`: fuses elemental fire into flame, inflicting damage
    - `A + A -> A2`: fuses elemental air into inert ("dephlogisticated") air
    - Some `F` radiates away
  - Effects applied:
    - `F2` flame substance damages susceptible objects/entities it comes into contact with, then decays into radiating `F`
  - Result: incomplete combustion, minor fire damage on target tile.
- `Pull(FA) + Break(F, A)`: `FA -> F + A`. Concentrates vital air from a target tile into the circle before applying the transmutation above.
  - Reactions proceed as above, but with more available substance
  - Effects applied:
    - As above, but vital air pulled from neighboring tile is added to the reaction, increasing the concentration of the reactants
  - Result: approximately twice as much flame and twice as much fire damage
- `Pull(FA) + Break(F, A) + Bind(F, F)`: `FA -> F + A, 2F -> F2`. Concentrates vital air from a target tile into a circle, and completely combusts it into flame
  - Reactions proceed as above, but the `2F -> F2` reaction cuts in before the natural reactions that would create the undesired `FA` byproducts
  - Result: creates twice as much flame as the previous reaction.

A transmutation circle can be drawn on:
- the ground and triggered by an alchemist on an adjacent tile
- a staff that applies a weaker form of the effect on an adjacent tile, but is more directed and easier to use

### Compounds

Not all substances are "molecules" of bonded elemental atoms. Some consist of one molecular substance "dissolved" into another, i.e. a _compound_. In Iosis alchemy, many molecules are too complicated for an alchemist's aura to match the full structure, even if the alchemist could deduce the exact correct formula of the substance. But some substances, though complex, are actually compounds of simpler substances that alchemists _can_ manipulate more readily.

Solids dissolved in water, mixtures of different types of air, alloys of metals, impurities in crystals, etc, are all described by compounds. Substances that compose a compound are separated by `+` when written as formulae.

Substances can be hard-coded in the game engine to be _solvents_ for specific _solutes_. Dissolved compounds can be formed as a result of natural reactions, if such reactions exist in the game code, but they can also be artificially induced by alchemists with a `Push` transmutation or reversed with a `Pull` transmutation.

NOTE: we may consider adding a new pair of transmutations `Infuse` and `Extract` to manipulate compounds if it's confusing to reuse `Push` and `Pull` for these.

Examples of dissolved substances that can be extracted with `Pull`:

- Crystals as accessible "materia" for elements
  - A **ruby** is elemental fire (`F`) dissolved in corundum (`Q3AE`). Any alchemist can easily extract the fire from the "materia" of a ruby crystal with `Pull(F)`, which requires no affinity because of the intrinsic alkahest in the runestone "wildcard matching" the single element `F`. The natural `2F -> F2` reaction then produces flame (`F2`) as a side effect.
  - An alchemist can also infuse corundum with elemental fire with a `Push` transmutation; if such a transmutation is paired with a `Break(F, F)` transmutation, the full transmutation, easily usable by any alchemist with two Fire aura points, can use a defensive action that negates an effect that would otherwise produce flame on their tile and instead infuse a ruby that can be later used as materia
- The atmosphere over a tile is typically composed primarily of inert air `A2`, vital air `FA`, and trace impurities from e.g. smoke (`AE`) or water vapor `AW`.
  - Alchemists can concentrate water vapor with `Pull(AW)`, then accelerate precipitation with `Break(A, W)` which induces natural reactions including `2W -> W2` to create liquid water. Such a transmutation would require at least a level 3 alchemist with 2 aura points in either water or air, and 1 aura point in the other; being able to precipitate water out of the air at decent concentrations is a skill limited to intermediate-level alchemists.
- Alloys like **steel** might be composed of a metal like iron (`QF2E3`) and "ash" (carbon)

### Diatomic matter

Unlike many simpler elemental magic systems, we stipulate in Iosis that atomic matter is rare in nature. The water you see in rivers and lakes, in rain and mist, is actually a *diatomic* substance with the formula `W2`.

- `Q2`: **Essence**
  - Unstable unless fused with another element; all crystal substances contain this
  - Alchemists can easily use transmutations to pick off `Q2` from crystals to temporarily create high concentrations
  - Reacts with biological matter to accelerate healing
- `QF`: **Lightning**.
  - Conducted by _conductive_ substances like water and metals
  - Applies _shock_ damage to entities
- `QA`: **Thunder**
  - Generated by lightning reacting through air by the natural reaction `QF + A2 -> QA + FA`
  - Deals minor damage in high concentrations, may have other sonic effects.
  - Broader theory suggests that all atmospheric sound is mediated by an alchemical "thunder" substance, via small quantities of `Q` being "knocked away" or "circulated" by physical impacts or vibrations. `Q` is broadly associated with "vibrations" and is a natural fit for an alchemical theory of sound.
- `QW`: **Ice**
  - Freezes with a reaction `2Q + W2 -> 2QW`
  - Source of aether with `Break(Q, W)`
  - Inflicts frost damage as a projectile
  - Can be created from standing water with a source of aether `Break(W, W) + Bind(Q, W)`
- `QE`: **Metal**
  - Unstable at room temperature/pressure unless fused with other substances; all metals contain this
- `F2`: **Flame**
  - Source of burning damage
  - Many natural reactions involve `F2` as an ingredient, and may produce more `F2` if "exothermic"
- `FA`: **Vital air**
  - Typically around 20% of the atmosphere
  - Replenishes stamina (if we have a stamina system)
  - `Push(FA)` is weaker than `Push(A2)` because of lower concentration, but still can work as a way to push units
- `FW`: **Steam**
  - Deals scalding damage in sufficiently high concentrations
  - Created in steam-powered weapons and machines
  - Transmutations that remove steam can interfere with weapon/machine functionality
  - Transmutations that increase or accelerate the formation of steam can increase weapon/machine functionality
- `FE`: **Sulfur**
  - Most convenient materia for powerful flame transmutations because it concentrates `F` in a way that can easily be broken off with `Break(F, E)`, with higher concentrations than available in vital air alone
  - Very combustible, reacts naturally with `F2 + FE + FA -> 2F2 + AE` (burning completely) in the presence of flame.
- `A2`: **Inert air**
  - Typically around 80% of the atmosphere
  - Compare to nitrogen
  - Does not feed fire
- `AW`: **Vapor**
  - Gas form of water
- `AE`: **Ash** (think **carbon**)
  - Typical byproduct of burning reactions
  - Alloys with iron to make steel
- `W2`: **Water**
  - Liquid form of water
- `WE`: **Mercury**
  - Caustic as a projectile
  - Easy source of elemental water for water alchemists (`Break(W, E)`)
- `E2`: **Salt**
  - Concentrated earth, useful in a pinch
  - Easy to push as a projectile for earth alchemists
  - Dissolves naturally in water

### Metals

Elementary metals are combinations of metal + one element
- `Q2E`: **Antimony** (`QE * Q`)
- `QFE`: **Arsenic** (`QE * F`)
- `QWE`: **Zinc** (`QE * W`)
- `QAE`: **Aluminum** (`QE * A`)
- `QE2`: **Silicon** (`QE * E`)

Seven planetary metals are composed of different mixtures of sulfur, mercury, salt, and metal.
- **Silver**: `QFWE3`
  - `QE * FE * WE` (metal + sulfur + mercury)
  - corresponding with the Moon ☽ or ☾
- **Gold**: `Q2FWE4`
  - `QE * QE * FE * WE` (2 metal + sulfur + mercury)
  - corresponding with the Sun ☉ 🜚 ☼
- **Quicksilver**,
  - `QE * WE * WE` (metal + 2 mercury)
  - corresponding with Mercury ☿
  - can't be forged into weapons or armor (because it's liquid)
  - note that unlike real life, "quicksilver" is a different substance from mercury, which is, in Iosis, a similar but more base substance that is primarily used as materia to access elemental water or earth with a simple `Break(W, E)` transmutation 
- **Copper**: `QFE4`
  - `QE * E2 * FE` (metal + salt + sulfur)
  - corresponding with Venus ♀
- **Iron**: `QF2E3`
  - `QE * FE * FE` (metal + 2 sulfur)
  - corresponding with Mars ♂
  - powerful attacks and defense in weapons or armor, but vulnerable to shock and rusting (particularly vitriol, but could even rust in the presence of concentrated vital air)
- **Tin**: `QWE4`
  - `QE * E2 * WE` (metal + salt + mercury)
  - corresponding with Jupiter ♃
  - light but brittle when used in weapons or armor
- **Lead**: `QE5`
  - `QE * E2 * E2` (metal + salt + salt)
  - corresponding with Saturn ♄
  - heavy but shock-resistant when used in weapons or armor

Bonus: to transmute lead into gold, you'd need to add 1 `Q`, 1 `F`, 1 `W`, and remove 1 `E`.

```
Melanosis: Break(QE4, E)  // blackening
Leucosis: Bind(QE4, W)  // whitening
Xanthosis: Bind(QWE4, Q)  // yellowing
Iosis: Bind(Q2WE4, F)  // reddening
```

It could be fun if this is used as a red herring in-game for a philosopher's stone formula. But to cast that many complex transmutations requires many elite alchemists.

In-game and in-lore, such transmutations are hard or impossible to pull off, because the alchemist performing the transmutation must have enough elemental "aura" to match the full formulae for those metals (minus one "wildcard" matched by the runestone's intrinsic alkahest). It takes a "level 5" alchemist to perform the fake melanosis and leucosis, a "level 6" for fake xanthosis, and a "level 7" for fake iosis.

We could also suggest that the expenditure of runestone in order to perform the transmutation is not cost-effective for the amount of gold produced; the quest for the Philosopher's Stone is for a raw source of alkahest that would make the transmutations cost-effective.

In addition to the seven planetary metals, we can say that **platinum** is metal + sulfur + mercury + salt, a more perfect balance of the "tria prima" (sulfur, mercury, salt; `FE`, `WE`, `EE`). 

### Crystals

- `Q3AE`: **Corundum**
  - `Q2 * QAE` (essence + aluminum)
  - Easily dissolves atomic fire to make **ruby** or water to make **sapphire**
- `Q3FAE2`: **Quartz**
  - `Q2 * QFAE2` (essence + silica)
  - Dissolves water vapor (`AW`) to make **opal**
- `Q2AE`: **Diamond**
  - `Q2 * AE` (essence + carbon)
  - Dissolves essence (`Q2`) to make **pink diamond**, ice (`QW`) to make **blue diamond**, lightning (`QF`) to make **yellow diamond**
  - Pink diamonds are useful materia for healing
  - Blue diamonds can be used to conjure ice
  - Yellow diamonds can be used to conjure lightning

We may find inspiration for other crystals that can dissolve other useful substances as a way to "magically" store them for use in transmutations in ways that wouldn't work in real life (alchemists use `Push` transmutations to force the infusion; the dissolution reactions are not natural).

### Other substances

Some miscellaneous substances that might be worth including, because they have some alchemical significance, gameplay potential, or thematic resonance.

- `QFAE2`: **silica**
  - `QE2 + FA`: silicon + vital air
  - Fused with essence (`Q2`) to make quartz
  - Material that glass is made of
- `QF4E5`: **fool's gold**
  - iron + 2 sulfur
- **niter** (formula TBD)
  - materia that can be used to produce air blasts with a low-level transmutation?
  - niter + sulfur + carbon = gunpowder?
- **calcium** (formula TBD, my previous notes have `WE2`)
  - found in minerals in various terrain types
  - could be a source of mercury via `Break(WE, E)`, a level 2 transmutation
- **caustic soda** (formula TBD, my previous notes have `W2E`)
  - purifies water?
  - absorbs moisture/removes "wet" effect?
  - applies corrosion damage?
- **sodium** (formula TBD, my previous notes have `F2E`)
  - powerful source of flame with `Break(F2, E)`, similar to sulfur
  - source of sulfur with `Break(FE, F)`
  - source of heat with `Break(F, FE)`
  - reacts with chlorine (`F2A`) in natural reaction `2F2A + 2F2E -> 4F2 + A2 + E2`, with `4F2` being a particularly violent flame and `E2` being salt (lol)
- **chlorine** (`F2A` to make sodium + chlorine reaction balance?)
  - extremely caustic
  - possibly a war crime
  - possibly downgrades Fable to Opus at the mere mention
- **oil** (`FAWE`?)
  - Burns exothermically, should balance to intuitive byproducts
  - Level 3 alchemists could extract elemental `F`, `A`, `W`, or `E` from it easily with a `Break` transmutation (e.g. `Break(F, AWE)`)
  - Units covered in it are vulnerable to flame and resist "wet" effect

## Metallurgy

Many weapons, armor, and other items are made of metals with alchemical formulae. Transmutations over the tiles that contain these items can affect the weapons or armor themselves.

Most weapons are not made purely of one of the planetary metals, but rather of alloys. In the game, alloys are compounds of a metal and other substances; for example:

- **steel** is an alloy of iron and carbon: `QE*FE*FE + AE`
- **bronze** is an alloy of copper and tin: `QE*E2*FE + QE*E2*WE`
- **pewter** is an alloy of tin and antimony: `QE*E2*WE + Q2E`
- **brass** is an alloy of copper and zinc: `QE*E2*FE + QWE`

## Transmutation library

The runes that perform transmutations are attached to tools. The tool determines the range of effect.

- A rune by itself affects the tile that the caster is in, with range (0, 0)
- A rune attached to a basic staff has a range (0, 1), with the caster able to choose whether to cast on its own tile or an adjacent tile
- A rune attached to a "spitter" has a range (1, 1) and an area of effect determined by the nozzle type or possibly other factors
- Idea: powdered runestone can be placed freely on the ground to make custom shapes for "traps" where a transmutation can be set off on the whole area covered by the powdered runestone

### Example transmutations

No names, effects, or formulae should be considered final, but I offer these as a source of inspiration for how the building blocks could compose into a progression of explorable, exploitable transmutations.

**Cooler**: `Extract(Q)`
- Level 0 (no aura required)
- Requires materia that has dissolved elemental aether (TBD)
- Cools the tile by repelling free `F`?
- If in the presence of water, may induce the reaction `2Q + W2 -> 2QW` to make ice

**Spark staff**: `Extract(F)`
- Level 0 (no aura required)
- Requires materia that has dissolved elemental fire, such as a ruby
- Induces the reaction `2F -> F2`, which on the target tile inflicts burning damage

**Exhale**: `Extract(A)`
- Level 0 (no aura required)
- Requires materia that has dissolved elemental air
- Induces the reaction `2A -> A2`, creating inert air
- If in the presence of heat, creates vital air `F + A -> FA`; can be used to reduce overwhelming heat

**Aqua staff**: `Extract(W)`
- Level 0 (no aura required)
- Requires materia that has dissolved elemental water
- Induces the reaction `2W -> W2`, creating liquid water
- Applies the "wet" effect to target tile

**Salt shaker**: `Extract(E)`
- Level 0 (no aura required)
- Requires materia that has dissolved elemental earth
- Induces the reaction `2E -> E2`, creating salt

**Phlogisticator staff**: `Break(F, A)`
- Level 1 (1 fire or 1 air)
- Consumes vital air in the atmosphere of the target tile (which is almost always available)
- Induces the reaction `2F -> F2`, but also `F + A -> FA`, as well as the useless `2A -> A2`, leading to "incomplete combustion" but still some flame
- Range (0, 1) (but the user would rarely select one's own tile as the target)

**Air push staff**: `Push(A2)`
- Level 1 (1 air)
- Pushes inert air in the atmosphere of the target tile
- Sufficiently light entities, including units, are carried along, moved one tile away as a side effect

**Deep breath**: `Pull(FA)`
- Level 1 (1 air or 1 fire)
- Concentrates vital air from the target tile onto the caster, increasing vital air concentration and boosting stamina (NOTE: stamina system not yet confirmed)

**Splash**: `Push(W2)`
- Level 1 (1 water)
- Pushes water in the target tile away from the caster.
- If target tile is shallow water, it may expose dry ground for the duration of the transmutation (though it will equilibrate back into shallow water at the end of the transmutation)
- The water that is pushed will apply the "wet" effect to anything dry in the destination tile

**Cold heal**: `Bind(Q, Q)`
- Level 1 (1 aether)
- Heals unit in target tile by creating salvific "essence"
- More effective on cold tiles, which radiate elemental `Q`

**Temperature Shock**: `Bind(Q, F)`
- Level 1 (1 aether or 1 fire)
- Conjures lightning on a tile that is affected by heat and cold at the same time
- Niche transmutation that is weak in most circumstances, but can be powerful if applied if e.g. applied on a tile with recent concentrated heat right after a fire transmutation on ice

**Salt blast**: `Push(E2)`
- Level 1 (1 earth)
- Salt is a cheap, abundant materia that can be used as ammunition for a basic transmutation that launches a projectile

**Spark launcher staff**: `Extract(F) + Push(F)`
- Level 1 (1 fire)
- Requires materia that has dissolved elemental fire, such as a ruby
- Range (0, 1), with target AOE extended by one

**Brimstone heat**: `Break(F, E)`
- Level 1 (1 fire or 1 earth)
- Requires sulfur
- Produces flame (`F2`) as a side effect from concentrated free `F`, and leaves behind salt (`E2`)

**Dispel fire**: `Break(F, F)`
- Level 1 (1 fire)
- Turns flame into raw heat (which dissipates)
- Can be used as a defensive move to block flame, though heat damage may still occur if sufficiently intense

**Flame retardant**: `Bind(A, FA)`
- Level 2 (2 air or 1 fire + 1 air)
- Turns free oxygen into ozone, quenching reactions that relied on it (particularly burning reactions)
- Requires elemental air, which may be sourced from niter or other materia

**Steam boost staff**: `Push(FW)`
- Level 1 (1 fire or 1 water)
- Increases attack power of steam-powered weapons (e.g. chainswords, drills) on target tile for turn

**Steam reduction staff**: `Pull(FW)`
- Level 1 (1 fire or 1 water)
- Decreases attack power of steam-powered weapons on target tile for turn

**Flame launcher staff**: `Extract(F) + Push(F2)`
- Level 2 (2 fire)
- Requires materia that has dissolved elemental fire, such as a ruby
- Pushes the flame, which increases damage modestly and extends reach by 1

**Fireball staff**: `Break(F, A) + Push(F2)`
- Level 3 (3 fire, or 2 fire + 1 air)
- Consumes vital air in the atmosphere of the target tile (which is almost always available)
- As above, induces `2F -> F2` and `F + A -> FA`, as well as `2A -> A2`, but pushes the `F2` one tile away, increasing the damage modestly and reach by 1

**Twister**: `Push(A2) + Pull(A2)`
- Level 3 (3 air)
- Creates a vortex on the target tile, dealing slash damage

**Fire twister**: `Push(F2) + Pull(F2)`
- Level 3 (3 fire)
- Turns any flame on a tile into a fire vortex, amplifying burn damage

**Brimstone flame**: `Break(F, E) + Bind(F, F)`
- Level 3 (3 fire or 2 fire + 1 earth)
- Induces powerful complete combustion, inflicting burn damage on target tile
- Sulfur concentrates `F` much more than free vital air and so can be used to create more powerful flames

**Long flame**: `Break(F, A) + Push(F2) + Push(F2)`
- Level 5 (5 fire or 4 fire + 1 air)
- Pushes flame _twice as hard_ as one `Push(F2)`, extending reach by 2

**Fireball**: `Break(F, A) + Bind(F, F) + Push(F2)`
- Level 5 (5 fire or 4 fire + 1 air)
- Consumes vital air in the atmosphere of the target tile, induces perfect combustion, and increases damage modestly and reach by 1

**Greater fireball**: `Pull(FA) + Break(F, A) + Bind(F, F) + Push(F2)`
- Level 7 (6 fire + 1 air or 5 fire + 2 air)
- Increases vital air concentration before breaking it apart and binding the elemental fire into flame and pushing it

## Questions to ponder

### What if you `Bind` two substances into an unnatural substance that doesn't have a name?

Some options:

- Make all unknown substances unstable, breaking down into byproducts in proportion to combinations of their component parts. Could have unpredictable effects, speedrunners rejoice
- Don't allow `Bind` transmutations if output isn't a real substance according to the game. Easy, but restrictive.

### Is aether really == cold?

This seems to work for some transmutations and thematic connections between substances (association of aether with crystals through "essence" substance translates well to crystalizing water into ice) but I'm not sure we've nailed how it fits together yet. The water cycle might be more complex than it needs to be, and there are some major unanswered questions about the implications of free `F` implying heat and free `Q` implying cold.

### How to balance?

We have a lot of knobs that we can tune to adjust game balance:

- We can control the "rate" of natural reactions, including induced reactions from transmutations, by hardcoding some scalar associated with a reaction formula
- We can tune the values for damage calculation (how much damage does "flame" do, or particular projectiles when `Push`ed?)
- We can try to make alchemical formulae calibrated to the difficulty level we want, e.g. keep the most useful basic substances in the "diatomic" realm accessible to level 1 alchemists, and carefully map out what the more complex substances are

### Would there be really broken transmutations that apply directly to people/biological matter/weapons?

My hand-wavey, ill-thought-out response is that most metals and biological substances would have formulae that are too complicated for most alchemists to attempt to `Break` without exceedingly many aura points. A human may be made of mostly carbon `AE` and water `W2`, but we could say that the actual biochemistry involves much more complicated substances; organic molecules are polymer chains and the like and are much too complicated to transmute; diatomic water likewise is turned into more complex molecules (unlike real life) so `Break(W, W)` wouldn't boil you from the inside out.

Alternatively, the more fantasy magic explanation could be that aura or some life force or whatever repels direct transmutation effects and so transmutations only work on non-living matter outside the skin.

### Full physics simulation seems very complex?

We should have hard-coded natural rules for all natural reactions, and a way to specify which ones occur immediately, which ones resolve at the end of an attack (after other transmutation effects resolve), which ones resolve at the end of a skirmish, and which ones resolve at the end of a player's turn.

Fully keeping track of potentially dozens of substances on a full 3D tile map and simulating what is essentially multiple 3D cellular automata, both as battle executes and in action queue as potential moves are planned, does indeed require smart data structures and algorithms. Some substances that permeate most of the board, like air and water, might call for 2D or 3D arrays, while less common substances might need to be stored in sparser data structures.

Effects and interactions should always be _local_, only considering substances in the same tile or adjacent tiles.

### How much info should be shown to the player?

We likely shouldn't frontload the nitty gritty of natural reactions to the player; but we should be smart about how to inform the player about the outcomes of the action queue, as well as end-of-turn effects like fire spread, equilibration of bodies of water/atmosphere, or dispersion of heat.

The player should be able to make do in the game if they understand runes available to them as ordinary sword-and-sorcery "spells" with understandable in-game effects, but the game should encourage exploration of the systems and reward it with hidden depths for players who want to experiment.

### How does the player choose the materia to expend?

Some transmutations, like ones that use `Extract` or `Infuse`, will need to select an item in the inventory. Transmutations that combine this with `Push` or `Bind` etc may also need to select a tile. Should the player choose the inventory item, then the target tile? Should the selection be automatic if only one inventory item is eligible? How do we communicate that there are no items eligible for a transmutation that requires materia? Could there be a way to choose between applying a transmutation to a substance that's part of the tile and applying it to an inventory item?

### How seriously should we take the law of equivalent exchange?

In other words, are we really going to ensure that every aether/fire/air/water/earth atom is accounted for and doesn't get created or destroyed?

My suggestion is to strive for this as much as possible to see how far we can get as an experiment. And then, to the extent that this is technically infeasible or inhibits fun, compromise conservatively. The bounds of the map are a way to excuse the fact that the game board is not a fully closed system, and virtually infinite air and water can enter or leave the "world" through the edge of the map in three dimensions.

I think it would be very cool, technically and thematically, to pull off an elemental magic system that actually obeys "equivalent exchange".

---

## Appendix — reviewer's notes (CLAUDE-AUTHORED)

> **Provenance:** everything above the horizontal rule is 100% human-authored (c3potheds@). This appendix was written by Claude (Fable 5) on 2026-09-16 at the author's request, as prep material for the design review. It records verification results, canon collisions, and exploit classes. It proposes nothing and decides nothing.

### The cost rule verifies against the whole library

The author's rule (stated in review, not yet written into the doc above): **a transmutation's level = the total sigil count across its formula runes, minus one** — the −1 being the runestone's intrinsic alkahest, applied once per transmutation. Audited against every priced example: `Break(F,A)`=1, `Push(A2)`=1, `Pull(FA)`=1, `Bind(Q,Q)`=1, `Bind(A, FA)`=2, Flame launcher=2, calcium=2, the ruby-infusion defense=2, Fireball staff=3, Twister=3, Brimstone flame=3, the `Pull(AW)+Break(A,W)` precipitator=3, Long flame=5, Fireball=5, Greater fireball=7, leucosis/xanthosis/iosis=5/6/7, and the whole `Extract` family=0. All reproduce. Three places failed the audit — all corrected in the cleanup commit that followed, kept on record here because each is exactly what the ReactionLint below would have caught:

1. **Melanosis was off by one under the doc's own notation.** `Break(X, Y)` decomposes the substance `XY`, so lead (`QE5`) → `QE4` is `Break(QE4, E)`; the draft's `Break(QE5, E)` took `QE6` as input. Corrected, melanosis prices at **level 5**, and the "level 6 … melanosis" sentence moved with it.
2. **The sodium–chlorine reaction didn't balance:** the draft's `2F2A + 2F2E -> 8F2 + A2 + E2` had 8 F on the left and 16 on the right; it now reads `4F2`. (A conservation proposal with unbalanced books in it is the best argument for the lint below.)
3. **Oil priced as Break, not Extract.** Oil is written as a molecule (`FAWE`), so pulling one element out is `Break(F, AWE)` = level 3 — exactly the level the bullet assigns — but the verb it named was `Extract`, which prices at 0. The bullet now says Break; whether oil should instead be a *compound* (of what?) is still the author's call.

A fourth erratum surfaced in a later human editing pass and was fixed in the same cleanup: the silver worked example gave the alchemical order of `QE * FE * WE` as `QFWE2` — three E's in that composition, so `QFWE3`. Two notation questions from the audit were then settled in review: element order inside every formula is standardized on `Q < F < A < W < E` (highest to lowest; the stray `EQ`/`EF`/`AF` spellings were inherited from older notes and have been swept), and **Break is commutative** — `Break(F, FE)` = `Break(FE, F)`, same outputs, same natural follow-ups. Separate from argument order is **partition choice**, and the author has confirmed it as an intended feature of the system, not an accident: a rune pair selects a *partition*, and distinct partitions of one substance are distinct transmutations — `Break(F2, E)` and `Break(F, FE)` both take sodium (`F2E`) and emit different products (flame + earth vs fire + sulfur). The carving encodes not just *break sodium* but *break sodium this way*. One knock-on for the prose: with argument order commutative, the doc's twin sodium bullets ("source of sulfur" via `Break(FE, F)`, "source of heat" via `Break(F, FE)`) describe one transmutation twice; the genuinely distinct second option on sodium is `Break(F2, E)`.

### Convergences with existing canon (worth citing in the room)

- **The −1 is already canon.** The shipped channeling model (anchor + wildcards, 2026-08-10) grants every rune a universal +1 of deficit coverage, attributed in-lore to the stone's own alkahest. Same mechanism, same lore justification, independently derived. The two systems disagree **only at one sigil** — which isolates the Rebecca fork exactly (below).
- **Break/Bind ≈ Solve et Coagula ≈ Quickening/Stillness.** [transmutation-model-proposal.md](transmutation-model-proposal.md) declares Stillness/Quickening as the Solve-et-Coagula polarity, and Push already exists as a flourish. Break/Bind can be presented as the substance-level *semantics* of marks that already exist, rather than a rival verb set. *(Superseded 2026-10-11, Phase 2: the verbs replaced the marks outright. Break/Bind are their own pair, and Quicken/Still now act on time only; see What is built.)*
- **The planetary metals table already exists** in [elemental-interactions.md](elemental-interactions.md) (mechanist side), with matching traits — lead shock-resistant, iron rusting. Two authors converged on one table; merge, don't fork.
- **Ice/lightning as aether compounds vs derived tags:** shipped code derives ICE = Water+Stillness and SHOCK = Fire+Quickening (`Flourish.DERIVED`); this doc composes them as `QW`/`QF`. Two answers to one question — though note `QW` ("water fixed by the heavens") and Water+Stillness are nearly the same sentence, so unification is plausible IF Q-as-cold survives, which the doc itself flags as open. Canon Aether = life/spirit/the heavens is [LOCKED] in [alchemy-kit.md](alchemy-kit.md). *(Resolved 2026-10-11, Phase 2: `Flourish.DERIVED` is gone. A hit's element is the substance it delivers read back through `SubstanceMap`, so ice `QW` is ICE and lightning `QF` is SHOCK; aether is the heavens, not cold.)*

### Ratified rulings this proposal touches (the repeal-record list)

The project's culture runs on explicit repeal records; name these rather than contradicting them silently.

1. **The materia law** (#693, [alchemy-kit.md](alchemy-kit.md), ratified 2026-08-29): *materia never gates function — it supercharges it.* The `Extract` family's "requires materia" is a reagent gate. Sanctioned doors: the exotic-reagent exception (#698), or the mechanist-device reframe below.
2. **The anchor / Rebecca rule + the equip gate** (#157, shipped code): Level 0 as proposed relaxes it.
3. **Rune sizing + cost doctrine** (#60): circle cap 3 / capacity 6 is the carvable ceiling, and Alkahest at 5 sigils is *deliberately* uncarvable story silhouette — the level 5–7 transmutations here exceed the ceiling. Cost-derived-from-recipe is canon and this doc's rule satisfies it; the **distribution rule** is the missing half (see spec gaps). *(Phase 2, 2026-10-11: both knobs now count VERBS, 1/2/3 and 1/4/6, and aura demand was the atoms across every argument, depth since #1530 (2026-10-30), the most any one verb works on; see What is built.)* *(The five-sigil guard went with it: three verbs can name all five elements. Alkahest stays uncarvable because it is the prima materia, with no formula a Bind could make, [#1314](https://github.com/Phaazoid/Godoiosis/issues/1314).)*
4. **Effects-first, tools-first** (co-dev ratification 2026-07-11, Stop 5) and *"the fix is not emergence"* ([transmutation-model-proposal.md](transmutation-model-proposal.md)): a full theory of matter first is a decided question being reopened — argue it knowingly, or scope this doc as the authoring-side order *behind* the authored table.
5. **The state layer owns "is this tile on fire"** (Law #4): BURNING/WET/FROZEN/CHILLED are shipped stores. A substance field answering the same questions must declare which representation is authoritative and which is derived.
6. **Axiom 1 — no permanent deletion of player investment** ([elemental-interactions.md](elemental-interactions.md)): rusting weapons via slow reactions is the cut "melt the prosthetic" in slow motion; AMALGAMATED (temporary fouling, never destruction) is the sanctioned shape for metallurgy attacks on gear.
7. **Law #1 — satisfied by the first Bind option, with one nuance each way.** "Breaking down into byproducts in proportion to their component parts" is deterministic as written; just make sure "unpredictable effects" always means *undiscovered*, never *nondeterministic*, and note that "in proportion" implies fractional quantities (see the integer-quantities point below). The second option — refusing Bind on unnamed outputs — collides with doctrine 2 ("every combination does something; no greyed-out slots"), which makes the first option the canon-compatible one.
8. **No leveling** ([progression.md](progression.md)): "level N" as aura-sum shorthand is fine but must be glossed early, or the word alone derails the session.

### The Rebecca fork has a third option

Level-0-for-everyone vs a hard-coded n=0 exception isn't the whole option space. The ratified class asymmetry is *machines burn, alchemists commune*, and the chemical spitter's flask injection (#97) is already the one sanctioned place where consuming materia loads shots. So: **level-0, materia-consuming transmutations are mechanist DEVICES, not channelings.** A spark staff with a ruby cartridge is item-use — no channel occurs, so the anchor is never asked, the Rebecca rule stays intact and exceptionless, and the sigils−1 rule stays universal *as the price of channeling* (the anchor being a precondition on the channeling verb, not a term in the price). One side effect to surface deliberately: Rebecca can pull a trigger. Whether her participating via gadgets is a story feature or breaks the point of her is the dev's call, not a mechanical one.

### Exploit and degeneracy classes

Equivalent exchange conserves atoms, not power; the exploit surface is loops and gradients.

1. **Catalytic value loops.** Freeze (`2Q + W2 -> 2QW`) then melt (`2QW + F -> Q2 + F + W2`) nets `2Q -> Q2` — free aether into healing essence, with fire an unconsumed catalyst. The authored reaction set needs an audit for net-value-positive cycles, and that audit is mechanizable (lint note below).
2. **The map-edge reservoir.** If edges are open, `Pull` at an edge tile is an infinite faucet of whatever the off-map holds. Rule needed: Pull cannot reach off-map, or off-map only equilibrates passively.
3. **Concentrate-then-trigger stalling.** Pull for N turns, Break once: the optimal line on any clockless map becomes "stall and nuke." Wants a per-tile concentration cap or dispersal pressure (dispersal is conservation-legal).
4. **Depletion warfare.** Conservation cuts both ways: a stripped tile stays stripped until something refills it. If absence has effects (suffocation), Pull-spam is a silent kill ignoring HP/DEF; if not, air is free ammo to hoard. Either way depletion is invisible on the board — a UI channel for substance presence/absence is a hard requirement, not polish.
5. **Unnamed-substance batteries.** If unnamed Bind outputs are legal (doctrine 2 says they must be), any that lack an authored decay rule become stable compressed ammo. Every *reachable* substance needs a decay rule or an explicit stability declaration — and reachability is player-composable, so that's the whole formula space, not the named roster.
6. **Cheap Push near hazards.** Shove-into-void is a removal and shove-into-deep-water a drowning under shipped rules, and canon deliberately gates mass-repositioning at ×3-Air / twin-Pull. Level-1 `Push(A2)` undercuts that ladder beside every cliff.
7. **Inventory participation.** The metallurgy section says tile transmutations reach worn gear — do they reach carried items? If so, enemy `Break(F, E)` detonates the sulfur in your pack, and a flask-carrier is a walking powder keg. Declare whether inventories are inside the circle; either answer has teeth.
8. **Ambient ammo vs the flask economy.** Salt "dissolves naturally in water" makes every water tile infinite `Extract(E)` ammo. The ratified materia model made ambient sources empowerment-only *specifically* to avoid ambient consumables; infinite projectile ammo at every shoreline reopens that.
9. **Healing thermodynamics.** Q as both cold and essence makes every cold map a sustain map, and level-1 `Bind(Q, Q)` undercuts the authored healing ladder (Soul Dew is an M-rune pair in canon).
10. **AI parity** (#117): every multi-turn setup verb here (Pull … Pull … Break) is invisible to the current one-step-lookahead AI, so the enemy plays none of it and playtest signal degrades. Not a reason not to build — a cost to price in.

### The determinism spec this needs

- The natural-reaction set is a **rewriting system over element multisets**. Determinism needs one of: (a) a total priority order over rules — previewable, but the priority list becomes hidden, load-bearing content players must learn; or (b) **confluence** — every mixture reaches the same normal form whatever the rule order. (b) is strictly better if achievable and is *checkable*: a lint over authored reactions for unresolvable critical pairs. Termination needs its own guard (evaporation/condensation must not oscillate forever at end of turn).
- **Quantities should be integers.** "Approximately twice as much flame" implies continuous amounts; determinism plus rounding breeds threshold exploits. Integer unit counts are previewable and save-friendly.
- **A balance lint.** The project already runs content lints in CI (`AttackLint`, `BoardLint`, `WeaponTemplateLint`). A ReactionLint that (1) refuses an unbalanced equation — it would have caught the sodium erratum above — (2) flags net-value-positive cycles, and (3) demands a decay rule for every reachable substance delivers "there is order to the world" mechanically, with or without a runtime simulation.
- **Law #2 posture:** combat previews stay exact; discovery lives in the blank codex at inscription time (the shipped stance). End-of-turn slow reactions follow the telegraphed-cadence precedent (the weather subsystem in [elemental-interactions.md](elemental-interactions.md)), not queue preview.

### Spec gaps to write down (the shared-understanding list)

1. **Matching semantics** — confirmed to exist verbally, not on paper. Does `Break(F, A)` consume ALL `FA` on the tile? Does it reach `FA` inside compounds? Exact-formula vs substructure matching?
2. **The aura distribution rule** — "3 fire, or 2 fire + 1 air" but never "1 fire + 2 air": which elements may the N points sit in, per component, and where may the −1 be spent?
3. **Break's argument order** — resolved in review: commutative. Its sibling, **partition choice**, is also resolved — author-confirmed as an intended feature (`Break(F2, E)` vs `Break(F, FE)` on sodium are different transmutations with different effects). What remains is only to *state* both rules in the matching-semantics section: `Break(X, Y)` matches any substance whose formula is exactly X + Y combined, splits it into X and Y, is commutative in its arguments, and distinct partitions are distinct carvings.
4. **"Duration of the transmutation"** (Splash) — transmutations with durations are a new concept; define or cut.
5. **Concentration caps / dispersal, edge rules, inventory participation** — one declared answer each, per the exploit list above.

---

## What is built (CLAUDE-AUTHORED)

> **Provenance:** written by Claude (Opus 5.5) on 2026-10-07, updated 2026-11-07. It records what the code holds today and proposes nothing. Everything above the first horizontal rule is still c3potheds@'s.

**Canon checked through #1638 (2026-11-09); #1660 slice 3 (the sky is a source: a weather's `weathers` row is present for every cast under it) folded in 2026-11-29; #1621 slice 3 (Zap retired: the Electric Rune casts Spark, which has no form) folded in 2026-11-29; #1660 slice 2 (the wind drifts gas and leans on a shove) folded in 2026-11-12; #1621 slice 2 (seven new carvings, each on its own rune that nobody carries: Salve, Spark, Twister, Scald, Stone Shards, Eruption and Hang Smoke, with Cyclone and Boiling Cloud as forms) folded in 2026-11-11; #1621 slice 1 (the starter list's first slice: Fireball one verb, Blow Dry `Push(F)`, Pressure Spray a fired jet on Wellspring's recipe with Wellspring retired, Smokescreen `Push(2AE)`, Quickening shown as Conflagration for 3 rounds, seven empowered forms, and a shove that needs any Push, loosening #1637) folded in 2026-11-11; #1660 slice 1 (the sky strikes the ground at the round's end: rain douses and slakes, snow freezes, and a Blizzard chills) folded in 2026-11-11; #1319 slice 2 (the rune card's aura line above an enlarged plate) folded in 2026-11-09; #1319 slice 1 (the readouts lead with the effect: the needs line, the coloured recipe, the whole-pool verdict, the red refusal) folded in 2026-11-09; #1637 (a carving shoves only by pushing the air: the shove stays authored, `AttackLint` flags the rest) folded in 2026-11-09; #1638 (gas blown past the board's edge leaves the board) folded in 2026-11-08; #1536 (Disperse's equation, `A2 -> A2`, with its carry and edge ideas split to #1637 and #1638) folded in 2026-11-08; #1635 slice 2 (gypsum and ore roasting: the Spray strikes tiles, vitriol corrodes lime, fire roasts a cinnabar ground) folded in 2026-11-08; #1635 slice 1 (quicklime, brick and thunderstone: ground reactions gated on what a tile is made of) folded in 2026-11-07; #1534 (the air's Normal and step move to `AtmosphereRules`, tuned on the Air & gas page) folded in 2026-11-05; #1622 (reaction steam lands after its volley's air half) folded in 2026-11-05; #1315 slice 2 (four new grounds) folded in 2026-11-05; #1311 (Quicken and Still) folded in 2026-11-05; #1421 (Smokescreen: a carving lays a smoke cloud, and smoke becomes the molecule `A2*AE`) folded in 2026-11-07; #696 (materia veins) folded in 2026-11-07; #695 slice 1 (empowered forms) folded in 2026-11-08; #699 (the aim's source outline) the same day; #695 slice 2 (the form seen and authored) the same day; #1319 follow-up (the cost bars read `AuraLine.tick_state`) folded in 2026-11-29; #1319 slice 3 (reach brackets while aiming) the same day; #1319 slice 4 (a fizzle names its fix) the same day; #1319 slice 5 (empowerment named) the same day; #1319 slice 6 (the tile card says what a tile is made of) folded in 2026-11-30; #1319 slice 7 (the rune card switches between a carving and its form) the same day; #1319 slice 8 (Smoked shown wherever states are listed) the same day; #1319 slice 9 (the roster says what the air does to each carving) the same day; #1319 slice 10 (the board names the ranges key and the gas key) the same day; #1701 (any snow lies from before turn one: `ground_from` 0) folded in 2026-12-06; #1704 (the water vein holds water too, and Cyclone, Hang Smoke, Stillness and Quickening land on Square 3, centred on the aimed tile) folded in 2026-12-06; the stale "Rain does not slake" limit corrected (rain slakes at each round's end since #1660 slice 1) in 2026-12-07.**

**Phase 1: formulas and a lint.** Agreed in #iosis-talk on 2026-10-06, filled in 2026-10-11. Nothing in play reads any of it. *(Since Phase 2, 2026-10-11, carvings read the substances, `AlchemyFormula` and `SubstanceMap` in play; the equations and `ReactionLint` still are not read.)*

- **Substances** are one `.tres` each in `Resources/Substances/` (`Classes/alchemy/Substance.gd`). The id is the file name. `formula` is a molecule (`FW`, or a `*` composition) or a compound of other substances joined by `+` (`AE + A2`). The atoms are the five sigil elements the game already has. `phase` is unbound, solid, liquid or gas.
- **The notation** is `AlchemyFormula`. A formula token resolves to the one molecule with those atoms; two molecules sharing a formula must be named by id. A compound is only ever named by id.
- **Equations** are one line of text on each reaction, `ElementalReaction.equation` and `TerrainReaction.equation`, written as above (`F2 + W2 -> 2FW`).
- **What each game thing is made of** is `SubstanceMap`: one row for every element, unit state, tile state, ground and gas. Every row names a substance except COVER and VOID, which hold none. A vial carries its own `substance` field; ichor's is still open. *(Since #1532, 2026-10-30, the ground, tile state, gas and unit state rows are authored in `Resources/SubstanceMap.tres`, and a row may name several substances. See that block below.)*
- **`ReactionLint`** refuses an equation that does not balance or names nothing real, and warns when an equation leaves out what its reaction is about (the incoming element, a required state, an added state or gas). CI holds every shipped reaction to it. `tests/dev/test_reaction_lint.gd` keeps two ledgers: **PENDING**, the reactions still waiting on a design answer (empty from 2026-10-11 until Disperse joined it on 2026-10-22, #1335, and empty again since its equation was written on 2026-11-08, #1536; a new reaction without an equation reds until it is listed), and **NOT_YET_FOLLOWED**, c3potheds@'s list of what an equation says that the game does not do yet, to work through one by one or all together later. Its gas half is checked since #1329: a gas an equation makes that its reaction does not release reds until it is released or listed. Its state half is checked since #1423, with no ledger to list it on: a unit state an equation leaves on the body must be applied.

**The rulings behind the equations** (c3potheds@ and Phaazoid@ in #claude-sessions, 2026-10-08 to 2026-10-11):

- **Rule of cool.** An equation explains an effect and never vetoes it. When a wanted effect will not balance, the chemistry gains a substance, a source or some lore, and the effect stays. The lint still refuses unbalanced books.
- **The circle owns the geometry, the cell owns the chemistry.** A carving's shape is its transmutation circle, and the chemistry runs in each cell it covers. A line of ice is Freeze with a line shape.
- **Every cell has an ambient baseline**: inert air, vital air, a trace of vapor and a trace of aether, and the ground's own substance *(and heat since #1324: below)*. A real source (a river, a fire, a vial) empowers a cast.
- **Aether is the heavens, not cold.** Ice is `QW`, water with heaven bound into it, and cold is not a substance. A Freeze hit carries free aether, which binds the first water it meets: a frozen tile and a wet unit freeze their own water, a dry unit takes frost out of the air's vapor. Chilled is frost on the body, which is also why Chilled beats Wet.
- **Melting is heat.** Flame decays to heat (`F`), and the heat melts the ice.
- **Temperature Shock's +5 is the sudden change in temperature, not chemistry** (Phaazoid@). Its equation is just the frost melting. *(Its meltwater wets the unit since #1423, 2026-10-22, and its heat lands as heat haze since #1427, 2026-10-23. The reaction left the NOT_YET_FOLLOWED ledger then, so this line is the +5's one record.)*
- **Electrocution's water conducts and is not used up**, so a shock no longer dries a wet unit (2026-10-11, c3potheds@ and Phaazoid@). How a unit dries off is a balance question for later.
- **Plants store phlogiston as vital air.** Dry fuel doubles its flame, which is why tall grass spreads further; green plants burn off their water as steam. Burning gives off exactly one ash per inert air, which is where smoke's `AE + A2` comes from. *(Smoke is the molecule `A2*AE` since [#1421](https://github.com/Phaazoid/Godoiosis/issues/1421), 2026-11-07, so a Bind can make it. The atoms are the same.)*
- **Thunder is lightning in air**, its own natural reaction (`2QF + 2A2 -> 2QA + FA2 + F`, ozone `FA2` as the byproduct), which Electrocute's equation carries.
- **Materia that is not consumed may gate a stronger or rarer transmutation**: [alchemy-kit.md](alchemy-kit.md) → *Materia*.
- **A motion is not a reaction** (a default Claude drafted under codev's five rules, approved by Phaazoid@ 2026-11-08, [#1536](https://github.com/Phaazoid/Godoiosis/issues/1536); c3potheds@ may amend it). A reaction that only moves a substance writes the identity of what moves it, the shape Water sets Wet already uses. Disperse is `A2 -> A2`: the wind passes through unchanged, and the gas it clears or blows is moved, not made or unmade, so it sits on neither side. The equation cannot name that gas, because Disperse moves whatever gas is there. Codev's two other ideas went to their own issues: a recipe that decides how far a push carries a unit ([#1637](https://github.com/Phaazoid/Godoiosis/issues/1637); Phaazoid@ kept the shove authored, with a check, 2026-11-09: see Phase 2), and gas blown past the board's edge leaving the board ([#1638](https://github.com/Phaazoid/Godoiosis/issues/1638)).

**Written:**

| Reaction | Equation |
|---|---|
| Douse, Boils, Quick Dry | `F2 + W2 -> 2FW` |
| Water sets Wet | `W2 -> W2` |
| Disperse (since 2026-11-08, #1536) | `A2 -> A2` |
| Frozen, Deep Chill | `2Q + W2 -> 2QW` |
| Chilled | `2Q + 2AW -> 2QW + A2` |
| Melt, Temperature Shock | `F2 + 2QW -> Q2 + W2 + 2F` |
| Burning (trees), GrassIgnites | `F2 + green_plant -> F2 + 2FW + smoke` |
| TallGrassIgnites | `F2 + dry_plant -> 2F2 + smoke` |
| Electrocute | `2QF + 2A2 + W2 -> 2QA + FA2 + F + W2` |

New substances: ice `QW`, frost cloud `QW + A2`, green plant `AE + 2FA + W2`, dry plant `AE + 2FA`, dirt `E2 + AE` (salt and carbon, mineralogy later), mud `dirt + W2`, silica `QFAE2`, stone `E2 + QFAE2` (a placeholder), nitre `FA2E`, vitriol `FE + W2 + FA` (oil of vitriol), ozone `FA2`. Sulfur gas `FAE` and smoke `AE + A2` are confirmed *(smoke is the molecule `A2*AE` since #1421, 2026-11-07)*. *(Mineralogy, #1315, 2026-11-05: dirt is now loam, stone sandstone, and mud `loam + W2`; see its block under the Phase 2 builds.)*

**Phase 2: what a carving is.** Settled by Phaazoid@ and c3potheds@ in #claude-sessions, 2026-10-08 to 2026-10-11; built 2026-10-11. It replaces the sigil/flourish anatomy of [transmutation-model-proposal.md](transmutation-model-proposal.md), whose banner says what went.

- **A carving is a recipe.** `TransmutationData.recipe` is one line in c3potheds@'s notation, verbs with substances as their arguments: `Break(F, A) + Push(F2)`. `CarvingRecipe` parses it. `sigils` (the weighted element list) and `flourishes` (the shaping marks) are gone. A lone formula does nothing: no verbs, no effect, so an empty recipe is illegal.
- **Ten verbs, five apart/together pairs** (solve et coagula; `Flourish` is now the verb lexicon). Break/Bind act on a bond and both take two arguments, with no defaults. Extract/Infuse act on a body, a unit or a materia. Push/Pull run along the line of the cast, away from or toward the caster. Spread/Focus work around the target, outward or inward. Quicken/Still act on time: they change WHEN, never how much. **Opposites combine rather than cancel** (Push + Pull is a twister, Spread + Focus a ring). The old opposite-rejection and the derived table (Water + Stillness → ICE, Fire + Quickening → SHOCK) are gone.
- **Cost on a rune = verbs.** Each verb brings its own argument slots, so the arguments are not counted again. Still derived from the recipe, never author-set (#60). `RuneData` counts verbs: circle cap 1/2/3 per carving, capacity 1/4/6 per rune (S/M/L). Medium rose from 3 to 4 so two two-verb carvings fit (Freeze + Splash).
- **Aura demand = atoms summed across every argument.** `Break(F, A) + Push(F2)` asks Fire 3, Air 1. This is c3potheds@'s level rule (atoms minus one, the appendix above) seen from the alchemist; the −1 is the rune's universal wildcard. The channel ladder (anchor + wildcards) is unchanged and is fed the demand. Temper = the most-demanded element, and the temper rule reads demand. *(Superseded 2026-10-30 by [#1530](https://github.com/Phaazoid/Godoiosis/issues/1530): demand is DEPTH, per element the most atoms any one verb works on, its arguments counted together, so `Break(F, A) + Push(F2)` asks Fire 2, Air 1. That departs from the level rule for every carving of more than one verb. See the depth block below.)*
- **What a hit carries** is what the LAST delivering verb leaves at the target. Push, Infuse, Focus and Spread leave their substance, Bind its product, and Break its two halves with lone atoms paired (`F` → flame). Pull, Extract, Quicken and Still leave nothing there, so the hit reads past them. The hit's element is that substance read back through `SubstanceMap.element_carried_by`: flame FIRE, lightning SHOCK, free aether ICE, free fire HEAT, essence AETHER, and ice ICE through the one-row `CARRIED_AS_TOO`. c3potheds@ marks free aether as ICE a placeholder he may revisit (2026-10-12).
- **Damage = power + aura in each element of the delivered substance, once each.** Fireball's flame scales off fire once, as a one-sigil carving did. Vial and terrain empowerment add +1 per matching delivered element *(since #695, 2026-11-08, only on a carving with no empowered form: a formed carving fires its form instead, see the block below)*. The AuraRing halo and the rune card's spare marks count delivered elements only: spare aura in an element a carving only spends is not damage.
- **Heat warms and never ignites** (Phaazoid@ and c3potheds@, 2026-10-12). A lone `F` is free heat, its own hit element `Elemental.Element.HEAT` (`SubstanceMap.ELEMENTS[HEAT]` is `atom_fire`). A reaction answers to its primary `incoming_element` and to every element in `also_triggered_by`, asked through `fires_for` (one rule, `Elemental.triggered`), and still fires once per hit however many of them the hit carries. Quick Dry, Temperature Shock, Boils and Melt list HEAT; no ignition does (`tests/law/test_heat_never_ignites.gd`), and `TerrainReactionCatalog.fuel_for_kind` reads the primary alone, so heat lights nothing. The equation and `ReactionLint` explain the primary; heat's triggers are the "flame decays to heat" lore above. A heat hit scales off Fire aura, damage reading the atoms delivered. Heat Insulation (`INSULATED_HEAT`) strips it, one ability per element, and the Asbestos Shroud grants it beside Fire Insulation. The Glossary words a reaction's triggers together ("Fire or Heat"), and the queue's combo chip wears whichever element set it off.
- **Verbs never move geometry.** Shape, range, shove, power and states stay authored on `AttackData`. Push, Spread and Focus never moved anything before either.
  - **A carving carries a body only with a Push: a check, not a rule** ([#1637](https://github.com/Phaazoid/Godoiosis/issues/1637), Phaazoid@ 2026-11-09, keeping this ruling over codev's idea that the recipe decides the distance; loosened by [#1621](https://github.com/Phaazoid/Godoiosis/issues/1621), Phaazoid@ the same day: shoving is not Air's alone, since water, earth and a big enough explosion can move a body). The shove stays the carving's `knockback`. `AttackLint` flags a carving, or failing that its empowered form, that shoves with no Push anywhere in its recipe: "Fireball shoves 1 tile, but its recipe has no Push to carry anyone." What the Push moves does not matter. DEGRADES, so the Attack Editor still saves it and it fires as authored. A weapon's shove has no recipe and is never flagged. The carvings that shove are Gust, `Push(A2)`, and its form Gale, and Greater Fireball's form Fireblast, whose flame Push carries the body. *(Until #1621 the LAST Push had to move the air, `Atmosphere.AIR` (inert air, vital air or vapor), and a flame Push read "its last Push carries flame, not air".)*
- **Basics come TIED or ANYWHERE.** A tied basic is one verb on a small rune and needs its material present (`Push(A2)`, `Push(E2)`, `Bind(Q, Q)`; *Rock Throw's is `Push(2E2)` since #1328: source amounts, below*). An anywhere basic sits on a medium rune and makes its material from the air (`Break(F, A) + Push(F2)`; *Fireball's since #1333 is `Bind(F, F) + Push(F2)`, flame bound from the air's own heat*). *(Since #1621 an anywhere basic may be one verb on a small rune: Fireball is `Bind(F, F)`, the Bind's flame being what the hit carries, and Blow Dry `Push(F)`, the air's own heat. Phaazoid@, 2026-11-09: Fireball is Fire's bread-and-butter damage and belongs on the smallest rune.)* **A Push with no material FIZZLES** (Phaazoid@). Materia supplies ARGUMENTS, never verbs. A tool may carry built-in verbs and a fitted materia source; that source's name is open ("focus" is the verb's).

**Shipped recipes:** *(Demand re-derived 2026-10-30 for depth, #1530. Until then each figure was the atoms summed across every argument.)*

| Carving | Recipe | Verbs | Demand | Delivers |
|---|---|---|---|---|
| Gust | `Push(A2)` | 1 | Air 2 | inert air (AIR) |
| Rock Throw | `Push(2E2)` | 1 | Earth 2 | salt (EARTH); needs salt nearby: sandstone (rock and the cut-stone floors). Loam holds none, so since #1315 it stops beside dirt, grass, trees and mud |
| Heal | `Bind(Q, Q)` | 1 | Aether 2 | essence (AETHER) |
| Blow Dry | `Push(F)` | 1 | Fire 1 | heat (HEAT) since 2026-10-12: dries, melts and boils, and lights no grass. Since #1621 it targets units and the map; until then `Break(F, A) + Push(F)`, 2 verbs, Fire 1, Air 1 |
| Splash | `Break(A, W) + Push(W2)` | 2 | Water 2, Air 1 | water (WATER) |
| Fireball | `Bind(F, F)` | 1 | Fire 2 | flame (FIRE); was `Bind(F, F) + Push(F2)`, 2 verbs, until #1621, and `Break(F, A) + Push(F2)`, Fire 3, Air 1 when summed, until #1333 |
| Greater Fireball | `Break(F, A) + Bind(F, F) + Push(F2)` | 3 | Fire 2, Air 1 | flame (FIRE); since #1333, on the Lightning Tome |
| Fire Wall | `Bind(F, F) + Spread(F2)` | 2 | Fire 2 | flame (FIRE); lays fire on the tiles it hits (#894), placeholder content |
| Freeze | `Break(A, W) + Bind(Q, W)` | 2 | Water 1, Air 1, Aether 1 | ice (ICE): frost from the air |
| Pressure Spray | `Extract(3W2) + Push(3W2)` | 2 | Water 2 | water (WATER); tied to water: open water, a wet unit, or a ground that holds water (dirt, grass, mud), within reach. Fired since #1621, which gave it the retired Wellspring's recipe; until then `Focus(3W2) + Push(3W2)` and a watch only |
| ~~Zap~~ | `Extract(2QF) + Push(2QF)` | 2 | Aether 1, Fire 1 | **retired 2026-11-29 (#1621 slice 3)**. It was lightning (SHOCK) that needed a carried yellow diamond, a conduit (#1312), or a lightning vein. The Electric Rune casts Spark now |
| Zap Cannon | `Break(F, A) + Bind(Q, F) + Push(QF)` | 3 | Fire 1, Aether 1, Air 1 | lightning (SHOCK); was FIRE + AIR |
| Salve | `Infuse(2Q2)` | 1 | Aether 2 | essence (AETHER); since #1621. An area heal, tied to an essence cloud: two essence is more than the air's one |
| Spark | `Bind(Q, F) + Push(QF)` | 2 | Aether 1, Fire 1 | lightning (SHOCK); since #1621. Works anywhere. The Electric Rune's carving since slice 3 |
| Twister | `Push(A2) + Pull(A2)` | 2 | Air 2 | inert air (AIR); since #1621. Works anywhere, and shoves nobody, so it clears gas |
| Scald | `Break(A, W) + Bind(F, W)` | 2 | Air 1, Water 1, Fire 1 | steam, which carries no element, so it scales off Fire and Water and wets nobody; since #1621. Works anywhere |
| Stone Shards | `Break(2A, 2E) + Push(2E2)` | 2 | Earth 2, Air 1 | salt (EARTH); since #1621. Tied to ash: dirt, grass, mud, limestone or smoke, where Rock Throw stops |
| Eruption | `Break(2F, 2E)` | 1 | Fire 1, Earth 1 | flame and salt (FIRE and EARTH); since #1621. Tied to sulfur, which today only a fire vein holds |
| Hang Smoke | `Still(AE)` | 1 | Air 1, Earth 1 | nothing: it marks ash HELD (#1311), so a smoke cloud keeps its level and cell; since #1621. Tied to ash |

**Aura raised inside affinity** so every carrier keeps what it could channel before: Celest Fire 2→3; Isaac Water 1→2 (cast file, missions/2) and Fire 1→2 (Prolog, verticality's BFire, whose rune moved small→medium); Marco Water 1→3; Castle Assault's soldiers, Ashwright and Kilnmaster Fire 2→3; AI Dry Alchemist's armed Isaac Fire 1→3. *(Reverted 2026-10-30 by #1530, Fireball's #1333 raises with them: under depth every carrier is back on its pre-Phase-2 aura. Marco's Splash, Water 2 and Air 1, is now refused at Water 1; his Water Rune still equips on Pressure Spray.)*

**Fizzle: built 2026-10-11.** A verb whose argument is not present FIZZLES, and the fizzle shows before the click (Phaazoid@, 2026-10-11; Law #2).

- **What counts as present** is `CellSubstances.available_near(cell, board, caster)`. Every cell holds the ambient air, `Atmosphere.SUBSTANCES`: inert air, vital air, vapor, heat (`atom_fire`, since #1324) and free aether (`atom_aether`). Within `Materia.REACH` of the casting cell (the cell and its four neighbours, Materia's "stand by your source" footprint) it adds what the tile's `made_of` column names (since #1315; a FROZEN water tile counts as ice, not water: ice is a floor, not a well; a hole adds nothing), what each tile state on the cell is made of, each gas lying there, Burning's row for a lit prop (flame, and since #1532 heat), and the states of whoever stands there (WET is water, CHILLED is ice). The caster's own states count wherever it casts from, since that is often a cell it has only queued a move to.
- **Compounds lend their parts, recursively.** Loam, the dirt, gives silica, alumina, chalk and ash, and holds its water for an Extract; mud gives loam (and so its parts) and its own water, free; sandstone gives salt and silica (#1315, below; until then dirt was `E2 + AE` and lent salt). **Plant matter lends nothing** (c3potheds@: organic matter is too complex to Break or Bind), authored as the substance's `lends_its_parts` tick (#1532 slice 3), so green and dry plant are present as themselves and a grass field holds no water. A molecule never lends its atoms; freeing them is a Break's job.
- **Grass, tall grass and trees stand on loam**, each tile saying so in its own `made_of` column (`green_plant + loam`, `dry_plant + loam`; #1315, below). *(History: an `ON_DIRT` rule in code until #1532, then a per-kind `SubstanceMap` row naming the dirt, retired by #1315. While dirt held salt this kept Rock Throw working on grass; loam holds none, which the #1315 ruling accepted.)*
- **The walk** is `CarvingRecipe.fizzle_reason(available)`, in recipe order over a working copy. A Break needs the molecule its two arguments join into, a Bind both arguments, every other verb its one argument; a step that passes adds what it makes (a Break's freed atoms and their pairs, a Bind's product). So `Break(A, W) + Push(W2)` works anywhere, the Break making the water the Push needs, while `Focus(W2) + Push(W2)` needs water beside the caster and a lone `Push(F2)` fizzles anywhere no fire is within reach. (A lone `Push(F)` fizzled the same way until heat joined the ambient air, #1324.) The first missing substance is named: "Fizzles: needs water within 1 tile" ("nearby" until #1319; the reach is `Materia.reach_text()`). *(Since #1328 the walk also counts HOW MUCH: see source amounts below. Since #1315 a part a compound HOLDS is handed to the walk apart, and only an Extract may draw on it: see the mineralogy block below.)*
- **Every caller asks the same function with a position** (one predicate, many cells): the menu's carving row and its WATCH row grey with the reason, judged from where the unit will stand after its queued moves (a watch-only carving's watch row too; Pressure Spray was one until #1621); the queue gate refuses a candidate aim or watch with it (`SquadManager._candidate_carving_holds`, the whiff clause's sibling); a stored aim whose caster a re-plan has walked away goes red, saying the resolve's own reason (the ring's sentence for that cell, #1319 slice 4; it read "Fizzles where they'll be standing" until then), when the resolve marks it, and a stored watch does the same when the carving would fizzle from the cell the resolve arms it at, on the ground at that slot (`OverwatchAction.resolved_anchor` and `resolved_fizzle_reason`; `SquadPlanValidator`, one-way validity); the F / Shift+F aim cycle offers no carving that would fizzle (`Unit.aim_options` handed the candidate board); the resolver turns a fizzling aim, counter or watch shot into a no-op at the caster's position in the pass (`ResolvedOutcome.fizzled` beside R7's `skipped`, the popup "Fizzled!", no damage, reaction, deposit or payload; expanded then marked, so the whiff clause and the AI's concede branch read it as they read a felled actor); the AI drops a fizzling candidate per origin and arms no watch that would fizzle, and `ThreatField` counts no threat from such an origin; the Play API refuses `legal_targets` (fire and watch) and `overwatch` with the reason and `focus` prints it. The queue row wears a "Fizzle" badge.
- **The ground as the pass has left it, the units where the plan puts them** ([#1480](https://github.com/Phaazoid/Godoiosis/issues/1480) stage 4, dev ruling 2026-10-24: "everywhere"; the ground since [#1498](https://github.com/Phaazoid/Godoiosis/issues/1498) stage 3, 2026-10-28). Inside a pass, tile states and gas are what the pass's earlier volleys have landed (`ResolvedPlan.tiles`, lent to the board for the pass): a fire an earlier attack lights is present for a later cast in the same plan, and a well an earlier attack froze is no longer water. A volley's own members read the ground as it was when the volley began (one blast, one moment). Empowerment reads the same ground. **The judges of a NEW order read that ground too** ([#1498](https://github.com/Phaazoid/Godoiosis/issues/1498) stage 3b, 2026-10-29): the ring's row and the red reach under it, the queue gate, the aim cycle, the AI's seek and the Play API judge a candidate on the tiles the queued orders leave where it lands, the attack prefix's (`SquadManager.candidate_board`). So a carving that needs what an earlier order lays is offered and queues, and one whose material an earlier order takes away is greyed with its reason and refused. A stored watch is judged at its arm slot: an order queued before it can take its material, one queued after it cannot. A neighbour is read through the doors the shock current reads (`PlanResolver.unit_threaded_at`, `projected_states`): inside the pass as the pass has moved and soaked it, and by the judges of a new order as the queued attacks leave it ([#1529](https://github.com/Phaazoid/Godoiosis/issues/1529), 2026-11-03: `SquadManager.candidate_bodies`, the bodies' twin of `candidate_board`). So an ally walked in Wet earlier in the plan lends water, one a queued hit soaks lends it too, and one walked out of reach or dried by a queued hit no longer does; a counter's soak, which lands after the cast, does not count. The caster's own body is its copy in the pass. The AI's carving pre-filters still read a neighbour at its queued destination with its current states (#117).
- **Not asked:** a payload (it is already in flight). A null board judges nothing, so nothing fizzles there. A watch armed beside its material and left standing is judged again when its shot fires, on the board as it stands then.

**Built 2026-10-12: runes hold the library carving, not a copy ([#1313](https://github.com/Phaazoid/Godoiosis/issues/1313)).** Every rune once held its own copy of each carving, so the Phase 2 migration rewrote the library and left the copies behind. All 37 now reference the library file, and the library's numbers won: Fireball, Freeze and Zap Cannon deal fire, cold and shock damage, and the Earth Rune's Rock Throw is power 7. A library edit now reaches every rune and board; the rule itself is in [alchemy-kit.md](alchemy-kit.md) → *Runes*.

**Built 2026-10-12: conduits, the yellow diamond ([#1312](https://github.com/Phaazoid/Godoiosis/issues/1312)).** A carried conduit is never used up, and its substance is present for its carrier's casts, so Zap fires for whoever carries a Yellow Diamond. *(Zap retired 2026-11-29, #1621 slice 3: no shipped carving needs the diamond now.)* The lightning tiles moved to #696 (they are a kind of vein; built 2026-11-07 as the lightning vein, which storms do not seek yet) and the storm rods to #1271 (they need storm strikes). The rule and where the diamonds are: [alchemy-kit.md](alchemy-kit.md) → *Conduits*.

**Built 2026-10-16: the atmosphere reading, slice 1 ([#1324](https://github.com/Phaazoid/Godoiosis/issues/1324)).** Rulings by Phaazoid@ in #claude-sessions (2026-10-13 and 10-14, after c3potheds@'s hover-breakdown idea) and in a Claude session (2026-10-16):

- **Trace material is one fixed standard level, authored per map.** Each board authors what its air holds, and the pre-mission screen shows it (slice 2, below). The player can trust it. Only specific geology, weather or alchemy changes it, visibly. Nothing random, and no heatmap to check tile by tile.
- **A reading is a percentage per ambient substance, in two groups:**
  - *Atmosphere*: inert air, vital air, vapor
  - *Ambient*: heat, aether

  `Atmosphere.SUBSTANCES` is the one list, replacing `CellSubstances.AMBIENT`. A missing key reads Normal, so an empty reading is a Normal board. `ScenarioData.atmosphere` stores it, `ScenarioManager.current_atmosphere` is the live store, and `BoardContext.atmosphere` carries it to the resolver. *(Since slice 4, `BoardContext.atmosphere` carries the effective reading, the authored one plus the weather's nudge, through `ScenarioManager.air_reading()`; `current_atmosphere` stays the authored reading: below.)* It is set by `game._board()` and by both of the Play API's boards.
- **Heat is in the air everywhere.** Free fire is the one atom found in nature, the heat of the sun (c3potheds@'s theory of matter above). So a lone `Push(F)` is a small heat hit anywhere, and flame giving off heat (`GIVES_OFF`) is gone: it said nothing once heat was everywhere. The player-facing name for `atom_fire` is now "Heat". *(It said something again once #1328 made the air hold only one of anything: a fire lends heat since #1532, 2026-10-30, through Burning's authored row, and `GIVES_OFF` stays gone, [#1535](https://github.com/Phaazoid/Godoiosis/issues/1535).)*
- **Concentration moves damage, never presence.** A carving moves **±1 per step** away from Normal for each substance it **draws from the air**: a need that is ambient and that no earlier step of its recipe made (`CarvingRecipe.drawn_from`). What the shipped carvings draw:
  - Fireball: vital air *(heat since #1333)*
  - Greater Fireball (#1333): vital air and heat
  - Zap Cannon: vital air and aether (its heat comes from its own Break)
  - Freeze: vapor and aether
  - Heal: aether, so an aether-rich map heals more

  Pressure Spray, Zap and Rock Throw are fed by a real source and ignore the air. *(Zap retired 2026-11-29, #1621 slice 3; Spark, which replaced it, binds its lightning from the air.)* *(By the same rule Gust draws inert air, Blow Dry heat (vital air until #1621), Splash vapor, and the Fire Wall (#894) heat. Smokescreen drew inert air until #1621 and draws nothing since.)* A thin reading lowers damage and never makes a carving fizzle (the floor is 0).
- **A step is a set size per substance.** Both numbers are authored in `Resources/AtmosphereRules.tres` (read through `Atmosphere.normal_of` and `step_of`) and tuned live on the dev tools' Project › Air & gas page (#1534). They are first guesses:

  | Substance | Normal | Step |
  |---|---|---|
  | inert air | 75% | 10 |
  | vital air | 20% | 5 |
  | vapor | 5% | 5 |
  | heat | 20% | 10 |
  | aether | 10% | 5 |

  Steps truncate toward zero.
- **Where it lands:**
  - `PlanResolver._source_base_damage` adds `Atmosphere.bonus_of` through `TransmutationData.base_damage(..., air)`, after the damageless guard and on both sides of the vial's differential, and stamps `ResolvedOutcome.air_steps`.
  - The AI prices it through the resolve. Its per-origin cache needs no new key, since the air is the same on every cell. *(Since slice 5 a gas moves one cell's air, and the seek's key reads it: below.)*
  - The Play API prints it as "air: vital air +2".
  - Boardless readouts (the rune card, menu hover, item tooltips) leave it out, as they leave out empowerment.
- **Authored** on Scenario › Properties, under the weather: one percentage box per substance and a "Normal air" button. A substance set back to Normal is erased rather than stored, so a board follows a retuned Normal.

**Built 2026-10-16: slice 2, the reading shown to the player.** Readability only; the rule did not change.
- **The pre-mission screen's CONDITIONS region**, above the stash: the board's weather, then the reading under `Atmosphere.GROUPS`' two headings. Each substance shows its percent, plus its steps from Normal when it is off Normal ("30% +2"). `PreMissionScreen._refresh_conditions` reads `ScenarioManager.current_weather` and `current_atmosphere`, the stores `game._board()` hands the resolver, so the reading shown is the one every carving resolves against. *(Since slice 4 it reads `ScenarioManager.air_reading()`, the effective reading `game._board()` hands the resolver: below.)* Hovering the reading shows the glossary's short text.
- **Glossary → Atmosphere** (Elemental). Its Normal and step per substance are composed from `Atmosphere.normal_of` and `step_of`, so a retune on the Air & gas page re-words it. It names no carving's recipe, because which carving draws what is #75's discovery layer.
- **The queue row's number** names the air's share, one line per `ResolvedOutcome.air_steps` entry ("Rich vital air: +2", "Thin vapor: -1"). A heal shows its air lines too: a heal has no damage kind, and `damage_tip` used to return nothing for one.
- **`SubstanceCatalog.name_of(id)`** is the one substance-name spelling these readouts, the Play API and the Scenario tab share.

**Built 2026-10-16: slice 3, the reading during the battle.** A board with no roster never opens the pre-mission screen, and on every board the CONDITIONS region goes once Begin is pressed. Rulings by Phaazoid@ in a Claude session (2026-10-16), approving a plan:
- **The corner HUD (`MissionStatusPanel`) lists whatever is off Normal**, below the objectives and FAIL IF and above a tutorial's instruction row, under `Atmosphere.GROUPS`' headings: "Vital air — 30%, +2". A group all at Normal draws no heading, and a Normal board draws nothing. That is "changes it, visibly"; the full reading stays on the pre-mission screen. Hovering a row shows the glossary's short text.
- **Every board, not only the roster-less ones**, so the HUD never forks per board.
- **Not the tile card**, which would put a board-wide fact on a per-tile card (the "check tile by tile" ruled out above); it is the home for a *local* reading once a gas moves an area *(since slice 5, it is)*. **Not the Glossary**, which has no board when the title screen opens it; it now says the corner lists what is off Normal.
- **Weather stays out of the HUD**: the board draws it, and the pre-mission screen lists it only because that screen covers the board. *(Since slice 4, a substance the weather moved names it on its row; there is still no weather row.)*
- `Atmosphere.off_normal(reading)` is the one answer to which substances are off Normal (`is_normal` derives from it, and the bug report's air line uses it), and `percent_text`/`steps_text` the one wording both surfaces print. `MissionStatusPanel.air_rows` is kept out of `briefing()`, whose pre-mission reader has its own Conditions region. `game.refresh_mission_status`'s hide gate asks about the air, or a board with air but no objectives hides its own reading (#101's trap). The Scenario tab's air spins refresh the HUD as they move.

**Built 2026-10-18: source amounts ([#1328](https://github.com/Phaazoid/Godoiosis/issues/1328)).** Proposed 2026-10-14 in #claude-sessions; plan approved by Phaazoid@ in a Claude session on 2026-10-18.
- **An argument may carry an amount**, written as a coefficient the way the equations write `2FW`. `Push(W2)` is a splash's worth and `Focus(3W2) + Push(3W2)` a jet's worth. No number means one. A Break or Bind takes one amount, written on both arguments (`Break(3A, 3W)`); unequal amounts do not parse.
- **The air supplies one** of each ambient substance (`CellSubstances.AIR`), whatever the board's reading. Every real source within reach supplies any amount (`CellSubstances.PLENTY`):
  - the ground, and its compound's parts
  - a tile state
  - a gas
  - a lit prop
  - a unit's states, the caster's own included
  - a carried conduit

  A compound lends its parts at its own amount, so a frost cloud (`QW + A2`) lifts its cell's inert air past the air's one. *(Smoke did too, until #1421 made it a molecule, 2026-11-07.)* A player reads it as: no number works anywhere; a number means bring the real thing.
- **A step makes its products at its own amount**, so nothing multiplies:
  - `Break(A, W) + Push(3W2)` fizzles. The air's one vapor makes one water, so no jet can be made out of air.
  - `Break(3A, 3W) + Push(3W2)` holds only beside a vapor source.

  Nothing is used up: `Focus(3W2) + Push(3W2)` needs three at each step, not six.
- **The amount is not aura** (Phaazoid@, 2026-10-18). Demand, cost and damage all ignore it, so `Push(3W2)` asks Water 2. The source supplies the bulk; otherwise tying a carving to a river would make it cost more aura, not less.
- **The air reading still moves damage only.** "A humid map's air holds 2 water" is unruled. A need of more than one is never drawn from the air (`CarvingRecipe.drawn_from`), so the reading does not scale it.
- **The reason names the fix.** An amount above one fizzles with "needs a source of water within 1 tile". An amount of one keeps "needs water within 1 tile".
- **Shipped carvings:** Pressure Spray `Focus(3W2) + Push(3W2)` (`Extract(3W2) + Push(3W2)` since #1621), Rock Throw `Push(2E2)` and Zap `Extract(2QF) + Push(2QF)`. *(Zap retired 2026-11-29, #1621 slice 3.)* Every shipped carving that needs a real source now writes a number. None of them changed behaviour, since none of their materials is in the air. The 2s are placeholders.
- `CellSubstances.available_near` now answers how much of each substance is present. `CellSubstances.fizzle_reason` is still the one predicate every caller asks. The Glossary's Transmutation page says the air holds only a little of anything.
- **Not built:**
  - A vial as a source. A vial is not present for casts at all, and something consumed never gates a cast.
  - A fire supplying heat. Flame has lent no heat since #1324, so `Push(3F)` fizzles even beside a fire. *(Heat haze does, since #1427: it is a real gas, so `Push(3F)` holds beside one. A fire does since #1532, 2026-10-30: Burning's row names heat.)*
  - A lint refusing an unnumbered carving that needs a source.

**Built 2026-10-19: Dried Off releases its steam ([#1329](https://github.com/Phaazoid/Godoiosis/issues/1329)).** First line off the NOT_YET_FOLLOWED ledger. Rulings by Phaazoid@ in a Claude session (2026-10-19), approving a plan:
- **Fire drying a wet unit boils its water off as steam**, as its equation `F2 + W2 -> 2FW` says: Boils' equation, on a body.
- **Thin.** Thin steam never soaks and never spreads, so drying stays drying. Medium would let Blow Dry dry an ally and then re-soak them at the end of your own turn.
- **On the cell the unit was hit on**, before any shove from the same hit. A guard who takes the blow steams on its own cell.
- **Plants wait for smoke.** A plant fire is mostly smoke; its steam is only the green plant's sap (`green_plant` is `AE + 2FA + W2`, and tall grass, a dry plant, gives smoke alone). So Burning and GrassIgnites keep their ledger line and release both gases in one later diff. *(Done by #1335, which took them off the ledger: below.)*
- **How:** `ElementalReaction` has TerrainReaction's `gas`/`gas_level` pair *(a `gases` list on all three since #1335)*, and `PlanResolver._release_reaction_gas` puts a fired reaction's gas into the one cell-effect channel every deposit uses. So the board ghosts it before Execute and both executors play it. It is released once per wet victim, where an attack's own gas lands once per volley, and the glossary line says "releases Steam". *(Since #1622, 2026-11-05, it lands after its volley's air half, so a blast that also disperses gas keeps every victim's steam, the lead's included.)*
- **The ledger's gas half is checked:** `ReactionLint.unreleased_gases` names any gas an equation makes (in its outputs, not its inputs) that its reaction does not release, and the lint suite reds unless that reaction is on NOT_YET_FOLLOWED.
- **Not built:**
  - A reaction holds ONE gas, so a burning plant cannot yet release steam and smoke together. Smoke's diff decides the shape. *(Built 2026-10-22, #1335: a list.)*
  - Whether a fire that SPREADS releases gas, rather than only one a hit lights, is open. It is the same question for both gases. *(It does since #1335.)*
  - Steam scalding: [#1331](https://github.com/Phaazoid/Godoiosis/issues/1331). *(Built 2026-10-22: medium and thick steam scald, below.)*

**Built 2026-10-19: the weather moves the reading ([#1324](https://github.com/Phaazoid/Godoiosis/issues/1324), slice 4).** Rulings by Phaazoid@ in a Claude session (2026-10-19), approving a plan:
- **A weather the board draws may nudge the air.** Rain adding vapor was his example. Four families do:

  | Weathers | Substance | Nudge |
  |---|---|---|
  | Light Rain, Rain, Heavy Rain, Thunderstorm | vapor | +1, +2, +3, +3 steps |
  | Mist, Fog, Thick Fog | vapor | +1, +2, +3 steps |
  | Light Snow, Snow, Blizzard | heat | −1, −2, −3 steps |
  | Faint Aurora, Aurora, Aetheric Storm | aether | +1, +2, +3 steps |

  One step per intensity; a thunderstorm matches heavy rain. The sands and ashes stay looks only.
- **Authored on the weather.** `WeatherRules.air` holds substance id → percentage points, one file per kind under `Resources/WeatherRules/`, tuned on Project › Weather (one "Air:" row per substance). So the snows, fogs and auroras gained a rules file that soaks nobody, and their parity rows are no longer `inert()`. A weather with no file moves nothing.
- **One composition.** `Atmosphere.effective(authored, weather)` is the reading a board plays under. `Atmosphere.nudged(reading, nudge)` is its arithmetic: points added per substance, each held to 0–100, so a blizzard on a Normal board takes heat to 0%, two steps down. A local gas is the next nudge to compose through it.
  - `BoardContext.atmosphere` carries the effective reading.
  - On the game side, `ScenarioManager.air_reading()` is the one door, read by `game._board()`, the HUD's hide gate, the pre-mission Conditions and the bug report.
  - The Play API's two boards compose the same way.
  - The queue tip and the Play API's "air:" line follow the resolver unchanged.
  - `current_atmosphere` stays the AUTHORED reading, which the Scenario tab edits and a save writes, so a reload never nudges twice.
- **The weather names itself on what it moved** (his pick over tooltip-only):
  - The corner HUD: "Vapor — 15%, +2 (Rain)".
  - The pre-mission Conditions: the weather's name at the row's end.
  - Each tooltip leads with what the weather does ("Rain adds 10% vapor.", "Snow lowers heat by 20%.").
  - The bug report's air line tags it the same way.
  - The Glossary's Atmosphere page lists every weather's nudge, composed from the files.
  - The Scenario tab says what the board's weather adds under the authored boxes.
  - The board drawing the weather is what makes the change visible, his rule.

**Built 2026-10-21: gases move the air where they lie ([#1324](https://github.com/Phaazoid/Godoiosis/issues/1324), slice 5).** Plan approved by Phaazoid@ in a Claude session on 2026-10-18 ([the plan](https://github.com/Phaazoid/Godoiosis/issues/1324#issuecomment-6256429279)), on his rulings that these gases are visible, diffuse back toward Normal, are a deliberate buff or nerf, and need a first gas that subtracts:
- **An air gas is an ordinary `Gas.Kind`.** `GasRules.air` holds substance id → percentage points **per level**, negative to lower: `WeatherRules.air`'s shape, one file per kind. So a gas that moves the air is drawn, spread, faded, saved, undone, brushed, ghosted before Execute and carried by the Play API like every other gas. `GasRules.air` is the one answer to what a gas does to the reading; `SubstanceMap`'s gas row still says what the gas *is*, for presence, because a formula cannot say what a gas has taken away.
- **One door: `BoardContext.air_at(cell)`** is the board's reading (`atmosphere`, authored + weather) nudged through `Atmosphere.nudged` by every gas on the cell, its air times its level (`GasRules.air_of`). Two gases on one cell add up; each substance stays within 0–100%. `atmosphere` stays the whole board's, for the readouts that speak for the board.
- **Read where the caster stands**, at its position in the pass (the cell empowerment reads): a queued move into the gas counts and a shove out of it does not. A counter reads the defender's cell. A payload reads the thrower's, as empowerment does. Phaazoid@ confirmed it in his own words in the smoke/ozone design: the reading is taken at the caster's cell and a carving's power is locked in once it is made. *Declared difference:* fizzle asks whether a substance is within reach (the caster's cell and its four neighbours); the air asks what the caster breathes, its own cell.
- **The ground as the pass has left it** ([#1498](https://github.com/Phaazoid/Godoiosis/issues/1498) stage 3, 2026-10-28): a gas an earlier volley in the same pass leaves moves a later cast standing in it, exactly as that gas lying there before the pass would, and empowerment reads the same ground, so a melt and a later heal in one plan give the bonus in that plan. The AI's cache key for a candidate (`AITactics._group_key`) reads the ground the gate judges on, the base plan's prefix tiles (stage 3b, 2026-10-29).
- **Diffusing back is `GasSpread`, unchanged.** Medium or thick gas spills a level thinner to each open side every round, and a cell thins a level after its gas's `hold_rounds`. As the gas fades, the cell returns to the board's own reading: Normal on a Normal board, the authored air elsewhere.
- **Content (first guesses, tuned in the inspector):**

  | Gas | Air per level | Where it comes from |
  |---|---|---|
  | Essence (new, the 7th kind; `essence`, Q2) | aether +5% | Melt and Temperature Shock release it **medium** on the thawed cell, as their equation `F2 + 2QW -> Q2 + W2 + 2F` says |
  | Frost (look-only until now; `frost`, `QW + A2`) | aether −5%, vapor −5% | Freeze leaves it **thin** on every tile it strikes: its recipe `Break(A, W) + Bind(Q, W)` locks the air's vapor and aether into ice |

  So a Heal cast from medium essence heals +2 (codev's "ice-pack healing"), and one cast from thin frost heals 1 less; a Freeze cast from its own frost hits 2 softer. Melting ice gives back the aether freezing took. Giving frost a rules file also made it spread and fade, which brushed frost never did. Melt's and Temperature Shock's `2F` heat stays unreleased on the ledger: no shipped carving draws heat, and folding it into essence would make one gas stand for two products. *(Both Fireballs draw heat since #1333, and the heat is released since #1427, 2026-10-23, as a gas of its own, heat haze: below.)*
- **Read on the tile card**, its first gas line: an **Air** section, its own page since the card shows one section at a time (the T key or its tab row turns it, visual-clarity.md), with one row per gas and its level ("Essence, medium: elemental aether +10%"), then each substance where the cell differs from the board ("Elemental aether 20%, +2"). `Atmosphere.differs` is the one answer to which substances a cell has moved, which the Play API's board view prints too ("air: elemental aether 20% +2"). The corner HUD and the pre-mission Conditions stay board-wide. The Glossary's Atmosphere page says the air is read where the caster stands and lists every gas's nudge, composed from the files.
- **The AI** prices it through the resolve, and `AITactics._group_key` gained the origin's air steps: two cells whose air differs no longer share a seek group. It never walks into a gas for its air (damage alone moves nobody, #760).
- **The renderer holds eight kinds.** The cells texture packs a cell's kinds in one byte, so `gas_puff.gdshader` and `gas_floor.gdshader` size their per-kind arrays to eight, and `tests/law/test_gas_look_coverage.gd` reds an array shorter than the kind count. Essence is the 7th; the smoke/ozone design ([#1335](https://github.com/Phaazoid/Godoiosis/issues/1335)) renames Thunder to Ozone rather than spending the 8th, and reuses `GasRules.air` for ozone's heat. *(Heat haze took the 8th and last, #1427.)*
- **Amended:** #508 ruling 22's "`Melt.tres` releases no gas" (2026-10-07, below). Melt still makes water, not steam, and a second fire hit still boils it; it now also releases essence *(and heat haze since #1427: below)*.

**Built 2026-10-22: smoke ([#1335](https://github.com/Phaazoid/Godoiosis/issues/1335)).** Rulings by Phaazoid@ in Claude sessions (2026-10-18/19, the issue body; amended 2026-10-22 approving the plan):
- **Smoke blinds whoever stands in it.** *"If someone walks into a smoke cloud, they will be unable to see while in the smoke cloud."* Unable to see is a shorter leash: a unit standing in **medium or thick** smoke holds the new **Smoked** state (`Elemental.State.SMOKED`, −2 COH through `Elemental.paired_stat_mods`, Chilled's shape). It holds it for exactly as long as it stands there. This amends the issue's ruling 3 (a state gained at the end of the turn, on a clock) and #508 ruling 6's threshold (thick). Thin smoke does nothing, since only medium and thick smoke reach past the burning cell.
  - Nothing is stored on the unit, so the gas field stays the one answer. `GasRules.while_standing` marks such a gas, and `GasRules.states_while_standing(packed)` names what a cell gives. `TileHitAction.gas_hits` grows no END OF TURN row for it.
  - **The leash is read where the leader stands:** `SquadCohesion.reach_at(leader, center, board)` is COH plus the COH change of every such state the gas at `center` gives (through `BoardContext.gas_at`, which folds deposits as `air_at` does), floored at 0. A leader already HOLDING Smoked is docked once. `SquadCohesion` is the leash's only production reader, so the validator, the group-move solver, #1069's leader-move refusal, the pass-end sweep, `SplitForecast` and the range line all read it. `GroupMoveSolver.stranding` walks from the member's end (path distance is symmetric), so it walks as far as the longest destination leash and judges each destination by its own.
  - **Forecast:** smoke a pass lays under a leader is a cell effect, so `SplitForecast`'s deposit replay names the split on the blow that laid it. Smoke that SPREADS onto a leader at the round tick splits at the next turn start; Alt's outline shows it coming, and since #1430 the member's tether is red (below).
  - **Readout:** the world-space status row shows Smoked while the unit stands in smoke, the tile card's gas row says "Smoked: -2 COH", and the Play API's "leash N" is read at the leader's cell. The 2D panels show HELD states only (declared).
  - A hit can ADD Smoked like any state (2-turn default clock): the hook for a smoke carving, its own ticket. *(#1421, 2026-11-07, chose the cloud instead: its carving lays smoke and adds no Smoked, so the clock is still unread.)*
- **Every ignition gives off smoke once.** The ignition reactions carry it, so a hit and a spreading fire release the same gases: GrassIgnites and Burning `{smoke: thick, steam: thin}`, TallGrassIgnites `{smoke: thick}`. A plant fire is mostly smoke; thin steam is the green plant's sap and never soaks or spreads.
  - **Spread:** `GasSpread.next` lays each cell `TerrainStateManager.cells_fire_takes()` names its fuel's gases, after spill and fade (with the board's planned tiles since #1430 and #1498, so the outline spreads a fire a queued hit lights). **The round runs gas before tiles** (`game._on_round_completed` and the Play API's twin), so the release lands on the frontier the tile tick then lights, and Alt's outline (`GasField.next_round`) is the round. The dev Step Gas button releases on the frontier too. *(Since #1660 the round opens with the weather's strike, `TurnBoundary.end_round`; Step Gas skips it. Below.)*
  - **Declared:** a TREE tile is not walkable, and gas lies only where a unit could stand (#508 ruling 5), so a burning tree's smoke goes nowhere; a forest fire smokes where it spreads into grass. *(Lifted by #1537, 2026-11-05: the tree's smoke spills onto the ground around it. Below.)*
  - A ground the Tiles page ticks burnable is seeded with thick smoke.
- **A reaction holds a LIST of gases.** `gases: Dictionary[Gas.Kind, Gas.Level]` replaces the `gas`/`gas_level` pair on `AttackData`, `TerrainReaction` and `ElementalReaction` together. Readers walk it through `Gas.released` (kind order), and the Attack Editor draws one level row per gas.
- **An Air hit disperses gas.** `Resources/TerrainReactions/Disperse.tres` (AIR) clears every gas on the cells the hit strikes, the wiki's Disperse. *(Since #1332, a hit that shoves blows it instead: below.)*
  - It is the first reaction **in the air** (`TerrainReaction.in_the_air`): it answers every struck cell whatever the attack's Targets says, since Targets is whether an element reacts with the GROUND.
  - It fires only where the cell holds gas as the board stands *(as the pass leaves it, since #1332)*. `ResolvedCellEffect.gas_cleared` folds first, so the END OF TURN forecast, the leash and both executors agree, and the board marks a cleared cell with the Air icon before Execute.
  - **Gust aims at any tile** now (Targets: both), so it can clear smoke on an empty tile.
  - Its equation is codev's to write: it is on the lint's PENDING ledger. *(Written 2026-11-08 as `A2 -> A2`, #1536: above, under the rulings behind the equations.)*
- **Ledger:** TallGrassIgnites, Burning and GrassIgnites come off NOT_YET_FOLLOWED.
- **The AI is blind to smoke** (#117): it neither seeks nor avoids a cloud. Its existing split term reads a smoke split the forecast stamps. *(Since #1514 a leader keeps out of the cells the round's smoke will drift onto, a walk asks only cells its squad can follow it to, and a Hard unit blows smoke onto an enemy leader to split its squad: ai-tactics.md → *Smoke and the leash*.)*

**Built 2026-10-22: ozone ([#1335](https://github.com/Phaazoid/Godoiosis/issues/1335), its second half).** Rulings 6 to 10 of the issue (Phaazoid@, 2026-10-18/19), as approved in the build plan:
- **Every shock hit makes ozone.** "Thunder is lightning in air" is now a natural reaction: `Resources/TerrainReactions/Ozone.tres`, keyed on SHOCK, with codev's `2QF + 2A2 -> 2QA + FA2 + F`.
  - It is the second reaction **in the air** (`TerrainReaction.in_the_air`, after Disperse), so it fires whatever the attack's Targets says: unit-only Zap Cannon, a map-only shock and a both-ways Zap alike.
  - It fires on every cell the hit struck and **every cell its current ran through**: both ends of each link the volley stamped (`AttackAction.arc_links`, `PlanResolver._current_cells`), never re-derived at playback.
  - Only the air half rides the current. The ground's reactions and an attack's own gas stay on the cells it struck.
- **Thin ozone on each.** Thin never spreads, so ozone stays where the shock landed and fades after its hold (`GasRules/OZONE.tres`, `hold_rounds` 2). Repeated shocks thicken a cell, and medium ozone spills like any gas.
- **Ozone lowers the heat where the alchemist stands**: `GasRules.air` `{"atom_fire": -10}` per level, one heat step per level, read through `BoardContext.air_at` at the caster's cell like every air gas. *(Since #1427 every shock also leaves thin heat haze on the same cells, +10 a level, so a shock cell reads Normal heat for the strike's own round and −1 once the haze has faded: below.)*
  - It moves damage only, never presence: a tile still catches and a fire still spreads in ozone (the 2026-10-14 ruling).
  - No shipped carving draws heat from the air yet (Blow Dry makes its own), so nothing's numbers move until Fireball's heat form ([#1333](https://github.com/Phaazoid/Godoiosis/issues/1333)). *(Built 2026-10-23: ozone lowers both Fireballs, below. Blow Dry draws heat since #1621, but it deals no damage, so ozone changes nothing it does.)*
  - The tile card and the Glossary's Atmosphere page compose the line from the file.
- **Ozone took THUNDER's gas slot by RENAME:** `Gas.Kind.THUNDER` is `OZONE` (the same int), its `SubstanceMap` gas row names `ozone` (`FA2`), and `GasLooks/THUNDER.tres` is `OZONE.tres`. Its glow and pixel lightning are kept as the charge a strike leaves, a first-pass look. The renderer's 8th and last slot stays free *(until #1427: heat haze took it, below)*; the `thunder` substance (`QA`) stays for the equations.
- **Electrocute's ozone is the struck cell's Ozone reaction,** not a second release from the unit reaction.
- **Ledger:** Electrocute now reads "the thunder (#1270) and the heat are not made", and Ozone.tres gets the same line. The reaction's `+ F` heat stays unreleased (dev, 2026-10-19), decided together with Melt's heat, since a heat gas would take the renderer's last slot. *(Decided 2026-10-23, #1427: it lands as thin heat haze, and both lines keep only the thunder.)*
- **Thunder, the clap on every shock strike, is [#1270](https://github.com/Phaazoid/Godoiosis/issues/1270)'s** (dev, 2026-10-22). Nothing in this build plays it.
- **The AI needs nothing new:** it prices ozone through the resolve (`ResolvedOutcome.air_steps`), and its seek key already reads the origin's air.

**Built 2026-10-22: Air blows gas along the line of the cast ([#1332](https://github.com/Phaazoid/Godoiosis/issues/1332)).** Phaazoid@ ruled on 2026-10-19 that Air both clears and pushes gas, and approved every recommendation of the plan in a Claude session on 2026-10-22 ([the plan](https://github.com/Phaazoid/Godoiosis/issues/1332#issuecomment-6351013446)):
- **The hit's own shove decides.** An Air hit that shoves (knockback above 0, mods included) blows the gas on each tile it strikes; one that shoves nobody disperses it as before. Gust (knockback 2) is a pusher now, so no shipped carving clears gas except where a push has no room to move. Not the recipe's last verb: shove stays authored on `AttackData` and verbs never move geometry (Phase 2, above), and a weapon's Air attack has no recipe.
- **As far as the hit shoves, the same at every level.** Gas weighs nothing, so the weight band never holds it. All of a tile's gases move together. *(Since #1660, 2026-11-12, as far as the shove the wind has lengthened or cut: the one length a body and its gas fly.)*
- **Along the shove's own direction:** the cardinal from where the hit was fired to the struck tile (`PlanResolver._shove_direction`, which the unit shove reads too), so a body and the gas it stands in fly together. A payload's centre has no line and disperses; a directional cone's side tiles go the way a unit there would be shoved. Not `struck_facings`, which would burst a shaped placed blast outward from its centre.
- **Stopped where spread stops.** It walks tile by tile through `GasSpread.can_cross` (a wall, a tree, a sheer ledge, a hole or the board's edge) and rests on the last tile it reached. With no room to move at all it disperses, so gas against a wall or a map edge is cleared. A unit never stops it, and it stops at a hole's edge where a shoved body flies over. *(Since [#1638](https://github.com/Phaazoid/Godoiosis/issues/1638), 2026-11-08, the board's edge no longer stops it: gas carried past the edge leaves the board, cleared as a dispersal is. Below.)*
- **Landing on gas is the deposit rule:** levels add per kind, capped at thick, and the hold starts over, so a cloud you keep blowing does not fade.
- **Read as the pass leaves it.** Dispersal and the push read the gas through the plan's earlier cell effects, what the batch apply will have folded by then: a Gust blows the steam a douse queued ahead of it, and a second Gust moves what the first blew in. This replaces the board-as-it-stands gate above. Fizzle, empowerment and the air reading keep the ground as it stands; they ask what a caster draws on. (Fizzle reads the units where the plan puts them since #1480 stage 4, above.) *(Since [#1498](https://github.com/Phaazoid/Godoiosis/issues/1498) stage 3, 2026-10-28, all three read the ground as the pass leaves it too, and a pass's tile changes land per volley rather than in one batch apply: above.)*
- **Law #2:** a push is a cleared tile plus an ordinary deposit on the landing tile, one effect per tile per hit, so the ghosts (the Air icon where it leaves, the gas's puff where it lands), both executors, the END OF TURN soak, the leash and the Split chip all fold it with no new field. Smoke blown under an enemy leader puts "Split" on the Gust's row. **Alt's outline folds the previewed plan's deposits** (every queued deposit, not only pushes), except while a pass runs; a fire a queued hit lights spreads in it since #1430 (below). *(Since [#1498](https://github.com/Phaazoid/Godoiosis/issues/1498) stage 2 it folds them while a pass plays too: the planned tiles are where each cell ends, so a cell playback has landed reads the same. Only the END OF TURN pass previews no plan, #1428.)*
- **One reaction:** `Disperse.tres` stays the only Air reaction in the air, its PENDING equation still codev's (dispersing and blowing both move gas without changing it). *(Its equation is `A2 -> A2` since 2026-11-08, #1536: one equation for both, since both move gas without changing it.)* Its popup still says "Disperses!".
- **The AI is blind to it** (#117): it never aims a Gust at a cloud. Its split term still prices a smoke split the forecast stamps. *(Since #1514 a Hard unit aims one to blow smoke onto an enemy leader when that cuts a member loose; steam blown onto anyone and a cloud blown for a later turn stay on #117: ai-tactics.md → *Smoke and the leash*.)*
- **Not built:** a drift animation along the cast (the gas jumps when the deposits land). *(The outline spreading a fire a queued hit lights: built 2026-10-23, #1430.)*

**Built 2026-10-22: Temperature Shock's meltwater wets the unit ([#1423](https://github.com/Phaazoid/Godoiosis/issues/1423)).** Phaazoid@'s ruling (2026-10-22), approving the plan with the checked state half:
- **Fire or heat on a Chilled unit leaves it Wet**, the `W2` of `F2 + 2QW -> Q2 + W2 + 2F`. One line of content, `add_states = [WET]` on `fire_chilled_temp_shock.tres`, through the door every setter uses.
- **The same hit does not dry it.** Every reaction is matched against the states held before the hit (E8), and a Chilled unit is never Wet (#1092), so Quick Dry cannot fire on the thawing hit. Chilled beating Wet is judged on what the hit leaves, and the hit removes Chilled, so the Wet lands. A second fire or heat hit is a Quick Dry.
- **It is an ordinary Wet:** no clock. It lasts until fire or heat dries it, ice chills it, or the mission ends; Electrocute does not use it up.
- **What it opens:**
  - A shock later in the same pass electrocutes (+5), and its current runs through the thawed unit (E4).
  - Ice after it is a Deep Chill (+5, three turns), so ice and fire alternate +5 combos.
  - Blow Dry on a Chilled ally still hurts (+5) and now leaves them Wet; a second Blow Dry dries them.
- **Preview:** a Wet chip beside the queue row's Shatter badge, whose glossary line says "applies Wet"; the health bars' forecast of a later shock; the Play API row's `gains` and `loses`. The icons over a unit show the states it holds, as for every state.
- **The AI** prices it through the resolve. It does not plan a thaw as a set-up on purpose, since the thaw scores on its own (#117).
- **The ledger's state half is checked:** `ReactionLint.unapplied_states` names a unit state whose substance a unit reaction's equation makes (in its outputs, not its inputs) that the reaction does not apply, and the lint suite reds on any. It has no ledger to list one on, since Temperature Shock stays listed for its heat *(it came off with #1427: below)*. A gas the reaction releases accounts for its substance: smoke is the gas and Smoked both.
- **Ledger:** Temperature Shock's line keeps only its heat and the +5. *(Off the ledger since #1427: below.)*

**Built 2026-10-22: steam scalds ([#1331](https://github.com/Phaazoid/Godoiosis/issues/1331)).** Ruled by Phaazoid@ in a Claude session (2026-10-22), approving a plan. This supersedes #508 ruling 9 (steam only wets).
- **Medium and thick steam scald; thin does nothing**, the soak's own threshold. Of the steam sources, Boils (medium), DouseBurning (thick) and a thick cloud's spill (medium) scald. Dried Off's and a burning plant's thin steam never do.
- **How much is content**: `GasRules.damage`, damage by level, where a level it does not name deals nothing. Steam is medium 2, thick 3, below fire's 5, so dousing a burning ally still helps them.
- **A scald is a tile hit, like fire's burn.** No reaction answers it, DEF never sees it and no limb goes. So Wet does not halve it: Quick Dry answers a delivered hit, and fire's own burn on a wet unit is a full 5. **Heat Insulation stops it** (`GasRules.damage_element`, HEAT: steam burns by heat and lights nothing). Every piece that grants either insulation grants both, so today the choice is invisible.
- **It still soaks, on the same row** ("Ann takes 3 from Steam", the HP arrow and a Wet chip), at the end of the unit's own side's turn. A unit already wet is only scalded. A heat-insulated one is only soaked. A Chilled one is scalded and stays dry.
- **It fells on fire's ladder.** A downed body holds 1 HP, so a downed ally lying in medium or thick steam dies at the end of its side's turn. Dousing the fire under a downed ally no longer saves them: get the body out of the cloud.
- **How:**
  - `RulesService.gas_damage_for` is the per-unit layer, `occupant_damage_for`'s twin. Under it, `GasRules.scald_at` is the authored number, and the one reader of `GasRules.damage` (the tile card's line reads it too).
  - `TileHitAction.end_of_turn` is the one composition of a unit's whole end of turn, in play order: gas, then sky, then burn. Both the forecast and the pass call it. It threads a COPY of the body between damage rows (`LethalityRules.land_rung` lands each scald's rung on it), because steam over fire is two damage rows and the burn is predicted on the HP the scald leaves. The body it is handed is never written, since the health bars ask this every frame. The copy is made only when a gas on the cell scalds (`GasRules.scalds`, the authored check before insulation, #1480), so a burn or a soak alone copies nothing.
  - The Play API reports the damage line, and the tile card's gas row says "3 damage at end of turn".
- **The AI avoids ending in scalding steam** while a safe cell offers the same: `AITactics._is_hazard` asks `RulesService.gas_damage_at`, beside the burn. It still scores no end-of-turn row in the resolve (#117).
- **Declared, then built by [#1428](https://github.com/Phaazoid/Godoiosis/issues/1428) (2026-10-23):** the board's health bar showed no end-of-turn damage, fire's or steam's, because the rows never write the plan's hypo. It now draws them in the same amber as a queued hit, for every unit of the side whose turn is ending, so a downed ally lying in scalding steam shows its death.

**Built 2026-10-23: Fireball's two forms ([#1333](https://github.com/Phaazoid/Godoiosis/issues/1333)).** Phaazoid@ ruled on 2026-10-19 that a simpler Fireball pulling loose heat should be the basic form. c3potheds@ wrote both recipes (Discord, 2026-10-23), and Phaazoid@ ruled to build both the same night. He approved [the plan](https://github.com/Phaazoid/Godoiosis/issues/1333#issuecomment-6375330073) in a Claude session the same day, taking every recommendation:
- **Fireball is `Bind(F, F) + Push(F2)`:** it binds two loose heats into flame and pushes it. Flame decaying into heat is the natural direction, so making flame takes a Bind. *(Since #1621 the Push is gone, `Bind(F, F)`: the Bind's flame is what the hit carries, so it costs one verb and fits a small rune. Its damage is unchanged.)*
  - Fire 4. *(Fire 2 since #1530, 2026-10-30: depth.)*
  - No material, so it never fizzles: heat is in every cell's air.
  - It draws heat, so snow and ozone weaken it and rich heat strengthens it. Vital air no longer moves it.
  - One edit to the library file reached every rune that holds it (#1313).
- **Greater Fireball is `Break(F, A) + Bind(F, F) + Push(F2)`,** a second library carving.
  - It breaks heat out of vital air and binds it with the air's own heat.
  - Three verbs, so it needs a large rune. Fire 5, Air 1. *(Fire 2, Air 1 since #1530.)*
  - Power 7, Fireball's 5 plus two: at Normal air the two forms differ only by their authored power, and the air makes them diverge.
  - It draws vital air and heat, so it out-hits the basic wherever vital air is above 10%, codev's "strict upgrade". No weather or gas moves vital air.
  - The Lightning Tome holds it in Fireball's place (Zap Cannon 3 + Greater Fireball 3 fills the tome's 6). Its one carrier is Castle Assault's enemy Soldier5. No player unit can channel it yet: Celest, the deepest, is Fire 3. *(Since #1530 she is Fire 2 again and it asks Fire 2, Air 1, so she would channel it on the wildcard. No player rune holds it.)*
- **A step draws what it needs beyond what earlier steps made** (`CarvingRecipe.drawn_from`). Greater Fireball's Bind binds two heats and its Break freed one, so the air gives the other. A Break frees one of each argument, so breaking flame frees both heats a Bind then needs.
  - Before, a need any earlier step had made was never drawn, which left Greater Fireball reading vital air alone.
  - No other library carving changed: Blow Dry's Push needs the one heat its Break freed, and Zap Cannon's Bind the same. *(Blow Dry has had no Break since #1621: its Push draws the air's heat.)*
  - Fizzle does not count: `Bind(F, F)` needs only heat present, and the air's one is enough.
- **Damage**, for a Fire 3 caster:

  | Air where the caster stands | Fireball | Greater Fireball |
  |---|---|---|
  | Normal | 8 | 10 |
  | Light Snow, thin ozone | 7 | 9 |
  | Snow, Blizzard, medium or thick ozone | 6 | 8 |
  | Heat 40% | 10 | 12 |
  | Vital air 30% | 8 | 12 |

  Heat floors at 0%, so on a Normal board a blizzard reads the same −2 as snow.
- **Aura sweep:** only the Isaacs in Prolog and the verticality fixture went from channelling Fireball (Fire 2, with a wildcard) to refused. Both rose from Fire 2 to 3 inside their affinity, and their Fireball deals one more. Every other carrier still channels it: Celest, Castle Assault's soldiers, the Kindlers, Ashwright, Kilnmaster. The Kindlers (Fire 3, Air 1) now lean on the rune's wildcard, which spends nothing. *(Undone 2026-10-30 by #1530: Fireball asks Fire 2 under depth, so the Isaacs are back on Fire 1 and channel it on the wildcard, and the Kindlers channel it outright.)*
- **Readouts:**
  - The queue row names the air's share ("Thin heat: −2").
  - The Play API prints "air: heat −2".
  - The Scenario tab's air tooltip says which carving draws what.
  - The Glossary still names no carving's recipe (#75).
- **The AI** prices it through the resolve; its seek key already reads the origin's air.
- **Not built:**
  - Zap Cannon is unchanged. c3potheds@'s basic spark, `Bind(Q, F) + Push(QF)`, is unruled. It would be a medium anywhere carving drawing aether and heat, with today's Zap Cannon as its upgrade. *(Built as Spark in #1621 slice 2, 2026-11-11, below.)*
  - His limiting-ingredient idea, where extra heat without extra aether makes heat rather than lightning, is an idea only: no rule caps a product by its scarcer input.
  - Heat can fall two steps below Normal and rise eight above it. Whether typical temperature needs a retune for the progression is codev's balance question.

**Built 2026-10-23: released heat lands as a heat haze ([#1427](https://github.com/Phaazoid/Godoiosis/issues/1427)).** Phaazoid@ ruled on 2026-10-23 that the free heat three equations make lands as a heat gas ([on #1335](https://github.com/Phaazoid/Godoiosis/issues/1335#issuecomment-6357154577)). c3potheds@ agreed that heat is another kind of gas, and left how fast it fades to feel. Phaazoid@ approved every recommendation of the plan in a Claude session the same day ([the plan](https://github.com/Phaazoid/Godoiosis/issues/1427#issuecomment-6375338024)):
- **Heat haze is the eighth `Gas.Kind`**: `HEAT_HAZE`, shown as "Heat Haze".
  - It is free heat: its `SubstanceMap` gas row names `atom_fire`.
  - Its rules, `GasRules/HEAT_HAZE.tres`, move the air and nothing else, so it reaches a carving through `BoardContext.air_at` like every air gas.
- **Who releases it, and at what level.** The equation's count is the level:

  | Reaction | Heat made | Haze left |
  |---|---|---|
  | Melt (fire or heat on ice) | `2F` | medium, on the thawed tile |
  | Temperature Shock (fire or heat on a Chilled unit) | `2F` | medium, on the unit's cell |
  | Ozone (every shock hit, in the air) | `F` | thin, on every cell it struck and along its current |

  Medium spills a thin cross onto its four sides at the round tick, and thin never spreads. Two releases on one cell stack: a melt under a Chilled unit leaves thick.
- **+10% heat a level**, one heat step (`Atmosphere.step_of`) and ozone's mirror. A carving that draws heat and is cast from inside it gets thin +1, medium +2 and thick +3. The tile card reads "Heat Haze, medium: heat +20%", then "Heat 40%, +2".
- **It holds one round a level** (`hold_rounds` 1, where every other gas holds 2), because heat leaves fast. A melt's haze is medium until the round ends, then a thin cross for one round, then gone.
- **On a shock cell it cancels ozone at first.** Thin ozone (−10) and thin haze (+10) are summed before steps, so the strike's own round reads Normal heat: the strike's heat. Once the haze fades at the round's end, ozone's −1 shows for its second round. Ozone's −10 is unchanged. The timing is the knob: `hold_rounds` on either file, or ozone's `air`.
- **Damage only, never presence** (the 2026-10-14 ruling). It gives no state, deals no damage and holds no one, and a gas triggers no reaction, so it lights no grass, dries no unit and melts no ice. `tests/items/test_atmosphere.gd` holds any gas made of an ambient substance to raising that substance and touching nobody.
  - *Declared:* as a real gas it is a real source (#1328), so a carving that needs more than one heat (`Push(3F)`) holds beside it, which a fire still does not allow. No shipped carving needs more than one. *(A fire allows it since #1532, 2026-10-30.)*
- **It moves both Fireballs**, which draw heat since [#1333](https://github.com/Phaazoid/Godoiosis/issues/1333) (above).
  - For a Fire 3 caster, Fireball deals 8 at Normal: 9 cast from thin haze, 10 from medium, 11 from thick. Greater Fireball deals two more in each.
  - On a freshly shocked cell, ozone and haze cancel: Fireball deals its Normal 8 for the strike's round, then the thin-ozone 7 once the haze has faded.
  - Blow Dry makes its own heat, so the haze does not move it. *(It draws the air's heat since #1621, but it deals no damage, so the haze still changes nothing it does.)*
- **An Air hit:** a Gust blows it along the shove (#1332). A hit that shoves nobody, or has no room to move it, clears it *(and so does one that carries it past the board's edge, since #1638)*. A cleared cell reads the board's own air again (Phaazoid@ on Discord, 2026-10-23).
- **Ledger:**
  - Melt and Temperature Shock come off NOT_YET_FOLLOWED; Temperature Shock's +5 note survives in the rulings above.
  - Electrocute and Ozone keep only the thunder (#1270).
  - The gas sweep now checks all three releases against their equations.
- **The renderer's eighth and last slot is spent.**
  - No shader changed, since the per-kind arrays were already eight wide.
  - `tests/law/test_gas_look_coverage.gd` now reds a kind count past the cells texture's one-byte mask.
  - The look is a first pass: [presentation-effects.md](presentation-effects.md) → *Gas*.
- **The AI** prices it through the resolve, and its seek key reads the origin's air (parity row `air`). It never walks into a gas for its air (#760).
- **Not built:**
  - Heat dissolving into liquids or solids: `Extract` heat from a hot object, `Infuse` it to boil water. c3potheds@ floated it, and it is not ruled. His limiting-ingredient idea is in Fireball's block above.
  - ~~A refractive shimmer~~: built by [#1460](https://github.com/Phaazoid/Godoiosis/issues/1460), 2026-12-26 (presentation-effects.md → *Gas*).

**Built 2026-10-23: the previews of a queued fire's spread and of the round's smoke split ([#1430](https://github.com/Phaazoid/Godoiosis/issues/1430)).** Two Law #2 gaps #1335 and #1332 had declared, closed by a plan Phaazoid@ approved in a Claude session (2026-10-23), with his rulings that the warning is the red tether and the red is the stranding move's own:
- **Alt's outline spreads a fire a queued hit lights.** `TerrainStateManager.cells_fire_takes(planned)` reads the tiles as those planned tiles leave them (`PlannedTiles`, whose landings use `apply()`'s fold; [#1498](https://github.com/Phaazoid/Godoiosis/issues/1498) stage 1 replaced the `projected_states_at` fold over a deposit list), and `GasSpread` asks it with the board's planned tiles. The outline's board carries the previewed plan's, so every tile the queued fire takes next round outlines its ground's gases, and a fire a queued douse puts out outlines none. The round's board carries none, so the round is unchanged.
- **The round's smoke split shows before it happens.** Smoke the round spills onto a leader shortens its leash, and the first contact sweep after it (`TurnBoundary.start_turn` → `enforce_contact`, the next turn start) ejects whoever it no longer reaches. `SplitForecast.round_leavers` names them: in range on the board this plan leaves, out of range once `GasField.next_round` has moved the gas, read through `SquadCohesion.reach_in` (the reach rule with the gas passed in) and `field_within`.
  - **Its readout is the red tether** (`SquadLines2D.Strain.STRAIN`, the red a stranding move draws), wherever a squad's lines stand: hovering, selecting, both move modes and aiming, at the cells drawn, so a hovered leader ghost a tile out of the spill shows the squad holding. Both sides: on an ENEMY squad it means "if they hold still", since the round comes after their turn.
  - **One board, one rule:** `game.previewed_plan()` and `game.next_round_board()` (moved from battle3d) are what the outline and the tether both rule on, so the red never disagrees with Alt.
  - A member already out of range is the pass's own split (the Split chip), not the round's.
- **Declared:** the forecast's premise is the outline's, this plan landed and nobody moving after it, so a later squad's orders, the other side's turn and a COH effect lapsing at the turn start are not foreseen. The Play API prints no next-round leash, as it prints no outline. The AI does not price a round's split (#117). *(Since [#1514](https://github.com/Phaazoid/Godoiosis/issues/1514) a leader keeps out of the cells the round's smoke will drift onto, as a hazard rather than a score: [ai-tactics.md](ai-tactics.md) → Smoke and the leash.)*

**Built 2026-10-27: the first mission that authors air and weather ([#1508](https://github.com/Phaazoid/Godoiosis/issues/1508)).** Until now every board played at Normal air under a clear sky. Phaazoid@ chose among measured options in a Claude session (2026-10-27):
- **The Dry Field is locked to Ashfall, heat 40% (+2) and vapor 0% (−1)**, under its own Forest Fire look (*"Would not make sense for this map to be rainy"*). The hot, dry air turns against the player:
  - The enemy Ashwright's Fireball deals 10 to each unit in its cross, where Normal air deals 8. A Wet unit takes 5 (Dried Off).
  - Isaac's Freeze deals 6, where Normal air deals 7.
  - *(Since #1530, 2026-10-30, Ashwright is Fire 2 and Isaac Water 1 again, so each hit above is one lower: the Fireball 9 where Normal deals 7, the Freeze 5 where Normal deals 6.)*
  - Aldin's Heal draws aether and stays at 7.
  - Ashfall is a look only, so it soaks nobody. The fire spreads and smokes as before: the air moves damage, never presence.
  - Rain was ruled out. It does not douse fire (#277), so the grass would burn on in a downpour, and soaked units would take half from every Fireball. *(Since [#1660](https://github.com/Phaazoid/Godoiosis/issues/1660), 2026-11-11, rain does douse: it strikes every tile's ground with water at each round's end. The Dry Field stays locked to Ashfall.)*
- **Prolog is locked to no weather**, as the mission that introduces the game. It already authored none.
- **A map may draw its weather** ([#1509](https://github.com/Phaazoid/Godoiosis/issues/1509)). The dev's vision is maps where several weathers may happen, by chance. Ruled: one is drawn when the mission starts and shown before the player commits, and play is deterministic from there. **Built 2026-10-27, as a general change to board authoring:** a board may offer a set of weathers with authored weights (`ScenarioData.weather_odds`), authored on the dev tools' Properties page. A mission start draws one and a restart keeps it, and a board with no set stays locked to its one weather. No board offers a set yet, so the Ford is still its first content and stays Normal until that is authored.
- **Authored through the dev tools' own Load and Update** (`ScenarioManager.save_scenario`, authored). Before the edit, Update wrote the committed file back byte for byte.
- **Declared: no demo mission can make heat haze yet.** Ice forms only on water, and the Ford is the only demo board with water. No Ford unit can channel a fire carving. *(This counts only melt and thaw. Every shock hit has also left thin heat haze since #1427, and the Ford's roster offers the Electric Rune (Zap's, Spark's since #1621 slice 3) and its Yellow Diamond.)*

**Built 2026-10-30: aura demand is depth ([#1530](https://github.com/Phaazoid/Godoiosis/issues/1530)).** Phaazoid@ ruled in a Claude session (2026-10-28 to 10-30), after *"Fireball needing 4 F, that's a lot"*:
- **A carving's demand, per element, is the most atoms any ONE verb works on**, that verb's arguments counted together. It is never summed across verbs: `Bind(F, F) + Push(F2)` asks Fire 2, since the flame it binds is the flame it pushes. Summing counted an atom again each time a verb touched it.
  - Fireball went from Fire 4 to Fire 2, and Greater Fireball from Fire 5, Air 1 to Fire 2, Air 1. The recipes table above is re-derived. A one-verb carving keeps its number.
  - Unchanged: the anchor, both wildcard pools, damage (power plus the whole pool in each delivered element), rune capacity in verbs, the temper rule (reading the smaller numbers), materia and fizzle.
  - It departs from c3potheds@'s level rule (atoms minus one) for every carving of more than one verb. Phaazoid@ has spoken with him.
- **Today's substances are placeholders.** No substance holds more than two atoms of one element, but that is no cap on the design.
- **The Phase 2 and #1333 aura raises are reverted** (the note under Phase 2), each through the dev tools' own save:
  - The Fire 2 carriers (Celest, Castle Assault's soldiers, Ashwright, Kilnmaster) channel Fireball outright, for 7 at Normal air. The Fire 1 Isaacs lean on the wildcard, for 6.
  - Marco (Water 1) channels Pressure Spray on the wildcard. His Splash is refused.
  - Units authored after Phase 2 keep their aura: the Gorge's casters and Castle Assault's Soldier5.
- **The rune card's bars draw the depth with no code change.** They count `demand_of`, the full demand ([#962](https://github.com/Phaazoid/Godoiosis/issues/962)'s fork R, settled R1 by #1521).
- **Declared: a tie for the most-demanded element goes to the first one named.** Freeze asks Air, Water and Aether 1 each, so its computed temper is Air. That matters only when a carving tempers a BLANK rune, and every authored rune's temper is already set. Out of scope while every rune is authored. Once rune creation is in the game, the player must see how a carving will temper a blank rune before carving it (Phaazoid@).
- **How:** `CarvingRecipe._derive` is the one change. Every reader goes through `demand()`: the channel ladder, `RuneData`'s temper rule, `AuraRing`, the rune card and the attack editor's readout.

**Built 2026-10-30: what each thing is made of is authored, and a fire lends heat ([#1532](https://github.com/Phaazoid/Godoiosis/issues/1532) slice 1, closing [#1535](https://github.com/Phaazoid/Godoiosis/issues/1535)).** The first of three slices toward authoring the alchemy in the dev tools (*"I'm going to need to be able to create equations for the new alchemy, and set tiles and reactions as sources of elements"*). Phaazoid@ ruled on the plan posted on the issue, in a Claude session the same day:
- **Four of `SubstanceMap`'s tables are authored data**, one file, `Resources/SubstanceMap.tres`: the grounds, tile states, gases and unit states. `SubstanceMap.authored()` reads it through Godot's resource cache. Its rows are game-wide, one per member: the four grass tiles of the sheet cannot disagree. *(The grounds table retired with #1315, 2026-11-05: a ground's makeup is its tile's own column, so two grass tiles may now differ. See the mineralogy block below.)* A single tile or cell being a source is a vein, [#696](https://github.com/Phaazoid/Godoiosis/issues/696)'s scope, to be read beside these rows rather than as a second answer. *(A fifth table, **veins**, joined with #696, 2026-11-07: what each kind of vein holds.)*
- **What stays code:** `ELEMENTS` and `CARRIED_AS_TOO`, what a hit of each element IS. They are the element vocabulary, read backwards for every carving's hit, not a source. The open-water gate (ice is a floor, not a well) is a rule, not content.
- **A row may name several substances**, and a cell lends every one. **An empty row holds nothing**, which replaces the old `none:` lines. Their two reasons: COVER is an entrenchment, a shape dug in the ground; VOID is a hole, which holds nothing.
- **What the move changed in play is one row.** **Burning is flame and heat** (`flame + atom_fire`), so a fire or a lit prop (which reads Burning's row) is a real source of heat: `Push(3F)` holds beside one, and two cells away it fizzles "needs a source of heat within 1 tile". `GIVES_OFF` stays gone. Grass, tall grass and trees name the dirt they stand on (`ON_DIRT` is gone), and every other row names what it named before.
- **A source feeds what is PRESENT, never what EMPOWERS** (ruling A). `Materia`'s three empowerment rules (open water, rock, something alight) are a declared second reading and did not change: a ground authored as flame lets `Push(F2)` hold beside it, without the +1 a real fire gives. Making empowerment follow the rows is its own issue, met first by veins. *(Veins kept the split, 2026-11-07: a vein's ROW feeds presence and its KIND empowers, `Vein.empowers`.)*
- **A reaction is a source through what it leaves** (ruling B): the tile states it adds and the gases it releases, each made of what its row says. Melt leaves heat haze, so it is a source of heat for as long as the haze lies there. Nothing else a reaction does is on the board to stand beside.
- **`ReactionLint` reads the rows, and naming any one of a row is enough** (ruling C). An equation about Burning must name flame or heat; naming neither is a DEGRADES finding that lists both ("never name flame or atom_fire, which Burning is made of"). Every shipped equation stays clean.
- **Tests hand their own map.** `CellSubstances.available_near` and the lint take an optional `map` (null is the authored file), the way they already take a catalog, so no behaviour test pins an authored row (the content razor). `tests/law/test_substance_map.gd` holds the file to a row for every member and a real substance for every id.
- **Not built:**
  - The page: the dev tools' Project › Alchemy, Sources. Built as slice 2, below.
  - Equations and substance formulas in the dev tools, and with them `CellSubstances.LENDS_NOTHING` becoming a tick on the substance. Built as slice 3, below.

**Built 2026-10-30: an attack's tile effect, and the Fire Wall ([#894](https://github.com/Phaazoid/Godoiosis/issues/894)).** Phaazoid@ reframed the ask in a Claude session: not one carving but a layer any attack can author in the dev tools, on tiles apart from where it hits.
- **Any attack may lay a tile effect** (`AttackData.tile_effect`, an element; `AttackData.TILE_EFFECTS` names the tile state it lays). Fire is the only one wired: it lays BURNING whatever the ground would take of the hit's element, so fire stands on stone. Once laid it is a regular fire, and on grass it burns and spreads as grass does.
- **Where:** the tiles the hit struck, or a second shape from the shared library (`tile_effect_shape`), set down and cut by walls and height by the hit's own rules (`Reach.get_effect_cells_from`).
- **How long:** the ground's own clock where it gives fire one (grass), otherwise the attack's `tile_effect_turns` (2 by default). A laid fire never re-times a state the cell already holds, so a brazier stays permanent.
- **Water fizzles, ice burns:** refused on open water as the hit's own reactions leave the cell (`Terrain.open_water_of`, which `BoardContext.is_open_water` now asks) and over a hole. On ice it lands and burns its life, until an ice rule exists.
- **A watch freezes its effect tiles when it arms**, beside its footprint, and a mid-battle save keeps them (`Watch.effect_cells`).
- **The look:** the aim ghosts the fire it would lay before the click (the ground ghost now draws the aim's forecast, over the aim fill). The rune and weapon cards say *Leaves fire where it hits — 2 rounds on ground that cannot burn*. The Attack Editor has a Tile effect section: the element, its life, and the effect-shape picker with its own grid.
- **Placeholder content:** the Fire Wall carving, `Bind(F, F) + Spread(F2)`, a self-anchored Line 3 that lays fire where it hits, on the Fire Wall Rune (medium, Fire), which nobody carries. Hand it out from the Unit Editor.
- **A laid fire is Burning, so it lends flame and heat to a later cast** like any fire (#1532 slice 1, above). **An authoring save writes the board as last painted (#1507)**, so a wall cast while authoring is not saved: it lands through the pass, like any fire.
- **Declared, not built:** the AI prices the cast by its damage alone (the parity ledger's `cell_effects` gap, #117); an ice rule.

**Built 2026-10-30: the Sources page ([#1532](https://github.com/Phaazoid/Godoiosis/issues/1532) slice 2).** The rows slice 1 made authored have an editor, the dev tools' **Project › Alchemy** page. Phaazoid@ approved the mock in the real dev window and the plan the same day:
- **One row per member, in four groups** (Grounds, Tile states, Gases, Unit states), the same members `tests/law/test_substance_map.gd` holds to a row. A row is substance ids joined by `+`, and an empty row holds nothing. *(Three groups since #1315: a ground's makeup moved onto each tile, edited on the Tiles page, and the tab says so in one note line.)*
- **An edit is live.** A valid row is written onto the authored map as it is typed, so the next cast reads it with no save; the open plan is re-resolved and the enemy ranges dropped. A row naming no real substance, or one twice, shows the reason in red and is not written.
- **The readout beside a row is `CellSubstances.present_from`**: the parts walk `available_near` runs, extracted rather than walked a second time, so it names what a cast beside that thing finds, parts included. Water's row adds that ice offers Frozen's row; Burning's that every lit prop reads it. *(Water's note left with the Grounds group, #1315.)*
- **Save asks first and Reset puts the file back**, the live-page idiom (#1376).
- **The Tiles page names its ground's row, read-only** (his ruling): *Made of: …  (edit on Project › Alchemy)* under *Every <Kind> tile*, re-read whenever the page is shown. *(Superseded by #1315: the Tiles page now EDITS the tile's own makeup.)*
- **A vein gets no row here.** It is per tile or per cell ([#696](https://github.com/Phaazoid/Godoiosis/issues/696)) and adds to these rows, authored wherever #696 puts it. *(Since #1315 a tile's makeup is its own column, so a per-TILE vein can be a tile whose column names its substance; a per-CELL one is still #696's to place.)* *(Superseded by #696, 2026-11-07: a per-cell vein got a row after all, the **Veins** table, because what a vein of one kind holds is one game-wide question, as for a gas.)*
- **Not built here:** the page's Substances and Reactions tabs. Built as slice 3, below.

**Built 2026-10-31: the Substances and Reactions tabs ([#1532](https://github.com/Phaazoid/Godoiosis/issues/1532) slice 3).** Project › Alchemy is now three tabs: Sources, Substances, Reactions. Phaazoid@ approved the mock in the real dev window, with its three recommendations, and the plan the same day:
- **Each substance is edited whole**, as a copy: its name, formula, phase, and whether it lends its parts. Beside the form: its atoms, what a cast beside it finds as well as it, and the lint. **A formula the lint blocks is never saved** (an unknown id, a substance that contains itself), because play reads a formula: it is what a compound lends. A new substance's id is lower-case letters, digits and `_`, since that is how a formula or an equation names it.
- **Whether a compound lends its parts is a tick on the substance** (`lends_its_parts`), replacing the `LENDS_NOTHING` list in code (his ruling). Green and dry plant have it off, so nothing changed in play.
- **No Delete** (his ruling): equations, recipes and Sources rows name a substance by text, and nothing would sweep them.
- **Each reaction is edited whole**, unit and ground alike, from one picker: when it fires, what it does, what it releases, its equation, and how it shows. The equation is checked as it is typed, with every line the lint would give CI: Balanced, or what does not balance, the gases it makes and never releases, the states it leaves and never applies.
- **A reaction with no equation, or an unbalanced one, still saves, with an amber warning** (his ruling). Nothing in play reads an equation, so CI is the gate, as it was before the page.
- **A new reaction fires in play at once**: a Save As re-reads its folder, and a new ground reaction re-wires the board's fuel through the same door the Tiles page's burnable tick uses.
- **Blaze is never offered**, though it is still in the TileState enum (`Terrain.RETIRED_STATES`).
- **Not built:** a texture picker for a reaction's icon (it shows the file name, set in Godot's own inspector).

**Built 2026-11-05: a burning tree smokes the ground around it ([#1537](https://github.com/Phaazoid/Godoiosis/issues/1537)).** Phaazoid@ ruled on 2026-10-30 that a burning tree's smoke should spill onto the walkable ground around it, and approved the plan's play-first defaults in a Claude session on 2026-11-05:
- **One rule for every release, not a tree rule.** Gas released on a cell that cannot hold it (`GasSpread.holds_gas`: a tree, a wall) **spills to that cell's open sides**: `GasSpread.released_onto`, which all three release sites ask. Those are a hit's deposits (`PlanResolver._resolve_cell_effects`: a ground reaction, an air reaction, the attack's own gas), a unit's reaction (`_release_reaction_gas`), and a fire spreading at the round tick (`GasSpread.next`'s ignitions). So a shock on a tree leaves its ozone and heat haze on the tree's sides, and a gas carving over a tree lays the tree's share beside it.
- **Four sides, each at the full level released, ADDED** to what lies there (a deposit's add-and-cap). A lone burning tree in grass leaves thick smoke and thin steam on every open side. Sides that two burning trees share take both, so thin plus thin steam is medium, which soaks and scalds.
- **An open side is one gas may cross onto**: it holds gas, and the edge is one a unit could step (`RulesService.height_step_ok`, ruling 6). A sheer ledge or another tree stops it. A cell with no open side, or a hole, loses its gas, so a forest smokes at its edge.
- **No new look.** The gas volume rising from the sides covers the tree's column. Nothing is conserved, as with every deposit; whether spread must conserve matter stays deferred, below.
- A spill lands the way a push does (#1332): in the side's own effect when the same hit struck it, after that tile's clear, otherwise in a new effect caused by the hit. So the ghost before Execute, the planned tiles, Alt's outline, the leash, the split forecast, both executors and the AI's drift avoidance all read it with no reader of their own.

**Built 2026-11-05: mineralogy defaults ([#1315](https://github.com/Phaazoid/Godoiosis/issues/1315), slice 1).** Phaazoid@ and c3potheds@ chose defaults to play with over more debate, recorded on the issue, and Phaazoid@ approved the plan in a Claude session the same day. Every value below is tweakable once felt.
- **The ground is built from three earths:** silica `QFAE2` (already a substance), alumina, which is clay, `QFA2E`, and chalk, which is lime, `WE2`. Limestone is `chalk + ash` (`WE2 + AE`). Alumina, chalk and limestone are new substance files.
- **What each ground is now:**

  | Ground | Substance | Holds salt? |
  |---|---|---|
  | dirt | `loam` = `silica + alumina + chalk + ash + W2` (renamed from `dirt`) | no; its water comes out by Extract alone, its ash is free |
  | stone (rock walls, boulders, props, and the three cut-stone floors) | `sandstone` = `E2 + QFAE2` (renamed from `stone`, formula unchanged) | yes |
  | mud | `loam + W2` | no (it had dirt's salt); its own water stays free |
  | water | `water` | no; unchanged, and frozen water still offers ice |

- **Rock Throw `Push(2E2)` pushes salt**, so it works only beside a ground that holds some: sandstone. It stops on dirt, grass, trees and mud, which the ruling accepted.
- **Grass is painted by the level author, never derived.** Nothing to build: it was already per tile.
- **What a tile is made of is its own TileSet column**, `made_of` on `Resources/TestTiles.tres` (a list of substance ids), read through `GridUtils.made_of` and `BoardContext.made_of_at`, so two grass tiles may differ. **The per-kind `SubstanceMap.grounds` row is retired** (Law #4: one answer, not two side by side). The Tiles page edits a tile's makeup live on every tile, flat ground included; a change reaches the next cast and re-reads the plan, and *Save tile fields* writes it. The Sources tab keeps tile states, gases and unit states. `ReactionLint` reads "the Grass ground" as every Grass tile's column together, so every shipped equation stays clean.
- **Only an Extract draws out a held part.** `Substance.extract_only` names parts of a compound that are present to an Extract step alone (loam holds its water). A passing Extract MAKES what it draws, so later verbs find it: `Extract(W2) + Push(W2)` works beside dirt, while a lone `Push(W2)` fizzles "only an Extract draws out the water here". A part free from any other source stays free. Before this, Extract parsed and did nothing.
- **Nothing is used up.** Sources stay permanent (`alchemy-kit.md` → *Sources — two kinds*); parching a ground would reverse that, and is the dev's call.
- **Placeholder content:** Wellspring, `Extract(3W2) + Push(3W2)`, a Line 3 water jet on the Wellspring Rune (medium, Water), which nobody carries. Hand it out from the Unit Editor. It works wherever dirt, grass, mud or a river is in reach, and fizzles where nothing but stone is. *(Retired by #1621, 2026-11-11, with the Wellspring Rune: Pressure Spray took its recipe and fires it.)*
- **Not built in this slice:** the four new tiles, which came in slice 2 (below). Empowerment still follows `Materia`'s three rules (rock empowers Earth); making it follow the column was to be [#696](https://github.com/Phaazoid/Godoiosis/issues/696)'s door. *(#696, 2026-11-07, built veins as their own per-cell layer instead, so a tile's column still feeds presence only; whether empowerment should follow it is unfiled.)*

**Built 2026-11-05: four new grounds ([#1315](https://github.com/Phaazoid/Godoiosis/issues/1315), slice 2).** Phaazoid@ approved the look from a mock in the real game and ruled limestone DIRT.
- **Sand, clay soil, chalky soil and limestone** are a new atlas source on `Resources/TestTiles.tres`: source 2, `Art/Board/Grounds.png`, placeholder pixel art in the Solaria sheet's style.
  - Each is Kind DIRT, walkable, with move cost 1.
  - Each is made of one earth: sand `silica`, clay soil `alumina`, chalky soil `chalk`, limestone `limestone`.
  - They are on the Tile Brush and each has a Tiles page, where one Made of edit changes it.
- **Limestone is DIRT, not ROCK** (his ruling). It wears earth sides in 3D, and it is not an Earth source for empowerment, which `Materia.sources_at` still answers by kind.
- **None holds salt or water.** Rock Throw stays greyed beside them, and Wellspring (Pressure Spray since #1621) fizzles with only these in reach, as it does on stone.
- **Nothing reads silica, alumina or chalk yet.** #1621's starter list is what will. *(Since #1635, a shock fuses sand, a fire bakes clay soil and vitriol corrodes chalky soil, below.)*
- **Walkable ground with a kind must name its makeup** (`tests/law/test_substance_map.gd`), so the next new ground cannot ship with every carving silently fizzling on it.
- **Not built:** the ground reactions (quicklime, brick, gypsum and the rest), which are not ruled. *(All five are built as working defaults, #1635, below: quicklime, brick and thunderstone in slice 1, gypsum and ore roasting in slice 2.)*

**Built 2026-11-05: Quicken and Still, the round clock ([#1311](https://github.com/Phaazoid/Godoiosis/issues/1311)).** Phaazoid@ approved the plan in a Claude session the same day. Every default below is one to change once played.
- **A mark holds X, not the whole cell.** A carving with `Still(X)` or `Quicken(X)` lays a time mark on every tile it strikes, one per substance its time verbs name. A tile state or gas on that tile is held or quickened when its `SubstanceMap` row makes X present, the parts it lends included. So `Still(F)` holds a fire (flame and heat) and leaves the smoke over it alone. `Pace` is the one answer.
- **Only the round clock is touched.** A held fire still burns whoever stands in it, and a hit in a pass still changes a held tile: a douse still puts a held fire out. A unit's own state clocks are out of scope.
- **Held:** the round leaves it as it is. A held fire's clock stops and it spreads nothing. A held gas keeps its level and age, spills nothing, and takes no raise or fresh smoke while it lies there. Arrival is not stopped: fire may catch on a stilled tile and gas may drift in, and from the next round it is held too.
- **Quickened:** it ticks twice. The round runs a second tick for quickened things only, so inside the circle a fire's front moves two tiles a round and burns down twice as fast, and a tile the first tick lit loses a turn to the second. A quickened gas spills and fades twice.
- **How long:** `TransmutationData.time_rounds`, default 2, which is the end of the round it is cast in and the next. A new mark on a substance replaces the old one. Where a Still and a Quicken both reach one thing, Still wins.
- **The forecast is the round.** Both ticks' fire catches are read from one snapshot (`TerrainStateManager.cells_fire_takes_again`), so the gas round, which runs first, forecasts both, and Alt's outline and the round share `GasSpread.next`. A queued Still shows in the outline before it executes. Declared edge: a fuel authored to relight Scorched ground (none is) would relight a burnt-out tile a round later than a literal second tick; the round and the forecast still agree.
- **Saves** carry each mark with its rounds left. An authored save carries none, as it carries no live clock (#1483).
- **Placeholder content:** Stillness (`Still(F)`) and Quickening (`Quicken(F)`), each a point aim at range 3 over Square 3 (the aimed tile and the eight round it; Wide 3 Deep 2 until #1704) that deals no damage, on the Stillness Rune and the Quickening Rune (medium, Fire), which nobody carries. Hand them out from the Unit Editor. Heat is in every tile's air, so they work anywhere for a caster with Fire 1. *(Since #1621, Phaazoid@ 2026-11-11, Quickening shows as **Conflagration** and lasts 3 rounds (`time_rounds` 3), and its rune reads Conflagration Rune. The files keep their old names.)*
- **The readout** (built 2026-11-06 to a mock Phaazoid@ approved): a marked tile wears a half-size badge in its top-right quarter, the held one or the quickened one (`OverlayManager.TIME_MARK_ICONS`, placeholder art), held winning on a tile with both. It is ghosted while the cast is only queued (`ResolvedPlan.pending_deposits`) and solid once it lands. The tile card adds one Ground line per mark, *"Held (Heat) — Nothing made of it changes at the round's end: … 2 rounds left."*, from the `Glossary` terms Held and Quickened. The Play API prints a mark in the preview's deposits and in the `terrain` view. The AI casts neither verb: nobody it plays carries them (#117).

**Built 2026-11-07: Smokescreen, a carving that lays a smoke cloud ([#1421](https://github.com/Phaazoid/Godoiosis/issues/1421)).** Phaazoid@ has not ruled on #1421; he approved a plan of working defaults in a Claude session the same day. Every default below is one to change once played.
- **The cloud does the blinding, not the hit** (c3potheds@'s answer, 2026-10-23). The carving's `gases` (#508) lays smoke on every tile it strikes, through `ResolvedPlan.deposit`, and Smoked (#1335) does the rest. A blinding hit would need a new seam: smoke carries no element, so no reaction can key on it.
- **Smoke is the molecule `A2*AE`**, no longer the compound `AE + A2`. A Bind makes only a molecule (`AlchemyFormula.resolve` skips compounds), so this is the only way `Bind(A2, AE)` makes smoke. The atoms are unchanged, so the plant fires' equations still balance. A molecule lends no parts, so inside a cloud inert air drops back to the air's one, and a `Still(A2)` or `Quicken(A2)` no longer touches smoke. No shipped carving asks for either. *(Since #1621 Smokescreen is `Push(2AE)` and lays its cloud through `gases` alone, so no shipped carving binds smoke.)*
- **Where ash comes from:** ground made of loam or limestone already lends it free (#1315), so on grass, tall grass and mud the cast works anywhere. On ground with none (sandstone, the bare earths, water) it needs scorched ground or smoke itself in reach: SMOKE's `SubstanceMap` row now names `smoke, ash`, so a cloud can be thickened or widened from inside it. Burning ground offers none: fire on stone has no ash, and a plant fire's ash leaves as its smoke.
- **The cloud:** medium smoke on a five-tile plus (`Resources/AttackShapes/Plus.tres`), a point aim at range 3. Medium is where Smoked starts, so the cloud blinds for SMOKE's `hold_rounds` (2) and then thins to thin, which blinds nobody. It spills only thin smoke, so it stays the size it was laid. Thick is one dropdown away: it blinds for four rounds and spreads medium smoke every round.
- **Placeholder content:** Smokescreen (`Bind(A2, AE)`: one verb, demand Air 3 and Earth 1), on the Smokescreen Rune (medium, Air), which nobody carries. It targets both, hits allies (smoke blinds anyone), deals no damage and has no counter of its own; a struck enemy may still counter, as against Gust. Nobody in the cast holds Air 3, so raise one in the Unit Editor to try it. *(Since #1621 it is `Push(2AE)`, still one verb: it pushes two ash, so it needs a real source of ash in reach (the places above), and asks only Air 1 and Earth 1. Its form is Pall, below.)*
- **Nothing new is drawn.** The queued plus ghosts its smoke (`ResolvedPlan.pending_deposits`), the queue row forecasts the split, and the tile card's gas line says Smoked. The ring's readout stays succinct; the rune card's "Leaves Smoke where it hits" line names the cloud.
- **Smoked's clock still has no Air & gas row:** the carving adds no Smoked, and standing in smoke stores no clock, so nothing reads it.
- **The AI never casts it** (#117): no victim pays, and a laid cloud is not priced (the ledger's `cell_effects` gap). A follow-up could price it the way #1514 prices a blow.

**Built 2026-11-07: materia veins ([#696](https://github.com/Phaazoid/Godoiosis/issues/696)).** Phaazoid@ ruled the storage (per cell) and chose the look from mocks in the real game (round 5, *Field*), then approved the plan in a Claude session the same day. Canon for what a vein DOES is [alchemy-kit.md](alchemy-kit.md) → *Sources — two kinds*.
- **A per-cell board store, one vein a cell:** `VeinField`, GasField's shape, saved with the board (`ScenarioData.veins`, `BoardSnapshot`), riding undo and an authored Update as painted (play never writes one). Painted with the Tile Brush's **Veins** mode; a vein needs ground under it, and erasing the ground takes it.
- **Seven kinds** (`Vein.Kind`, append-only): fire, water, earth, air, aether, **alkahest** and **lightning**. Aether arrives this way (#696's first comment) and lightning moved here from #1312 (its second).
- **Empowerment is the KIND's** (`Vein.empowers`, read by `Materia.sources_at` beside the terrain): its own element, alkahest every sigil element (`Materia.alkahest`, the vial's one answer), lightning nothing. Reach and binariness are Materia's.
- **Presence is the ROW's**: `SubstanceMap.veins`, a fifth authored table on Project › Alchemy, read by `CellSubstances` at PLENTY. Defaults, each a working pick: an element vein holds its vial's substance (sulfur, mercury, salt, nitre), aether and alkahest hold nothing, lightning holds lightning. *(#1704, 2026-12-06: the water vein holds mercury AND water, Phaazoid@: "functionally it should be usable to empower water transmutations". Mercury is the molecule `WE` and lends no water, so until then Pressure Spray fizzled on a water vein while its form Torrent was chosen there.)* So Zap should hold for anyone beside a lightning vein: the presence rule is tested, the real Zap beside a vein is not. *(Zap retired 2026-11-29, #1621 slice 3, so no shipped carving draws on a lightning vein now.)*
- **The look:** low crystals strung toward same-kind neighbours, each element in its own habit and colour, alkahest mixing all five, the middle of each tile kept clear for a unit; a soft stain under the vein on the ground alone. Every value is a Game-tab row (the **Veins** groups on the Elemental page).
- **Not built:** a drill that opens or buries a vein, a tile-card line (#1319's readability pass; the aim's outline is #699, built below), hidden veins and Vein-sense (the hidden-information grill), and any authored board that holds one: no committed mission paints a vein yet.

**Built 2026-11-07: quicklime, brick and thunderstone, the first ground reactions ([#1635](https://github.com/Phaazoid/Godoiosis/issues/1635), slice 1).** Phaazoid@ approved the plan of working defaults and the look, from a mock in the real game, in a Claude session the same day. Every default below is one to change once played. Gypsum and ore roasting are slice 2, below.
- **The gate is what the tile is MADE of:** `TerrainReaction.required_made_of`, one substance the tile's own `made_of` column must name. All four earths are DIRT, so `required_kind` cannot tell them apart. A part another substance lends does not count, so loam's alumina is not clay. It joins the one predicate, `applies_to_tile(kind, held, made_of)`, so the tile card and the resolver still read one rule. The glossary page words it "Fire on Limestone".
- **What a reaction leaves is a tile state on the same ground**, never a new ground: a pass cannot write the grid. Three new `Terrain.TileState` members, appended: QUICKLIME, BRICK, THUNDERSTONE. Each has a `SubstanceMap` row naming its substance.
- **Calcines:** a fire hit on limestone sets Quicklime and releases thin smoke. `F2 + limestone + A2 -> quicklime + smoke`: limestone's fixed air leaves as the smoke, and the fire stays bound in the lime.
- **Slakes:** a water hit on Quicklime clears it and releases thick steam, which soaks and scalds whoever stands in it at the end of their turn. This is "stores fire". `quicklime + 2W2 -> slaked_lime + 2FW`. The tile is plain limestone again afterwards, so it can calcine again.
- **Bakes:** a fire hit on clay soil sets Brick. `F2 + alumina -> brick`. Brick is a molecule, `QFA2E*F2`, so it lends nothing and its fire is bound for good.
- **Fuses:** a shock hit on sand sets Thunderstone. `QF + silica -> thunderstone`.
- **Held, not free.** Quicklime (`WE2 + F2`) holds its flame and thunderstone (`QFAE2 + QF`) its lightning, as loam holds its water: only an Extract draws on them. So `Extract(2QF) + Push(2QF)` casts beside thunderstone with no lightning carried, and a lone `Push(2QF)` there fizzles.
- **How long:** all permanent. Quicklime lasts until slaked. A ground reaction's `add_state_turns` is now the added state's own life (`PlanResolver._fire_into`), so a duration is one row on the Reactions tab. A fuel ground's clock still outranks it, so no shipped reaction changes.
- **The look:** three flat placeholder icons, drawn and ghosted the way Scorched is (`OverlayManager.TERRAIN_STATE_ICONS`). Each has a glossary entry the tile card shows, and the card lists the reaction a ground can take. The Play API draws them as `%`, `=` and `*`.
- **Declared limits:**
  - Chalky soil does not calcine. Chalk is the lime with no fixed air left to drive off.
  - Only a fire HIT calcines or bakes. A standing fire beside the tile does not, and neither does Heat.
  - Rain slakes quicklime at each round's end (#1660 slice 1).
  - A unit-only shock (Zap Cannon) fuses nothing.
  - Thunderstone gives no Shock empowerment: `Materia` stays its own reading.
  - A state laid on a ground leaves the ground's own makeup present too.
  - The AI does not seek any of this out (#117).

**Built 2026-11-08: gypsum and ore roasting ([#1635](https://github.com/Phaazoid/Godoiosis/issues/1635), slice 2).** Both had waited on a missing piece: nothing delivered vitriol to the ground, and no ground was an ore. Phaazoid@ approved one default for each, the plan and the look, from a mock in the real game, in a Claude session the same day, and renamed "Effervesces" to "Fizzes" as too unknown a word. Every default below is one to change once played.
- **Vitriol reaches the ground through the Chemical Spitter's Spray**, which now strikes tiles as well as units (`targets` BOTH on the Spray and the Pressurised Spray). A Corrosion hit already IS vitriol (`SubstanceMap.ELEMENTS`); the Spray never touched the ground. So a Spray at bare ground is now a legal order, and a Spray at a body corrodes the ground under it too. The AI never aims one at bare ground, which scores nothing (`AITactics._map_pays`).
- **Cinnabar is a fifth ground** on the ground sheet: DIRT, made of `cinnabar` (`QE*WE*WE*FE`, a molecule, so it lends nothing). It is on the Tile Brush and has a Tiles page, like the four before it.
- **Corrodes:** a Corrosion hit on chalky soil sets Gypsum. `chalk + vitriol -> gypsum`.
- **Fizzes:** a Corrosion hit on limestone sets Gypsum and releases thin smoke. `limestone + vitriol + A2 -> gypsum + smoke`: limestone's fixed air leaves as the smoke, as it does when it calcines.
- **Roasts:** a fire hit on cinnabar sets Quicksilver and releases thin smoke. `F2 + cinnabar + FA -> 2F2 + quicksilver + AE`: the burning of sulfur (`F2 + FE + FA -> 2F2 + AE`) with the ore in sulfur's place. Its ash is why it smokes; `ReactionLint` reads ash as smoke.
- **Gypsum** (`WE2*FE*W2*FA`) and **quicksilver** (`QE*WE*WE`, a liquid; the quicksilver of the list above, not mercury) are molecules too. Gypsum keeps its vitriol for good. Quicksilver is FREE, not held: a Quicksilver tile makes it present to any carving cast beside it, though nothing shipped asks for it yet.
- **How long:** both permanent. Each reaction forbids its own state, so a second hit does nothing.
- **The look:** a crimson-veined cinnabar ground, and two flat placeholder icons drawn and ghosted the way Scorched is. Each state has a glossary entry, the card lists the reaction a ground can take, and the Play API draws them as `|` and `$`.
- **Declared limits:**
  - The roast's freed flame is not lit: the tile does not catch.
  - Quicklime does not take vitriol, and gypsum does not calcine.
  - Cinnabar is the only ore.
  - A state laid on a ground leaves the ground's own makeup present too, so roasted cinnabar is still cinnabar.
  - The AI does not seek any of this out (#117).

**Built 2026-11-08: empowered forms, slices 1 and 2 ([#695](https://github.com/Phaazoid/Godoiosis/issues/695)).** Phaazoid@ ruled the shape and R1 to R7 in a Claude session the same day, and the picks are recorded on #695. Canon for what empowerment buys is [alchemy-kit.md](alchemy-kit.md) → *Empowerment*.
- **A DELTA held inside the carving's own file:** `TransmutationData.empowered`, an `EmpoweredForm` sub-resource. It may set a name and popup, a shape (and Swing), a power and shove bonus, a tile effect and gases. The recipe, range, cost, demand and fizzle stay the base's: it is the same carving, fired differently. `empowered_carving()` builds the derived carving once (`form_of` points back) and drops it when either half emits `changed`.
- **It fires where the caster is empowered in EVERY element its `requires` checklist names** (R1, changed by the dev from the proposal). Empty means the elements the hit delivers, the set the +1 reads. A carving empowered in only some of them fires its base at plain power, with no +1.
- **It replaces the +1** (R2). A carving with no form keeps the +1.
- **One chooser, `Materia.form_choice`**, ground first and then the vial. The pass asks it at the caster's cell at its slot (R3), so a re-planned walk or an earlier shove off the source fires the base. A watch asks at its arm and keeps the answer (R6), a counter at the reactor's cell (R7), and a payload fires its base (R5). Every judge before the click asks it too: the hover, the reach layer, the click and queue gates, the Play API (which prints `X (fires Y)`), the AI's candidates and the threat field.
- **The vial burns only when it changes which form fires** (R4). Beside a natural source of the element it stays in the bag.
- **A watch saves its form:** `ScenarioUnitEntry.watch_empowered` and `watch_leans_on_vial`, false in every earlier save.
- **The lint** (`AttackLint`, DEGRADES only): a form that changes nothing, a checklist naming an element the recipe never uses, Swing with no shape, a form that can never fire, and the form's own geometry.
- **Placeholder content:** Fireball's form is **Fireburst**, the Plus shape at one power less, needing Fire. *(#1621 added seven more, 2026-11-11, below.)*
- **A declared second reading** beside #97's `WeaponAttackData.empowered_form`: that one is a whole attack chosen at AIM and may aim differently, while a carving's form is a delta chosen in the PASS and keeps the base's aim.
- **Slice 2, the same day: the form seen and authored.** Every wording is a play-first default from the approved mocks.
  - **The words.** `TransmutationData.form_text(wielder)` is the one wording: `Beside a source of Fire: becomes Fireburst (Damage 8)`, with the number only for a wielder and a damaging form. `mechanical_text` carries it as a second line, so the ring's readout, a carried rune's `ItemText` and the rune card read it with no change of their own. A stash rune, which nobody holds, shows the line without the number.
  - **The aim strip** names the form beside the carving (`Fireball → Fireburst`), off the same `Materia.fires` choice the reach layer draws. On a hovered cell the forecast would spend a vial on, it adds `burns <vial>` (`SquadManager.vial_burned_by` reads `ResolvedOutcome.burned_vial` off the candidate's spending row). Nothing new appears on hover (#1105): the strip is the aim preview that already existed. Once shown in an aim, the note keeps its width and only fades, so the centred strip does not slide from cell to cell.
  - **The queue.** A member row that fired the form wears the form's name as a chip, tipped `Empowered by Fire: fires as Fireburst`. The matchup card wears a pill, `Empowered by Fire`. Both come from `OutcomeFacts`, which is now handed the row's `fired_attack`. A volley's header draws the aim-level facts, the form and the vial burn (`OutcomeFacts.of_aim`), which also closes #697's gap: a collapsed volley no longer hides its burn.
  - **The Attack Editor's *Empowered form* section.**
    - A tick gives the carving a form or clears it.
    - A lead line says when the form fires, derived from `form_requires`, `damage_elements` and `Materia.REACH`.
    - The form's own `property_sections()` follow, indented.
    - The *Needs* checklist offers the recipe's elements plus any element already ticked, and follows a recipe edit in place.
    - Swing hides until the form has a shape, and the effect's life and shape hide until it has an element (`EmpoweredForm.hidden_fields`).
    - The form's shape and effect shape are `LibraryField`s. Any of the carving's four shape fields that name one library file share ONE staged copy, so Update writes that file once.
  - **The Play API** needed nothing: it already named the form and the burn.
  - **Not built:**
    - A queued watch's row says nothing of its form.
    - There is no Glossary line for *empowered* or *source*.
    - The rune card draws no plate of the form's shape.
    - The AI's approach walk (`AITactics._standable_attack_cells`) still reads the base, a declared approximation.

**Built 2026-11-08: the aim's source outline ([#699](https://github.com/Phaazoid/Godoiosis/issues/699)).** Phaazoid@ ruled the triggers after a first mock marked too much, then picked look A, *Outline*, from a re-mock in the real game, and approved the plan, all in a Claude session the same day. Canon for what empowerment buys is [alchemy-kit.md](alchemy-kit.md) → *Empowerment*; the mechanics are [board.md](../architecture/board.md) → *The aim's source outline*.
- **Only while AIMING a carving**, fire or watch. Never while moving, at rest, or for a weapon attack.
- **The SOURCES, never where to stand:** a stroke in the element's `ElementPalette` colour round each group of source cells, with no fill. A vein gets one box, and the stretch of river beside the caster one long box. Both views draw it.
- **Only sources on or beside a cell the caster can stand on this turn** (Move's own range plus their cell). A vein across the map stays unmarked. "Beside" is there because a river cannot be stood in; it is the same `Materia.REACH` that would empower the caster.
- **Which elements is `TransmutationData.empowering_elements()`, the one answer:** the form's checklist (`form_requires()`) for a formed carving, the delivered elements for a formless one (the set the +1 reads through it), and nothing for a damageless formless carving.
- **The Play API's `legal_targets`** names the same cells as `sources`.
- **Knobs:** the stroke's width in each view, on the Game tab's Aiming group. Its colours are the element colour rows.
- **Not built:** the live board only, so a fire a squadmate's queued order would light is not outlined until it burns. #1319's other readability items (the damage tooltip's empowerment line, the tile card's "made of") stay there.

**Built 2026-11-08: the board's edge is open sky for blown gas ([#1638](https://github.com/Phaazoid/Godoiosis/issues/1638)).** A default Claude drafted when #1536's edge idea was split out at Phaazoid@'s call, approved by him in a Claude session the same day. c3potheds@ (whose idea it was, #1335) may amend it.
- **Gas a shove would carry past the board's edge leaves the board.** It is cleared on the tile it was struck on, and the Air mark shows there, as for a dispersal. Until now the edge stopped it like a wall, so a cloud parked on the last row. A shove that runs out ON the last row still rests there.
- **Every other stop holds:** a wall, a tree, a sheer ledge, a hole. Off the board means no tile and not a hole, `GridUtils.is_void_at`'s used-rect rule, so a notch inside a ragged board's bounding rect is a hole and stops it.
- **No new field.** `PlanResolver._gas_landing` hands back the struck tile itself, which is how a dispersal was already spelled, so the ghost before Execute, both executors, Alt's outline, the Play API and the AI's blow (`AITactics._blow_splits`) read it unchanged. The Glossary's Disperse line adds "or off the board".
- **Indoors is not built.** No board has a roof. A roofed board would make the edge a wall again; that waits for the first indoor board.

**Built 2026-11-09: the readouts lead with the effect ([#1319](https://github.com/Phaazoid/Godoiosis/issues/1319) slice 1).** Phaazoid@ ruled D1, D6, D7 and the fizzle's styling on real-game mocks. The rest of #1319 is ordered on the issue.
- **The formula is on the rune card only**, as its last line, `Recipe:`, dim. **Every E/A/F/W/Q letter shown is drawn in its element's colour** (`ElementPalette.formula_bbcode`, which colours formula tokens only, so a verb's name and a substance id stay plain). `mechanical_text` dropped the recipe, so the ring's readout and the carving rows lead with what the carving does.
- **The needs line**: where there is no board (the gear hover and the rune card, through `TransmutationData.boardless_text`), a carving says what it needs beyond the air: "Works anywhere", or "Needs water and a source of fire within 1 tile". It is `CarvingRecipe.needs_text`, the fizzle's own walk run past each gap and asked of the air alone (`CellSubstances.needs_text`). It ignores the carrier's conduits: naming those is a later slice.
- **The reach is said in tiles** everywhere a fizzle is worded, from `Materia.reach_text()`, which the Glossary reads too.
- **The verdict names the whole pool** (D7): "Channels on Fire 2. Your Fire 3 adds 3 damage." Its number is `base_damage`'s own count, since damage reads the pool and not the aura past the recipe.
- **The legend** says "asked for, not held" and "what it asks" (D6): "cost" means rune capacity alone.
- **A greyed ring row's reason is drawn whole in the refusal red, behind a caution triangle** (dev: *"Caution symbol, whole thing in red"*), for every refusal, not only a fizzle. `MainActionMenu._entry` marks where the reason starts (`refused_from`); `ActionMenuController.draw_caution` draws the mark.

**Built 2026-11-09: the rune card's aura line ([#1319](https://github.com/Phaazoid/Godoiosis/issues/1319) slice 2).** Phaazoid@ approved the layout from a real-game mock, reversing #1019's ring beside the plate.
- **The demand is a LINE above the shape plate** (`AuraLine`): each element's name and five ticks in the ring's states, with what the carving asks UNDERLINED where the ring drew an arc. It draws `AuraRing.rows`, so the ring and the line share one model; the ring itself draws only the pool again (the pre-mission card, the inspect panel).
- **The plate fills the ring's room** (`RuneDetailCard.PLATE_PX`, two plates and the gap): bigger cells, the same span cap (`ShapePlate.max_span`), so one attack reads the same reach on every plate.
- **The list's cost bars read the line's rule** (follow-up, 2026-11-29): `RuneDetailCard.cost_bars` asks `AuraLine.tick_state` over `AuraRing.rows` for each atom, where it used to walk its own copy of the carrier's pool. Nothing looks different; the line and the list can no longer disagree. Spare stays uncapped in the list, since only the line stops at the ring's display cap.

**Built 2026-11-30: the board names the ranges key and the gas key ([#1319](https://github.com/Phaazoid/Godoiosis/issues/1319) slice 10).** Phaazoid@ picked the place (the top-right strip, beside the report sign) and the rule (only while the key would show something), and OK'd real-game shots. It is the last of the readability pass's ten slices.

- **Two signs in the top-right strip:** "V: Enemy ranges" while an enemy stands on the board, and "Alt (hold): Gas tiles" while gas lies on the board and the 3D view is up. They are signs like the report sign: no click, no hover.
- **The key and the words are the registry's** (`Controls.key_for_action`, `Controls.label_for_action`), the ones Settings › Controls prints. The words are placeholders.
- **Each key's owner answers whether it would show anything**, never the strip: `GasMirror.floor_available` (handed over by `battle3d`, so there is no gas hint without a 3D host) and `game.has_previewable_enemy`. `MissionStatusPanel` takes each through `set_hint_live` and re-lays the row only when an answer changes.
- **Declared:** both stay up during playback, when the ranges key is refused. A strip that blinks every pass would be worse.

**Built 2026-11-30: the roster says what this board's air does to each carving ([#1319](https://github.com/Phaazoid/Godoiosis/issues/1319) slice 9, D2).** Phaazoid@ ruled D2 on the issue, picked the place (under the rune's row) and OK'd real-game shots.
- **A line under a rune's row on the pre-mission roster card** for each carving the air moves: "Freeze +2 here" (`TransmutationData.air_line`). A carving the air does not move, and any carving on a board at Normal air, gets none. The rune card and the rune's hover text say the same line; the hover adds why, in the queue tooltip's words (`Atmosphere.step_lines`, moved there from the queue row).
- **"Here" is the board's air as CONDITIONS shows it** (`ScenarioManager.air_reading()`: the authored reading moved by the weather, drawn before the screen opens). The hit reads the caster's CELL (`BoardContext.air_at`), where a gas can move it further, so the line is the board-wide part and is exact on a cell with no gas.
- **One composition:** `TransmutationData.air_steps(reading)` is what the pass stamps (`PlanResolver._source_base_damage`) and what every readout words. It is empty for a carving that deals no damage, the rule the stamp already followed.
- **The printed damage does not fold the air in.** "Damage 6" stays the carving at Normal air; the line is what this board adds.

**Built 2026-11-30: Smoked shown wherever a unit's states are listed ([#1319](https://github.com/Phaazoid/Godoiosis/issues/1319) slice 8).** Phaazoid@ ruled the scope (icons everywhere, no sprite effect: a Smoked unit is always inside smoke the board draws) and OK'd real-game shots.
- **`GasRules.states_of(unit, board)` is the one list a readout draws:** the states the unit holds, then any it holds only while it stands where it does. Smoked is stored nowhere (`while_standing`), so a reader of `element_states` alone cannot see it.
- **Four readers ask it:** the 3D status row (`UnitMirror._states_shown`, which held the composition before), the hover card, the inspect panel's states bar, and the Play API's unit line.
- **An open panel is read again** when its unit finishes a walk (the inspect panel) and when either panel comes back from being hidden for a pass, so gas a pass laid or cleared under the unit shown is on the card. That also closed an older gap: the inspect bar never redrew a state gained in a pass.
- **Not changed:** the planned ghost's row still shows the unit's states now, drawn at the planned spot. The red tether (#1430) is what warns of a walk into smoke.

**Built 2026-11-30: the rune card switches between a carving and its form ([#1319](https://github.com/Phaazoid/Godoiosis/issues/1319) slice 7).** Phaazoid@ ruled the design from real-game shots of a first build and OK'd the second.
- **Two toggles sit under the carving picker** (`RuneDetailCard._switch`), named for the carving and for what it becomes. The card shows ONE at a time, on the one full-size plate.
- **The form's view is the same readout handed `TransmutationData.empowered_carving()`:** its shape, its effect lines, its channel lines. "Fires beside a source of Fire." replaces the "becomes" line there.
- **What a form cannot change stays put:** the aura line, the channelling verdict, the range and the recipe keep reading the carving.
- **The switch shows exactly where the "becomes" line does** (a form, and something it requires), whether or not the form has a shape of its own. A carving with no form has no switch.
- **Picking another carving returns to the carving's view.**
- **Dropped: two plates side by side.** Built first; each plate fits its own span (`ShapePlate`), so the pair drew at two scales and could not be compared.

**Built 2026-11-30: the tile card says what a tile is made of ([#1319](https://github.com/Phaazoid/Godoiosis/issues/1319) slice 6).** Phaazoid@ approved the plan and OK'd the wording from real-game shots.
- **Up to three lines join the card's Ground section** (`TileReadout.made_of_lines`, after the states and time marks):
  - what the ground is: "Made of sandstone."
  - what a cast can take from it: "A carving can draw salt and silica from it. An Extract draws out its water." Each half shows only when `CellSubstances.present_from` or `held_from` gives more than the ground's own substances.
  - its vein: "Fire vein: a source of fire. Empowers Fire." A vein with no substance row says only what it empowers.
- **A tile made of nothing, with no vein, adds no line.**
- **Frozen water says nothing of its water.** `CellSubstances.ground_of(cell, board)` is the one answer to what the ground lends a cast, the open-water clause included; a cast's presence (`_add_cell`) and the card both ask it.
- **Only the ground and the vein.** A tile's states and gas already have their own lines on the card, so the card does not restate everything a cast could draw from the cell.
- **The names are the substance catalog's** (`SubstanceCatalog.name_of`), placeholder content; the card follows whatever they become.

**Built 2026-11-29: empowerment named ([#1319](https://github.com/Phaazoid/Godoiosis/issues/1319) slice 5, D8).** Phaazoid@ approved the plan and read the words before the PR.
- **The +1 has a name and a stamp.** `TransmutationData.plus_one_elements(empowered_in)` is `base_damage`'s own count, and the resolver writes `ResolvedOutcome.empowered_by`: the elements a source ON THE GROUND gave the hit, at the cell the pass casts from. A formed carving stamps none (a form replaces the +1), and an element only a burned vial supplied is left to the vial's chip.
- **The queue's damage hover names it** (`ActionQueueRow.empowered_lines`): "Beside a source of Fire: +1", after the air's lines. The Play API prints "source: fire +1".
- **A queued watch shows the form it will arm** (`OutcomeFacts.of_watch`, off `OverwatchAction.resolved_empowered`), the chip a queued attack already wore.
- **Glossary: *Source* and *Empowered*.** *Source* says both halves a player meets as one (a substance in reach stops a fizzle; an element in reach empowers), and *Empowered* marks the edge: the air and the weather never empower.

**Built 2026-11-29: a fizzle names its fix everywhere ([#1319](https://github.com/Phaazoid/Godoiosis/issues/1319) slice 4).** Phaazoid@ approved the plan and OK'd the wording from a real-game shot.
- **The resolver keeps the sentence.** `CellSubstances.fizzle_reason` already gave the pass the ring's words; `PlanResolver._fizzle_reason` now stamps them on `ResolvedOutcome.fizzle_reason`, and `fizzled` is a read of that field, so there is never a fizzle with no reason. A stored watch keeps `OverwatchAction.resolved_fizzle_reason` the same way.
- **Three readers say it:** the validator's red on a stored aim and a stored watch (the queue panel's refusal line), the queue row's *Fizzle* chip on hover, and the Play API row (`fizzle_reason`). The playback word and the matchup card's pill stay "Fizzled!", one word by design.
- **The reason is the cell's own**, so it is not always "needs a source": on ground that holds the substance bound it is "only an Extract draws out the water here".
- **The needs line names a carrier's conduit** (`CellSubstances.needs_text(attack, carrier)`): one holding what the carving is short of joins the line, "Works anywhere: your Yellow Diamond supplies the lightning". Only conduits count there; a state the carrier wears now is the board's fact. No shipped carving needs a conduit since Zap retired, so this is built on test content.

**Built 2026-11-29: the reach brackets while aiming ([#1319](https://github.com/Phaazoid/Godoiosis/issues/1319) slice 3, D4).** Phaazoid@ confirmed reading A from a mock on today's build, then OK'd the built look from five real-game shots.
- **While a carving that draws on a source is aimed, corner brackets mark the cell the cast is made from and each cell within `Materia.REACH`**, all in the colour of the element it draws on, flashing. They appear exactly when the source outline (#699) does.
- **One call for the cells** (`Materia.reach_cells`, which the source search uses too), the aim's own origin (so they follow a queued move), and the outline's own tie-break for the colour.
- **The flash** is on three Game-tab knobs and holds still under the photosensitivity setting. Long form: `docs/architecture/board.md` → *The reach brackets*.
- **Also fixed here:** the cost bars' error line called a name carvings do not have (`shown_name`); it reads `display_name`.

**Built 2026-11-11: the starter list, slice 1 ([#1621](https://github.com/Phaazoid/Godoiosis/issues/1621)).** Phaazoid@ reviewed the draft list in a Claude session on 2026-11-09 and 2026-11-11 (his rulings are posted on #1621) and approved this slice's plan on 2026-11-11. It changes only carvings that already shipped. The new carvings are slices 2 and 3.
- **Re-derived** (the recipes table above is current):
  - **Fireball** is `Bind(F, F)`, one verb on the smallest rune. Its demand, element and air draw are the same, so its damage is unchanged.
  - **Blow Dry** is `Push(F)`, Fire 1, and targets units and the map.
  - **Pressure Spray** is `Extract(3W2) + Push(3W2)`, Wellspring's recipe, and is FIRED: Phaazoid@ chose one fired jet over a standing watch. It drops `can_overwatch`, so it counters too (`can_counter` defaults on). Wellspring and the Wellspring Rune are deleted; nothing else referenced either.
  - **Smokescreen** is `Push(2AE)`: Air 1 and Earth 1, where it asked Air 3 and Earth 1.
  - **Quickening shows as Conflagration** and lasts 3 rounds. Its rune, and Cinder Row's copy of it, read Conflagration Rune. Stillness stays `Still(F)`, because Cinder Row is built around it holding a fire; Hang Smoke is a new carving in slice 2.
- **Seven empowered forms**, each a delta inside its carving's file. An empty checklist means the elements the hit delivers.

  | Carving | Form | Delta | Fires where empowered in |
  |---|---|---|---|
  | Fire Wall | Blazing Wall | Line 5, swinging, power −1 | Fire |
  | Greater Fireball | Fireblast | power +1, shoves 1 | Fire |
  | Gust | Gale | shoves one tile further | Air |
  | Smokescreen | Pall | thick smoke where the base lays medium | Air (checklist: it delivers ash, Air and Earth) |
  | Pressure Spray | Torrent | Path Line 4, swinging | Water |
  | Freeze | Hoarfrost | Wide 3 Deep 2, swinging, power −1 | Water (checklist: ice delivers Water and Aether) |
  | Heal | Greater Heal | power +2 | Aether |

  A form whose base shouts a popup shouts its own name, as Fireburst does.
- **A shove needs any Push** (the #1637 check, loosened above). Fireblast needs it: its Push moves flame.
- **Not changed:** rune sizes and who carries what (a kit pass). The AI needs nothing: a form is chosen in the pass by `Materia.form_choice`, which its candidates already ask.

**Built 2026-11-11: the starter list, slice 2 ([#1621](https://github.com/Phaazoid/Godoiosis/issues/1621)).** Phaazoid@ approved this slice's plan on 2026-11-11. It adds the list's seven content-only carvings, with no game code. Each copies its nearest shipped carving's reach and who-it-hits fields and takes the draft's numbers, all first guesses (the recipes table above has their chemistry):

| Carving | Copies | What it does | Form |
|---|---|---|---|
| Salve | Heal | range 0–1, the Plus, heals 4 + Aether | none |
| Spark | Zap, every field | range 2, power 4, Shock | none (slice 3 ruled against a Zap form) |
| Twister | Fireball's reach | range 2, the Plus, power 3, Slash, no shove | **Cyclone**: Square 3 (Wide 3 Deep 2 until #1704, which landed two rows north of the aimed tile and missed it), needs Air |
| Scald | Fireball's reach | range 2, one tile, power 3, Fire, medium steam | **Boiling Cloud**: thick steam, needs Water (named, because steam carries no element) |
| Stone Shards | Rock Throw's reach | range 2, power 4, Pierce | none |
| Eruption | Fireball's reach | range 2, one tile, power 6, Fire | none |
| Hang Smoke | Stillness, every field | range 3 over Square 3 (Wide 3 Deep 2 until #1704), holds smoke for 2 rounds | none |

- **Each sits on its own rune that nobody carries.** Small: Salve, Eruption, Hang Smoke. Medium: Spark, Twister, Scald, Stone Shards. Each was inscribed through `RuneData.inscribe`, so its temper is the real rule's (Spark's and Salve's Aether, Twister's, Scald's and Hang Smoke's Air, Stone Shards' Earth, Eruption's Fire). Hand them out from the Unit Editor.
- **Salve heals everyone on its Plus, enemies included**, the way Fireball hits allies: no flag spares a side. It is the first shipped heal with a shape, so `test_execute_two_hosts.gd` gained `test_an_area_heal`.
- **Hang Smoke's mark on ash also reaches Scorched ground**, which is made of ash. Scorched has no clock, so this changes nothing.
- **Eruption scales off both its auras**, so a caster with Fire 3 and Earth 3 hits for 12.
- **Not built here:** Zap's retirement (slice 3, below), and Raise Wall and Snare (each its own issue).

**Built 2026-11-29: the starter list, slice 3, Zap retired ([#1621](https://github.com/Phaazoid/Godoiosis/issues/1621)).** Phaazoid@ approved this slice's plan on 2026-11-29. It is content only, with no game code.

- **The Electric Rune casts Spark.** The rune keeps its name, its file and its Fire temper, and its one inscription is Spark. `Zap.tres` is deleted, and so is the Spark Rune, which duplicated it. The six boards that embed an Electric Rune (The Glass Walk, The Gorge, The Lodes, The Long Dark, The Quarry, The Switchbacks) point at Spark.
- **What changes in play:** the rune's carrier casts at power 4 anywhere, where Zap cast at power 5 only beside a source of lightning.
- **Spark has no empowered form (Phaazoid@, 2026-11-29).** Slice 2 planned Zap as Spark's form. Measured, that form made Spark weaker: a form replaces the +1 a carving takes per empowered element (Spark delivers Aether and Fire, so up to +2), and fires only when every element it needs is empowered. So Spark stays formless and keeps the +1s.
- **For the next pass on transmutations (Phaazoid@, 2026-11-28):** *"zap doesn't feel powerful enough to be an upgraded form."* Spark wants a real empowered form, one that is worth more than the +1s it replaces.
- **Left as they are, and now doing less:**
  - The Glass Walk was built on Zap working only beside its one vein. That lock is gone and the board has not been played since.
  - The Yellow Diamond carried on The Gorge, The Quarry and The Switchbacks no longer changes what its carrier can cast. No shipped carving needs a conduit or a lightning vein now.
- **A fresh rune inscribed with Spark tempers to Aether**, the first element its recipe names. The Electric Rune's Fire temper is authored and stays legal, since Spark demands Fire and Aether equally.

**Built 2026-11-11: the sky strikes the ground ([#1660](https://github.com/Phaazoid/Godoiosis/issues/1660), slice 1).** Phaazoid@ approved slices 1 then 2 of the proposal on #1660, the plan and the look (a mock in the real game), in a Claude session the same day, and ruled *"Blizzard should chill, and rain should soak."* Every default below is one to change once played.
- **At each round's end the weather strikes every tile's ground with one element**, through the terrain reactions, the ground half of a hit. Rain, Heavy Rain and Thunderstorm strike with water from the first round, so a fire is doused into thick steam (a burning tree's on its open sides) and quicklime slakes. Snow strikes with ice from the end of round 3 and Blizzard from the first, so water freezes. Light Rain and Light Snow strike nothing. *(Since [#1701](https://github.com/Phaazoid/Godoiosis/issues/1701), 2026-12-06: all three snows strike with ice from before turn one. Phaazoid@: *"any snow = frozen water."* A weather at `ground_from` 0 strikes the ground once at a mission's fresh start, straight after the weather draw, before deployment and before the start-of-battle soak, then at every round's end, which refreezes what fire melted. Light Rain still strikes nothing, and the rains still wait for the first round's end, so an authored fire burns into turn one.)*
- **It lands before the gas round and the fire tick:** a fire the rain puts out neither spreads nor smokes, and the steam spreads with the rest. Alt's outline, the red tether and the AI's drift read it through `GasField.next_round`. Step Gas runs the gas alone.
- **A Blizzard chills** a unit at the end of its own turn, on rain's soak seam; Chilled keeps Wet off, as always.
- **The player reads it** on the pre-mission CONDITIONS box, under the Weather row (the soak, then what the sky strikes with and from when, one line per reaction), and as the tile card's last row ("Rain, at the round's end → clears Burning, releases Steam").
- **Knobs:** `WeatherRules.ground` and `ground_from`, the Weather page's *Strikes the ground with* and *From the end of round* (0 = already lying when a mission starts, #1701).
- **Not changed:** rain was already a water source for a carving from the first end of turn on, because a Wet caster lends water. Wind is slice 2.

**Built 2026-11-12: the wind moves gas and leans on a shove ([#1660](https://github.com/Phaazoid/Godoiosis/issues/1660), slice 2).** Phaazoid@ approved the plan, then the look of its two readouts (a mock in the real game), in a Claude session the same day. The wind was a look since #1286; it is a rule now, and every default below is one to change once played.
- **Gas drifts downwind** a set number of tiles each round, inside the round's own step, after spill and fade and before a fire's fresh smoke (`GasSpread._drift`). So the rain's steam travels the round it is struck, and a fire's new smoke sits a round first. It walks the round's crossing rule (a wall, a sheer ledge or a hole stops it) and leaves past the board's edge (#1638's rule, now `GasSpread.off_board`). Every cloud walks from one snapshot, and a tile keeps the thickest of what ends there, the younger on a tie. A Still holds a gas in place and a cloud of its kind stops short of it; a Quickened gas drifts again on the second step only while it lies on a quickened tile. A diagonal wind moves a cloud a tile diagonally, through either side tile.
- **A shove leans with the wind:** going with it, a set number of tiles further; against it, that many shorter, never below none; across it, unchanged. A diagonal wind counts for both of its sides. Weight holds its tiles after the wind, and gas a Gust blows (#1332) flies the same length (`PlanResolver._shove_length`). The outcome says what the wind did (`ResolvedOutcome.knockback_wind`), even when it cut the shove to nothing.
- **Defaults** (`Resources/WindRules/`, the Weather page's *Gas drifts* and *Shoves with or against it* rows): a Breeze does neither, a Strong Wind drifts 1 and leans 1, a Gale drifts 2 and leans 1.
- **Law #2:** the drift is in the round's own function, so Alt's outline, the red tether and the AI's next-round gas carry it with no wiring; the shove is the resolver's, so the ghost, the trail and both executors carry it. `ThreatField` dilates a payload's shove by the wind's lean, so it stays a superset. The Play API prints "wind +1" on a shove's row.
- **The player reads it** on the pre-mission CONDITIONS box, under the weather's lines: a *Wind* row ("Gale, toward east"), then how far gas drifts each round and which shoves the wind lengthens and which it shortens (`PreMissionScreen.what_the_wind_does`, asked of `WindRules.lean` per side). A shove the wind changed wears a `Wind +1` or `Wind -1` chip on its queue row, in the Held chip's style with its sentence on hover, and the matchup card shows the same badge as a pill.
- **Not changed:** no wind shoves a unit that nothing hit, and none disperses gas (the Tempest row of [elemental-interactions.md](elemental-interactions.md)). The wind's look is unchanged.

**Built 2026-11-29: the sky is a source ([#1660](https://github.com/Phaazoid/Godoiosis/issues/1660), slice 3).** Phaazoid@ approved the plan on 2026-11-29 and ruled the one fork: the sky supplies **any amount**, as a river does, not one, as the air does.
- **A weather is made of something, and that is present for every cast on the board**, wherever the caster stands, from round 1. It answers only whether a carving fizzles. It never empowers one: a source feeds presence, never the +1 (the 2026-10-30 ruling).
- **Where it is authored:** a new table in `Resources/SubstanceMap.tres`, `weathers`, edited on Project › Alchemy under *Weathers*. An empty row is a sky that supplies nothing.
- **Defaults, each a working pick:** the four rains hold water, the three snows hold ice, the three ashfalls hold ash, and every other weather holds nothing.
- **A declared second answer (Law #4).** `WeatherRules.ground` is what a weather *strikes the ground with*; `SubstanceMap.weathers` is what it is *made of*. The first could not carry the second: ash is not an element, snow struck only from round 3 when this was written (from before turn one since #1701), and Light Rain strikes nothing. A tile state and a gas already split the same way.
- **One clause, every reader.** `CellSubstances.presence_near` adds the board's weather row. The ring, the queue gate, the resolver, the AI and the Play API all ask that one function, so none of them changed, and the AI casts a sky-fed carving anywhere with no AI code.
- **Measured on the shipped boards:** on Cinder Row (Ashfall), Smokescreen, Hang Smoke and Stone Shards fizzled on 226 of 384 cells and now fizzle on none. On Stormgate (Thunderstorm), Pressure Spray went from 180 of 320 cells to none. On Meltwater (Light Snow) nothing changes: no shipped carving needs ice alone.
- **The player reads it** as the first line under the Weather row of the pre-mission CONDITIONS box: "The ashfall is a source of ash for a carving."
- **Not built:** a board with a fixed cast has no pre-mission screen, so Cinder Row shows that line nowhere. Its carvings simply stop greying out.

**Next:**
- **A ninth gas kind** needs the renderer's cells texture to pack kinds wider than a byte: all eight are spent since #1427.
- **Thunder's clap** ([#1270](https://github.com/Phaazoid/Godoiosis/issues/1270)).

**Still open in Phase 2:** alkahest's guard (#1314, closed 2026-10-12: c3potheds@ answered that alkahest is the prima materia, not `QFAWE`, so it has no formula and no Bind can make it; an alkahest aura point stays a channeling wildcard); mineralogy's ground reactions, all five built as working defaults (#1635, above) and open only to tuning once played. Ichor, light and shadow, and whether gas spread conserves matter stay open below.

**Still open:**

- ichor's formula (c3potheds@)
- **Phase 2, what a carving is.** *Answered 2026-10-11, see the block above.* Settled first: transmutations stay carvings, and Break, Bind, Push and Pull join the flourishes; no verb means no effect, so every carving names its verbs; Break and Bind take both arguments, with no defaults; Push/Pull and Infuse/Extract stay separate marks; rune sizes are flexible. Its last question, whether a basic Push works away from its material: **a Push with no material fizzles.** Splash is `Break(A, W) + Push(W2)`, which makes its own water from the air, so it works anywhere and a river empowers it with no special rule.
- whether gas spread must conserve matter (deferred)
- light and shadow

**Built 2026-10-07:** ice melts to water, not steam (Phaazoid, 2026-10-06, #508 ruling 22). `Melt.tres` releases no gas; a second fire hit on the open water boils it. *(Since #1324 slice 5, 2026-10-21, it releases essence, and since #1427, 2026-10-23, heat haze. Neither is steam, and the boiling rule is unchanged.)* **Still open:** Whether gas spread must conserve matter is deferred.
