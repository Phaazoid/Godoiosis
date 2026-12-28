extends GdUnitTestSuite

# The inspect panel's DERIVED rows must survive the unit MOVING (#44 checklist item).
#
# DEF is the one cell-dependent row -- RulesService.def_breakdown reads Cover at the unit's CURRENT
# cell -- and UnitInfoPanelControl re-read its derived rows on inventory_panel.loadout_changed
# alone. So walking onto a Burrow-dug Cover tile with the panel open left DEF showing the number
# from inspect time, and set_unit's same-unit early return meant re-inspecting could not clear it
# either: only closing the panel, right-clicking, inspecting someone else or ending the turn did.
#
# MovementComponent.movement_finished already announced arrival and had ZERO connect() callers, so
# the fix is one wire rather than a new signal -- which is exactly the kind of thing a green suite
# stays green without. These cases drive a REAL walk and assert the label the player reads.
#
# The DEF assertion is a DELTA against Terrain.COVER_DEF, never a literal DEF value: stats, armour
# and board geometry are all authored, and pinning any of them here would red on a content commit
# (tests/README.md #9, the content razor).
#
# DELIBERATELY NOT COVERED -- a Burrow depositing Cover in the SAME pass. OrderExecutor applies cell
# effects AFTER the move phase, so the refresh runs before the deposit lands; covering that needs an
# end-of-pass announcement OrderExecutor does not have (dev ruling, 2026-08-21).

const MAIN_SCENE := "res://Scenes/Main.tscn"

var _main: Node
var game: Node2D


func before_test() -> void:
	# Named + parented exactly as in production so game.gd's dev-overlay lookup resolves; fixture
	# copied from tests/ui/test_game_scene_smoke.gd.
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	_main.name = "Main"
	get_tree().root.add_child(_main)
	await await_idle_frame()
	game = _main.get_node("GameContainer/GameView/Game")
	game.spawn_sandbox()
	game.game_state = game.GameState.IDLE
	await await_idle_frame()


func after_test() -> void:
	get_tree().root.remove_child(_main)
	_main.free()


func test_walking_onto_cover_moves_the_def_on_the_open_panel() -> void:
	var pair := _movable_unit_and_destination()
	assert_bool(pair.size() == 2).override_failure_message(
			"no spawned unit could be ordered anywhere, so a walk proves nothing"
			).is_true()
	var unit: Unit = pair[0]
	var destination: Vector2i = pair[1]

	_deposit_cover(destination)
	var panel: UnitInfoPanelControl = game.unit_info_panel
	panel.set_unit(unit, true, game._board())
	var before := _def_value()
	assert_str(before).override_failure_message(
			"the panel rendered no DEF row, so there is nothing to go stale").is_not_empty()

	await _walk(unit, destination)

	var after := _def_value()
	assert_int(after.to_int() - before.to_int()).override_failure_message(
			"DEF stayed at %s after walking onto Cover -- the open panel is showing the number "
			% before + "from inspect time").is_equal(Terrain.COVER_DEF)


func test_walking_off_cover_moves_it_back() -> void:
	# The twin direction, because a refresh that only ever ADDED would also pass the case above if
	# it re-read the wrong cell. Start ON cover, walk off it.
	var pair := _movable_unit_and_destination()
	assert_bool(pair.size() == 2).override_failure_message(
			"no spawned unit could be ordered anywhere, so a walk proves nothing"
			).is_true()
	var unit: Unit = pair[0]
	var destination: Vector2i = pair[1]

	_deposit_cover(unit.movement.cell)
	var panel: UnitInfoPanelControl = game.unit_info_panel
	panel.set_unit(unit, true, game._board())
	var before := _def_value()

	await _walk(unit, destination)

	assert_int(before.to_int() - _def_value().to_int()).override_failure_message(
			"DEF stayed at %s after walking OFF Cover" % before).is_equal(Terrain.COVER_DEF)


