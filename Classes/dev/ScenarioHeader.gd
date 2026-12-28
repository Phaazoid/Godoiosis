extends PanelContainer
class_name ScenarioHeader

# The scenario's file operations, as a persistent header over the whole dev-tools window (#382):
# SCENARIO -- <name> (modified), Load / Update / Save As / Delete, and the authored-save checkbox.
# Carved out of the Scenario tab when the window went from tabs to a scope tree, for the same
# reason the Moods tab pinned its buttons above its sub-tabs (dev ask, 2026-08-14): saving must be
# reachable from wherever you are, never a navigation away.
#
# The file ops are ScenarioTool's old ones, verbatim in behaviour: Update is load-gated AND
# confirmed, Delete confirms, Save As refuses a taken name. What is new is the DIRTY MARKER --
# "(modified)" means ANY change since load/save, authored or played (dev, 2026-10-09, #1182): Update
# would then write something the file does not hold. Five sources, each "touched since the stamp":
# the board stores' own DirtyCells.version counters (terrain, corner heights, tile states, gas --
# the #308 any-number-of-readers counter), ScenarioManager.play_version for what play changes
# (units, turns, the mission's latches), zones (zones_changed), and mark_modified() from the
# panels that edit scenario fields. This reverses the earlier rule that play never marks.
#
# Win mission / Lose mission sit at the right end of the Save As row (#1753), so every page reaches them.
# MissionController owns the act and the words for why it cannot; the buttons only show them.
#
# A file op that changes the board emits file_changed; DevOverlay routes it to the panels that
# draw board state. The header never reaches into a panel itself.

signal file_changed
# About to capture the board for a save (#259 rework round 2) -- the window routes it to panels
# holding STAGED edits (the Unit Editor's flush_staged), so a save can never disagree with what
# is on screen. Emitted synchronously before save_scenario in both Update and Save As.
signal capturing

@onready var loaded_label: Label = %LoadedScenarioLabel
@onready var scenario_dropdown: OptionButton = %ScenarioDropdown
@onready var update_button: Button = %UpdateScenarioButton
@onready var delete_button: Button = %DeleteScenarioButton
@onready var scenario_name_input: LineEdit = %ScenarioNameInput
@onready var status_label: Label = %ScenarioStatusLabel

var win_button: Button
var lose_button: Button
var _verdict_tips: Dictionary[Button, String] = {}   # what each says while it can act

var scenario_manager: ScenarioManager
var game
# Authored vs snapshot (#177). ON: cast units (spawned from character files) save as references
# and re-read their files on every load, and the board saves as AUTHORED (#1507). OFF: the exact #87
# mid-battle snapshot, cast and board included. Ad-hoc units snapshot fully either way.
var authored_save := true

const SAVED_AS_AUTHORED := "Saved as authored. Play had changed the tile states or gas on %d %s; those were saved as you last painted them."

# The dirty marker's memory: what each counter read at the last load/save, and whether anything
# else (zones, scenario fields) has marked since. _process polls the counters because DirtyCells is
# deliberately signal-free; gated on the window being visible.
var _seen_terrain_version := -1
var _seen_gas_version := -1   # the gas store's counter, the same poll (#508)
var _seen_vein_version := -1   # the vein store's, the same poll (#696)
var _seen_heights_version := -1   # corner heights (#1182)
var _seen_states_version := -1    # tile states (#1182)
var _seen_play_version := -1      # what play changed (#1182)
var _marked := false
var _shown_dirty := false   # what the label currently says, so the poll only redraws on a flip


func init(p_scenario_manager: ScenarioManager, p_game) -> void:
	scenario_manager = p_scenario_manager
	game = p_game
	refresh_dropdown()
	var row := get_node("HeaderVbox/NewRow") as HBoxContainer
	DevWidgets.add_checkbox(row, "Authored",
		authored_save, func(pressed: bool): authored_save = pressed,
		"ON (authoring mode): units spawned from a character file (Resources/Units/) save as\n"
		+ "REFERENCES to that file — every load re-reads the character as authored, so editing\n"
		+ "the file later updates this mission too. Their mid-battle state (HP, wounds, elemental\n"
		+ "states, weapon charge) is deliberately NOT saved. Ad-hoc units always save as full\n"
		+ "snapshots either way.\n"
		+ "Tile states and gas save as you last PAINTED them: what playing turns did to them\n"
		+ "(fire spreading or burning out, gas drifting) is left out.\n\n"
		+ "OFF (snapshot mode): everything saves as an exact mid-battle snapshot, cast included —\n"
		+ "the save replays this precise moment forever and stops following character-file edits.\n"
		+ "Use for save-and-resume of a fight in progress.\n\n"
		+ "Bug reports (F3, and the instant Shift+F3) ignore this and always snapshot.")
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(gap)
	win_button = _add_verdict_button(row, "Win mission", MissionRules.Outcome.VICTORY, "victory")
	lose_button = _add_verdict_button(row, "Lose mission", MissionRules.Outcome.DEFEAT, "defeat")
	refresh_verdict_buttons()
	game.zone_manager.zones_changed.connect(mark_modified)
	# A board can arrive from OUTSIDE the header's own Load -- Mission Select, F2, the boot screen.
	# A load's restore_board bumps every store's counter, so without re-stamping here every external
	# load would read (modified) on arrival.
	scenario_manager.board_loaded.connect(_on_board_loaded)
	_stamp_clean()
	refresh_loaded_label()


