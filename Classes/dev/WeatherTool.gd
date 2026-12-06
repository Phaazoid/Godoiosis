extends VBoxContainer
class_name WeatherTool

# The Weather page (#1260): how each weather looks and what it does, tuned LIVE. Pick a weather and
# its WeatherLook and WeatherRules are the very objects WeatherMirror draws from and the soak reads
# (each is cached per kind), so a slider shows on the board the next frame. Save writes the touched
# files through DevWidgets.save_over, asking first, since a save overwrites.
#
# Which weather a BOARD wears is the Scenario page's (its Weather picker beside Look). This page opens
# on that one, so tuning the rain you are looking at is one click. A look draws only the rows of what
# it drops (WeatherLook.row_shows), so a snow page lists no splashes.
#
# The wind's strengths are on this page too (#1286), below the weathers in the one picker: a wind is
# a weather the board wears beside the other, and each strength's WindLook is tuned the same way. Its
# WindRules (#1660: how far gas drifts, what it does to a shove) head its page, as a weather's rules do.
#
# The unsaved marker is per FILE (#1370), WeightsTool's _touched: an edit lives on the cached resource,
# so it outlives picking another weather, and Save writes every file touched since the last save.
# Reset is Save's mirror (#1376): every touched file re-read from DISK onto the cached object.

const CONFIRM_LIST_MAX := 12   # WeightsTool's: a confirm listing every file is one nobody reads
const NO_LOOK := "No look file for this weather -- add one under Resources/WeatherLooks/."
const NO_WIND_LOOK := "No look file for this wind -- add one under Resources/WindLooks/."
# A wind strength's id in the picker, past every weather's.
const WIND_ID := 100

var _game   # untyped back-ref: game.gd has no class_name
var _picker: OptionButton
var _save: Button
var _reset: Button
var _status: Label
var _rows: VBoxContainer
var _kind := Weather.Kind.RAIN
var _wind := -1   # the Wind.Kind on show, or -1 while a weather is
# Touched since the last save: each edited look or rules resource -> the file it saves to.
var _touched: Dictionary[Resource, String] = {}


func init(game) -> void:
	_game = game
	var head := HBoxContainer.new()
	add_child(head)
	var label := Label.new()
	label.text = "Weather"
	head.add_child(label)
	_picker = OptionButton.new()
	for kind: Weather.Kind in Weather.Kind.values():
		if kind != Weather.Kind.CLEAR:
			_picker.add_item(Weather.display_name(kind), kind)
	_picker.add_separator()
	for kind: Wind.Kind in Wind.Kind.values():
		if kind != Wind.Kind.CALM:
			_picker.add_item("Wind: " + Wind.display_name(kind), WIND_ID + kind)
	_picker.item_selected.connect(func(index: int) -> void:
		var id := _picker.get_item_id(index)
		if id >= WIND_ID:
			_show_wind((id - WIND_ID) as Wind.Kind)
		else:
			_show(id as Weather.Kind))
	head.add_child(_picker)
	_save = Button.new()
	_save.text = "Save"
	_save.pressed.connect(_on_save_pressed)
	head.add_child(_save)
	DevWidgets.apply_tooltip(_save, DevWidgets.wrap_tooltip(
		"Write every weather and wind file changed on this page since the last save, whichever is on show. "
		+ "Asks first: the saved versions are lost."))
	_reset = Button.new()
	_reset.text = "Reset"
	_reset.pressed.connect(_on_reset_pressed)
	head.add_child(_reset)
	DevWidgets.apply_tooltip(_reset, DevWidgets.wrap_tooltip(
		"Put every weather and wind file changed on this page back to what is saved on disk, whichever "
		+ "is on show. Greyed while nothing has moved."))
	_status = Label.new()
	add_child(_status)
	_rows = DevWidgets.add_knob_scroll(self)
	_show(_kind)


# On every show: open on the weather the loaded board wears, if it wears one, or else on its wind.
func refresh_on_show() -> void:
	if _game == null:
		return
	var board: Weather.Kind = _game.scenario_manager.current_weather
	var wind: Wind.Kind = _game.scenario_manager.current_wind
	if board != Weather.Kind.CLEAR:
		if board != _kind or _wind >= 0:
			_show(board)
	elif wind != Wind.Kind.CALM and wind != _wind:
		_show_wind(wind)


func _show(kind: Weather.Kind) -> void:
	_kind = kind
	_wind = -1
	_picker.select(_picker.get_item_index(kind))
	_status.text = ""
	_fill()
	_refresh_dirty()


