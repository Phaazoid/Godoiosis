extends Node
class_name ScenarioManager

# Owns scenario save/load and the board-reset flow (dev_reset_scenario): serializes every
# live unit into a ScenarioUnitEntry/ScenarioData, and rebuilds the board from a saved one.
# Since #87 a save is a true mid-battle snapshot, battle-scoped layer included. Player save
# slots (#144) live here too: same capture/apply pair, wrapped in a SaveGame under user://.
# board_loaded (#222) fires once per board build, after the last settle step.

# Every board swap crosses apply_scenario (begin_mission, Load Game, F2/Restart, the dev
# Scenario tab) EXCEPT game.spawn_sandbox, which emits this itself after TestBoard.spawn.
# turn_started deliberately never fires on menu arrivals (#144), so the load funnel speaks
# for itself — the 3D mirror rebuilds on it.
signal board_loaded

const SCENARIO_DIR := "res://Scenarios/"

# Missions are ordinary saved scenarios living in a subfolder -- the convention fixtures/ set.
# Saving under this path needs no new code: save_scenario already makes the directory, so a
# scenario named "missions/Camp" lands here.
const MISSION_DIR := SCENARIO_DIR + "missions/"

static func scenario_path(scenario_name: String) -> String:
	return SCENARIO_DIR + scenario_name + ".tres"

# Player save slots (#144). user://, never Scenarios/ -- res:// is read-only once exported, and
# anything under Scenarios/ is picked up by Mission Select's scan and #9's integrity suite.
const SLOT_COUNT := 3
const DEFAULT_SAVE_DIR := "user://saves/"
# Why save_to_slot refuses in a campaign run away from camp (#186); the pause menu greys its row with it.
const SAVE_REFUSED_CAMPAIGN := "In a campaign, save at camp."
# Injectable for TESTS ONLY -- suites redirect it so falsification runs never touch real slots.
static var save_dir := DEFAULT_SAVE_DIR

static func slot_path(slot: int) -> String:
	return save_dir + "slot_%d.tres" % slot

static func slot_exists(slot: int) -> bool:
	return FileAccess.file_exists(slot_path(slot))

# Statics so UI can gate rows (the pause menu's Load, the title's Load Game) without a manager ref.
static func any_save_exists() -> bool:
	for slot in range(1, SLOT_COUNT + 1):
		if slot_exists(slot):
			return true
	return false

# The inverse: a saved path's dropdown-relative name ("missions/Prolog"). One spelling for the
# trim -- the Scenario tab's list, its Loaded label, and its auto-aim all read this.
static func display_name(path: String) -> String:
	return path.trim_prefix(SCENARIO_DIR).trim_suffix(".tres")

@onready var game = get_parent()
@onready var grid: TileMapLayer = $"../Grid"
@onready var units_root: Node2D = $"../Units"
@onready var reserve_root: Node2D = $"../Reserve"   # #738; freed by clear_board beside the board's own
@onready var squad_manager: SquadManager = $"../SquadManager"
@onready var overlay_manager: OverlayManager = $"../OverlayManager"
@onready var turn_manager: TurnManager = $"../TurnManager"

# Which board is standing: bumped by every clear_board. A coroutine that awaits across a pass or a
# turn captures it on entry and stops if it moved, so a pass interrupted by a board swap never acts on
# the board that replaced it (#661).
var board_generation := 0

# How many times PLAY has changed the standing board: a pass, a turn ending, a free gear act, a
# deployment edit. Each of those doors calls note_play(). The dev header's "(modified)" reads it
# beside the stores' own DirtyCells counters, because unit and mission state have no counter of
# their own and some of their writers are transient (the AI preview stands units on cells and puts
# them back), so a per-field count would tick on a hover (#1182).
var play_version := 0

var last_loaded_path := ""

# The look the CURRENT board wears (#253 part 2), by preset name; "" = the default. One store,
# one writer per path: apply_scenario sets it from the loaded board, clear_board zeroes it, and
# the dev Scenario tab writes it when you pick one. capture_scenario reads it back out.
var current_look_preset := ""

# The weather over the CURRENT board (#1260). The look's store/writer shape, but a RULE input: the
# game's BoardContext reads it, so the end-of-turn soak and its forecast see what the board says. A
# mission start may replace it with a draw (#1509, MissionController._draw_weather); a load never does.
var current_weather: Weather.Kind = Weather.Kind.CLEAR

# The weathers a mission start on the CURRENT board may draw (#1509): the air's store shape, a copy on
# both doors, so the draw and the Properties page never write into the cached ScenarioData. Empty = a
# locked board.
var current_weather_odds: Dictionary[Weather.Kind, int] = {}