# --- Win / Lose (#1753) ----------------------------------------------------------------------

const VERDICT_TIP := "End this mission now, as a %s. The real ending plays: the banner, and in a campaign the results, the cutscene and the camp. Nobody is killed and nothing is captured. From the loadout screen, whoever is placed is sent in first."

func _add_verdict_button(row: HBoxContainer, text: String, verdict: MissionRules.Outcome,
		noun: String) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(_on_verdict_pressed.bind(verdict))
	_verdict_tips[button] = DevWidgets.wrap_tooltip(VERDICT_TIP % noun)
	row.add_child(button)
	return button


# Polled beside the dirty marker: what blocks a verdict (a turn playing, a card) announces nothing.
func refresh_verdict_buttons() -> void:
	var reason: String = game.mission_controller.verdict_block_reason()
	for button: Button in _verdict_tips:
		button.disabled = reason != ""
		button.tooltip_text = reason if reason != "" else _verdict_tips[button]


func _on_verdict_pressed(verdict: MissionRules.Outcome) -> void:
	status_label.text = game.mission_controller.declare(verdict)   # "" once it acted
	refresh_verdict_buttons()


func _on_board_loaded() -> void:
	_stamp_clean()
	refresh_on_show()


# --- The dirty marker ----------------------------------------------------------------------

# Anything that authors the board and is not the terrain counter's business calls this: a zone
# paint (wired above), an objective toggle, a look pick, a camera capture, a squad field.
#
# Every dev edit funnels here, so it is also where a recording run learns a dev tool touched it
# (#1364). BEFORE the latch: _marked outlives MissionLog.begin(), so an edit after the first would
# never reach the log.
func mark_modified() -> void:
	game.mission_log.note_dev_intervention()
	if _marked:
		return
	_marked = true
	refresh_loaded_label()


# Modified is relative to a FILE: an unsaved board has nothing to have drifted from, so it never
# wears the marker however much has been painted onto it.
func is_modified() -> bool:
	if game == null or scenario_manager == null or scenario_manager.last_loaded_path == "":
		return false
	return _marked or game.grid.dirty.version != _seen_terrain_version \
		or game.gas_field.dirty.version != _seen_gas_version \
		or game.vein_field.dirty.version != _seen_vein_version \
		or game.board_heights.dirty.version != _seen_heights_version \
		or game.terrain_states.dirty.version != _seen_states_version \
		or scenario_manager.play_version != _seen_play_version


# A load or a save is the board and the file agreeing again, by definition.
func _stamp_clean() -> void:
	_marked = false
	if game != null:
		_seen_terrain_version = game.grid.dirty.version
		_seen_gas_version = game.gas_field.dirty.version
		_seen_vein_version = game.vein_field.dirty.version
		_seen_heights_version = game.board_heights.dirty.version
		_seen_states_version = game.terrain_states.dirty.version
	if scenario_manager != null:
		_seen_play_version = scenario_manager.play_version


# The terrain counter has no signal, so the label follows it by poll -- window-local, an int
# compare, and only while the window is up. Everything else updates the label at the moment it
# marks, so this only ever catches the brush.
func _process(_delta: float) -> void:
	var window := get_window()
	if window == null or not window.visible:
		return
	if is_modified() != _shown_dirty:
		refresh_loaded_label()
	refresh_verdict_buttons()


func refresh_loaded_label() -> void:
	var path: String = scenario_manager.last_loaded_path if scenario_manager != null else ""
	var shown := "(unsaved board)" if path == "" else ScenarioManager.display_name(path)
	_shown_dirty = is_modified()
	loaded_label.text = "SCENARIO — %s%s" % [shown, "  (modified)" if _shown_dirty else ""]


# --- File ops (ScenarioTool's, moved whole) --------------------------------------------------

# select_name is a dropdown-relative name ("fixtures/Foo"), not a path. Load and Save As hand it
# whatever they just touched; the empty default re-selects what was already showing, so a rebuild
# never silently moves Update's target.
func refresh_dropdown(select_name := "") -> void:
	if select_name == "":
		select_name = DevWidgets.selected_name(scenario_dropdown)
	scenario_dropdown.clear()
	for path in scenario_manager.get_saved_scenarios():
		scenario_dropdown.add_item(ScenarioManager.display_name(path))
	# add_item auto-selects index 0 -- force "nothing picked" unless the name really matched,
	# or a deleted scenario leaves Update aimed at whatever sorts first.
	scenario_dropdown.select(-1)
	for i in scenario_dropdown.item_count:
		if scenario_dropdown.get_item_text(i) == select_name:
			scenario_dropdown.select(i)
			break
	_refresh_update_button()


