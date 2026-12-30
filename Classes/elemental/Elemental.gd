extends Object
class_name Elemental

# Elemental vocabulary for the Combinatrix — docs/design/elemental-system.md.
# Two separate vocabularies (kept apart so the data stays clean):
#   Element = a tag on an OUTGOING hit (what an attack IS).  Lives on the weapon/attack.
#   State   = a condition HELD by a target.                  Lives on the transient Unit.
#
# APPEND-ONLY. These serialize as ints in saved .tres; reordering or deleting a value
# silently corrupts existing resources (enum note in elemental-system.md). Always add
# new values at the END. NONE = 0 is the unset default, so an omitted/default .tres
# field loads cleanly as "no element / no state".

enum Element {
	NONE,
	FIRE,
	WATER,
	SHOCK,
	ICE,
	EARTH,
	AIR,
	AETHER,
	# Not a sigil and not aura-bearing -- an exotic result tag like ICE and SHOCK, and inert for
	# now: no reaction, no paired State, no terrain source (#97). It exists because the Chemical
	# Spitter's identity is corrosion and its Spray had nothing to be tagged with.
	# NOT the same thing as AttackData.Kind.CORROSION, which is the DELIVERY axis (#424) -- the two
	# vocabularies already share FIRE and SHOCK for the same reason, so a grep hits both.
	CORROSION,
	# Free heat, a lone F (Deep Alchemy, 2026-10-12): a derived hit tag like ICE, not a sigil and not
	# aura-bearing. It WARMS but never ignites -- a reaction answers to it only by listing it in
	# also_triggered_by, and no ignition does (tests/law/test_heat_never_ignites.gd).
	HEAT,
}

enum State {
	NONE,
	WET,
	CHILLED,  # cold-slowed: carries a paired StatEffect (see the pairing block below)
	SMOKED,   # can't see: a shorter leash. HELD while standing in smoke (GasRules.while_standing), #1335
	STONE_ARMOR,   # #113, this and all below: an attack gives them (AttackData.applies_state). More Defence
	AQUA_RING,     # no slash damage
	WIND_WALKER,   # more movement, until the next walk
	ROOTED,        # can't walk, until a damaging hit or the end of its turn
	STAGGERED,     # can't counter
}

# The five base elements: the only Sigils, the only aura carriers. Exotics (ICE, SHOCK,
# ...) are DERIVED result tags — docs/design/transmutation-model-proposal.md.
const SIGIL_ELEMENTS: Array[Element] = [
	Element.FIRE, Element.WATER, Element.EARTH, Element.AIR, Element.AETHER,
]

static func is_sigil_element(e: Element) -> bool:
	return SIGIL_ELEMENTS.has(e)

# What the PLAYER calls this element ("Fire"). Three UI sites hand-rolled the same
# keys()[e].capitalize() before this existed. Dev readouts that deliberately show the raw
# enum key keep doing so — this is the player-facing spelling, not a general stringifier.
static func display_name(e: Element) -> String:
	return Element.keys()[e].capitalize()

# Does a hit carrying `hit_elements` set off a reaction keyed on `primary` that also answers to
# `also`? The ONE rule for both reaction kinds (ElementalReaction / TerrainReaction.fires_for).
static func triggered(primary: Element, also: Array[Element], hit_elements: Array[Element]) -> bool:
	if hit_elements.has(primary):
		return true
	for e: Element in also:
		if hit_elements.has(e):
			return true
	return false

# Every element a reaction answers to, as the player reads it: "Fire or Heat".
static func trigger_names(primary: Element, also: Array[Element]) -> String:
	var names: Array[String] = [display_name(primary)]
	for e: Element in also:
		names.append(display_name(e))
	return " or ".join(names)

# The State twin ("Wet") — same rule, same reason (StateIcons' fallback label and the Glossary's
# composed reaction lines both need it).
static func state_display_name(s: State) -> String:
	return State.keys()[s].capitalize()

# --- States that carry an effect -------------------------------------------------------------------
# Such a state is PAIRED with a StatEffect while held. The marker on Unit.element_states is the
# authority for "does the unit hold it"; the StatEffect carries its stat change, its amount and its
# clock. Unit's element-state doors own the pairing — nothing else creates or retires these effects,
# and the effect's countdown expiring ends the state itself.
#
# Turn math: StatEffect ticks at the OWNER's turn start (TurnBoundary.turn_start_ticks), before the
# unit acts — so 2 turns = debuffed for exactly its next activation, 3 covers two.