func _show_wind(kind: Wind.Kind) -> void:
	_wind = kind
	_picker.select(_picker.get_item_index(WIND_ID + kind))
	_status.text = ""
	_fill()
	_refresh_dirty()


func _fill() -> void:
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	if _wind >= 0:
		_fill_wind(_wind as Wind.Kind)
		return
	var kind := _kind
	var rules := WeatherRules.for_kind(kind)
	if rules != null:
		var states: Array = []
		for key: String in Elemental.State.keys():
			states.append(key.capitalize())
		DevWidgets.add_knob_row(_rows, {"label": "Soaks with", "options": states}, int(rules.state),
			func(picked: Variant) -> void: _write(rules, "state", int(picked)),
			DevWidgets.wrap_tooltip("The state a unit gains at the end of its own turn while this "
				+ "weather falls. None soaks nobody."))
		var elements: Array = []
		for key: String in Elemental.Element.keys():
			elements.append(key.capitalize())
		DevWidgets.add_knob_row(_rows, {"label": "Strikes the ground with", "options": elements},
			int(rules.ground),
			func(picked: Variant) -> void: _write(rules, "ground", int(picked)),
			DevWidgets.wrap_tooltip("The element this weather hits every tile's ground with at each "
				+ "round's end, through the terrain reactions a hit of it fires there: Water douses fire "
				+ "and slakes quicklime, Ice freezes water. Units are not struck. None strikes nothing."))
		DevWidgets.add_knob_row(_rows, {"label": "From the end of round", "min": 0, "max": 20, "step": 1},
			rules.ground_from,
			func(first: Variant) -> void: _write(rules, "ground_from", int(first)),
			DevWidgets.wrap_tooltip("The first round whose end the ground is struck: 1 strikes from "
				+ "the first round, 3 lets two rounds pass first (snow taking time to lie), and 0 means it "
				+ "already lies when a mission starts: struck once before deployment, then every round's end."))
		for id: String in Atmosphere.SUBSTANCES:
			DevWidgets.add_knob_row(_rows,
				{"label": "Air: " + SubstanceCatalog.name_of(id), "min": -100, "max": 100, "step": 1},
				int(rules.air.get(id, 0)),
				func(points: Variant) -> void: _write_air(rules, id, int(points)),
				DevWidgets.wrap_tooltip("Percentage points this weather adds to the board's %s while "
					% SubstanceCatalog.name_of(id).to_lower()
					+ "it falls, on top of what the board authors (negative lowers it). The board names "
					+ "this weather beside the substance. One step is %d points (Project > Air & gas)."
						% Atmosphere.step_of(id)))
	var look := WeatherLook.for_kind(kind)
	if look == null:
		DevWidgets.add_label(_rows, NO_LOOK)
	else:
		for row: Dictionary in WeatherLook.ROWS:
			if not WeatherLook.row_shows(row, look.fall):
				continue
			var prop: String = row["prop"]
			DevWidgets.add_knob_row(_rows, row, look.get(prop),
				func(value: Variant) -> void: _write(look, prop, value),
				DevWidgets.wrap_tooltip(row["tip"]))


func _fill_wind(kind: Wind.Kind) -> void:
	var rules := WindRules.for_kind(kind)
	if rules != null:
		DevWidgets.add_knob_row(_rows, {"label": "Gas drifts (tiles a round)", "min": 0, "max": 4, "step": 1},
			rules.drift,
			func(tiles: Variant) -> void: _write(rules, "drift", int(tiles)),
			DevWidgets.wrap_tooltip("Tiles every gas moves downwind at each round's end, after it spills "
				+ "and fades. A wall, a ledge or a hole stops it; past the board's edge it is gone. 0 moves "
				+ "nothing."))
		DevWidgets.add_knob_row(_rows, {"label": "Shoves with or against it (tiles)", "min": 0, "max": 3, "step": 1},
			rules.shove,
			func(tiles: Variant) -> void: _write(rules, "shove", int(tiles)),
			DevWidgets.wrap_tooltip("Tiles a shove gains going with this wind and loses going against "
				+ "it, never below none. A shove across the wind keeps its length; weight holds its tiles "
				+ "after the wind. 0 changes no shove."))
	var look := WindLook.for_kind(kind)
	if look == null:
		DevWidgets.add_label(_rows, NO_WIND_LOOK)
		return
	for row: Dictionary in WindLook.ROWS:
		var prop: String = row["prop"]
		DevWidgets.add_knob_row(_rows, row, look.get(prop),
			func(value: Variant) -> void: _write(look, prop, value),
			DevWidgets.wrap_tooltip(row["tip"]))