# The wind over the CURRENT board (#1286): the weather's store/writer shape, a rule input since #1660
# (WindRules), read through game._board().
var current_wind: Wind.Kind = Wind.Kind.CALM
var current_wind_direction: Wind.Direction = Wind.Direction.EAST

# The air the CURRENT board AUTHORS (#1324): the weather's shape. A copy on both doors, so editing it
# never writes into the cached ScenarioData it came from. What the board plays under is air_reading(),
# which the weather moves; this is what the Scenario tab edits and a save writes.
var current_atmosphere: Dictionary[String, int] = {}

# Where the CURRENT board opens the camera (#234); null = derive from the player's units. Same
# store/writer shape as the look right above -- apply_scenario sets it, clear_board zeroes it, the
# dev Scenario tab captures into it, capture_scenario reads it back out.
var current_camera_start: CameraPose = null

# Which roster the CURRENT board offers (#735), by name; "" = no pre-mission phase. Same store and
# same four writers as the look right above -- apply_scenario sets it from the loaded board,
# clear_board zeroes it, the dev Scenario tab writes it when you pick one, capture_scenario reads
# it back out. MissionController.deploy_roster resolves it at the mission-start doors (#737).
var current_roster := ""

# How many of that roster the CURRENT board lets the player deploy (#736); 0 = as many as the
# deployment zone holds. Same store and same four writers as the roster right above, and it lives
# HERE rather than beside MissionController.round_limit because it is the roster's other half --
# one question ("what force may be fielded on this board"), one home. MissionController owns the
# mission's ENDING, which a deployment cap has nothing to do with.
var current_deployment_cap := 0

# Whether the CURRENT board opens the pre-mission screen (#46). Same store and same four writers as
# the roster above. TRUE at rest, unlike in_demo below: clear_board's false would switch the phase off
# for every suite and Sandbox board that authors a roster after a clear.
var current_offers_pre_mission := true

# Does the CURRENT board appear in a shipped build's mission list (#860)? Same store and same four
# writers as the roster above -- apply_scenario sets it from the loaded board, clear_board zeroes
# it, the dev Scenario tab writes it when you tick the box, capture_scenario reads it back out.
# MissionController.open_mission_select is the one reader, and only in a non-devtools build.
var current_in_demo := false

# Whose turn the CURRENT board OPENS on (#1599): the authored half of ScenarioData.active_faction, the
# live half being turn_manager's. apply_scenario sets it from the loaded board, clear_board rests it on
# the player, and an AUTHORED capture writes it back, so an Update made mid-play never bakes the turn
# it was made on. A full capture writes the live turn.
var current_opening_faction: Team.Faction = Team.Faction.PLAYER

# The #182 lesson content, same seam: authored scenario content that is not board state. THE store
# — ScenarioDirector reads these LIVE (never copies), capture_scenario writes them back out, and
# clear_board empties them so a sandbox spawn cannot inherit the last mission's lesson.
var current_dialog_beats: Array[DialogBeat] = []
var current_tutorial_steps: Array[TutorialStep] = []

# Entries whose unit_data failed to resolve (resource deleted/moved since saving) come back
# null. Drop them with a push_error instead of letting load_scenario null-deref (#13). Pure +
# static so it's unit-testable without the game scene.
static func valid_entries(scenario: ScenarioData) -> Array[ScenarioUnitEntry]:
	var result: Array[ScenarioUnitEntry] = []
	for entry in scenario.unit_entries:
		if entry.unit_data == null:
			push_error("Scenario: skipping a unit whose unit_data could not be resolved.")
			continue
		result.append(entry)
	return result

# Take back a unit a load spawned and then refused (#1597): its finished body cannot stand on its cell.
# Before the squad rebuild, so it is still a solo; release() destroys that squad. Static so both
# loaders call it.
static func drop_refused(squad_manager: SquadManager, unit: Unit) -> void:
	squad_manager.release(unit)
	unit.get_parent().remove_child(unit)
	unit.queue_free()

# The squads' order (#1566), after the rebuild. A saved `squad_id` is the squad's index in
# SquadManager.squads, so it already IS the order a load must give back. Static so both loaders call
# it, as relink_guards below is (#46).
static func restore_squad_order(squad_manager: SquadManager, unit_of_entry: Dictionary) -> void:
	var rank_of := {}
	for entry: ScenarioUnitEntry in unit_of_entry:
		var unit: Unit = unit_of_entry[entry]
		if entry.is_leader and entry.squad_id >= 0 and unit.squad != null:
			rank_of[unit.squad] = entry.squad_id
	squad_manager.restore_order(rank_of)