func test_the_panel_lets_go_of_a_unit_it_stops_showing() -> void:
	# The disconnect is the risky half of this wire: the panel outlives the units it shows, and a
	# leaked connection means a freed unit's signal still points at it.
	var units := _live_units()
	assert_bool(units.size() >= 2).override_failure_message(
			"need two units to swap between").is_true()
	var first := units[0]
	var second := units[1]
	var panel: UnitInfoPanelControl = game.unit_info_panel

	panel.set_unit(first, true, game._board())
	assert_bool(first.movement.movement_finished.is_connected(panel._refresh_derived_rows)).is_true()

	panel.set_unit(second, true, game._board())
	assert_bool(first.movement.movement_finished.is_connected(panel._refresh_derived_rows)
			).override_failure_message(
			"inspecting a second unit left the first one still wired to the panel").is_false()
	assert_bool(second.movement.movement_finished.is_connected(panel._refresh_derived_rows)).is_true()

	panel.clear()
	assert_bool(second.movement.movement_finished.is_connected(panel._refresh_derived_rows)
			).override_failure_message(
			"closing the panel left its unit still wired to it").is_false()


func test_the_loadout_trigger_still_reaches_the_same_refresh() -> void:
	# Both triggers must land on one handler -- they were one method before arrival was added, and a
	# rename that missed this connect would fail at runtime rather than at parse time.
	var panel: UnitInfoPanelControl = game.unit_info_panel
	var inventory: Node = panel.inventory_panel
	assert_bool(inventory.loadout_changed.is_connected(panel._refresh_derived_rows)).is_true()


# --- helpers -------------------------------------------------------------------------------

func _live_units() -> Array[Unit]:
	var live: Array[Unit] = []
	for child in game.units_root.get_children():
		var unit := child as Unit
		if unit != null:
			live.append(unit)
	return live


# A unit the board actually lets move, and one cell it may be ordered to. Both DERIVED from the real
# move-range seam rather than assumed -- on an authored board the first unit can genuinely be boxed
# in, and a hardcoded cell is a content pin.
func _movable_unit_and_destination() -> Array:
	for unit in _live_units():
		var reach: Dictionary = game.compute_move_range(unit)
		var cells: Array[Vector2i] = game.get_move_range(reach, unit)
		if not cells.is_empty():
			return [unit, cells[0]]
	return []


func _deposit_cover(cell: Vector2i) -> void:
	var effect := ResolvedCellEffect.new()
	effect.cell = cell
	effect.states_added.assign([Terrain.TileState.COVER] as Array[Terrain.TileState])
	game.terrain_states.apply(effect)


# The real walk, not set_cell: movement_finished is what the panel listens to, and a teleport does
# not emit it. Cranked speed keeps the tween real but short.
func _walk(unit: Unit, destination: Vector2i) -> void:
	unit.movement.move_speed = 4000
	unit.movement.move_along_path([unit.movement.cell, destination] as Array[Vector2i])
	await unit.movement.movement_finished


# The DEF value Label out of the live panel. queue_free()d rows linger until the next frame, so the
# is_queued_for_deletion filter is what makes this readable straight after a refresh.
func _def_value() -> String:
	var grid: GridContainer = game.unit_info_panel.stats_section.stats_grid
	var kids := grid.get_children()
	for i in kids.size():
		var label := kids[i] as Label
		if label == null or label.is_queued_for_deletion():
			continue
		if label.text == "DEF" and i + 1 < kids.size():
			var value := kids[i + 1] as Label
			if value != null:
				return value.text
	return ""


# --- the panel's own height budget (#930) ---

# THE PANEL IS AS TALL AS THE SCREEN AND ITS CONTENT NEARLY FILLS IT, which nothing said out loud
# until #930 measured it: the body wanted 648 of a 720px column, so the 72px left over is the entire
# budget any future row has to fit in. That ticket's first attempt put a 160px wheel in the body and
# overflowed by 92 -- the squad box and the states bar ran off the bottom of the screen, silently,
# because a VBoxContainer simply lays its children past its own rect and nothing complains.
# #966 then spent 38 of the rest on a one-column inventory: 698 of 720, 22px left.
#
# Asked as a PROPERTY against the panel's own height rather than a pixel count, which is what
# tests/ui/test_title_screen_fits_the_viewport.gd learned: the design space is exactly 720 tall for
# any 16:9 window, so this is never resolution-dependent, and the number to compare against is the
# thing the .tscn anchors rather than a literal.
#
# It reads the outermost CONTAINER, never the panel Control: a plain Control aggregates no minimum,
# so asking `panel.get_combined_minimum_size()` answers (0, 0) however much is built underneath it.
func test_the_inspect_panels_content_fits_the_column_it_is_anchored_to() -> void:
	var panel: Control = game.find_child("UnitInfoPanelControl", true, false)
	assert_object(panel).is_not_null()
	var units: Array = game._all_units()
	assert_int(units.size()).override_failure_message(
		"the sandbox stood nobody up, so there is no unit to inspect").is_greater(0)

	var subject: Unit = units[0]
	panel.set_unit(subject)
	panel.visible = true
	await await_idle_frame()
	await await_idle_frame()

	var body: Control = panel.get_node("UnitInfoPanel/Margin/VBox")
	assert_float(body.get_combined_minimum_size().y).override_failure_message(
		"the inspect panel wants %d of the %d it has -- its bottom rows are off screen"
			% [body.get_combined_minimum_size().y, panel.size.y]).is_less_equal(panel.size.y)


