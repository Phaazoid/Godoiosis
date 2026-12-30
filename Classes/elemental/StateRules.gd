extends Resource
class_name StateRules

# What a unit state that carries an EFFECT does while held (#1534, #113): one file per such state under
# Resources/StateRules/, named for the state. WHICH states carry one is code (Elemental.carries_effect);
# what it does, how much and how long is this file, tuned on the dev tools' Air & gas page or in the
# inspector. GasRules' shape. Every default is "does nothing", so a file names only what it changes.

const FOLDER := "res://Resources/StateRules/"

# The temporary stat change the state carries (Unit's element-state doors make it a StatEffect).
@export var stat_mods: Dictionary[Stats.Stat, int] = {}
# The default clock in turns when something ADDS the state; a reaction may author a longer one
# (ElementalReaction.add_state_turns). A state held while standing in a gas stores no clock. 0 = no
# clock at all: something else ends the state (spent_by_move).
@export var turns := 2

# --- Conditions an attack applies (#113) ---
# Good for whoever holds it: a cast that only gives such a state is a helpful one (AttackData.is_helpful_cast).
@export var helps := false
# Defence, the third term of RulesService.def_breakdown, and movement, on top of UnitInstance.get_mov.
# A state authors ONE of the two, because an attack's own amount (AttackData.state_amount) replaces it.
@export var def_bonus := 0
@export var mov_bonus := 0
# Damage kinds that deal nothing to the holder. Not Defence, so nothing pierces it; a fall still hurts.
@export var immune_kinds: Array[AttackData.Kind] = []
# Kinds whose hit ends the state, judged after that hit has met it.
@export var broken_by: Array[AttackData.Kind] = []
# A source of this element puts the clock back to full when a walk passes it, and holds it still while
# the holder starts its turn there (Materia.states_kept_at).
@export var refreshed_by: Elemental.Element = Elemental.Element.NONE
# The holder's next real walk ends the state.
@export var spent_by_move := false
# What the holder can't do: take a walk of its own (a shove or a haul still moves it), or counter.
@export var cannot_walk := false
@export var cannot_counter := false
# The clock's last turn ends as the holder's turn does, not as its next one starts (TurnBoundary), so
# `turns` 2 is up to the end of its next turn.
@export var ends_with_turn := false


# The number an attack may replace: whichever of the two bonuses this state authors, 0 for neither.
func own_amount() -> int:
	return def_bonus if def_bonus != 0 else mov_bonus


static var _rules_by_state: Dictionary = {}


# This state's rules, or null when it has no file. Cached for the process.
static func for_state(state: Elemental.State) -> StateRules:
	if not _rules_by_state.has(state):
		var path: String = FOLDER + Elemental.State.keys()[state] + ".tres"
		_rules_by_state[state] = load(path) as StateRules if ResourceLoader.exists(path) else null
	return _rules_by_state[state]
