# The headless twin of tests/flow/test_battle_begins_frozen.gd (#1701): a Play API `load` that starts
# the battle under a weather whose strike lies from round 0 lands that strike before the battle's first
# boundary, so the water is ice and the unit standing on it is not soaked. Drives the REAL bridge in a
# child process (tests/support/bridge_process.gd), on a board this suite authors into the run dir.
#
# The child reads the committed weather rules, so the content razor is kept by ASKING them: the sky is
# whichever weather lies from round 0 and freezes the shallow tile's kind, found here by its rules, and
# the suite warns and passes when no weather does (that is content, not a failure of the rule).
extends GdUnitTestSuite

const BridgeProcess := preload("res://tests/support/bridge_process.gd")
const BoardBuilder := preload("res://play/board_builder.gd")
const BoardView := preload("res://play/board_view.gd")

const SHALLOW_WATER := Vector2i(6, 6)   # TestTiles' wadeable water (#116)
const WET_CELL := Vector2i(1, 0)
const OPEN_POOL := Vector2i(5, 3)   # shallow water nobody stands on, so the view draws its ground

var _bridge: BridgeProcess
var _id := 0
var _sky := Weather.Kind.CLEAR


func before() -> void:
	_bridge = BridgeProcess.new("user://test_play_bridge_battle_begins_frozen")
	await _bridge.open()
	var scenario := _scenario()
	if scenario != null:
		assert_int(ResourceSaver.save(scenario, _path())).is_equal(OK)


func after() -> void:
	await _bridge.close()


func _path() -> String:
	return _bridge.run_dir.path_join("frozen_board.tres")


# The first weather whose committed rules lie from round 0 and freeze `kind`, or CLEAR.
static func _sky_freezing(kind: Terrain.Kind) -> Weather.Kind:
	for sky: Weather.Kind in Weather.Kind.values():
		var rules := WeatherRules.for_kind(sky)
		if rules == null or rules.ground_from != 0:
			continue
		for reaction in WeatherStrike.reactions(rules.ground):
			if reaction.add_tile_states.has(Terrain.TileState.FROZEN) and reaction.required_kind == kind:
				return sky
	return Weather.Kind.CLEAR


# A grass field with two shallow cells, a player standing in one, a foe far off, under _sky.
func _scenario() -> ScenarioData:
	var src: Dictionary = BoardBuilder.build(self, "FrozenSrc")
	auto_free(src.root)
	BoardBuilder.paint_rect(src.grid, Rect2i(-2, -2, 14, 8))
	BoardBuilder.paint_cell(src.grid, WET_CELL, SHALLOW_WATER)
	BoardBuilder.paint_cell(src.grid, OPEN_POOL, SHALLOW_WATER)
	_sky = _sky_freezing(GridUtils.get_terrain_kind_at_cell(src.grid, WET_CELL))
	if _sky == Weather.Kind.CLEAR:
		return null
	var scenario := ScenarioData.new()
	scenario.tile_data = src.grid.tile_map_data
	scenario.weather = _sky
	_place(scenario, "Wader", Team.Faction.PLAYER, WET_CELL)
	_place(scenario, "Foe", Team.Faction.ENEMY, Vector2i(10, 0))
	return scenario


func _place(scenario: ScenarioData, name: String, fac: Team.Faction, cell: Vector2i) -> void:
	var entry := ScenarioUnitEntry.new()
	entry.unit_data = UnitFactory.create_unit_data(Stats.STAT_DEFAULTS.duplicate(), name, fac)
	entry.cell = cell
	scenario.unit_entries.append(entry)


func _ask(body: String) -> Dictionary:
	_id += 1
	return await _bridge.send(_id, '{"id":%d,%s}' % [_id, body])


func test_a_fresh_load_lands_the_ice_before_the_soak() -> void:
	if _sky == Weather.Kind.CLEAR:
		push_warning("no committed weather lies from round 0 and freezes shallow water; nothing to drive")
		return
	var r := await _ask('"cmd":"load","args":{"path":%s}' % JSON.stringify(_path()))
	assert_bool(r.ok).override_failure_message("the load failed:\n%s" % r.text).is_true()
	assert_str(r.text).override_failure_message(
			"the unit on the ice was soaked: the opening strike landed after the battle began:\n%s" % r.text) \
			.not_contains("standing in water")
	assert_str(r.text).override_failure_message(
			"%s lies from round 0, but the water is not drawn frozen:\n%s" % [Weather.display_name(_sky), r.text]) \
			.contains("%s %s" % BoardView.GROUND["frozen"])
