# Mission Select's dev gallery (#1689): a tile per board, its facts and weathers (#1690), and the
# picture cache.
#
# Headless, so no picture is ever rendered here. What a suite CAN ask:
#   * does a dev build get a tile per board, and a shipped build none?
#   * does a tile show what the cache holds for its board, a symbol per weather?
#   * does describe say what a board holds, and does an entry from before #1690 read as a miss?
#   * are a board's weathers its locked one, or exactly what it draws between?
#   * does a changed board file get a new cache key, and is a dead entry pruned?
#   * does a fill STOP the moment the screen closes, leaving the board that was picked?
#
# The last one drives BoardShots._fill with a stand-in host, because fill() refuses a headless run.
# What nothing here covers: the real shot (battle3d.shoot_whole_board) and what a fill does to the
# running game's music and dev window. Those are windowed checks.
extends GdUnitTestSuite

const MAIN_SCENE := "res://Scenes/Main.tscn"
const PROBE_DIR := "user://test_mission_gallery/boards/"
const SHOT_DIR := "user://test_mission_gallery/shots/"

var _main: Node
var game: Node2D
var _real_dir: String


class FakeHost extends Node:
	func shoot_whole_board() -> Image:
		await get_tree().process_frame
		return Image.create(4, 4, false, Image.FORMAT_RGBA8)


func before_test() -> void:
	_real_dir = BoardShots.dir
	BoardShots.dir = SHOT_DIR
	_wipe(SHOT_DIR)
	_wipe(PROBE_DIR)
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	_main.name = "Main"
	get_tree().root.add_child(_main)
	await await_idle_frame()
	game = _main.get_node("GameContainer/GameView/Game")
	game.scenario_manager.clear_board()
	await await_idle_frame()


func after_test() -> void:
	for child: Node in game.card_layer.get_children():
		child.queue_free()
	get_tree().root.remove_child(_main)
	_main.free()
	_wipe(SHOT_DIR)
	_wipe(PROBE_DIR)
	BoardShots.dir = _real_dir
	await await_idle_frame()


func _wipe(folder: String) -> void:
	var dir := DirAccess.open(folder)
	if dir == null:
		return
	for file: String in dir.get_files():
		dir.remove(file)


func _write_probe(file_name: String, weather := Weather.Kind.CLEAR) -> String:
	DirAccess.make_dir_recursive_absolute(PROBE_DIR)
	var scenario := ScenarioData.new()
	scenario.scenario_name = file_name
	scenario.weather = weather
	var path := PROBE_DIR + file_name + ".tres"
	assert_int(ResourceSaver.save(scenario, path)).is_equal(OK)
	return path


func _tiles(screen: Node) -> Array[Button]:
	var tiles: Array[Button] = []
	for node: Node in screen.find_children("*", "Button", true, false):
		if node.has_meta(MissionSelectScreen.TILE_PATH_META):
			tiles.append(node as Button)
	return tiles


func _labels_under(node: Node) -> Array[String]:
	var texts: Array[String] = []
	for label: Node in node.find_children("*", "Label", true, false):
		texts.append((label as Label).text)
	return texts


func _picture() -> Image:
	return Image.create(4, 4, false, Image.FORMAT_RGBA8)


func _about(foes := 0, weathers: Array[Weather.Kind] = []) -> Dictionary:
	return {"size": Vector2i(7, 5), "objectives": [MissionRules.Objective.ROUT] as Array[MissionRules.Objective],
			"foes": foes, "deploy": BoardShots.NO_DEPLOY, "weathers": weathers}


func test_a_dev_build_gets_a_tile_per_board_and_a_shipped_build_none() -> void:
	var missions: Array[String] = [_write_probe("a"), _write_probe("b")]
	var others: Array[String] = [_write_probe("c")]

	var dev := MissionSelectScreen.open(game, missions, others, true)
	await await_idle_frame()
	assert_int(_tiles(dev).size()).is_equal(missions.size() + others.size())
	dev.queue_free()
	await await_idle_frame()

	var shipped := MissionSelectScreen.open(game, missions, [] as Array[String], false)
	await await_idle_frame()
	assert_int(_tiles(shipped).size()).is_equal(0)