# Armed Guards (#414), after every spawn: a pair cannot be re-linked until both ends exist. A ward
# whose entry never spawned (blocked cell, off-map) simply loses the Guard rather than failing the
# load, matching how a squad saved without a leader degrades to solos. Static so both loaders call
# it (#46); unit_of_entry maps each ScenarioUnitEntry to the Unit it spawned.
static func relink_guards(scenario: ScenarioData, unit_of_entry: Dictionary) -> void:
	for entry: ScenarioUnitEntry in unit_of_entry:
		if entry.guard_ward_index < 0 or entry.guard_ward_index >= scenario.unit_entries.size():
			continue
		var ward_entry: ScenarioUnitEntry = scenario.unit_entries[entry.guard_ward_index]
		if not unit_of_entry.has(ward_entry):
			continue
		var guarding_unit: Unit = unit_of_entry[entry]
		guarding_unit.arm_guard(unit_of_entry[ward_entry], guarding_unit.get_guard_range(), entry.guard_spent,
				entry.guard_sequence)

func note_play() -> void:
	play_version += 1


# The air the CURRENT board plays under (#1324): its authored reading moved by its weather. The game's
# one door onto Atmosphere.effective -- game._board() hands it to the resolver, and every readout that
# has no board reads it here, so what is shown is what a carving resolves against.
func air_reading() -> Dictionary[String, int]:
	return Atmosphere.effective(current_atmosphere, current_weather)


# The write itself is DevWidgets.save_over -- dir creation, the take_over_path cache claim, and
# the error path (mirrored into status_label when given, #168) all live there, not here. Answers
# whether the file was written, so the header only calls the board clean when it is (#1182). `board` is
# capture_scenario's own, below.
func save_scenario(scenario_name: String, status_label: Label = null, authored := false,
		board: BoardSnapshot = null) -> bool:
	if scenario_name.strip_edges() == "":
		push_warning("Scenario needs a name")
		return false

	var scenario := capture_scenario(scenario_name, authored, board)
	var path := scenario_path(scenario_name)
	if not DevWidgets.save_over(scenario, path, status_label):
		return false
	last_loaded_path = path
	return true

# A player save (#144): a FULL snapshot -- authored stays false, the #177 reference mode captures
# no state -- wrapped with its origin mission so Restart-after-resume returns to the mission start.
# Refuses on a board with no loaded mission (Save is only offered there, but the handler is the
# real gate -- the disabled row is only its surface).
func save_to_slot(slot: int) -> bool:
	# A campaign run saves only at camp, and as the run (#186): a board slot would drop the run.
	# First, since the camp stands on a finished board, or on none after a resume.
	if game.mission_controller.in_campaign():
		return _save_run_to_slot(slot)
	if last_loaded_path == "":
		push_warning("No mission loaded -- nothing to save")
		return false
	# Refused during the pre-mission phase (#739/#731 ruling 8). A slot is a MID-BATTLE snapshot and
	# resume_from_slot correctly bypasses the phase, so a save taken while deploying would record
	# the units already placed -- capture_scenario walks units_root, so the reserve is invisible to
	# it -- and the resume would drop the rest of the roster with no way to finish choosing. HERE
	# rather than at the pause menu's row, which is only the surface: this is the real gate.
	if game.mission_controller.is_deploying():
		push_warning("Cannot save during deployment -- begin the mission first")
		return false
	# Refused once the mission is over (#1352). Stay leaves the finished board open to the pause
	# menu, and a slot taken then resumes as ONGOING: the outcome is not saved, nor is the
	# protected_lost latch, so a lost protect mission would come back playable and winnable.
	if game.mission_controller.is_over():
		push_warning("Cannot save once the mission is over -- restart it to play again")
		return false
	var save := SaveGame.new()
	save.scenario = capture_scenario(display_name(last_loaded_path), false)
	save.mission_path = last_loaded_path
	save.saved_at = int(Time.get_unix_time_from_system())
	save.version = Build.version()
	return DevWidgets.save_over(save, slot_path(slot))

func _save_run_to_slot(slot: int) -> bool:
	var mc: MissionController = game.mission_controller
	if not mc.at_camp():
		push_warning(SAVE_REFUSED_CAMPAIGN)
		return false
	var save := SaveGame.new()
	save.run = mc.run.to_save()
	save.mission_path = mc.run.mission_path()
	save.saved_at = int(Time.get_unix_time_from_system())
	save.version = Build.version()
	return DevWidgets.save_over(save, slot_path(slot))

# null on empty or unreadable -- callers grey the row rather than crash (#166 shape).
func load_slot(slot: int) -> SaveGame:
	var path := slot_path(slot)
	if not FileAccess.file_exists(path):
		return null
	var refused := ForeignResource.refusal(path)   # #1555: a slot is a file anyone can drop in
	if refused != "":
		push_error("Save slot %d was refused at %s -- %s" % [slot, path, refused])
		return null
	var save := load(path) as SaveGame
	if save == null or (save.scenario == null and save.run == null):
		push_error("Save slot %d is unreadable at %s" % [slot, path])
		return null
	return save

