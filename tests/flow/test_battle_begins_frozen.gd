# Any snow means frozen water, from before turn one (#1701). A weather whose ground strike lies from
# round 0 (WeatherRules.ground_from) strikes the ground once at a mission's fresh start, straight after
# the weather draw (TurnBoundary.opening_strike): before the deployment phase opens and before the
# battle's first boundary asks who stands in open water (#1653), so a unit placed in shallows that froze
# is dry.
#
# Each case drives a real fresh-start door (begin_mission, restart_mission) and asks the board. The
# content razor applies: the sky is this suite's own rules in memory, striking with the element of the
# reaction that freezes the shallow tile, found by what it DOES; the expectation is that reaction's and
# RulesService.wets_in's, never restated. A sky at 1 is the control: the water is open when the battle
# begins, and the stander is Wet.
#
# The scratch mission is authored in memory and saved to user://, never into Scenarios/
# (test_battle_begins_wet.gd's setup).
extends GdUnitTestSuite

const H := preload("res://tests/support/squad_fixtures.gd")
const MAIN_SCENE := "res://Scenes/Main.tscn"
const SCRATCH := "user://__battle_begins_frozen_1701.tres"

const GRASS_SOURCE := 0
const GRASS_ATLAS := Vector2i(5, 0)   # walkable=true in the shipped tileset
const SHALLOW_WATER := Vector2i(6, 6)   # TestTiles' wadeable water (#116)
const ROW_WIDTH := 10
const WET_CELL := Vector2i(1, 0)
const OPEN_POOL := Vector2i(2, 0)   # shallow water nobody stands on
const DRY_CELL := Vector2i(3, 0)
const FOE_CELL := Vector2i(8, 0)
# Any kind with a rules file will do: its rules are replaced by each case's own, in memory.
const SKY := Weather.Kind.SNOW

var _main: Node
var game: Node2D
var sm: ScenarioManager
var mc: MissionController
var _authored: Variant = null   # the cache's own entry for SKY, put back after


func before_test() -> void:
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	_main.name = "Main"
	get_tree().root.add_child(_main)
	await await_idle_frame()
	game = _main.get_node("GameContainer/GameView/Game")
	mc = game.mission_controller
	sm = game.scenario_manager
	mc._close_mission_select()
	sm.clear_board()
	game.game_state = game.GameState.IDLE
	await await_idle_frame()
	WeatherRules.for_kind(SKY)
	_authored = WeatherRules._rules_by_kind[SKY]


func after_test() -> void:
	WeatherRules._rules_by_kind[SKY] = _authored
	await DialogFixtures.end_all_dialog(self)
	sm.clear_board()
	await await_idle_frame()
	get_tree().root.remove_child(_main)
	_main.free()
	if FileAccess.file_exists(SCRATCH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH))


# The ground reaction that freezes the shallow tile's kind, or null (the caller fails the precondition).
func _freeze_of(kind: Terrain.Kind) -> TerrainReaction:
	for reaction in TerrainReactionCatalog.get_all():
		if not reaction.in_the_air and reaction.add_tile_states.has(Terrain.TileState.FROZEN) \
				and reaction.required_kind == kind and reaction.required_tile_state == Terrain.TileState.NONE:
			return reaction
	return null


# A grass row with two shallow cells, a player standing in one and one on grass, a foe far off, under
# SKY striking with the freeze's element from round `from`. `roster` draws into a deployment zone over
# the row's left half instead of placing the players.
func _author(from: int, roster := "") -> String:
	for x in range(ROW_WIDTH):
		game.grid.paint(Vector2i(x, 0), GRASS_SOURCE, GRASS_ATLAS)
	game.grid.paint(WET_CELL, GRASS_SOURCE, SHALLOW_WATER)
	game.grid.paint(OPEN_POOL, GRASS_SOURCE, SHALLOW_WATER)
	var freeze := _freeze_of(GridUtils.get_terrain_kind_at_cell(game.grid, WET_CELL))
	assert_object(freeze).override_failure_message(
			"precondition: no ground reaction freezes the shallow tile's kind").is_not_null()
	var rules := WeatherRules.new()
	rules.ground = freeze.incoming_element
	rules.ground_from = from
	WeatherRules._rules_by_kind[SKY] = rules
	sm.current_weather = SKY
	game.spawn_unit(H.make_unit_data({}, Team.Faction.ENEMY), FOE_CELL)
	if roster == "":
		game.spawn_unit(H.make_unit_data({}, Team.Faction.PLAYER), WET_CELL)
		game.spawn_unit(H.make_unit_data({}, Team.Faction.PLAYER), DRY_CELL)
	else:
		for x in range(DRY_CELL.x + 1):
			game.zone_manager.paint_cell("landing", ZoneManager.Kind.DEPLOYMENT, Vector2i(x, 0))
		sm.current_roster = roster
		sm.current_deployment_cap = 1
	var scenario := sm.capture_scenario("battle_begins_frozen_1701", true)
	assert_int(ResourceSaver.save(scenario, SCRATCH)).is_equal(OK)
	sm.clear_board()
	return SCRATCH