# Into the live resource: the mirror and the soak read the cached object, so this IS the preview.
func _write(resource: Resource, prop: String, value: Variant) -> void:
	if typeof(resource.get(prop)) == TYPE_INT:
		value = int(value)
	resource.set(prop, value)
	resource.emit_changed()
	_touch(resource)
	if prop == "fall":
		_fill.call_deferred()   # deferred: the picker that fired this is one of the rows freed
	if resource is WeatherRules or resource is WindRules:
		_redraw_plan()


# Into the live rules' air (#1324), erasing a substance at 0 so the file names only what the weather
# moves. game._board() composes from the cached rules, so the open plan and the corner HUD are redrawn
# to show the new reading at once.
func _write_air(rules: WeatherRules, id: String, points: int) -> void:
	if points == 0:
		rules.air.erase(id)
	else:
		rules.air[id] = points
	rules.emit_changed()
	_touch(rules)
	_redraw_plan()


# The open plan's END OF TURN rows and the corner HUD's air read the cached rules: re-resolve them now,
# as the Scenario page's weather picker does, rather than show what the rules said before the edit.
func _redraw_plan() -> void:
	if _game != null:
		_game.refresh_action_queue(_game.squad_manager.active_squad)
		_game.refresh_mission_status()


func _touch(resource: Resource) -> void:
	if not _touched.has(resource):
		_touched[resource] = resource.resource_path
	_refresh_dirty()


func _refresh_dirty() -> void:
	DevWidgets.mark_unsaved(_save, "Save", has_unsaved_changes())
	DevWidgets.offer_reset(_reset, has_unsaved_changes())


func has_unsaved_changes() -> bool:
	return not _touched.is_empty()


func touched_files() -> PackedStringArray:
	var files := PackedStringArray(_touched.values())
	files.sort()
	return files


func _on_save_pressed() -> void:
	var files := touched_files()
	if files.is_empty():
		_status.text = "Nothing has moved off what is saved."
		return
	var shown := PackedStringArray()
	for path: String in files:
		shown.append(path.trim_prefix("res://"))
	if shown.size() > CONFIRM_LIST_MAX:
		var more := shown.size() - CONFIRM_LIST_MAX
		shown = shown.slice(0, CONFIRM_LIST_MAX)
		shown.append("...and %d more" % more)
	DevWidgets.confirm(self,
		"Write %d changed file(s)? The saved versions are lost.\n\n%s" % [files.size(), "\n".join(shown)],
		_save_now)


# A file whose write FAILED stays touched, so the marker keeps saying so and the next Save retries it.
func _save_now() -> void:
	var saved := PackedStringArray()
	var failed := PackedStringArray()
	for resource: Resource in _touched.keys():
		var path: String = _touched[resource]
		if DevWidgets.save_over(resource, path, _status):
			saved.append(path.get_file())
			_touched.erase(resource)
		else:
			failed.append(path.get_file())
	var parts := PackedStringArray()
	if not saved.is_empty():
		parts.append("Saved: %s" % ", ".join(saved))
	if not failed.is_empty():
		parts.append("FAILED: %s" % ", ".join(failed))
	_status.text = " | ".join(parts)
	_refresh_dirty()


# Save's mirror: every touched file re-read from DISK onto the cached object the mirror and the soak
# already hold, so the board follows at once. A file that will not read stays touched, as on Save.
func _on_reset_pressed() -> void:
	var reset := PackedStringArray()
	var failed := PackedStringArray()
	var rules_moved := false
	for resource: Resource in _touched.keys():
		var path: String = _touched[resource]
		if DevWidgets.revert_to_saved(resource, path, _status):
			reset.append(path.get_file())
			_touched.erase(resource)
			rules_moved = rules_moved or resource is WeatherRules
		else:
			failed.append(path.get_file())
	_fill()
	_refresh_dirty()
	if rules_moved:
		_redraw_plan()
	var parts := PackedStringArray()
	if not reset.is_empty():
		parts.append("Back to disk: %s" % ", ".join(reset))
	if not failed.is_empty():
		parts.append("FAILED: %s" % ", ".join(failed))
	_status.text = " | ".join(parts)