# --- the BOARD half, on its own (#391) ---
#
# Terrain, height, tile states and zones: what the Tile Brush writes, and what an authoring undo
# puts back. The whole-battle pair below is built on top of these, so there is ONE answer to "put a
# board back" rather than one for loading and a second for undoing.
func capture_board() -> BoardSnapshot:
	var snapshot := BoardSnapshot.new()
	snapshot.tile_data = grid.tile_map_data
	snapshot.terrain_states = game.terrain_states.to_state_dict()
	snapshot.terrain_state_turns = game.terrain_states.to_turns_dict()
	snapshot.terrain_state_starts = game.terrain_states.to_starts_dict()
	snapshot.terrain_paces = game.terrain_states.to_paces_dict()   # #1311
	snapshot.corner_heights = game.board_heights.to_corner_dict()
	snapshot.gas = game.gas_field.to_dict()
	snapshot.veins = game.vein_field.to_dict()
	snapshot.zones = game.zone_manager.to_dict()
	return snapshot

# Two things a load does are deliberately NOT here, so that routing apply_scenario through this
# could not move the load path:
#   - CameraController.refresh_bounds. A load gets it from board_loaded (game.gd, #974); the dev
#     brush does it at its own three sites, and undo joins them there.
#   - the CAPTURED-zone redraw. MissionController.apply_scenario runs one immediately after a
#     load and is the last writer either way; the plain redraw here is what an undo needs, since
#     nothing else follows it.
func restore_board(snapshot: BoardSnapshot) -> void:
	# The store list both loaders share (#1365); the redraws are this host's own.
	snapshot.restore_into(grid as BoardGrid, game.terrain_states, game.board_heights, game.gas_field,
			game.vein_field, game.zone_manager)
	# Authored state must be VISIBLE at turn one -- nothing else redraws until the first round tick (#174).
	overlay_manager.redraw_terrain_live(game.terrain_states)
	overlay_manager.redraw_zones(game.zone_manager, game.mission_controller.hidden_zone_names())