# --- a rescue stands the body up on every open readout (#1009) ---

# The two panels that draw the downed clock off downed_countdown_changed (the 3D bar polls instead)
# redraw it only on that signal, and nothing else a revive touches reaches them. Driven through the
# real revive() and asserted on what is drawn, never on the signal: the issue's own ask.

func test_a_revive_takes_the_down_badge_off_the_open_inspect_panel() -> void:
	var unit := _standing_unit()
	assert_object(unit).override_failure_message("the sandbox stood nobody up").is_not_null()
	unit.force_down()
	var panel: UnitInfoPanelControl = game.unit_info_panel
	panel.set_unit(unit, true, game._board())
	assert_int(_down_badges().size()).override_failure_message(
		"the panel drew no DOWN badge on a downed unit, so there is nothing to go stale").is_equal(1)

	unit.revive()
	await await_idle_frame()

	assert_bool(unit.is_active()).override_failure_message("revive() left the body down").is_true()
	assert_array(_down_badges()).override_failure_message(
		"the open panel still reads %s over a unit that is standing" % [_down_badges()]).is_empty()


# The badge names the clock that kills FIRST (#1779): a body down in the water reads either, a tie reads
# DROWNING, and the count is that clock's.
func test_the_badge_names_the_clock_that_kills_first() -> void:
	var unit := _standing_unit()
	assert_object(unit).override_failure_message("the sandbox stood nobody up").is_not_null()
	unit.force_down()
	unit.water_turns_remaining = Unit.DROWNING_TURNS
	unit.downed_turns_remaining = Unit.DROWNING_TURNS - 1
	var panel: UnitInfoPanelControl = game.unit_info_panel
	panel.set_unit(unit, true, game._board())
	assert_array(_clock_badges()).is_equal(["DOWN %d" % (Unit.DROWNING_TURNS - 1)])

	unit.downed_turns_remaining = Unit.DROWNING_TURNS
	unit.downed_countdown_changed.emit(unit.rescue_turns())
	await await_idle_frame()
	assert_array(_clock_badges()).override_failure_message("a tie must read as the water, which a heal cannot stop") \
		.is_equal(["DROWNING %d" % Unit.DROWNING_TURNS])

	unit.heal(1)
	await await_idle_frame()
	assert_array(_clock_badges()).override_failure_message("a healed body in the water reads as safe") \
		.is_equal(["DROWNING %d" % Unit.DROWNING_TURNS])


func test_a_revive_takes_the_downed_glyph_off_the_unit_card() -> void:
	var unit := _standing_unit()
	assert_object(unit).override_failure_message("the sandbox stood nobody up").is_not_null()
	unit.force_down()
	game.show_unit_card(unit)
	var card: HoverInfoPanelControl = game.hover_info_panel
	assert_bool(card.is_showing_unit_card()).override_failure_message(
		"the unit card did not open, so there is nothing to go stale").is_true()
	assert_int(_downed_glyphs(card)).override_failure_message(
		"the card drew no DOWNED glyph on a downed unit").is_equal(1)
	assert_int(_clock_counts(card)).override_failure_message(
		"the card drew no clock beside the DOWNED glyph").is_equal(1)

	unit.revive()
	await await_idle_frame()

	assert_int(_downed_glyphs(card)).override_failure_message(
		"the card still wears the DOWNED glyph over a unit that is standing").is_equal(0)
	assert_int(_clock_counts(card)).override_failure_message(
		"the card still counts a death clock for a unit that is standing").is_equal(0)


# --- a rescued unit wears the Wounded glyph (#1174) ---

