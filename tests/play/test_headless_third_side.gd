# A third side that fights everyone (#1710): OTHER is hostile to PLAYER, ENEMY and ALLY, through the
# Play API on an in-memory board. Which side attacks whom is AIController's own pick; these cases read
# only what it did -- the HP it took and the log the session wrote -- so they cannot pin a target.
extends GdUnitTestSuite

const BoardBuilder := preload("res://play/board_builder.gd")
const PlaySession := preload("res://play/play_session.gd")

const PLAYER := Team.Faction.PLAYER
const ENEMY := Team.Faction.ENEMY
const OTHER := Team.Faction.OTHER

var _board: Dictionary
var _session


func before_test() -> void:
	_board = BoardBuilder.build(self)
	auto_free(_board.root)
	BoardBuilder.paint_rect(_board.grid, Rect2i(-2, -2, 24, 24))


func _spawn(name: String, faction: Team.Faction, cell: Vector2i) -> Unit:
	var data := UnitFactory.create_unit_data(Stats.STAT_DEFAULTS.duplicate(), name, faction)
	var unit := BoardBuilder.spawn(_board, data, cell)
	BoardBuilder.arm(unit, 4)
	return unit


func _start(ai: Array) -> void:
	_session = PlaySession.new(_board)
	var data := ScenarioData.new()   # a fixture board has no ScenarioData; one carries ai_factions
	var list: Array[Team.Faction] = []
	for f in ai:
		list.append(f)
	data.ai_factions = list
	_session.scenario_data = data


func _hurt(unit: Unit) -> bool:
	return unit.get_current_hp() < unit.get_max_hp()


# The first "X hits Y" line in `events`, as its actor's handle; empty when nobody hit.
func _first_hitter(events: Array) -> String:
	for line in events:
		var words := str(line).split(" ")
		if words.size() > 2 and words[1] == "hits":
			return words[0]
	return ""


# The Play API names every side hostile to you in lowercase, OTHER as well as ENEMY.
func test_an_other_unit_gets_a_hostile_handle() -> void:
	_spawn("P", PLAYER, Vector2i(0, 0))
	var other := _spawn("O", OTHER, Vector2i(10, 10))
	_start([])
	var handle: String = _session.handle_for(other)
	assert_str(handle).override_failure_message("an OTHER unit took a player's handle: %s" % handle) \
		.is_equal(handle.to_lower())


# An AI ENEMY whose only reachable foe is an OTHER unit attacks it; the player, out of reach, is untouched.
func test_an_ai_enemy_with_only_an_other_unit_in_reach_attacks_it() -> void:
	var player := _spawn("P", PLAYER, Vector2i(0, 0))
	var enemy := _spawn("E", ENEMY, Vector2i(16, 0))
	var other := _spawn("O", OTHER, Vector2i(17, 0))
	_start([ENEMY])
	var res: Dictionary = _session.end_turn()
	assert_bool(res.ok).is_true()
	assert_bool(_hurt(other)).override_failure_message(
			"the enemy left the OTHER unit beside it alone: %s" % [res.get("ai_events", [])]).is_true()
	assert_bool(_hurt(player)).override_failure_message("fixture: the player was in the enemy's reach") \
		.is_false()
	assert_bool(_hurt(enemy)).override_failure_message(
			"the OTHER unit did not counter the enemy's blow").is_true()


# An AI OTHER side attacks an ENEMY unit and a PLAYER unit: one OTHER body beside each.
func test_an_ai_other_side_attacks_both_an_enemy_and_a_player() -> void:
	var player := _spawn("P", PLAYER, Vector2i(0, 0))
	var enemy := _spawn("E", ENEMY, Vector2i(16, 0))
	_spawn("O1", OTHER, Vector2i(1, 0))
	_spawn("O2", OTHER, Vector2i(17, 0))
	_start([OTHER])
	var to_enemy: Dictionary = _session.end_turn()   # PLAYER -> ENEMY, which nobody plays for us
	assert_str(str(to_enemy.faction)).is_equal("ENEMY")
	var res: Dictionary = _session.end_turn()        # ENEMY -> OTHER, which acts, -> PLAYER
	assert_str(str(res.faction)).is_equal("PLAYER")
	assert_bool(_hurt(player)).override_failure_message(
			"the OTHER side spared the player beside it: %s" % [res.ai_events]).is_true()
	assert_bool(_hurt(enemy)).override_failure_message(
			"the OTHER side spared the enemy beside it: %s" % [res.ai_events]).is_true()


# Turn order is the enum's: PLAYER -> ENEMY -> OTHER. With both on AI, one end_turn plays the enemy's
# turn, then OTHER's, and comes back to the player; the enemy's blow is the first in the log.
func test_one_end_turn_plays_the_enemy_then_other_and_returns_to_the_player() -> void:
	_spawn("P", PLAYER, Vector2i(0, 0))
	var enemy := _spawn("E", ENEMY, Vector2i(16, 0))
	var other := _spawn("O", OTHER, Vector2i(17, 0))
	_start([ENEMY, OTHER])
	var res: Dictionary = _session.end_turn()
	assert_bool(res.ok).is_true()
	assert_str(str(res.faction)).override_failure_message(
			"end_turn left the board on a side the driver cannot command").is_equal("PLAYER")
	var events: Array = res.ai_events
	assert_str(_first_hitter(events)).override_failure_message(
			"OTHER acted before the enemy: %s" % [events]).is_equal(_session.handle_for(enemy))
	# Its counter to the enemy's blow is one line; its own turn's attack is a second.
	var other_struck := 0
	for line in events:
		if str(line).begins_with("%s hits %s" % [_session.handle_for(other), _session.handle_for(enemy)]):
			other_struck += 1
	assert_int(other_struck).override_failure_message(
			"OTHER countered but never took a turn of its own: %s" % [events]).is_greater_equal(2)
