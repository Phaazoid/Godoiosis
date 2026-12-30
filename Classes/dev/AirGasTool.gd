extends VBoxContainer
class_name AirGasTool

# The Air & gas page (#1534): the air's and the gases' balance numbers, tuned LIVE. Three kinds of rules
# file, each the object every reader already holds (cached per path), so a slider moves the rule at once:
#   The air  -- AtmosphereRules: each ambient substance's Normal and its step.
#   A gas    -- its GasRules: how long it lingers, the level its state starts at, its scald, its air.
#   Its state -- when a gas gives a PAIRED state (smoke's Smoked), that state's StateRules stat change.
#   A condition -- every other state with a rules file (Chilled, #113's three): the whole StateRules.
#   Its look  -- when a gas is drawn as a film on its tiles, the GasLook.ROWS of its GasLook (#1460, #1538).
# WeatherTool's shape: Save writes every touched file through DevWidgets.save_over, asking first; Reset
# re-reads each from DISK. Every edit re-resolves the open plan, so the forecast shows the new rule.
#
# Not tuned here: a gas's state, while_standing and insulation (what it IS, one read-only line), the
# clock of a state a gas gives (read only when something ADDS the state, and nothing does: #1421 lays a
# cloud), and a gas with no rules file.

const AIR_ID := 100   # the picker's entry for the air, past every Gas.Kind
const STATE_ID := 200   # ...and for a condition, plus its Elemental.State
const CONFIRM_LIST_MAX := 12   # WeatherTool's
const LEVELS: Array[Gas.Level] = [Gas.Level.THIN, Gas.Level.MEDIUM, Gas.Level.THICK]
const LEVEL_NAMES: Array[String] = ["Thin", "Medium", "Thick"]

var _game   # untyped back-ref: game.gd has no class_name
var _picker: OptionButton
var _save: Button
var _reset: Button
var _status: Label
var _rows: VBoxContainer
var _shown := AIR_ID   # AIR_ID, or the Gas.Kind on show
# Touched since the last save: each edited rules resource -> the file it saves to.
var _touched: Dictionary[Resource, String] = {}


func init(game) -> void:
	_game = game
	var head := HBoxContainer.new()
	add_child(head)
	var label := Label.new()
	label.text = "Show"
	head.add_child(label)
	_picker = OptionButton.new()
	_picker.add_item("The air", AIR_ID)
	_picker.add_separator()
	for kind: Gas.Kind in Gas.Kind.values():
		if GasRules.for_kind(kind) != null:
			_picker.add_item("Gas: " + Gas.display_name(kind), kind)
	_picker.add_separator()
	for state: Elemental.State in conditions():
		_picker.add_item("Condition: " + Elemental.state_display_name(state), STATE_ID + state)
	_picker.item_selected.connect(func(index: int) -> void: show_entry(_picker.get_item_id(index)))
	head.add_child(_picker)
	DevWidgets.apply_tooltip(_picker, DevWidgets.wrap_tooltip(
		"The air every board starts from, one gas's rules, or one condition a unit can hold. A gas with "
		+ "no rules file lies where it is put and never moves, so it is not listed."))
	_save = Button.new()
	_save.text = "Save"
	_save.pressed.connect(_on_save_pressed)
	head.add_child(_save)
	DevWidgets.apply_tooltip(_save, DevWidgets.wrap_tooltip(
		"Write every rules file changed on this page since the last save, whichever is on show. "
		+ "Asks first: the saved versions are lost."))
	_reset = Button.new()
	_reset.text = "Reset"
	_reset.pressed.connect(_on_reset_pressed)
	head.add_child(_reset)
	DevWidgets.apply_tooltip(_reset, DevWidgets.wrap_tooltip(
		"Put every rules file changed on this page back to what is saved on disk, whichever is on "
		+ "show. Greyed while nothing has moved."))
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_status)
	_rows = DevWidgets.add_knob_scroll(self)
	show_entry(AIR_ID)


# On every show: re-read the files, in case the inspector moved one.
func refresh_on_show() -> void:
	if _rows != null:
		_fill()


