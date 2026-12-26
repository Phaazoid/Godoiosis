extends VBoxContainer
class_name CampaignTool

# Project > Campaigns (#1724): authors a `Campaign`, the ordered steps a run plays (each a mission, its
# interlude and whether the hub opens after it, #1730), on the pool chrome every Project-scope editor
# wears (Load / Update / Delete / New / name / Save As).
# RosterTool's file half, and like it the page edits a COPY. Mission Select reads the saved files by
# name (Campaign.saved_campaigns), so nothing here has to tell it a campaign changed.
#
# Play from here / Open camp on each row (#1754) run what is ON SCREEN, saved or not, from a copy.
# MissionController owns both acts and the words for why one cannot; the buttons only show them.

@onready var load_dropdown: OptionButton = %CampaignLoadDropdown
@onready var name_input: LineEdit = %CampaignNameInput
@onready var update_button: Button = %UpdateCampaignButton
@onready var delete_button: Button = %DeleteCampaignButton
@onready var status_label: Label = %CampaignStatusLabel
@onready var mission_rows: VBoxContainer = %CampaignMissions
@onready var mission_picker: OptionButton = %CampaignMissionPicker
@onready var add_button: Button = %AddCampaignMissionButton

const NOUN := "campaign"
const MISSING_INK := Color(1, 0.45, 0.35)
const PLAY_TIP := "Start this campaign at this mission, as it is on screen. The missions before it count as won with nobody hurt, so the company and stash are what a real run would bring. Leaves whatever is being played."
const CAMP_TIP := "Go straight to the camp after this mission, as the campaign is on screen: no battle, results or cutscene. Every mission up to here counts as won with nobody hurt. Leaves whatever is being played."

# Always a copy with no resource_path (`load()` serves the cache); `_loaded_name` is what Update aims at.
var current: Campaign = Campaign.new()
var _loaded_name := ""
var _dirty := false
var _scenario_manager: ScenarioManager
var game   # the Game coordinator, untyped as everywhere; null until init
# One per row, in order; rebuilt with the rows.
var _play_buttons: Array[Button] = []
var _camp_buttons: Array[Button] = []


func _ready() -> void:
	_refresh_dropdown()
	_rebuild()


func init(scenario_manager: ScenarioManager, p_game) -> void:
	_scenario_manager = scenario_manager
	game = p_game
	_refresh_picker()


# --- the file chrome ---

func _refresh_dropdown() -> void:
	var keep := DevWidgets.selected_name(load_dropdown)
	load_dropdown.clear()
	for name: String in Campaign.saved_campaigns():
		load_dropdown.add_item(name)
	load_dropdown.select(-1)   # add_item auto-selects index 0
	for i in load_dropdown.item_count:
		if load_dropdown.get_item_text(i) == keep:
			load_dropdown.select(i)
	_refresh_buttons()


func _refresh_buttons() -> void:
	var target := DevWidgets.selected_name(load_dropdown)
	DevWidgets.refresh_update_button(update_button, target, NOUN, _update_block_reason(target))
	DevWidgets.refresh_delete_button(delete_button, target, NOUN)
	DevWidgets.mark_unsaved(update_button, "Update", _dirty)   # a literal base: see RosterTool


# "" = allowed. Update overwrites only the campaign actually loaded (#166's shape).
func _update_block_reason(target: String) -> String:
	if target == "":
		return "Pick a campaign to overwrite"
	if target == _loaded_name:
		return ""
	return "Load '%s' first -- Update overwrites it with whatever is in the editor" % target


func _on_load_dropdown_item_selected(_index: int) -> void:
	_refresh_buttons()


func _on_load_pressed() -> void:
	var picked := DevWidgets.selected_name(load_dropdown)
	if picked == "":
		return
	var loaded := Campaign.resolve(picked)
	if loaded == null:
		status_label.text = "Could not load '%s'." % picked
		return
	current = loaded.duplicate(true)
	current.resource_path = ""
	_loaded_name = picked
	_dirty = false
	name_input.text = picked
	_rebuild()