# The snapshot itself, split from writing it (#87) -- apply_scenario is its inverse.
# authored (#177): cast units — those spawned from a standalone character file — save as a
# REFERENCE to that file with no state captured, so every load re-reads the character as it is
# then. Default false keeps every other caller (BugReporter's #87 mid-battle snapshot above all)
# a byte-exact capture. Ad-hoc units snapshot fully in both modes; nothing else holds them. An
# authored save also writes no fire countdowns (#1483), no mission latches, no live turn (#1599) and no
# spent squads (#1130).
# board: the board to write, the live one when null. The dev header hands an authored save the board AS
# AUTHORED (BoardHistory.authored, #1507), so what play did to the tile states and gas stays out of it;
# every other caller writes the live board.
func capture_scenario(scenario_name: String, authored := false, board: BoardSnapshot = null) -> ScenarioData:
	var scenario := ScenarioData.new()
	scenario.scenario_name = scenario_name
	(board if board != null else capture_board()).write_into(scenario)
	# #1483: a fire's live countdown is a battle fact, so an authored save keeps none and each fire
	# loads on its authored start (#1484) or its ground's own clock. Dropped HERE, not in capture_board:
	# the authoring undo and every full capture put the clocks back exactly as they were.
	if authored:
		scenario.terrain_state_turns = {}
		scenario.terrain_paces = {}   # #1311: a Still's mark is the same kind of battle fact
	# #1599: whose turn it is is battle state too, so an authored save writes the turn the board was
	# loaded with, and a full capture the live one.
	scenario.active_faction = current_opening_faction if authored else turn_manager.active_faction()
	scenario.objectives = game.mission_controller.objectives.duplicate()
	scenario.lose_conditions = game.mission_controller.lose_conditions.duplicate()   # #101: what loses it
	scenario.round_limit = game.mission_controller.round_limit
	scenario.ai_factions = game.ai_controller.ai_factions()   # #150: who the computer plays here
	scenario.look_preset = current_look_preset               # #253 part 2: the look it wears
	scenario.weather = current_weather                       # #1260: and the weather over it
	# #1509: on a board that draws, the weather standing is battle state, so an authored save writes
	# none and Update never bakes the last draw into the file.
	if authored and WeatherDraw.draws(current_weather_odds):
		scenario.weather = Weather.Kind.CLEAR
	scenario.weather_odds = current_weather_odds.duplicate()   # and what a mission start may draw
	scenario.wind = current_wind                             # #1286: and the wind (a rule since #1660)
	scenario.wind_direction = current_wind_direction
	scenario.atmosphere = current_atmosphere.duplicate()     # #1324: and the air it holds
	scenario.roster = current_roster                         # #735: who it offers, if anyone
	scenario.deployment_cap = current_deployment_cap         # #736: and how many of them
	scenario.offers_pre_mission = current_offers_pre_mission   # #46: and whether they get a screen
	scenario.in_demo = current_in_demo                       # #860: and whether it ships
	scenario.camera_start = current_camera_start             # #234: where it opens, if authored
	scenario.dialog_beats = current_dialog_beats.duplicate()       # #182/#397: Update must not wipe
	scenario.tutorial_steps = current_tutorial_steps.duplicate()   # the lesson it cannot see on the board
	# #1599: the mission's latches are what PLAY did, and nothing authors them. An authored save writes
	# none, so its board opens where a mission start does (MissionState.reset): round 0, uncontested,
	# nothing captured.
	if not authored:
		scenario.captured_zones = game.mission_controller.captured_zone_names()
		scenario.contested = game.mission_controller.is_contested()
		scenario.rounds_elapsed = game.mission_controller.rounds_elapsed()

	var entry_of: Dictionary = {}   # Unit -> its ScenarioUnitEntry, for the guard re-link below
	for unit: Unit in units_root.get_children():
		if unit.is_queued_for_deletion():
			continue
		# #737: an AUTHORED save records what this BOARD authors, and a roster draw is authored by
		# the roster. Recording them would make the next boot draw a second force on top of the one
		# it just wrote in -- and Update is reachable straight after a mission-select boot, so the
		# trip is play, F1, tweak something, Update. A full capture (a save slot, a bug report) keeps
		# them: it is restoring a battle, not re-authoring a board. Residual, worth knowing: a squad
		# the player later builds ACROSS the two kinds loses its drawn members from an authored save.
		if authored and unit.drawn_from_roster:
			continue

		var entry := capture_entry(unit, authored)
		entry_of[unit] = entry
		scenario.unit_entries.append(entry)

	# An armed Guard (#414) is a pair, so it can only be written once every entry exists -- the same
	# after-the-loop shape the squad rebuild uses on load. Stored as an INDEX into unit_entries, the
	# limb-prosthetic re-link pattern: a Unit reference cannot serialize, and a name is not unique.
	# A reference entry (#177) captured no battle state and gets none here either.
	for unit: Unit in entry_of:
		var entry: ScenarioUnitEntry = entry_of[unit]
		if not entry.state_saved or unit.guard == null or not unit.guard.is_intact():
			continue
		if not entry_of.has(unit.guard.ward):
			continue   # ward is leaving the board this frame -- the Guard goes with it
		entry.guard_ward_index = scenario.unit_entries.find(entry_of[unit.guard.ward])
		entry.guard_spent = unit.guard.spent

	# Arm order (#1565): which watch, and which Guard, is older -- what decides which one an entry
	# spends. An authored save writes none: the board as authored arms in entry order, as it always has.
	if not authored:
		_write_arm_order(entry_of)

	return scenario

# Each saved watch's and Guard's RANK among its kind, 1 = oldest (#1565). A rank rather than the
# process's counter, so one board captures to the same bytes in any process.
static func _write_arm_order(entry_of: Dictionary) -> void:
	var watchers: Array[Unit] = []
	var guards: Array[Unit] = []
	for unit: Unit in entry_of:
		var entry: ScenarioUnitEntry = entry_of[unit]
		if not entry.watch_cells.is_empty():
			watchers.append(unit)
		if entry.guard_ward_index >= 0:
			guards.append(unit)
	watchers.sort_custom(func(a: Unit, b: Unit) -> bool: return a.watch.sequence < b.watch.sequence)
	guards.sort_custom(func(a: Unit, b: Unit) -> bool: return a.guard.sequence < b.guard.sequence)
	for i in watchers.size():
		(entry_of[watchers[i]] as ScenarioUnitEntry).watch_sequence = i + 1
	for i in guards.size():
		(entry_of[guards[i]] as ScenarioUnitEntry).guard_sequence = i + 1

