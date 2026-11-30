extends Control
class_name UnitInfoPanelControl

# Controller for the click-to-inspect panel (UnitInfoPanel.tscn) — a docked, full-height
# left column as of #68 (replaces the old flip-top/bottom popup). Owns show/hide + which
# unit is open, sets the header (name/jobs), and fans set_unit/clear out to the child
# sections so their signal hookups tear down together. The tile the unit stands on is not read
# here: Inspect opens it in the info card beside this dock (#1105), which closes with it.

@onready var portrait_panel = $UnitInfoPanel/Margin/VBox/HeaderRow/PortraitPanel
@onready var name_label: Label = $UnitInfoPanel/Margin/VBox/HeaderRow/HeaderText/NameLabel
@onready var jobs_label: Label = $UnitInfoPanel/Margin/VBox/HeaderRow/HeaderText/JobsLabel
@onready var stats_section = $UnitInfoPanel/Margin/VBox/StatsSection
@onready var inventory_panel = $UnitInfoPanel/Margin/VBox/InventoryPanel
@onready var squad_panel = $UnitInfoPanel/Margin/VBox/SquadInfoPanel
@onready var states_bar = $UnitInfoPanel/Margin/VBox/UnitStatesBar

# The player changed what this unit carries or holds. Forwarded rather than handled here: the
# panel knows nothing about the queue, and the plan's numbers are the game's to re-resolve (#697).
signal loadout_changed
signal loadout_acted(unit: Unit, verb: String, index: int)   # #53: what the player DID, not that it is stale
signal detail_requested(item: Item, owner: Unit)   # #1152: read an item's card; the game opens it
# The panel let go of its unit; the tile card beside it goes with it (#1105).
signal closed

var current_unit: Unit
var current_board: BoardContext   # kept so a live refresh can recompute terrain-dependent DEF

# Hidden while a cinematic pass owns the frame (#722), and what the CONTENT rule last decided.
# `_content_shown` is exactly what `visible` meant before #722, which is why is_showing/
# is_showing_unit read it: a panel hidden for a cinematic has NOT let go of its unit, and
# game asks those two to decide where the info card parks and whether it would be a second card
# for the same unit. Answering "no unit is open" there would move the card mid-pass.
var _hidden_for_playback := false
var _content_shown := false

func _ready() -> void:
	$UnitInfoPanel/Margin/VBox/HeaderRow/CloseButton.pressed.connect(clear)
	inventory_panel.loadout_changed.connect(_refresh_derived_rows)
	inventory_panel.loadout_changed.connect(loadout_changed.emit)
	inventory_panel.loadout_acted.connect(loadout_acted.emit)   # #53: forwarded on the line above's idiom
	inventory_panel.detail_requested.connect(detail_requested.emit)
	restyle()

# The player's palette (#1105): the frame, the two paper boxes and the header's inks, asked of
# QueueStyle -- the dock's own old colours are where slate was copied from, so slate looks as it
# did. Nothing is pushed on a palette switch, so SettingsScreen calls this on close; the children
# re-ink themselves from it.
func restyle() -> void:
	$UnitInfoPanel.add_theme_stylebox_override("panel", QueueStyle.panel_box())
	inventory_panel.add_theme_stylebox_override("panel", QueueStyle.section_box())
	squad_panel.add_theme_stylebox_override("panel", QueueStyle.section_box())
	name_label.add_theme_color_override("font_color", QueueStyle.ink(QueueStyle.Role.TITLE_TEXT))
	jobs_label.add_theme_color_override("font_color", QueueStyle.ink(QueueStyle.Role.FRAME_TEXT))
	stats_section.restyle()
	inventory_panel.restyle()
	squad_panel.restyle()

func set_unit(unit: Unit, can_act := false, board: BoardContext = null):
	# The same unit again re-asks only its gear gate (#1351): a can_act that moved since the last
	# Inspect would otherwise stick for as long as the dock stays open.
	if current_unit == unit:
		set_can_act(can_act)
		return
	if unit == null:
		clear()
		return
	_release_current_unit()
	current_unit = unit
	current_board = board
	_content_shown = true
	_apply_visibility()
	name_label.text = unit.get_unit_name()
	jobs_label.text = jobs_text(unit)
	portrait_panel.set_unit(unit)
	stats_section.set_unit(unit, board)
	inventory_panel.set_unit(unit, can_act)
	squad_panel.set_unit(unit)
	states_bar.set_unit(unit, board)
	unit.movement.movement_finished.connect(_refresh_derived_rows)

# Re-read only the derived numbers. set_unit early-returns on the same unit (it's called on every
# inspect), so a change made while the panel is OPEN would otherwise leave DEF and MOV showing
# their values from inspect time -- and re-inspecting cannot clear it. Two triggers, because two
# things move these numbers: a loadout edit, and ARRIVAL -- DEF's cover term is read at the unit's
# current cell, so walking on or off Cover changes it.
func _refresh_derived_rows():
	if current_unit == null:
		return
	stats_section.set_unit(current_unit, current_board)
	states_bar.set_unit(current_unit, current_board)

# Whether the open unit's gear verbs are offered (#1351). game re-asks at each edge of a fact its gate
# reads; only a CHANGE reaches the section, since re-gating closes whatever popup is open.
func set_can_act(can_act: bool) -> void:
	if current_unit == null or inventory_panel.can_act == can_act:
		return
	inventory_panel.set_unit(current_unit, can_act)

# Re-read the loadout after an act made somewhere other than this panel (#929: an aim that commits to
# another carried weapon). set_unit early-returns on the same unit, so nothing else would.
func refresh_loadout() -> void:
	if current_unit == null:
		return
	inventory_panel.refresh()
	_refresh_derived_rows()

# The panel outlives the units it shows. Guarded the way info_panel.set_unit guards its own
# teardown: a freed ref compares == null as TRUE (#149), so this skips instead of faulting.
func _release_current_unit() -> void:
	if current_unit != null and is_instance_valid(current_unit):
		current_unit.movement.movement_finished.disconnect(_refresh_derived_rows)

func clear():
	var was_open := _content_shown
	_release_current_unit()
	current_unit = null
	_content_shown = false
	_apply_visibility()
	portrait_panel.set_unit(null)
	stats_section.set_unit(null)
	inventory_panel.set_unit(null)
	squad_panel.set_unit(null)
	states_bar.set_unit(null)
	if was_open:
		closed.emit()

# #722's one input.
func set_hidden_for_playback(hidden: bool) -> void:
	var returning := _hidden_for_playback and not hidden
	_hidden_for_playback = hidden
	_apply_visibility()
	# What a pass did under the unit shown (its gas, its states) is read again as the card comes back (#1319).
	if returning and current_unit != null and is_instance_valid(current_unit):
		_refresh_derived_rows()

func _apply_visibility() -> void:
	visible = _content_shown and not _hidden_for_playback

func is_showing() -> bool:
	return _content_shown and current_unit != null

func is_showing_unit(unit: Unit) -> bool:
	return _content_shown and current_unit == unit

func panel_width() -> float:
	return $UnitInfoPanel.size.x

# The dock header's job line, also the Play API unit line's (#1662): one wording.
static func jobs_text(unit: Unit) -> String:
	# Always-reveal placeholder (#69: the real PER-gated enemy-job reveal needs a
	# "who's inspecting" concept that doesn't exist yet).
	var names: Array[String] = []
	for job_id in unit.unit_instance.jobs:
		var job := JobCatalog.get_job(job_id)
		if job != null:
			names.append(job.display_name)
	return ", ".join(names) if not names.is_empty() else "Jobless"