# The states with a rules file that no gas gives: a gas's own is under that gas.
static func conditions() -> Array[Elemental.State]:
	var from_gas: Array[Elemental.State] = []
	for kind: Gas.Kind in Gas.Kind.values():
		var rules := GasRules.for_kind(kind)
		if rules != null:
			from_gas.append(rules.state)
	var found: Array[Elemental.State] = []
	for state: Elemental.State in Elemental.State.values():
		if Elemental.rules_of(state) != null and not from_gas.has(state):
			found.append(state)
	return found


# AIR_ID, a Gas.Kind with a rules file, or STATE_ID plus one of conditions().
func show_entry(id: int) -> void:
	_shown = id
	_picker.select(_picker.get_item_index(id))
	_status.text = ""
	_fill()
	_refresh_dirty()


func _fill() -> void:
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	if _shown == AIR_ID:
		_fill_air()
	elif _shown >= STATE_ID:
		_fill_state((_shown - STATE_ID) as Elemental.State)
	else:
		_fill_gas(_shown as Gas.Kind)


func _note(text: String) -> void:
	var note := Label.new()
	note.text = text
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rows.add_child(note)


func _fill_air() -> void:
	var rules := AtmosphereRules.authored()
	_note("The air every board starts from. A substance a board does not author reads Normal, and each "
		+ "step away from Normal adds (or takes) one damage on a carving that draws it.")
	for group: String in Atmosphere.GROUPS:
		DevWidgets.add_heading(_rows, group)
		for id: String in Atmosphere.GROUPS[group]:
			var said := SubstanceCatalog.name_of(id)
			var readout := Label.new()
			DevWidgets.add_knob_row(_rows, {"label": said + ": Normal %", "min": 0, "max": 100, "step": 1},
				Atmosphere.normal_of(id),
				func(value: Variant) -> void: _write_table(rules, rules.normal, id, int(value), readout),
				DevWidgets.wrap_tooltip("The %s a board reads when it does not author its own. A "
					% said.to_lower() + "board's reading is on Scenario > Properties; a weather or a gas "
					+ "moves it from there."))
			DevWidgets.add_knob_row(_rows, {"label": said + ": points per step", "min": 1, "max": 50, "step": 1},
				Atmosphere.step_of(id),
				func(value: Variant) -> void: _write_table(rules, rules.step, id, int(value), readout),
				DevWidgets.wrap_tooltip("How many points of %s away from Normal make one step. A "
					% said.to_lower() + "carving that draws it hits one harder per step above Normal and "
					+ "one softer per step below. Steps are whole: a part step counts for nothing."))
			readout.text = _steps_text(id)
			_rows.add_child(readout)


# Where a substance first reads one step off Normal, both ways: "+1 at 85%, -1 at 65%".
static func _steps_text(id: String) -> String:
	var normal := Atmosphere.normal_of(id)
	var step := Atmosphere.step_of(id)
	var parts: Array[String] = []
	if normal + step <= 100:
		parts.append("+1 at %d%%" % (normal + step))
	if normal - step >= 0:
		parts.append("-1 at %d%%" % (normal - step))
	return "      " + (", ".join(parts) if not parts.is_empty() else "no step fits between 0% and 100%")