func test_one_click_on_a_tile_chooses_its_board() -> void:
	var path := _write_probe("a")
	var screen := MissionSelectScreen.open(game, [path] as Array[String], [] as Array[String], true)
	await await_idle_frame()
	var chosen: Array[String] = []
	screen.mission_chosen.connect(func(picked: String): chosen.append(picked))
	_tiles(screen)[0].pressed.emit()
	assert_int(chosen.size()).is_equal(1)
	assert_str(chosen[0]).is_equal(path)


func test_a_tile_shows_what_the_cache_holds_for_its_board() -> void:
	var path := _write_probe("a")
	var weathers: Array[Weather.Kind] = [Weather.Kind.RAIN, Weather.Kind.SNOW, Weather.Kind.THUNDERSTORM]
	BoardShots.store(BoardShots.key_of(path), _picture(), _about(13, weathers))

	var screen := MissionSelectScreen.open(game, [path] as Array[String], [] as Array[String], true)
	await await_idle_frame()
	var tile := _tiles(screen)[0]
	var texts := _labels_under(tile)
	assert_bool(texts.has("7x5")).is_true()
	assert_bool(texts.has("13")).override_failure_message("the tile has no foe count").is_true()
	var symbols: Array[String] = []
	for node: Node in tile.find_children("*", "WeatherSymbol", true, false):
		symbols.append((node as Control).tooltip_text)
	assert_int(symbols.size()).override_failure_message("the tile shows %s" % [symbols]).is_equal(weathers.size())
	for kind: Weather.Kind in weathers:
		assert_bool(symbols.has(Weather.display_name(kind))).override_failure_message(
			"the tile has no symbol for %s" % Weather.display_name(kind)).is_true()


func test_describe_says_what_a_board_holds() -> void:
	var scenario := ScenarioData.new()
	var plain := BoardShots.describe(scenario, Vector2i(9, 4))
	assert_object(plain["size"]).is_equal(Vector2i(9, 4))
	assert_array(plain["objectives"]).contains_exactly([MissionRules.Objective.ROUT])
	assert_int(plain["deploy"]).override_failure_message("a board with no roster deploys nobody") 			.is_equal(BoardShots.NO_DEPLOY)

	var objectives: Array[MissionRules.Objective] = [MissionRules.Objective.CAPTURE, MissionRules.Objective.EXTRACT]
	scenario.objectives = objectives
	scenario.roster = "res://some_roster.tres"
	scenario.deployment_cap = 4
	var mission := BoardShots.describe(scenario, Vector2i(9, 4))
	assert_array(mission["objectives"]).contains_exactly(objectives)
	assert_int(mission["deploy"]).is_equal(4)


func test_an_entry_from_before_the_symbols_reads_as_a_miss() -> void:
	var path := _write_probe("a")
	var key := BoardShots.key_of(path)
	BoardShots.store(key, _picture(), _about())
	var index := ConfigFile.new()   # rewrite it the way #1689 wrote it: one facts string, no fields
	index.set_value(key, "facts", "7x5  Rout  0 foes")
	index.set_value(key, "weathers", [])
	index.save(SHOT_DIR.path_join(BoardShots.INDEX_FILE))
	assert_bool(BoardShots.entry(key).is_empty()).override_failure_message(
		"an old entry answered, so its board is never re-shot").is_true()

	var screen := MissionSelectScreen.open(game, [path] as Array[String], [] as Array[String], true)
	await await_idle_frame()
	assert_int(_tiles(screen).size()).is_equal(1)