func _on_new_pressed() -> void:
	current = Campaign.new()
	_loaded_name = ""
	_dirty = false
	name_input.text = ""
	_rebuild()


func _on_save_as_pressed() -> void:
	var new_name := name_input.text.strip_edges()
	if DevWidgets.refuse_illegal_name(new_name, NOUN, status_label):
		return
	var path := Campaign.campaign_path(new_name)
	if DevWidgets.refuse_existing_file(path, NOUN, status_label):
		return
	_write(path, new_name)


func _on_update_pressed() -> void:
	var target := DevWidgets.selected_name(load_dropdown)
	if _update_block_reason(target) != "":
		return
	DevWidgets.confirm_overwrite(self, target, "the campaign on screen",
		func(): _write(Campaign.campaign_path(target), target))


# Nothing names a campaign file by path (Mission Select passes the NAME), so there is no one to ask
# about first: tests/law/test_dev_deletes_ask_who_uses_the_file.gd's NAMED_BY_NOTHING.
func _on_delete_pressed() -> void:
	var target := DevWidgets.selected_name(load_dropdown)
	if target == "":
		return
	DevWidgets.confirm_delete(self, target, func():
		if DevWidgets.delete_saved_file(Campaign.campaign_path(target), NOUN, status_label):
			if target == _loaded_name:
				_loaded_name = ""
			_refresh_dropdown()
	)


# Through DevWidgets.save_over and nowhere else (#589, #99, #481).
func _write(path: String, saved_name: String) -> void:
	if not DevWidgets.save_over(current, path, status_label):
		return
	_loaded_name = saved_name
	_dirty = false
	name_input.text = saved_name
	_refresh_dropdown()
	for i in load_dropdown.item_count:
		if load_dropdown.get_item_text(i) == saved_name:
			load_dropdown.select(i)
	_refresh_buttons()
	status_label.text = "Saved '%s'." % saved_name


func _mark_dirty() -> void:
	_dirty = true
	_refresh_buttons()


# --- the mission list ---

func _refresh_picker() -> void:
	mission_picker.clear()
	if _scenario_manager != null:
		for path: String in _scenario_manager.get_missions():
			mission_picker.add_item(ScenarioManager.display_name(path))
			mission_picker.set_item_metadata(mission_picker.item_count - 1, path)
	add_button.disabled = mission_picker.item_count == 0


# Appends; the same mission twice is allowed, since a campaign may revisit a board.
func _on_add_mission_pressed() -> void:
	var index := mission_picker.selected
	if index < 0:
		return
	current.steps.append(CampaignStep.of(String(mission_picker.get_item_metadata(index))))
	_edited()


func _move_mission(index: int, delta: int) -> void:
	var step := current.steps[index]   # the whole step, so its hub flag travels with it
	current.steps.remove_at(index)
	current.steps.insert(index + delta, step)
	_edited()


func _remove_mission(index: int) -> void:
	current.steps.remove_at(index)
	_edited()


# Deferred: a row's own button asks for the rebuild, and freeing the emitter inside its signal is
# "Attempted to free a locked object" (#741).
func _edited() -> void:
	_mark_dirty()
	_rebuild.call_deferred()


func _rebuild() -> void:
	_play_buttons.clear()
	_camp_buttons.clear()
	for child in mission_rows.get_children():
		mission_rows.remove_child(child)
		child.queue_free()
	var missing := current.missing_missions()
	for index in current.steps.size():
		mission_rows.add_child(_mission_row(index, missing.has(current.steps[index].mission)))
	status_label.text = current.start_block_reason()
	_refresh_buttons()
	refresh_run_buttons()


# --- Play from here / Open camp (#1754) ---

# Polled while the page shows, as the header's verdict buttons are: a card opening announces nothing.
func _process(_delta: float) -> void:
	if is_visible_in_tree():
		refresh_run_buttons()


