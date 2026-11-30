extends BaseAction
class_name OverwatchAction

# Overwatch (#413, docs/design/standing-reactions.md): a main action that AIMS an attack instead of
# firing it. The aimed cells become a standing watch, and the first ACTIVE enemy to ENTER one during
# another faction's phase takes the shot. Declared through the normal targeting flow — same aim,
# same facing, same overlay — so "tile or line" is not a new choice: a directional pattern watches
# its whole spread, a point-targeted attack watches the aimed cell.
#
# This order only ARMS the watch. The trigger, the shot and everything it costs the crosser belong
# to the resolver (PlanResolver / SquadManager.resolve_plan), exactly as GuardAction only arms a
# ward and the substitution is entirely the resolver's.

# The queue row wears the same mark the BOARD does (#591, the dev's pick) — one texture, one answer
# to what a watch looks like, exactly as Guard's row wears the ward shield. It replaces #413's
# placeholder, which was the default cursor's own file; see OverlayManager.WATCH_MARK_TEXTURE for
# what was wrong with that and the rule the replacement was picked by.
const OVERWATCH_ICON := OverlayManager.WATCH_MARK_TEXTURE

var target_cell: Vector2i         # the aim, frozen at declare (Law #2 provenance)
var fired_attack: AttackData = null   # what will fire, stamped at declare — never re-picked

# The resolver's verdict for THIS pass, rewritten every resolve: did this watch already fire at
# something a LATER order in the same queue shoved into it? Side-channel verbs execute after the
# attack phase, so without it a watch that ate its own shove-combo would arm fresh and unspent —
# the queue would have previewed a spent watch and execution would hand back a live one (Law #2).
# GuardAction.resolved_spent's twin, for the same reason and by the same R8 pattern.
var resolved_spent := false

# The footprint the resolver last projected, and the cell it was aimed from — rewritten every
# resolve beside resolved_spent, and what execute() arms. Since #756 the geometry asks the BOARD (a
# spread is truncated by the terrain) and no action can reach one at execute time: an order applies
# what the pass decided, exactly as AttackAction applies the knockback landing the resolve stamped.
# An EMPTY footprint is the "nothing to arm" sentinel, which is already Unit.arm_watch's own refusal.
#
# The footprint is the watch's PATHS back to back and resolved_path_lengths says where each ends --
# AttackShape's own flat pair (#1057), so a revisit is kept and the shot walks the order it was drawn.
var resolved_anchor: Vector2i = Vector2i.ZERO
var resolved_footprint: Array[Vector2i] = []
var resolved_path_lengths: Array[int] = []
# Where its tile effect lands from that anchor (#894), frozen beside the footprint so the shot lays the
# tiles the watch showed. Empty unless the attack lays on a shape of its own.
var resolved_effect: Array[Vector2i] = []
# Whether its carving fizzles from that anchor, on the ground the pass has at its slot (#1498 stage 3b):
# a stored watch is judged where it arms, as a stored aim is where it lands. Written beside the anchor.
# The sentence, "" when it holds (#1319 slice 4), ResolvedOutcome.fizzle_reason's twin.
var resolved_fizzle_reason := ""
# Whether it arms its carving's EMPOWERED FORM (#695 R6), chosen at that anchor on that ground, and
# whether the choice leaned on the vial (R4). Written beside the anchor; execute() arms both.
var resolved_empowered := false
var resolved_leans_on_vial := false


func init(watching_unit: Unit, aim_cell: Vector2i, attack: AttackData) -> void:
	actor = watching_unit
	target_cell = aim_cell
	fired_attack = attack
	action_type = BaseAction.ActionType.OVERWATCH