# One unit's entry as capture_scenario writes it, minus the Guard link and the arm order, which need
# every entry. Its own function so BoardLint can ask an entry what the next load makes of the unit
# (spawns_as_body, #1432) instead of re-deriving the #177 fork.
func capture_entry(unit: Unit, authored := false) -> ScenarioUnitEntry:
	var entry := ScenarioUnitEntry.new()
	if authored and unit.unit_data_source != null and not unit.dev_edited:
		# Reference, not copy: serializes as an ExtResource to the character file, and
		# state_saved=false tells the loader the spawn's own initialize+kit is the whole answer.
		# A DEV-EDITED unit falls through to the snapshot branch (dev-ratified, #259 rework):
		# the edit made it board-local, and a re-reference would silently discard it.
		entry.unit_data = unit.unit_data_source
		entry.state_saved = false
	else:
		entry.unit_data = unit.unit_data.duplicate(true)
	entry.cell = unit.movement.cell
	entry.must_survive = unit.must_survive   # #572: authored, and outside the #177 fork above
	entry.ai_profile = unit.ai_profile   # #1230: the same, verbatim -- a stale name survives to be linted
	entry.squad_id = squad_manager.squads.find(unit.squad)
	entry.is_leader = unit.is_leader()
	if entry.is_leader:
		entry.squad_name = unit.squad.squad_name
		entry.squad_archetype = unit.squad.archetype
		entry.squad_zone = unit.squad.zone_name
		if not authored:
			entry.squad_has_acted = unit.squad.has_acted   # #87: a spent squad reloads spent
			# #1564: the live post; an authored save keeps the spawn-cell rule
			entry.squad_home_saved = true
			entry.squad_home_cell = unit.squad.home_cell

	if entry.state_saved:
		entry.capture_unit_state(unit)
	return entry

# False when the file would not load, and the board is then untouched.
func load_scenario(path: String) -> bool:
	var scenario: ScenarioData = ContentRepair.load_tolerant(path)
	if scenario == null:
		push_error("Could not load scenario at %s" % path)
		return false

	apply_scenario(scenario, path)
	return true

# Rebuild the board from a snapshot. path is the file this board answers to ("" = none).
func apply_scenario(scenario: ScenarioData, path := "") -> void:
	clear_board()
	# Board identity, settled before board_loaded like the fields below: the header reads it (#967).
	last_loaded_path = path

	restore_board(BoardSnapshot.from_scenario(scenario))
	game.mission_controller.apply_scenario(scenario)   # objectives, lose conditions, the clock (#46)
	# Before any turn starts: MissionController._begin_turn runs after load_scenario returns, and
	# start_faction_turn is what reads these. The set is REPLACED, not merged (#150).
	game.ai_controller.set_ai_factions(scenario.ai_factions)
	# #182 lesson content: REPLACED, not merged (#150's shape). The director reads these stores
	# live; clear_board (first line of this function) already reset its execution state.
	current_dialog_beats = scenario.dialog_beats
	current_tutorial_steps = scenario.tutorial_steps
	# Set BEFORE board_loaded fires (it is this function's last line), because battle3d reads this
	# from that signal. The 3D view is the only reader; a flat Main.tscn launch has no host and
	# correctly applies nothing.
	current_look_preset = scenario.look_preset
	current_weather = scenario.weather            # #1260: a rule input, read through game._board()
	current_weather_odds = scenario.weather_odds.duplicate()   # #1509: drawn from at a mission start, never here
	current_wind = scenario.wind                  # #1286; a rule input since #1660, like the weather
	current_wind_direction = scenario.wind_direction
	current_atmosphere = scenario.atmosphere.duplicate()   # #1324: a rule input, like the weather
	current_camera_start = scenario.camera_start   # #234, same signal, same reason: read from board_loaded
	current_roster = scenario.roster              # #735; the mission-start doors draw from it (#737)
	current_deployment_cap = scenario.deployment_cap   # #736: its other half, and BoardLint reads it today
	current_offers_pre_mission = scenario.offers_pre_mission   # #46: whether the phase opens on it
	current_in_demo = scenario.in_demo            # #860: whether a shipped build lists it
	current_opening_faction = scenario.active_faction   # #1599: the turn it opens on, which Update keeps

	var leaders_by_squad_id := {}
	var members_by_squad_id := {}
	var acted_squad_ids: Array[int] = []
	var unit_of_entry: Dictionary = {}   # ScenarioUnitEntry -> the Unit it spawned, for the #414 re-link

	for entry in valid_entries(scenario):
		# Handed WITHOUT the old outer duplicate (#177): UnitFactory copies anyway, and the copy
		# here was destroying resource_path — the provenance a reference entry exists to keep.
		# Spawned with the terrain clause DEFERRED (#1597): it is asked below, of the finished body.
		var unit: Unit = game.spawn_unit(entry.unit_data, entry.cell, true)
		if unit == null:
			push_warning("Could not spawn unit at %s (blocked or off-map)" % entry.cell)
			continue

		entry.apply_placement(unit)   # the VIP flag and a leader's squad fields, BEFORE the fork (#46)
		if entry.state_saved:
			entry.apply_unit_state(unit)
		var refusal := entry.stand_block_reason(unit, game._board())
		if refusal != "":
			push_warning("Could not spawn unit at %s (%s)" % [entry.cell, refusal])
			drop_refused(squad_manager, unit)
			continue

		unit_of_entry[entry] = unit

		if entry.squad_id == -1:
			continue

		if entry.is_leader:
			leaders_by_squad_id[entry.squad_id] = unit
			if entry.squad_has_acted:
				acted_squad_ids.append(entry.squad_id)   # applied AFTER the rebuild below
		else:
			if not members_by_squad_id.has(entry.squad_id):
				members_by_squad_id[entry.squad_id] = []
			members_by_squad_id[entry.squad_id].append(unit)

	for squad_id in members_by_squad_id.keys():
		var leader: Unit = leaders_by_squad_id.get(squad_id)
		if leader == null:
			continue #group saved without a leader; leave them as solos

		for member in members_by_squad_id[squad_id]:
			squad_manager.join_squad(member, leader.squad)

	# has_acted after the rebuild: join_squad is ungated, but assemble-then-mark-spent stays correct
	# if the loader is ever routed through the player-facing gate (formation_block_reason).
	for squad_id: int in acted_squad_ids:
		var acted_leader: Unit = leaders_by_squad_id.get(squad_id)
		if acted_leader != null:
			squad_manager.set_has_acted(acted_leader.squad, true)
	restore_squad_order(squad_manager, unit_of_entry)   # #1566: the saved order, not the spawn order

	relink_guards(scenario, unit_of_entry)   # armed Guards (#414), after every spawn
	game.refresh_guard_markers()
	game.refresh_watch_markers()   # a loaded watch is telegraphed the moment the board is up (#413)

	turn_manager.set_active_faction(scenario.active_faction)
	game.refresh_end_turn_button()   # a resumed save can load straight into an already-spent faction (#189)
	# The board has finished mutating -- re-push the mission HUD (#134's write-point set was missing
	# this one). MissionController.apply_scenario refreshes it mid-load, BEFORE units spawn, so
	# extraction read its progress off an empty board and the stale answer sat until the first turn event.
	game.refresh_mission_status()
	# ...and only NOW can a board-dependent lose condition be judged (#572). apply_scenario sets the
	# conditions mid-load, which is before a single unit has spawned -- so a PROTECTED_UNIT_LOST judged
	# there, on a perfectly good board, would report itself broken every single load.
	game.mission_controller.report_missing_setup()
	board_loaded.emit()

