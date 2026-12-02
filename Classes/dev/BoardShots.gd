extends Node
class_name BoardShots

# Dev only (#1689): the board pictures Mission Select's gallery shows, and the facts beside them.
# A cache under user://, keyed by each board file's MD5, filled by loading a board behind the menu
# and asking the 3D host for a picture. The host makes this node (start); nothing looks one up.

signal shot_ready(path: String)

const SHOT_LOOK := "Day"
const SETTLE_FRAMES := 4
const INDEX_FILE := "index.cfg"

static var dir := "user://board_shots/"
static var live: BoardShots = null

var _host: Node = null
var _run := 0


static func start(host: Node) -> BoardShots:
	if not DevTools.enabled():
		return null
	var shots := BoardShots.new()
	shots._host = host
	host.add_child(shots)
	live = shots
	return shots


func _exit_tree() -> void:
	if live == self:
		live = null


static func can_shoot() -> bool:
	return is_instance_valid(live) and DisplayServer.get_name() != "headless"


# A board file's identity: any edit to its bytes is a new key, so a stale picture is unreachable.
static func key_of(path: String) -> String:
	return FileAccess.get_md5(path)


static func shot_path(key: String) -> String:
	return dir.path_join(key + ".png")


static func _index() -> ConfigFile:
	var index := ConfigFile.new()
	index.load(dir.path_join(INDEX_FILE))
	return index


# {} when nothing is cached for this key; else {"texture", "facts", "weathers"}.
static func entry(key: String) -> Dictionary:
	if key == "" or not FileAccess.file_exists(shot_path(key)):
		return {}
	var index := _index()
	if not index.has_section(key):
		return {}
	var image := Image.load_from_file(shot_path(key))
	if image == null:
		return {}
	var weathers: Array[Weather.Kind] = []
	for kind: int in index.get_value(key, "weathers", []):
		weathers.append(kind as Weather.Kind)
	return {
		"texture": ImageTexture.create_from_image(image),
		"facts": str(index.get_value(key, "facts", "")),
		"weathers": weathers,
	}


static func store(key: String, image: Image, about: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	image.save_png(shot_path(key))
	var index := _index()
	index.set_value(key, "facts", about["facts"])
	index.set_value(key, "weathers", Array(about["weathers"]))
	index.save(dir.path_join(INDEX_FILE))


# Drops every entry no listed board answers to.
static func prune(live_keys: Array[String]) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	var index := _index()
	for key: String in index.get_sections():
		if not live_keys.has(key):
			index.erase_section(key)
	index.save(dir.path_join(INDEX_FILE))
	for file: String in DirAccess.get_files_at(dir):
		if file.get_extension() == "png" and not live_keys.has(file.get_basename()):
			DirAccess.remove_absolute(dir.path_join(file))


static func forget_all() -> void:
	prune([] as Array[String])


# The weathers a board can have: what it draws between, or the one it is locked to.
static func weathers_of(scenario: ScenarioData) -> Array[Weather.Kind]:
	var kinds := WeatherDraw.offered(scenario.weather_odds)
	if kinds.is_empty():
		kinds.append(scenario.weather)
	return kinds


static func describe(scenario: ScenarioData, size: Vector2i) -> Dictionary:
	var goals: Array[String] = []
	for objective: MissionRules.Objective in scenario.objectives:
		goals.append(String(MissionRules.Objective.keys()[objective]).capitalize())
	if goals.is_empty():
		goals.append("Rout")
	var foes := 0
	for unit_entry: ScenarioUnitEntry in scenario.unit_entries:
		if unit_entry.unit_data != null and Team.is_enemy(Team.Faction.PLAYER, unit_entry.unit_data.faction):
			foes += 1
	var facts := "%dx%d  %s  %d foes" % [size.x, size.y, ", ".join(goals), foes]
	if scenario.roster != "":
		facts += "  deploy %d" % scenario.deployment_cap
	return {"facts": facts, "weathers": weathers_of(scenario)}


# The board as the picture wants it: one plain look, no weather, no authored start camera. A copy,
# because the loaded scenario is Godot's cached resource.
static func shot_copy(scenario: ScenarioData) -> ScenarioData:
	var copy: ScenarioData = scenario.duplicate()
	copy.look_preset = SHOT_LOOK
	copy.weather = Weather.Kind.CLEAR
	var no_odds: Dictionary[Weather.Kind, int] = {}
	copy.weather_odds = no_odds
	copy.camera_start = null
	return copy


func stop() -> void:
	_run += 1


# Shoots every listed board with no cached entry, one at a time, behind `screen`. Ends the moment
# the screen goes: whatever closed it is loading the board that matters.
func fill(game: Node, paths: Array[String], screen: Variant) -> void:
	if not can_shoot():
		return
	_fill(game, paths, screen)


# The loop alone, with no can-we-render question: a suite drives it with a stand-in host.
func _fill(game: Node, paths: Array[String], screen: Variant) -> void:
	_run += 1
	var run := _run
	var loaded_any := false
	var held: int = game.game_state   # a load unlocks the board; the menu's own state goes back after each
	for path: String in paths:
		if _over(run, screen):
			return
		var key := key_of(path)
		if key == "" or not entry(key).is_empty():
			continue
		while game.process_mode == Node.PROCESS_MODE_DISABLED:   # a card over the menu holds the lock
			await get_tree().process_frame
			if _over(run, screen):
				return
		var scenario := ContentRepair.load_tolerant(path) as ScenarioData
		if scenario == null:
			continue
		game.scenario_manager.apply_scenario(shot_copy(scenario))
		game.game_state = held
		var frames := SETTLE_FRAMES if loaded_any else SETTLE_FRAMES * 3   # the first look change takes longer
		loaded_any = true
		for i in frames:
			await get_tree().process_frame
		if _over(run, screen):
			return
		var image: Image = await _host.shoot_whole_board()
		if _over(run, screen):
			return
		if image == null:
			continue
		var size: Vector2i = game.grid.get_used_rect().size
		store(key, image, describe(scenario, size))
		shot_ready.emit(path)
	if loaded_any:
		game.scenario_manager.clear_board()
		game.game_state = held


func _over(run: int, screen: Variant) -> bool:   # Variant: a freed screen fails a typed parameter
	return run != _run or not is_instance_valid(screen) or screen.is_queued_for_deletion()