func _fill_gas(kind: Gas.Kind) -> void:
	var rules := GasRules.for_kind(kind)
	if rules == null:
		return
	_note(_what_it_is(kind, rules))
	DevWidgets.add_heading(_rows, "How long it lingers")
	DevWidgets.add_knob_row(_rows, {"label": "Rounds per level", "min": 1, "max": 4, "step": 1},
		rules.hold_rounds, func(value: Variant) -> void: _write(rules, "hold_rounds", int(value)),
		DevWidgets.wrap_tooltip("How many rounds a cell holds a level before it thins one step. Thin "
			+ "gas that thins is gone. Four is the most the cell can count."))
	if rules.state != Elemental.State.NONE:
		var state := Elemental.state_display_name(rules.state)
		DevWidgets.add_heading(_rows, state)
		DevWidgets.add_knob_row(_rows, {"label": "From level", "options": LEVEL_NAMES},
			LEVELS.find(rules.state_from),
			func(index: Variant) -> void: _write(rules, "state_from", int(LEVELS[int(index)])),
			DevWidgets.wrap_tooltip("The thinnest level of this gas that gives %s. Anything thinner "
				% state + "is harmless."))
		var state_rules := StateRules.for_state(rules.state)
		if state_rules != null and not Elemental.paired_stat_mods(rules.state).is_empty():
			_fill_stat_changes(state, state_rules)
	DevWidgets.add_heading(_rows, "Scald at the end of its side's turn")
	for i in LEVELS.size():
		var level := LEVELS[i]
		DevWidgets.add_knob_row(_rows, {"label": "Damage at " + LEVEL_NAMES[i], "min": 0, "max": 10, "step": 1},
			int(rules.damage.get(level, 0)),
			func(value: Variant) -> void: _write_sparse(rules, rules.damage, level, int(value)),
			DevWidgets.wrap_tooltip("What a unit still standing in %s gas takes when its own side's "
				% LEVEL_NAMES[i].to_lower() + "turn ends. A tile hit like fire's burn: no armour, no "
				+ "reaction, no limb. Zero deals nothing."))
	DevWidgets.add_heading(_rows, "Air, per level")
	for id: String in Atmosphere.SUBSTANCES:
		var said := SubstanceCatalog.name_of(id)
		DevWidgets.add_knob_row(_rows, {"label": said, "min": -50, "max": 50, "step": 1},
			int(rules.air.get(id, 0)),
			func(value: Variant) -> void: _write_sparse(rules, rules.air, id, int(value)),
			DevWidgets.wrap_tooltip("Percentage points of %s this gas adds to the air of the cell it "
				% said.to_lower() + "lies on, for each level (negative lowers it). One step is %d points."
				% Atmosphere.step_of(id)))
	_fill_look(GasLook.for_kind(kind))


func _fill_stat_changes(state: String, rules: StateRules) -> void:
	for stat: Stats.Stat in rules.stat_mods:
		var stat_name: String = Stats.Stat.keys()[stat]
		DevWidgets.add_knob_row(_rows,
			{"label": "%s: %s change" % [state, stat_name], "min": -10, "max": 10, "step": 1},
			rules.stat_mods[stat],
			func(value: Variant) -> void: _write_table(rules, rules.stat_mods, stat, int(value)),
			DevWidgets.wrap_tooltip("What %s does to %s while it is held, however the unit "
				% [state, stat_name] + "came by it. Saved in %s." % rules.resource_path.get_file()))