# Called when the window shows and when a board arrives from outside (Mission Select, F2): aim
# the dropdown at the loaded scenario -- with the load-gate it is the only target Update can act
# on, so finding it by hand every visit was pure friction. Nothing loaded leaves the selection
# alone; refresh_dropdown re-evaluates the Update button either way.
func refresh_on_show() -> void:
	refresh_loaded_label()
	if scenario_manager.last_loaded_path != "":
		refresh_dropdown(ScenarioManager.display_name(scenario_manager.last_loaded_path))
	else:
		_refresh_update_button()


func _refresh_update_button() -> void:
	DevWidgets.refresh_update_button(update_button, DevWidgets.selected_name(scenario_dropdown), "scenario", _update_block_reason())
	DevWidgets.refresh_delete_button(delete_button, DevWidgets.selected_name(scenario_dropdown), "scenario")


# "" = allowed. Update only writes the LOADED board back over its own file (dev call 2026-08-11);
# aiming it anywhere else is how missions/Prolog got destroyed.
func _update_block_reason() -> String:
	var target := DevWidgets.selected_name(scenario_dropdown)
	if target == "":
		return ""
	if ScenarioManager.scenario_path(target) != scenario_manager.last_loaded_path:
		return "Load '%s' before updating it -- Update saves the loaded board back over its own file" % target
	return ""


func _on_load_pressed() -> void:
	var target := DevWidgets.selected_name(scenario_dropdown)
	if target == "":
		return
	# MissionController's act, not the bare load: what is on screen has to make way for the board (#1769).
	status_label.text = game.mission_controller.load_board(ScenarioManager.scenario_path(target))
	if status_label.text != "":
		return
	_stamp_clean()
	refresh_dropdown(target)
	refresh_loaded_label()
	file_changed.emit()


func _on_update_pressed() -> void:
	var target := DevWidgets.selected_name(scenario_dropdown)
	if target == "":
		return
	# The handler is the real gate -- the disabled button is only its surface (#166 shape).
	var reason := _update_block_reason()
	if reason != "":
		status_label.text = reason
		return
	# Confirmed like Delete (dev call 2026-08-12): the load-gate cannot catch a mis-click at the
	# loaded file itself -- a wrecked board (accidental resize) one button away from Load is
	# exactly how Level_1 died.
	DevWidgets.confirm_overwrite(self, "scenario '%s'" % target, "the current board",
		func(): _update_confirmed(target))


func _update_confirmed(target: String) -> void:
	# Subfolder names round-trip untouched: save_over make_dir_recursive's the base dir.
	_save(target)
	refresh_dropdown(target)
	refresh_loaded_label()
	file_changed.emit()


# Update's and Save As's one write. capturing goes first: it flushes staged unit edits, so the save
# matches what the panels show. An authored save writes the board as authored and says so when play
# had moved its tile states or gas, since the file then differs from the screen on purpose (#1507).
func _save(scenario_name: String) -> bool:
	capturing.emit()
	var board := authored_board()
	if not scenario_manager.save_scenario(scenario_name, status_label, authored_save, board):
		return false
	_stamp_clean()   # only a written file agrees with the board (#1182)
	if board != null:
		var moved := board.cells_moved_from(scenario_manager.capture_board())
		if moved > 0:
			status_label.text = SAVED_AS_AUTHORED % [moved, "cell" if moved == 1 else "cells"]
	return true


# The board an Update or Save As writes (#1507): the undo history's board as authored while Authored is
# ticked, else null, which saves the live board.
func authored_board() -> BoardSnapshot:
	if not authored_save:
		return null
	var controller: DevController = game.dev_controller
	return controller.history.authored()


func _on_delete_pressed() -> void:
	var target := DevWidgets.selected_name(scenario_dropdown)
	if target == "":
		return
	DevWidgets.confirm_delete(self, "scenario '%s'" % target, func(): _delete_confirmed(target))


func _delete_confirmed(target: String) -> void:
	if DevWidgets.delete_saved_file(ScenarioManager.scenario_path(target), "scenario", status_label):
		refresh_dropdown()


func _on_save_as_pressed() -> void:
	var entered := scenario_name_input.text.strip_edges()
	if entered == "":
		var msg := "Scenario needs a name"
		push_warning(msg)
		status_label.text = msg
		return
	# allow_slash: Scenarios/fixtures/-style subfolder names are a real feature here, unlike
	# Item/Attack's flat catalogs (#168).
	if DevWidgets.refuse_illegal_name(entered, "scenario", status_label, true):
		return
	if DevWidgets.refuse_existing_file(ScenarioManager.scenario_path(entered), "scenario", status_label):
		return
	_save(entered)
	scenario_name_input.text = ""
	refresh_dropdown(entered)
	refresh_loaded_label()
	file_changed.emit()


func _on_load_dropdown_item_selected(_index: int) -> void:
	_refresh_update_button()