func _unit_at(cell: Vector2i) -> Unit:
	for unit: Unit in game.units_root.get_children():
		if unit.movement.cell == cell:
			return unit
	return null


func _frozen(cell: Vector2i) -> bool:
	return game.terrain_states.has_state(cell, Terrain.TileState.FROZEN)


func _is_wet(unit: Unit) -> bool:
	return unit.element_states.has(Elemental.State.WET)


func _assert_frozen_and_dry(door: String) -> void:
	for cell in [WET_CELL, OPEN_POOL]:
		assert_bool(_frozen(cell)).override_failure_message(
				"after %s, the water at %s is open: a sky at 0 lies before turn one" % [door, cell]).is_true()
	var stander := _unit_at(WET_CELL)
	assert_object(stander).override_failure_message("fixture: nobody stands on the water").is_not_null()
	assert_bool(RulesService.wets_in(stander.movement.cell, stander.state, game._board())).override_failure_message(
			"the frozen cell still soaks (wets_in) -- the strike did not land as the rules read it").is_false()
	assert_bool(_is_wet(stander)).override_failure_message(
			"after %s, the unit on the ice is Wet: the battle's first boundary ran before the opening strike"
			% door).is_false()


func test_a_sky_at_zero_freezes_the_water_before_turn_one_and_the_stander_is_dry() -> void:
	mc.begin_mission(_author(0), false)
	await await_idle_frame()
	_assert_frozen_and_dry("begin_mission")


func test_a_restart_freezes_the_water_again() -> void:
	mc.begin_mission(_author(0), false)
	await await_idle_frame()
	mc.restart_mission()
	await await_idle_frame()
	_assert_frozen_and_dry("restart_mission")


# The control: a sky at 1 waits for round 1's end, so the water is open and the stander soaked.
func test_a_sky_at_one_leaves_the_water_open_at_the_start() -> void:
	mc.begin_mission(_author(1), false)
	await await_idle_frame()
	assert_bool(_frozen(OPEN_POOL)).override_failure_message(
			"a sky at 1 froze the water before the battle began").is_false()
	var stander := _unit_at(WET_CELL)
	assert_bool(_is_wet(stander)).override_failure_message(
			"fixture: the stander in open water is not Wet (#1653) -- the control is vacuous").is_true()


# The ice is the sky's doing, not the author's: an authored save (#1507) leaves it out.
func test_an_authored_save_does_not_capture_the_ice() -> void:
	mc.begin_mission(_author(0), false)
	await await_idle_frame()
	assert_bool(_frozen(OPEN_POOL)).override_failure_message("fixture: nothing froze").is_true()
	var authored: BoardSnapshot = game.dev_controller.history.authored()
	for cell: Vector2i in [WET_CELL, OPEN_POOL]:
		var states: Array = authored.terrain_states.get(cell, [])
		assert_bool(states.has(Terrain.TileState.FROZEN)).override_failure_message(
				"the board as authored holds the sky's ice at %s" % cell).is_false()


# Frozen before the deployment phase opens, so the phase and its screen see the ice.
func test_the_water_is_frozen_while_deploying() -> void:
	var names: Array[String] = RosterCatalog.saved_rosters()
	if names.is_empty():
		push_warning("no rosters are shipped, so the phase cannot be exercised")
		return
	mc.begin_mission(_author(0, names[0]))
	await await_idle_frame()
	if not mc.is_deploying():
		push_warning("the roster board did not open its phase")
		return
	assert_bool(_frozen(OPEN_POOL)).override_failure_message(
			"the water is open while deploying: the opening strike must land before the phase opens").is_true()