# One readout per case, since the card stands down while the dock shows the same unit. Each drives
# one real sequence: never down, then downed by a hit (so `wounded` is the flag _go_downed sets, never
# one written by hand), then stood up through revive(), a rescue's own path. A body shows DOWN and no
# bandage, since its DOWN glyph already says it.
func test_a_rescued_unit_wears_the_wounded_glyph_on_the_inspect_panel() -> void:
	var unit := _standing_unit()
	assert_object(unit).override_failure_message("the sandbox stood nobody up").is_not_null()
	var panel: UnitInfoPanelControl = game.unit_info_panel
	panel.set_unit(unit, true, game._board())
	var limbs: Node = panel.stats_section.limbs_row
	await _down_then_rescue(unit, func() -> int: return _wounded_glyphs(limbs), "the inspect panel")
	# The badge explains itself with the Glossary's own line, never a second copy of it.
	var tips: Array[String] = []
	for child in limbs.find_children("*", "Control", true, false):
		var control := child as Control
		if not control.is_queued_for_deletion() and control.tooltip_text != "":
			tips.append(control.tooltip_text)
	assert_array(tips).override_failure_message(
		"the WOUNDED badge's tooltip is not the Glossary's Wounded line: %s" % [tips]
		).contains([UiText.wrap(Glossary.short(Glossary.Term.WOUNDED))])


func test_a_rescued_unit_wears_the_wounded_glyph_on_the_unit_card() -> void:
	var unit := _standing_unit()
	assert_object(unit).override_failure_message("the sandbox stood nobody up").is_not_null()
	game.show_unit_card(unit)
	var card: HoverInfoPanelControl = game.hover_info_panel
	assert_bool(card.is_showing_unit_card()).override_failure_message(
		"the unit card did not open, so there is nothing to read").is_true()
	await _down_then_rescue(unit, func() -> int: return _wounded_glyphs(_status_row(card)), "the unit card")


func _down_then_rescue(unit: Unit, glyphs: Callable, surface: String) -> void:
	assert_int(int(glyphs.call())).override_failure_message(
		"%s puts the bandage on a unit that never went down" % surface).is_equal(0)

	unit.take_damage(unit.get_current_hp())
	await await_idle_frame()
	assert_bool(unit.is_downed()).override_failure_message(
		"a hit for exactly its HP did not down the unit, so there is no down to be wounded by").is_true()
	assert_int(int(glyphs.call())).override_failure_message(
		"%s puts the bandage beside a body's DOWN" % surface).is_equal(0)

	unit.revive()
	await await_idle_frame()
	assert_int(int(glyphs.call())).override_failure_message(
		"%s shows no bandage on a unit that went down and was rescued" % surface).is_equal(1)


# Live WOUNDED glyphs anywhere under `root`; the inspect badge nests its glyph beside the word.
func _wounded_glyphs(root: Node) -> int:
	var count := 0
	for child in root.get_children():
		if child.is_queued_for_deletion():
			continue
		var rect := child as TextureRect
		if rect != null and rect.texture == StateIcons.WOUNDED:
			count += 1
		count += _wounded_glyphs(child)
	return count


func _standing_unit() -> Unit:
	for unit in _live_units():
		if unit.is_active():
			return unit
	return null


# The live DOWN badge texts in the inspect panel's limb row; queue_free()d ones are skipped.
func _clock_badges() -> Array[String]:
	var found: Array[String] = []
	for child in game.unit_info_panel.stats_section.limbs_row.get_children():
		var label := child as Label
		if label != null and not label.is_queued_for_deletion() \
				and (label.text.begins_with("DOWN") or label.text.begins_with("DROWNING")):
			found.append(label.text)
	return found


func _down_badges() -> Array[String]:
	var found: Array[String] = []
	var row: HBoxContainer = game.unit_info_panel.stats_section.limbs_row
	for child in row.get_children():
		var label := child as Label
		if label != null and not label.is_queued_for_deletion() and label.text.begins_with("DOWN"):
			found.append(label.text)
	return found


func _downed_glyphs(card: HoverInfoPanelControl) -> int:
	var count := 0
	for child in _status_row(card).get_children():
		var rect := child as TextureRect
		if rect != null and not rect.is_queued_for_deletion() and rect.texture == StateIcons.DOWNED:
			count += 1
	return count


# The clock is a bare number beside the glyph; a state with no art falls back to its NAME instead.
func _clock_counts(card: HoverInfoPanelControl) -> int:
	var count := 0
	for child in _status_row(card).get_children():
		var label := child as Label
		if label != null and not label.is_queued_for_deletion() and label.text.is_valid_int():
			count += 1
	return count


func _status_row(card: HoverInfoPanelControl) -> Node:
	var row: Node = card.hover_gridcontainer.states_row
	return row