func reload_current():
	if last_loaded_path == "":
		return
	load_scenario(last_loaded_path)

func get_saved_scenarios() -> Array[String]:
	var paths: Array[String] = []
	_collect_scenarios(SCENARIO_DIR.trim_suffix("/"), paths)
	return paths

# The player-facing subset: everything the Mission Select screen offers. Dev scratch saves in the
# root (and fixtures/) are deliberately excluded -- that separation IS the mission/sandbox split.
func get_missions() -> Array[String]:
	var result: Array[String] = []
	for path in get_saved_scenarios():
		if path.begins_with(MISSION_DIR):
			result.append(path)
	return result

# Subfolders first, so fixtures/ groups above the root playtest saves.
func _collect_scenarios(dir: String, paths: Array[String]) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub in DirAccess.get_directories_at(dir):
		_collect_scenarios(dir.path_join(sub), paths)
	for file in ResourceDir.files_with_extension(dir, ".tres"):
		paths.append(dir.path_join(file))

func clear_board():
	board_generation += 1   # first, so anything this teardown wakes already sees the board as gone (#661)
	# Director BEFORE controller: mc.reset() is a refresh_mission_status write point, and that
	# refresh reads active_instruction() -- reset the director first or the instruction row
	# re-renders stale on the dying board (#182).
	game.scenario_director.reset()
	game.mission_controller.reset()   # mission START resets battle-scoped state (#96/#87 seam)
	game.squad_tether_presenter.reset()   # no tether moment outlives its board (#367)
	# A cleared board has NO loaded scenario. Update's load-gate reads this; a stale path would let
	# a sandbox board overwrite the last-loaded mission (the Prolog accident, 2026-08-11). A load
	# re-sets it: apply_scenario writes its path straight after this, before board_loaded (#967).
	last_loaded_path = ""
	# Same reasoning for the look (#253 part 2): spawn_sandbox() lands here with no ScenarioData,
	# so without this it would keep wearing the last mission's preset. Empty = the default.
	current_look_preset = ""
	# And the weather (#1260), with a sharper consequence than the look: rain is a rule, so a sandbox
	# board inheriting the last mission's would soak units nobody told it to.
	current_weather = Weather.Kind.CLEAR
	current_weather_odds = {}   # and what it may draw (#1509): a sandbox is locked to a clear sky
	# And the wind (#1286), for the look's reason: a sandbox must not blow the last mission's gale.
	current_wind = Wind.Kind.CALM
	current_wind_direction = Wind.Direction.EAST
	# And the air (#1324), for the weather's reason: a sandbox breathes Normal air.
	current_atmosphere = {}
	# And the camera start (#234): a sandbox spawn must not open on the last mission's authored shot.
	current_camera_start = null
	# And the roster (#735), for exactly the look preset's reason and with a sharper consequence:
	# Sandbox lands here with no ScenarioData, so without this a sandbox board would keep offering
	# the last mission's pool -- and the next Save As would write that name into a fixture.
	current_roster = ""
	# And the cap with it (#736) -- a sandbox board offers nobody, so it can hardly cap them at six,
	# and the same Save As would write the stale number into a fixture beside the stale name.
	current_deployment_cap = 0
	# And the screen box (#46), back to TRUE: the field's own default, so a board authored after a
	# clear opens its phase as every board did before the box existed.
	current_offers_pre_mission = true
	# And whether it ships (#860) -- the sharpest Save As consequence of the three: inheriting a
	# TRUE here would bake a scratch fixture into the demo's mission list without anyone ticking it.
	current_in_demo = false
	# And the opening turn (#1599): a sandbox board opens on the player, the field's own default.
	current_opening_faction = Team.Faction.PLAYER
	# And the lesson (#182/#397): content follows its board out.
	current_dialog_beats = []
	current_tutorial_steps = []
	# Same seam for AI control (#150): spawn_sandbox() lands here with no ScenarioData, so without
	# this it would inherit the last mission's flags. A typed local, not a bare [] -- `game` is
	# untyped, and a literal passed through it is not coerced to the typed parameter.
	var no_ai_factions: Array[Team.Faction] = []
	game.ai_controller.set_ai_factions(no_ai_factions)
	# And the AI's claim on the camera (#484). A new board owns no AI turn, same reasoning as the line
	# above -- but load-bearing rather than tidy since that flag became the board lock's authority: a
	# reload mid-enemy-phase rests game_state on _base_state() through exit_current_mode below, so an
	# playback_locked left standing by an interrupted turn would lock the fresh board for good.
	game.camera_controller.set_playback_locked(false)
	# ...and the PASS itself (#661). A pass suspended on a unit this teardown frees never reaches its
	# own end, so what that end releases is released here, or executing_plan stays set and every
	# reader of it (the queue panel's re-derive above all) refuses the next board for good.
	game.order_executor.abandon_pass()
	# ...and the TEAR-OUT the same pass may have left in the sky (#521, wired to the camera in #520
	# diff 2b). Same shape as the line above and the same trigger: only execute_orders clears the
	# staging, so a board swapped mid-pass (F2, Mission Select) hands the fresh board a lifted set of
	# cells nothing will ever put down -- and since the rig now RIDES that lift, the camera goes with
	# it. `BoardSpace` is a static, so it outlives the board exactly the way that flag does.
	BoardSpace.clear_staging()
	# ...and which cells the water basin experiment dipped (#654): the next board re-marks its own as
	# BoardMirror draws them.
	BoardSpace.clear_basin()
	game.zone_manager.load_dict({})   # zones are board content; load_scenario refills them after
	overlay_manager.redraw_zones(game.zone_manager, game.mission_controller.hidden_zone_names())
	game.terrain_states.clear()   # tile states are board content too -- a sandbox spawn inherits no fire (#174)
	overlay_manager.redraw_terrain_live(game.terrain_states)
	game.board_heights.clear()   # so is elevation (#257) -- a sandbox spawn starts flat, not on the
								 # last mission's cliff. apply_scenario refills it straight after.
	game.gas_field.clear()   # and gas (#508) -- the atmosphere is board content like the rest
	game.vein_field.clear()   # and the veins (#696)
	if game.dev_overlay != null:
		game.dev_overlay.unit_editor.edit_unit(null)
	game.unit_info_panel.clear()
	squad_manager.clear_all_squads()
	# Not clear_selection: only this nulls selected_unit, which the frees below would strand (#149).
	game.exit_current_mode()
	game.refresh_action_queue(null)
	game.refresh_end_turn_button()   # a cleared board must not leave a stale flashing button up (#189)
	overlay_manager.clear_all_planned_paths()
	overlay_manager.clear_all_projected_sprites()

	for unit in units_root.get_children():
		#remove_child immediately so same-frame respawns don't see dying units in occupancy checks
		units_root.remove_child(unit)
		unit.queue_free()

	# The roster's UNDEPLOYED half goes out with the board (#738), and this line is half of why the
	# reserve is allowed to exist at all: a holding parent outside the teardown would leave those
	# units standing after a board swap, pointing into a board that has been freed -- #107's shape,
	# one node over. They need no occupancy dance; nothing looks them up by cell.
	for unit in reserve_root.get_children():
		reserve_root.remove_child(unit)
		unit.queue_free()