# A condition's whole rules file (#113). Its one amount shows whichever of the two bonuses it authors, and
# never reaches 0, which would leave the file with neither.
func _fill_state(state: Elemental.State) -> void:
	var rules := Elemental.rules_of(state)
	if rules == null:
		return
	var said := Elemental.state_display_name(state)
	var told := "%s, a condition a unit holds." % said
	if rules.own_amount() != 0:
		told += " An attack may give it with a strength of its own (State Amount in the Attack Editor), " \
			+ "which stands in for the number here."
	_note(told)
	DevWidgets.add_heading(_rows, "What it does")
	_fill_stat_changes(said, rules)
	for row: Array in [["def_bonus", "Defence"], ["mov_bonus", "Movement"]]:
		var prop: String = row[0]
		if rules.get(prop) != 0:
			DevWidgets.add_knob_row(_rows, {"label": row[1], "min": 1, "max": 10, "step": 1}, rules.get(prop),
				func(value: Variant) -> void: _write(rules, prop, int(value)),
				DevWidgets.wrap_tooltip("The %s %s gives where the attack giving it names no strength of its own."
					% [String(row[1]).to_lower(), said]))
	_fill_kinds("No damage from", rules, "immune_kinds",
		"A hit of this kind does nothing to the holder. Not Defence, so an attack that ignores Defence is "
		+ "stopped as well. A fall still hurts.")
	DevWidgets.add_knob_row(_rows, {"label": "Can't walk"}, rules.cannot_walk,
		func(on: Variant) -> void: _write_flag(rules, "cannot_walk", on),
		DevWidgets.wrap_tooltip("The holder's movement is 0, whatever else it holds. A shove still moves it."))
	DevWidgets.add_knob_row(_rows, {"label": "Can't counter"}, rules.cannot_counter,
		func(on: Variant) -> void: _write_flag(rules, "cannot_counter", on),
		DevWidgets.wrap_tooltip("The holder answers no blow. The rest of its squad still can."))
	DevWidgets.add_heading(_rows, "How it ends")
	DevWidgets.add_knob_row(_rows, {"label": "Turns", "min": 0, "max": 9, "step": 1}, rules.turns,
		func(value: Variant) -> void: _write(rules, "turns", int(value)),
		DevWidgets.wrap_tooltip("How many of the holder's own turns it lasts. 0 = no clock: it stays until "
			+ "something else on this page ends it. A unit already holding it keeps the clock it has."))
	DevWidgets.add_knob_row(_rows, {"label": "Ends with its turn"}, rules.ends_with_turn,
		func(on: Variant) -> void: _write_flag(rules, "ends_with_turn", on),
		DevWidgets.wrap_tooltip("On: the last turn runs out as the holder's turn ends, so 2 turns lasts to the "
			+ "end of its next turn. Off: it runs out as a turn starts, so 1 turn is over before the holder acts."))
	var elements: Array = []
	for key: String in Elemental.Element.keys():
		elements.append(key.capitalize())
	DevWidgets.add_knob_row(_rows, {"label": "Kept up by", "options": elements}, int(rules.refreshed_by),
		func(picked: Variant) -> void: _write(rules, "refreshed_by", int(picked)),
		DevWidgets.wrap_tooltip("Walking on or beside a source of this element starts the turns over, and "
			+ "they don't run down on a turn that starts there. None: nothing does."))
	DevWidgets.add_knob_row(_rows, {"label": "Used up by a walk"}, rules.spent_by_move,
		func(on: Variant) -> void: _write_flag(rules, "spent_by_move", on),
		DevWidgets.wrap_tooltip("The holder's next real walk ends it. A Hold, a cancelled order or a shove does not."))
	_fill_kinds("Broken by", rules, "broken_by",
		"A hit of this kind ends it, after the hit has met it. Armor soaking up all the damage does not save it.")
	DevWidgets.add_heading(_rows, "Whose side it is on")
	DevWidgets.add_knob_row(_rows, {"label": "Good for its holder"}, rules.helps,
		func(on: Variant) -> void: _write_flag(rules, "helps", on),
		DevWidgets.wrap_tooltip("A cast that only gives a good condition cannot land on an enemy, and does "
			+ "not break its target's Overwatch."))


# One tick per damage kind an attack can deliver, for a rules file's list of them.
func _fill_kinds(label: String, rules: StateRules, prop: String, tip: String) -> void:
	for kind: AttackData.Kind in AttackData.Kind.values():
		if kind == AttackData.Kind.NONE:
			continue
		DevWidgets.add_knob_row(_rows, {"label": "%s: %s" % [label, AttackData.kind_name(kind)]},
			(rules.get(prop) as Array).has(kind),
			func(on: Variant) -> void: _write_member(rules, prop, kind, on), DevWidgets.wrap_tooltip(tip))


func _fill_look(look: GasLook) -> void:
	var group := ""
	for row in GasLook.ROWS:
		if not look.row_shows(row):
			continue
		if row["group"] != group:
			group = row["group"]
			DevWidgets.add_heading(_rows, group)
		var prop: String = row["prop"]
		DevWidgets.add_knob_row(_rows, row, look.get(prop),
			func(value: Variant) -> void: _write_look(look, prop, value), DevWidgets.wrap_tooltip(row["tip"]))