func refresh_run_buttons() -> void:
	if game == null:
		return
	var controller: MissionController = game.mission_controller
	var play_refusal := controller.run_block_reason(current)
	for step in _play_buttons.size():
		_wear(_play_buttons[step], play_refusal, PLAY_TIP)
		# camp_block_reason, with its run half already asked: that half looks up every mission's file.
		var no_hub := current.hub_block_reason(step)
		_wear(_camp_buttons[step], no_hub if no_hub != "" else play_refusal, CAMP_TIP)


static func _wear(button: Button, refusal: String, tip: String) -> void:
	button.disabled = refusal != ""
	button.tooltip_text = refusal if refusal != "" else DevWidgets.wrap_tooltip(tip)


func _on_play_pressed(step: int) -> void:
	status_label.text = game.mission_controller.start_run(current.duplicate(true), _loaded_name, step)
	refresh_run_buttons()


func _on_camp_pressed(step: int) -> void:
	status_label.text = game.mission_controller.open_camp_after(current.duplicate(true), _loaded_name, step)
	refresh_run_buttons()


# Greyed until refresh_run_buttons says otherwise.
func _run_button(text: String, act: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.disabled = true
	button.pressed.connect(act)
	return button


# The step's interlude (#1730), from Dialogic's registry through DialogicSource, the one reader the beat
# editor uses too. Item 0 is none.
func _interlude_picker(index: int) -> OptionButton:
	var step := current.steps[index]
	var picker := OptionButton.new()
	picker.add_item("(no interlude)", 0)
	var directory := DialogicSource.directory("dtl")
	var names: Array = directory.keys()
	names.sort()
	var selected := 0
	for i in names.size():
		picker.add_item(names[i], i + 1)
		if step.interlude != null and step.interlude.resource_path == String(directory[names[i]]):
			selected = i + 1
	picker.select(selected)
	picker.disabled = index == current.steps.size() - 1
	DevWidgets.apply_tooltip(picker, "No interlude after the last mission" if picker.disabled
		else "A cutscene played once this mission is cleared, before the camp or the next mission")
	picker.item_selected.connect(func(item_index: int) -> void:
		step.interlude = null if item_index == 0 \
				else load(String(directory[picker.get_item_text(item_index)])) as DialogicTimeline
		_mark_dirty())
	return picker


func _mission_row(index: int, missing: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	var label := Label.new()
	var shown := ScenarioManager.display_name(current.steps[index].mission)
	label.text = "%d.  %s" % [index + 1, ("missing: " + shown) if missing else shown]
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if missing:
		label.add_theme_color_override("font_color", MISSING_INK)
	row.add_child(label)
	var play := _run_button("Play from here", _on_play_pressed.bind(index))
	_play_buttons.append(play)
	row.add_child(play)

	# No rebuild on a toggle: which row is last, the only thing the box's state depends on, is unchanged.
	var hub := CheckBox.new()
	hub.text = "Hub after"
	hub.button_pressed = current.steps[index].hub_after
	hub.disabled = index == current.steps.size() - 1
	hub.tooltip_text = "No hub after the last mission" if hub.disabled \
			else "Open the camp between this mission and the next"
	hub.toggled.connect(func(on: bool) -> void:
		current.steps[index].hub_after = on
		_mark_dirty()
		refresh_run_buttons())   # Open camp follows the box
	row.add_child(hub)
	var camp := _run_button("Open camp", _on_camp_pressed.bind(index))
	_camp_buttons.append(camp)
	row.add_child(camp)
	row.add_child(_interlude_picker(index))

	var up := Button.new()
	up.text = "^"
	up.disabled = index == 0
	up.pressed.connect(func() -> void: _move_mission(index, -1))
	row.add_child(up)
	var down := Button.new()
	down.text = "v"
	down.disabled = index == current.steps.size() - 1
	down.pressed.connect(func() -> void: _move_mission(index, 1))
	row.add_child(down)
	var remove := Button.new()
	remove.text = "✕"
	remove.pressed.connect(func() -> void: _remove_mission(index))
	row.add_child(remove)
	return row