# THE footprint rule, and the only spelling of it. The resolver asks it from the actor's PROJECTED
# cell each pass so re-planning the walk that precedes the declaration moves the preview honestly,
# and STAMPS the answer (resolved_footprint) for execution to arm from — the pass owns the geometry
# now that the geometry reads the board (#756), where before this took two positional sources and
# execution re-derived from where the actor had landed. The resolve runs immediately before the
# orders execute (OrderExecutor.execute_orders), so the stamp is this pass's own.
#
# EVERY WATCH IS SINGLE-TARGET (#1040; dev 2026-09-22 -- "only hit the first enemy they encounter,
# ever"). The answer is always PATHS: a single-target swing's own walked paths, and for any other
# attack its whole footprint as ONE path, nearest first -- Reach emits a self-anchored shape near to
# far along the facing, and a lone cell is a path of one. So a mod that turns a cleave into a watch
# attack is single-target too, and a watch never needs to ask what kind of attack it holds.
#
# A watch watches only cells with a SURFACE (#1228), so its footprint, which the reticle draws and the
# Play API prints, never reaches past the board's edge or into a hole. Paths and footprint are one
# store (AttackShape.joined_cells / joined_lengths), so the paths are trimmed here and a path left
# empty is dropped; the other branch is trimmed by get_affected_cells_from itself.
#
# STATIC, taking the attack (#695): a stored order keeps its declared carving, but the pass arms the
# EMPOWERED FORM it chose at the slot (Materia.form_choice), so the resolver hands that in. The instance
# door below is this rule asked of the order's own stamp, which a probe sets to the attack it means.
static func watched_paths(attack: AttackData, origin: Vector2i, aim_cell: Vector2i, board: BoardContext) -> Array[Array]:
	if attack != null and attack.is_single_target_swing():
		var walked := Reach.get_paths_from(origin, aim_cell, attack, board)
		if board == null:
			return walked
		var kept: Array[Array] = []
		for path: Array in walked:
			var cells: Array[Vector2i] = []
			cells.assign(path)
			var surfaced := Reach.surfaced(cells, board)
			if not surfaced.is_empty():
				kept.append(surfaced)
		return kept
	var one: Array[Array] = []
	var cells := Reach.get_affected_cells_from(origin, aim_cell, attack, board)
	if not cells.is_empty():
		one.append(cells)
	return one


func watched_paths_from(origin: Vector2i, board: BoardContext) -> Array[Array]:
	return watched_paths(fired_attack, origin, target_cell, board)


# Where the watch's tile effect lands from `origin` (#894): the effect shape set down as an aim's is.
# Empty for an attack laying where it strikes, which only the shot's own walk can answer. Static for
# watched_paths' reason.
static func effect_cells(attack: AttackData, origin: Vector2i, aim_cell: Vector2i, board: BoardContext) -> Array[Vector2i]:
	if attack == null or not attack.lays_effect_apart():
		return []
	return Reach.get_effect_cells_from(origin, aim_cell, attack, board)


func effect_cells_from(origin: Vector2i, board: BoardContext) -> Array[Vector2i]:
	return effect_cells(fired_attack, origin, target_cell, board)


func execute() -> void:
	begin_execution()
	actor.arm_watch(resolved_anchor, target_cell, resolved_footprint, fired_attack, resolved_spent,
			false, resolved_path_lengths, resolved_effect, 0, resolved_empowered, resolved_leans_on_vial)
	finish_execution()




# The queue-time gate (Law #3), AttackAction's own shape. Without it play_session.overwatch checked
# only that the attack CAN watch, so the Play API could arm a dry Carbine's watch that the menu
# greys out and AITactics._try_overwatch refuses -- the API stronger than the game. Declared
# residual of #810 part 1; closed here.
func actor_block_reason() -> String:
	return AttackAction.fire_block_reason(actor, fired_attack)


func get_description() -> String:
	var attack_name := fired_attack.display_name if fired_attack != null else "watch"
	if resolved_spent:
		# The queue says so rather than quietly arming a used watch: the player's own shove is what
		# spent it, and sequencing around that is the agency the arms-at-its-slot rule buys.
		return "%s watches with %s (fired this pass)" % [actor.get_unit_name(), attack_name]
	return "%s watches %s with %s" % [actor.get_unit_name(), str(target_cell), attack_name]


func get_action_icon() -> Texture2D:
	return OVERWATCH_ICON