# How MUCH and how LONG are each paired state's StateRules file (#1534), tuned on the dev tools' Air &
# gas page; WHICH states pair is carries_effect below. Chilled slows (DEX). Smoked blinds, and a leader who
# can't see holds its squad closer (#1335): only a LEADER's COH is ever read (Squad.range_of), so on a
# member it says nothing. Smoked's clock runs only when something ADDS it, and nothing does yet (#1421's
# carving lays a cloud); standing in smoke holds it for exactly as long as the unit stands there, and
# stores nothing.

# THE pairing registry (#113): does holding `s` carry a StatEffect, its clock and its rules file? The one
# question every such reader asks. Never infer it from stat_mods: Aqua Ring moves no stat.
static func carries_effect(s: State) -> bool:
	match s:
		State.CHILLED, State.SMOKED, State.STONE_ARMOR, State.AQUA_RING, State.WIND_WALKER, \
		State.ROOTED, State.STAGGERED:
			return true
	return false


# What `s` does while held, or null for a state that only marks (Wet).
static func rules_of(s: State) -> StateRules:
	return _paired_rules(s) if carries_effect(s) else null


# The stats `s` moves while held. Empty for a state that moves none, which is not "carries nothing".
static func paired_stat_mods(s: State) -> Dictionary[Stats.Stat, int]:
	if carries_effect(s):
		return _paired_rules(s).stat_mods
	var none: Dictionary[Stats.Stat, int] = {}
	return none


# A paired state's default clock; a reaction may author a longer one (ElementalReaction.add_state_turns).
# StatEffect.PERMANENT for a state that does not pair, and for one with no clock (StateRules.turns 0).
static func default_turns(s: State) -> int:
	var rules := rules_of(s)
	return rules.turns if rules != null and rules.turns > 0 else StatEffect.PERMANENT


# What holding `s` does, in a readout's words: "+4 Defence, 3 turns". `amount` and `turns` 0 = the
# file's own. "" for a state that only marks. A stat change is left to the Glossary, which words those.
static func effect_text(s: State, amount := 0, turns := 0) -> String:
	var rules := rules_of(s)
	if rules == null:
		return ""
	var given := amount if amount != 0 else rules.own_amount()
	var parts: Array[String] = []
	if rules.def_bonus != 0:
		parts.append("%+d Defence" % given)
	elif rules.mov_bonus != 0:
		parts.append("%+d movement" % given)
	for kind: AttackData.Kind in rules.immune_kinds:
		parts.append("no %s damage" % AttackData.kind_name(kind))
	if rules.cannot_walk:
		parts.append("can't walk")
	if rules.cannot_counter:
		parts.append("can't counter")
	if parts.is_empty():
		return ""
	if rules.spent_by_move:
		parts.append("until its next move")
	else:
		var clock := turns if turns > 0 else rules.turns
		if clock > 0:
			parts.append(_clock_text(rules, clock))
	return ", ".join(parts)


# A clock in the holder's own turns. The last one ends as its next turn starts, or, for a state that
# ends with the turn, as that turn does.
static func _clock_text(rules: StateRules, clock: int) -> String:
	if not rules.ends_with_turn:
		return "until its next turn" if clock == 1 else "%d turns" % clock
	match clock:
		1:
			return "until the end of this turn"
		2:
			return "until the end of its next turn"
	return "%d turns" % (clock - 1)


# A paired state's file. A missing one is a fault, not a design: the state would hold no clock.
static func _paired_rules(s: State) -> StateRules:
	var rules := StateRules.for_state(s)
	if rules == null:
		push_error("Elemental: paired state %s has no file under %s" % [State.keys()[s], StateRules.FOLDER])
		return StateRules.new()
	return rules

# Provenance tag for the paired StatEffect ("Chilled") — what Unit.remove_stat_effects_from keys on.
static func state_effect_source(s: State) -> String:
	return state_display_name(s)

# --- Exclusive states (#1092) -------------------------------------------------------------------
# Winner -> loser: a unit never holds both, and the winner wins in both orders (dev ruling). Every
# place a unit gains a state asks the two functions below; none restates the pair.
const OVERRIDES: Dictionary[State, State] = { State.CHILLED: State.WET }

# Does a state in `held` keep `s` off the unit?
static func is_blocked(held: Array[State], s: State) -> bool:
	for h in held:
		if OVERRIDES.has(h) and OVERRIDES[h] == s:
			return true
	return false

# What `s` strips from a unit when it lands.
static func overridden_by(s: State) -> Array[State]:
	var beaten: Array[State] = []
	if OVERRIDES.has(s):
		beaten.append(OVERRIDES[s])
	return beaten