# A look is not a rule: GasMirror hears the change and redraws, and no plan is re-resolved.
func _write_look(look: GasLook, prop: String, value: Variant) -> void:
	look.set(prop, type_convert(value, typeof(look.get(prop))))
	_mark_changed(look)


# What the gas IS, which this page does not tune: its state, how it gives it, and what stops its scald.
static func _what_it_is(kind: Gas.Kind, rules: GasRules) -> String:
	var said := Gas.display_name(kind)
	var line: String
	if rules.state == Elemental.State.NONE:
		line = "%s gives no state." % said
	elif rules.while_standing:
		line = "%s: a unit standing in it is %s for as long as it stays." \
			% [said, Elemental.state_display_name(rules.state)]
	else:
		line = "%s: a unit still in it when its side's turn ends is left %s." \
			% [said, Elemental.state_display_name(rules.state)]
	if rules.damage_element != Elemental.Element.NONE:
		line += " %s insulation stops its scald." % Elemental.display_name(rules.damage_element)
	return line


# Into a live rules file's own field.
func _write(resource: Resource, prop: String, value: int) -> void:
	resource.set(prop, value)
	_changed(resource)


func _write_flag(resource: Resource, prop: String, on: bool) -> void:
	resource.set(prop, on)
	_changed(resource)


# In or out of one of a condition's lists of damage kinds.
func _write_member(rules: StateRules, prop: String, kind: AttackData.Kind, on: bool) -> void:
	var list: Array = rules.get(prop)
	list.erase(kind)
	if on:
		list.append(kind)
	_changed(rules)


# Into one key of a table a row always names (Normal, a step, a stat change), with the air's readout.
func _write_table(resource: Resource, table: Dictionary, key: Variant, value: int, readout: Label = null) -> void:
	table[key] = value
	if readout != null:
		readout.text = _steps_text(String(key))
	_changed(resource)


# Into a table that names only what moves (a scald, a gas's air): zero erases, so the file stays sparse.
func _write_sparse(resource: Resource, table: Dictionary, key: Variant, value: int) -> void:
	if value == 0:
		table.erase(key)
	else:
		table[key] = value
	_changed(resource)


func _changed(resource: Resource) -> void:
	_mark_changed(resource)
	_redraw()


func _mark_changed(resource: Resource) -> void:
	resource.emit_changed()
	if not _touched.has(resource):
		_touched[resource] = resource.resource_path
	_refresh_dirty()


# Every reader holds the edited object, but the open plan, the corner HUD's air and the Glossary's text
# were derived from the old rule: re-derive them now (AlchemyTool.redraw_plan also drops the enemy
# ranges, which a leash or a carving's damage can move). The hover repaints last, for the pointer
# left on the board: the leash ring and an aim's forecast redraw only on a cell change otherwise.
func _redraw() -> void:
	Glossary.refresh()
	if _game == null:
		return
	AlchemyTool.redraw_plan(_game)
	_game.refresh_mission_status()
	_game.hover_presenter.refresh()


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
	_report(saved, failed, "Saved: %s")
	_refresh_dirty()


# Save's mirror: every touched file re-read from DISK onto the object every reader holds. A file that
# will not read stays touched, as on Save.
func _on_reset_pressed() -> void:
	var reset := PackedStringArray()
	var failed := PackedStringArray()
	for resource: Resource in _touched.keys():
		var path: String = _touched[resource]
		if DevWidgets.revert_to_saved(resource, path, _status):
			reset.append(path.get_file())
			_touched.erase(resource)
		else:
			failed.append(path.get_file())
	_fill()
	_refresh_dirty()
	if not reset.is_empty():
		_redraw()
	_report(reset, failed, "Back to disk: %s")


func _report(done: PackedStringArray, failed: PackedStringArray, done_text: String) -> void:
	var parts := PackedStringArray()
	if not done.is_empty():
		parts.append(done_text % ", ".join(done))
	if not failed.is_empty():
		parts.append("FAILED: %s" % ", ".join(failed))
	_status.text = " | ".join(parts)