func test_a_locked_board_offers_its_one_weather() -> void:
	var scenario := ScenarioData.new()
	scenario.weather = Weather.Kind.RAIN
	var kinds := BoardShots.weathers_of(scenario)
	assert_int(kinds.size()).is_equal(1)
	assert_int(kinds[0]).is_equal(Weather.Kind.RAIN)


func test_a_drawing_board_offers_exactly_what_it_draws_between() -> void:
	var scenario := ScenarioData.new()
	scenario.weather = Weather.Kind.FOG   # the standing weather is not offered unless the odds name it
	var odds: Dictionary[Weather.Kind, int] = {Weather.Kind.CLEAR: 1, Weather.Kind.SNOW: 2, Weather.Kind.RAIN: 0}
	scenario.weather_odds = odds
	var kinds := BoardShots.weathers_of(scenario)
	var offered := WeatherDraw.offered(odds)
	assert_int(kinds.size()).is_equal(offered.size())
	for kind: Weather.Kind in offered:
		assert_bool(kinds.has(kind)).is_true()


func test_an_edited_board_gets_a_new_key_and_a_dead_entry_is_pruned() -> void:
	var path := _write_probe("a", Weather.Kind.CLEAR)
	var before := BoardShots.key_of(path)
	BoardShots.store(before, _picture(), _about(1))
	_write_probe("a", Weather.Kind.RAIN)
	var after := BoardShots.key_of(path)
	assert_str(after).is_not_equal(before)
	assert_bool(BoardShots.entry(after).is_empty()).override_failure_message(
		"an edited board still answered with its old picture").is_true()

	BoardShots.store(after, _picture(), _about(2))
	BoardShots.prune([after] as Array[String])
	assert_bool(BoardShots.entry(before).is_empty()).is_true()
	assert_int(BoardShots.entry(after)["foes"]).is_equal(2)
	assert_bool(FileAccess.file_exists(BoardShots.shot_path(before))).is_false()


func test_a_fill_shoots_every_board_and_hands_the_menu_its_state_back() -> void:
	var paths: Array[String] = [_write_probe("a"), _write_probe("b")]
	var host := FakeHost.new()
	add_child(host)
	var shots := BoardShots.new()
	shots._host = host
	host.add_child(shots)
	var screen := Node.new()
	add_child(screen)
	game.game_state = game.GameState.MENU

	await shots._fill(game, paths, screen)

	for path: String in paths:
		assert_bool(BoardShots.entry(BoardShots.key_of(path)).is_empty()).is_false()
	assert_int(game.game_state).override_failure_message(
		"a fill left the board unlocked behind the menu").is_equal(game.GameState.MENU)
	assert_str(game.scenario_manager.last_loaded_path).is_equal("")
	screen.free()
	host.free()


func test_a_fill_stops_when_the_screen_closes_and_leaves_the_picked_board() -> void:
	var paths: Array[String] = [_write_probe("a"), _write_probe("b"), _write_probe("c")]
	var picked := _write_probe("picked")
	var host := FakeHost.new()
	add_child(host)
	var shots := BoardShots.new()
	shots._host = host
	host.add_child(shots)
	var screen := Node.new()
	add_child(screen)

	shots._fill(game, paths, screen)   # not awaited: the pick lands while it runs
	await shots.shot_ready
	# What begin_mission does: close the screen, load the board, in one frame.
	screen.queue_free()
	game.scenario_manager.load_scenario(picked)
	for i in 30:
		await get_tree().process_frame

	assert_str(game.scenario_manager.last_loaded_path).override_failure_message(
		"the fill went on after the screen closed and replaced the board that was picked").is_equal(picked)
	var cached := 0
	for path: String in paths:
		if not BoardShots.entry(BoardShots.key_of(path)).is_empty():
			cached += 1
	assert_int(cached).override_failure_message(
		"all %d boards were shot, so the fill never stopped" % paths.size()).is_less(paths.size())
	host.free()
