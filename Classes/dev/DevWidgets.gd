extends Object
class_name DevWidgets

# The dev panels' shared widget kit: the builders every tool draws its rows with (knobs, reflective
# resource forms, pickers) and the guards every tool saves through (name refusal, overwrite confirm,
# the single ResourceSaver door below). Never shown to a player.

# One knob row, whichever panel is drawing it (#212's Moods tab, #272's Object tab). The widget is
# picked from the LIVE VALUE's type rather than from a column on the table, which is why one builder
# serves both -- and why a knob whose property does not resolve draws a labelled failure instead of
# a row that edits nothing. The value and the writer are PASSED, so this stays ignorant of which
# host either panel is bound to.
# Returns EVERY control it appended, so a panel that filters rows can hide one without knowing what
# shape it is -- a slider is a row, a colour is several, an unresolved knob is a bare label (#520
# 2b slice 2, for the Playback page's profile and action filters). Existing callers ignore it.
static func add_knob_row(rows: VBoxContainer, knob: Dictionary, value: Variant,
		on_write: Callable, tip: String) -> Array[Node]:
	var label: String = knob["label"]
	var first := rows.get_child_count()
	if typeof(value) == TYPE_NIL:
		var where := "%s:%s" % [knob.get("node", "?"), knob.get("prop", "?")]
		add_label(rows, "%s - UNRESOLVED (%s)" % [label, where])
		push_error("knob does not resolve: %s" % where)
		return _added_since(rows, first)
	if knob.has("options"):
		var options: Array = knob["options"]
		var current: int = int(value)
		var current_label: String = options[current] if current >= 0 and current < options.size() else ""
		add_option(rows, label, options, current_label,
			func(picked: String) -> void: on_write.call(options.find(picked)))
	else:
		match typeof(value):
			TYPE_BOOL:
				add_checkbox(rows, label, value, func(on: bool) -> void: on_write.call(on))
			TYPE_COLOR:
				add_color(rows, label, value, func(picked: Color) -> void: on_write.call(picked))
			_:
				add_slider(rows, label, value, knob["min"], knob["max"], knob["step"],
					func(moved: float) -> void: on_write.call(moved))
	# Every control the row added, so hovering the slider handle answers as well as the label.
	var added := _added_since(rows, first)
	for control in added:
		apply_tooltip(control, tip)
	return added


# What a row put into `rows` -- the same span apply_tooltip walks, returned so a caller can keep it.
static func _added_since(rows: Node, first: int) -> Array[Node]:
	var added: Array[Node] = []
	for i in range(first, rows.get_child_count()):
		added.append(rows.get_child(i))
	return added


# The GDScript spelling of a tuned value. Every reader writes it into a source declaration --
# GameKnobs and ObjectKnobs into an @export default, KnobSource into a static var -- so it belongs
# to none of their panels.
static func literal_for(value: Variant) -> String:
	match typeof(value):
		TYPE_BOOL:
			return "true" if value else "false"
		TYPE_FLOAT:
			return String.num(value, 4)
		TYPE_COLOR:
			var color: Color = value
			return "Color(%s, %s, %s, %s)" % [String.num(color.r, 4), String.num(color.g, 4),
				String.num(color.b, 4), String.num(color.a, 4)]
		TYPE_VECTOR2:
			var vec2: Vector2 = value
			return "Vector2(%s, %s)" % [String.num(vec2.x, 4), String.num(vec2.y, 4)]
		TYPE_VECTOR3:
			var vec3: Vector3 = value
			return "Vector3(%s, %s, %s)" % [String.num(vec3.x, 4), String.num(vec3.y, 4),
				String.num(vec3.z, 4)]
	return str(value)


# The scrolling half of a knob page -- the ScrollContainer plus the row VBox that goes in it,
# which Moods, Game and Objects each built identically before #403. Returns the row container, so
# a caller keeps the only thing it ever used.
#
# SCROLL_MODE_AUTO on the horizontal axis is the load-bearing bit, and it is the fix rather than
# the tidy-up. A ScrollContainer with an axis DISABLED declares its content's full width as its own
# MINIMUM, so a knob page pushed its widest row all the way up to the window: an add_color row is
# 841px (label 190 + swatch + four 0-255 slider/SpinBox pairs, whose SpinBoxes measure 87 each
# however small a minimum they are asked for), and the dev window could not be narrowed below it
# without the panel running off the right edge with no scrollbar to say so. Scrolling instead
# costs nothing at the default size -- the rows still EXPAND to fill a window with room -- and
# degrades to a scrollbar rather than to clipping when there is not.
#
# The page NOT dictating the window's width is why tests/dev/test_dev_window_fit.gd measures the
# rows rather than this container: the container's minimum is now near zero by design.
static func add_knob_scroll(parent: Node, page_name := "") -> VBoxContainer:
	var scroll := ScrollContainer.new()
	if page_name != "":
		scroll.name = page_name   # a TabContainer titles its tab from the child's name
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(rows)
	return rows


# Every tab strip in the dev window reads alphabetically, by tab title. Call it once the tabs are
# added: whatever was showing stays showing, so a strip still OPENS on the tab its page added first.
# tests/dev/test_dev_tree.gd walks the built window for a strip that skipped this.
static func sort_tabs(tabs: TabContainer) -> void:
	var showing := tabs.get_current_tab_control()
	var pages: Array[Control] = []
	for i in tabs.get_tab_count():
		pages.append(tabs.get_tab_control(i))
	pages.sort_custom(func(a: Control, b: Control) -> bool:
		return reads_before(tabs.get_tab_title(tabs.get_tab_idx_from_control(a)),
			tabs.get_tab_title(tabs.get_tab_idx_from_control(b))))
	for i in pages.size():
		tabs.move_child(pages[i], i)
	if showing != null:
		tabs.current_tab = tabs.get_tab_idx_from_control(showing)


# The one alphabetical order: the tab strips' and the tool tree's.
static func reads_before(a: String, b: String) -> bool:
	return a.naturalnocasecmp_to(b) < 0


static func add_label(container: Node, text: String) -> void:
	var label := Label.new()
	label.text = text
	container.add_child(label)


# The gold section heading every knob page draws -- a separator unless it is opening the page, then
# the label. It lived as THREE byte-identical private copies (GameTool, MoodsTool, ObjectTool), each
# with its own HEADING_COLOR, and #825 wanted a fourth for the Attack Editor's form. One question,
# one answer: the copies are gone and the colour lives here with the only code that reads it.
const HEADING_COLOR := Color(1, 0.83, 0.4, 1)   # the Look and Scenario tabs' heading gold
# Marks the label as a section heading, so DevSearch can name the section a row sits in (#1184).
const HEADING_META := &"dev_heading"

#
# Returns the nodes it added -- the rule and its label -- so a caller that can HIDE a whole section
# has something to hide (#900). Both, because a lone rule floating over nothing reads as a bug.
static func add_heading(container: Node, text: String) -> Array[Node]:
	var added: Array[Node] = []
	if container.get_child_count() > 0:
		var rule := HSeparator.new()
		container.add_child(rule)
		added.append(rule)
	var heading := Label.new()
	heading.text = text
	heading.add_theme_color_override("font_color", HEADING_COLOR)
	heading.set_meta(HEADING_META, true)
	container.add_child(heading)
	added.append(heading)
	return added

# Returns the SpinBox (add_slider/add_option/add_lineedit's convention), so a caller can narrow its
# range or write a value back into the widget on a refresh.
static func add_spinbox(container: Node, label_text: String, initial_value: float, on_change: Callable) -> SpinBox:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = label_text
	var spinbox := SpinBox.new()
	spinbox.min_value = -999
	spinbox.max_value = 999
	spinbox.value = initial_value
	spinbox.value_changed.connect(on_change)
	row.add_child(label)
	row.add_child(spinbox)
	container.add_child(row)
	return spinbox

# Bound a spinbox by the field's own @export_range, read off the property rather than restated, so a
# bespoke row cannot drift from the declaration. A field with no range hint leaves the box as it was.
static func apply_range_hint(spinbox: SpinBox, resource: Resource, prop_name: String) -> void:
	for prop in resource.get_property_list():
		if prop.name != prop_name or prop.hint != PROPERTY_HINT_RANGE:
			continue
		var bounds: PackedStringArray = String(prop.hint_string).split(",")
		if bounds.size() >= 2:
			spinbox.min_value = float(bounds[0])
			spinbox.max_value = float(bounds[1])
		return

# Feel work is DRAG work: a value you sweep while watching the board, with the number beside it
# so a landed setting can be read off. add_spinbox is the typing form; this is the hunting form.
# Returns the slider so a caller can write a value back into the widget (the Moods panel's Reset).
static func add_slider(container: Node, label_text: String, initial_value: float,
		min_value: float, max_value: float, step: float, on_change: Callable) -> HSlider:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = label_text
	label.custom_minimum_size = Vector2(190, 0)
	var slider := HSlider.new()
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = step
	slider.value = initial_value
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size = Vector2(120, 0)
	var readout := Label.new()
	readout.custom_minimum_size = Vector2(64, 0)
	readout.text = format_decimals(initial_value, step)
	slider.value_changed.connect(func(v: float) -> void:
		readout.text = format_decimals(v, step)
		on_change.call(v))
	row.add_child(label)
	row.add_child(slider)
	row.add_child(readout)
	container.add_child(row)
	return slider


const COLOR_CHANNELS := ["R", "G", "B", "A"]   # index == Color's own component order

# NO ColorPicker, deliberately. ColorPickerButton froze the dev window solid the first time one
# was opened (dev, 2026-08-14) -- this window is a real OS window that embeds its own subwindows
# while the project does not, and CLAUDE.md's sharp edge #4 says prefer Control-based. A plain
# inline ColorPicker is not the escape either: it carries its own menus for colour mode and picker
# shape, i.e. the same family one layer down. Four component sliders plus a live swatch are
# Control-only by construction, and they match the drag idiom the rest of the panel already uses.
# (OptionButton popups are fine here -- every other dev tab uses them -- so this is a ban on the
# ColorPicker family, not on popups.)
static func add_color(container: Node, label_text: String, initial_value: Color,
		on_change: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = label_text
	label.custom_minimum_size = Vector2(190, 0)
	row.add_child(label)
	var swatch := ColorRect.new()
	swatch.color = initial_value
	swatch.custom_minimum_size = Vector2(30, 0)
	row.add_child(swatch)
	# The LIVE colour, boxed in a Dictionary because a GDScript lambda captures a local by VALUE --
	# a plain Color local could not carry an edit from one channel's callback to the next. Editing
	# one channel replaces only that component, so the untouched three keep their authored float
	# precision instead of being re-derived through 8-bit and reading as changed.
	var state := {"color": initial_value}
	for i in COLOR_CHANNELS.size():
		var tag := Label.new()
		tag.text = COLOR_CHANNELS[i]
		row.add_child(tag)
		# Slider AND field both work in 0-255, the scale you read off a hex code. One scale, so
		# typing a number and dragging the handle can never disagree about what the value is.
		var slider := HSlider.new()
		slider.min_value = 0.0
		slider.max_value = 255.0
		slider.step = 1.0
		slider.value = roundi(initial_value[i] * 255.0)
		slider.custom_minimum_size = Vector2(44, 0)
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(slider)
		var field := SpinBox.new()
		field.min_value = 0
		field.max_value = 255
		field.step = 1
		field.value = slider.value
		field.custom_minimum_size = Vector2(58, 0)
		row.add_child(field)
		# Each drives the other with set_value_no_signal, or the two would bounce a change back
		# and forth forever.
		slider.value_changed.connect(func(v: float) -> void:
			field.set_value_no_signal(v)
			_write_channel(state, i, v, swatch, on_change))
		field.value_changed.connect(func(v: float) -> void:
			slider.set_value_no_signal(v)
			_write_channel(state, i, v, swatch, on_change))
	container.add_child(row)
	return row


static func _write_channel(state: Dictionary, index: int, value_255: float,
		swatch: ColorRect, on_change: Callable) -> void:
	var color: Color = state["color"]
	color[index] = value_255 / 255.0
	state["color"] = color
	swatch.color = color
	on_change.call(color)


# Godot's tooltip does NOT reliably walk up to a parent -- a slider or SpinBox under the cursor
# has mouse_filter STOP and answers for itself -- so a row's tooltip has to be set on every
# control in it, or hovering the handle (the thing you are actually dragging) shows nothing.
#
# A node marked OWN_TIP_META keeps its own text, subtree included: a row nested inside a larger
# tipped row (#1056's path controls, inside the shape row) would otherwise wear its parent's tip.
const OWN_TIP_META := &"own_tip"

static func apply_tooltip(node: Node, text: String) -> void:
	if node.has_meta(OWN_TIP_META):
		return
	var control := node as Control
	if control != null:
		# A grid cell showing its path visits keeps its resting tip aside (#1079); the row's tip is
		# that resting one, and the visits stay on screen.
		if control.has_meta(STAMP_TIP_META):
			control.set_meta(STAMP_TIP_META, text)
		else:
			control.tooltip_text = text
	for child in node.get_children():
		apply_tooltip(child, text)


# A tooltip is a plain Label with no autowrap, so a long one renders as one very wide line off
# the edge of the screen. Wrapping is done HERE rather than by hand-typed newlines in the text so
# the width holds no matter how the wording is later edited. Existing newlines are kept as
# paragraph breaks.
static func wrap_tooltip(text: String, width := 74) -> String:
	var out: PackedStringArray = PackedStringArray()
	for paragraph: String in text.split("\n"):
		var line := ""
		for word: String in paragraph.split(" ", false):
			if line == "":
				line = word
			elif line.length() + 1 + word.length() <= width:
				line += " " + word
			else:
				out.append(line)
				line = word
		out.append(line)
	return "\n".join(out)


# How many decimals a step implies -- 0.005 prints 3, 1.0 prints 0. Derived rather than declared
# so a knob's precision cannot disagree with the step it moves in.
static func format_decimals(value: float, step: float) -> String:
	var decimals := 0
	var remaining := absf(step)
	while remaining > 0.0 and remaining < 1.0 and decimals < 5:
		remaining *= 10.0
		decimals += 1
	return String.num(value, decimals)


static func add_checkbox(container: Node, label_text: String, initial_value: bool, on_change: Callable, tooltip := "") -> void:
	var checkbox := CheckBox.new()
	checkbox.text = label_text
	checkbox.button_pressed = initial_value
	checkbox.toggled.connect(on_change)
	checkbox.tooltip_text = tooltip
	container.add_child(checkbox)

# Returns the row (like add_lineedit) so callers can show/hide it with a mode (#174).
static func add_option(container: Node, label_text: String, options: Array, current: String, on_change: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = label_text
	var option := OptionButton.new()
	for i in options.size():
		option.add_item(options[i])
		if options[i] == current:
			option.select(i)
	option.item_selected.connect(func(idx): on_change.call(options[idx]))
	row.add_child(label)
	row.add_child(option)
	container.add_child(row)
	return row

static func add_lineedit(container: Node, label_text: String, initial_value: String, on_change: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = label_text
	var edit := LineEdit.new()
	edit.text = initial_value
	edit.custom_minimum_size = Vector2(100, 0)
	edit.text_changed.connect(on_change)
	row.add_child(label)
	row.add_child(edit)
	container.add_child(row)
	return row

# Parse an enum @export hint_string into ordered {name, value} entries. Godot emits
# "Name0,Name1,..." for contiguous 0-based enums, or "Name:Val,..." when the values are
# explicit / non-sequential. Handle both so the dropdown maps labels -> real enum ints.
static func parse_enum_hint(hint_string: String) -> Array:
	var entries := []
	var parts := hint_string.split(",", false)
	for i in parts.size():
		var part: String = parts[i]
		var colon := part.find(":")
		if colon != -1:
			entries.append({"name": part.substr(0, colon), "value": int(part.substr(colon + 1))})
		else:
			entries.append({"name": part, "value": i})
	return entries

# Dropdown for an int-backed enum property: shows the names, reports back the enum int. `skip` holds
# members never offered (a retired tombstone, retired_values), unless one is already the value.
static func add_enum_option(container: Node, label_text: String, hint_string: String, current: int, on_change: Callable,
		skip: Array = []) -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = label_text
	var option := OptionButton.new()
	var entries := parse_enum_hint(hint_string).filter(func(e: Dictionary) -> bool:
		return e["value"] == current or not skip.has(e["value"]))
	for i in entries.size():
		option.add_item(entries[i]["name"])
		if entries[i]["value"] == current:
			option.select(i)
	option.item_selected.connect(func(idx): on_change.call(entries[idx]["value"]))
	row.add_child(label)
	row.add_child(option)
	container.add_child(row)

# A scaling blend as four STEAL-TO-BALANCE sliders (#485, dev call 2026-08-25). Drag one up and the
# others give up the difference in proportion; the total is ALWAYS Stats.BLEND_TOTAL, so an invalid
# blend is unrepresentable rather than refused after the fact. That is what makes the dev's rule
# literal -- "STR is at 55? That means STR scaling is 55%" -- instead of a claim the panel has to
# police.
#
# LOWERING a stat that holds everything is REFUSED (the slider snaps back), because the points have
# nowhere to go: the other three are at zero and handing them an even split would author a mix
# nobody asked for. The gesture is always "drag the stat you WANT up", which is also what removes
# the deadlock a total-is-100 guard would otherwise create -- every weapon starts at exactly 100, so
# a rule that refuses to add while the total is full refuses the very first edit.
static func add_blend_sliders(container: Node, blend: Dictionary, on_change: Callable, tooltip := "") -> void:
	var first := container.get_child_count()
	var sliders: Dictionary[Stats.Stat, HSlider] = {}
	var labels: Dictionary[Stats.Stat, Label] = {}
	var guard := [false]   # array so the lambdas share one cell; a bare bool captures by value
	for stat: Stats.Stat in Stats.SCALING_STATS:
		var key := stat
		var row := HBoxContainer.new()
		var name_label := Label.new()
		name_label.text = Stats.Stat.keys()[key]
		name_label.custom_minimum_size = Vector2(48, 0)
		var slider := HSlider.new()
		slider.min_value = 0
		slider.max_value = Stats.BLEND_TOTAL
		slider.step = Stats.BLEND_STEP
		slider.custom_minimum_size = Vector2(180, 0)
		slider.value = blend.get(key, 0)
		var pct := Label.new()
		# The READOUT comes off the dictionary, never off the slider. Godot snaps a Range to its
		# step on assignment (measured: 33 with step 5 reads back 35), so a hand-edited .tres
		# holding an off-grain weight would otherwise be reported as a value its file does not
		# hold -- the "only the FILE shows it" divergence, one widget along. The handle sits at
		# the nearest legal notch; the number tells the truth until the first drag reconciles them.
		pct.text = "%d%%" % int(blend.get(key, 0))
		pct.custom_minimum_size = Vector2(44, 0)
		row.add_child(name_label)
		row.add_child(slider)
		row.add_child(pct)
		container.add_child(row)
		sliders[key] = slider
		labels[key] = pct
		slider.value_changed.connect(func(v: float):
			if guard[0]:
				return
			guard[0] = true
			_rebalance_blend(blend, key, int(v), sliders, labels)
			guard[0] = false
			on_change.call()
		)
	_tip_rows_from(container, first, tooltip)


# Give `moved` the value it was dragged to and spread the remainder across the other three in
# proportion to what they already hold, so the total lands exactly on BLEND_TOTAL. Integer split
# with the leftover handed to the largest fractional parts -- a plain floor loses up to three
# points, which would show as a total of 97 on screen.
static func _rebalance_blend(blend: Dictionary, moved: Stats.Stat, value: int,
		sliders: Dictionary[Stats.Stat, HSlider], labels: Dictionary[Stats.Stat, Label]) -> void:
	var others: Array[Stats.Stat] = []
	var others_total := 0
	for stat: Stats.Stat in Stats.SCALING_STATS:
		if stat == moved:
			continue
		others.append(stat)
		others_total += blend.get(stat, 0)

	var remainder := Stats.BLEND_TOTAL - value
	if others_total == 0 and remainder > 0:
		# Nowhere to put the points -- refuse, and put the slider back where it was.
		sliders[moved].set_value_no_signal(blend.get(moved, 0))
		return

	blend[moved] = value
	# Split in STEPS rather than points, so every share lands on a notch a slider can actually
	# show. BLEND_STEP divides BLEND_TOTAL and Godot snaps `value` to the step before this is
	# called, so the remainder is a whole number of steps by construction.
	var steps := remainder / Stats.BLEND_STEP
	var shares: Array[int] = []
	var fractions: Array[float] = []
	var handed := 0
	for stat: Stats.Stat in others:
		var exact := 0.0 if others_total == 0 else float(blend.get(stat, 0)) * steps / others_total
		var whole := int(floor(exact))
		shares.append(whole)
		fractions.append(exact - whole)
		handed += whole
	# Hand the rounding leftover to the largest fractional parts, biggest first.
	while handed < steps:
		var best := 0
		for i in range(1, fractions.size()):
			if fractions[i] > fractions[best]:
				best = i
		shares[best] += 1
		fractions[best] = -1.0
		handed += 1

	for i in range(others.size()):
		blend[others[i]] = shares[i] * Stats.BLEND_STEP
	# ZERO MEANS ABSENT, add_stat_dict's rule one widget along: a stat contributing nothing is not
	# an entry worth storing, and writing it grows every saved attack four keys wide with stats
	# nobody set. The math cannot tell the difference (a 0 weight adds 0 to the total either way),
	# so only the FILE shows it -- which is how this shipped and was caught by reading a save diff.
	for stat: Stats.Stat in Stats.SCALING_STATS:
		var held: int = blend.get(stat, 0)
		if held == 0:
			blend.erase(stat)
		sliders[stat].set_value_no_signal(held)
		labels[stat].text = "%d%%" % held


# A SPARSE Dictionary[Stats.Stat, int] -- one spinbox per stat, and ZERO MEANS ABSENT: the key is
# erased rather than stored as 0. That is what makes it different from the dense base-stat grids
# the character and unit editors draw; those author what a stat IS, so every key belongs in the
# file. This authors a DELTA, where "no entry" and "+0" are the same fact, and storing both would
# grow a saved .tres a key for every stat nobody touched.
#
# It exists because build_resource_editor draws no dictionary at all -- its match has arms for
# int/float/bool/string/object and nothing else -- so every Dictionary field in the project has
# been silently undrawn (WeaponModData.scaling_change, ArmorData.stat_modifiers).
#
# `exclude` names stats this dictionary may never hold, so the form does not offer what a law refuses
# (gear passes Stats.GEAR_EXCLUDED).
static func add_stat_dict(container: Node, label_text: String, values: Dictionary, tooltip := "", exclude: Array = []) -> void:
	var first := container.get_child_count()
	add_label(container, label_text)
	var grid := GridContainer.new()
	grid.columns = 4
	for stat: Stats.Stat in Stats.STAT_DEFAULTS:
		if exclude.has(stat):
			continue
		var key := stat
		var name_label := Label.new()
		name_label.text = Stats.Stat.keys()[key]
		name_label.custom_minimum_size = Vector2(48, 0)
		var spin := SpinBox.new()
		spin.min_value = -99
		spin.max_value = 99
		spin.value = values.get(key, 0)
		spin.value_changed.connect(func(v: float):
			if int(v) == 0:
				values.erase(key)
			else:
				values[key] = int(v)
		)
		grid.add_child(name_label)
		grid.add_child(spin)
	container.add_child(grid)
	_tip_rows_from(container, first, tooltip)   # pre-wrapped, as property_tip already returns

static func build_resource_editor(container: Node, resource: Resource, rebuild: Callable, skip: Array = []) -> void:
	for prop in resource.get_property_list():
		if prop.name in skip:
			continue
		if not is_exported(prop):
			continue
		_add_property_control(container, resource, prop, rebuild)


# Does get_property_list() report this entry as an authored @export? The one spelling of that
# filter -- build_resource_editor's loop, add_property_row's lookup and the coverage laws in
# tests/dev all have to agree about which fields a form is answerable for.
static func is_exported(prop: Dictionary) -> bool:
	return (prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE) != 0 and (prop.usage & PROPERTY_USAGE_EDITOR) != 0


# ONE field's row, drawn exactly as build_resource_editor draws it, for a form that chooses its own
# order rather than taking the declaration order (#825's sectioned Attack Editor). It is the same
# builder underneath -- factored OUT of that loop rather than written beside it, so the two can
# never disagree about how a bool or an enum is drawn.
#
# Returns the nodes it appended, add_knob_row's convention, so a caller can show or hide the row
# without knowing what shape it is. EMPTY means the resource has no such exported property; the
# section law is what reports that, since drawing code cannot tell a typo from a field this mode
# deliberately leaves to a bespoke control.
static func add_property_row(container: Node, resource: Resource, prop_name: String, rebuild: Callable) -> Array[Node]:
	var prop := exported_property(resource, prop_name)
	if prop.is_empty():
		return []
	var first := container.get_child_count()
	_add_property_control(container, resource, prop, rebuild)
	return _added_since(container, first)


# One exported field's get_property_list() entry, for a form that routes a field by its TYPE before
# drawing it. {} = no such exported field.
static func exported_property(resource: Resource, prop_name: String) -> Dictionary:
	for prop in resource.get_property_list():
		if prop.name == prop_name and is_exported(prop):
			return prop
	return {}


# Hide the rows of every field the resource says does not apply right now, and KEEP them right --
# re-asked on `changed`, the signal every reflective edit already emits through _write (#804).
# `rows` maps a field name to the nodes its control occupies, filled in by whoever drew the form; a
# field the resource names and the form never drew is simply absent, and ignored.
#
# VISIBILITY, NEVER A REBUILD. A form redrawn from a row's own signal frees the node that emitted it
# (#741), so this follows add_cell_grid's caption rule: touch what is already built. Hiding a row
# inside a VBoxContainer reflows the rest for free.
#
# The connection is dropped with the form -- a lambda has no object to auto-disconnect against, so
# it rides the first registered row's tree_exiting, exactly as the grid's caption sync does.
#
# `headings` is the optional second half (#900): `{"nodes": [...], "fields": PackedStringArray}` per
# section whose title should hide when every row under it does, so a heading drawn over nothing goes
# with them. A LIST of entries rather than a node-keyed dictionary, because GDScript hashes an Array
# key BY VALUE -- a fine way to lose a heading the day two of them hold equal spans.
#
# The CALLER decides which headings are eligible; it is the only one that knows what else it drew
# under each. This applies the rule and does not derive it.
static func bind_hidden_fields(resource: Resource, rows: Dictionary, headings: Array[Dictionary] = []) -> void:
	if resource == null or not resource.has_method("hidden_fields"):
		return
	var anchor: Node = null
	for field: String in rows:
		var nodes: Array = rows[field]
		if not nodes.is_empty():
			anchor = nodes[0]
			break
	if anchor == null:
		return
	var apply := func() -> void:
		var hidden: PackedStringArray = resource.call("hidden_fields")
		for field: String in rows:
			var shown := not hidden.has(field)
			for node: Node in rows[field]:
				var control := node as Control
				if control != null:
					control.visible = shown
		for heading: Dictionary in headings:
			var governed: PackedStringArray = heading["fields"]
			var any := false
			for field: String in governed:
				if not hidden.has(field):
					any = true
					break
			for node: Node in heading["nodes"]:
				var control := node as Control
				if control != null:
					control.visible = any
	apply.call()
	resource.changed.connect(apply)
	anchor.tree_exiting.connect(func() -> void:
		if resource.changed.is_connected(apply):
			resource.changed.disconnect(apply))

# The text for one reflectively-drawn field, from the resource's own property_tips() -- which each
# class overrides and merges into its parent's, so WeaponAttackData answers for AttackData's fields
# without restating them. The text lives beside the @export it describes rather than in a table
# here (#473): a tip in this file and the field in another is the pair that drifts, and nothing
# would say so. "" = a resource with no table, or a field with no entry, which draws an untipped
# row exactly as before.
static func property_tip(resource: Resource, prop_name: String) -> String:
	if not resource.has_method("property_tips"):
		return ""
	var tips: Dictionary = resource.call("property_tips")
	if not tips.has(prop_name):
		return ""
	var text: String = tips[prop_name]
	return wrap_tooltip(text)


# The enum members a reflective row must not offer for one field, from the resource's own
# property_retired() table -- property_tip's shape. A tombstone kept in an append-only enum
# (Terrain.RETIRED_STATES) is in the hint string like every live member, so only the resource can
# say it is gone. [] = a resource with no table, which offers every member as before.
static func retired_values(resource: Resource, prop_name: String) -> Array:
	if resource == null or not resource.has_method("property_retired"):
		return []
	return (resource.call("property_retired") as Dictionary).get(prop_name, [])


# Tooltip every control a row just added, add_knob_row's shape -- these builders return void or a
# single row, and Godot's tooltip does not walk up to a parent, so the row is identified by the
# children that appeared rather than by a handle.
static func _tip_rows_from(container: Node, first: int, tip: String) -> void:
	if tip == "":
		return
	for i in range(first, container.get_child_count()):
		apply_tooltip(container.get_child(i), tip)


static func _add_property_control(container: Node, resource: Resource, prop: Dictionary, rebuild: Callable) -> void:
	var value = resource.get(prop.name)
	var label: String = prop.name.capitalize()
	var tip := property_tip(resource, prop.name)
	var first := container.get_child_count()

	# Split out because a nested resource's OWN rows must not inherit this field's tip: apply_tooltip
	# recurses, so tipping the object row after the nested block was built would overwrite every tip
	# inside it with the parent's.
	if prop.type == TYPE_OBJECT:
		if prop.hint == PROPERTY_HINT_RESOURCE_TYPE:
			_add_resource_swapper(container, resource, prop, value, rebuild)
		_tip_rows_from(container, first, tip)
		if value is Resource and value.get_script() != null:
			var indent := MarginContainer.new()
			indent.add_theme_constant_override("margin_left", 16)
			container.add_child(indent)
			var inner := VBoxContainer.new()
			indent.add_child(inner)
			build_resource_editor(inner, value, rebuild)
		return

	match prop.type:
		TYPE_INT:
			if prop.hint == PROPERTY_HINT_ENUM:
				add_enum_option(container, label, prop.hint_string, value, func(v): write(resource, prop.name, v),
						retired_values(resource, prop.name))
			else:
				add_spinbox(container, label, value, func(v): write(resource, prop.name, int(v)))
		TYPE_FLOAT:
			add_spinbox(container, label, value, func(v): write(resource, prop.name, v))
		TYPE_BOOL:
			add_checkbox(container, label, value, func(v): write(resource, prop.name, v))
		TYPE_STRING:
			if prop.hint == PROPERTY_HINT_ENUM:
				add_option(container, label, prop.hint_string.split(","), value, func(s): write(resource, prop.name, s))
			else:
				add_lineedit(container, label, value, func(s): write(resource, prop.name, s))
		TYPE_ARRAY:
			# A centred cell STAMP gets a clickable grid (#804); any other Array[Vector2i] keeps the
			# coordinate row #803 shipped. The RESOURCE says which of its fields is which -- see
			# _is_grid_field. Any other array is still not drawn.
			if _is_cell_array(prop):
				if _is_grid_field(resource, prop.name):
					add_cell_grid(container, label, resource, prop.name)
				else:
					add_lineedit(container, label, cells_to_text(value), func(s): write(resource, prop.name, cells_from_text(s)))
		TYPE_DICTIONARY:
			# An enum -> enum map gets one dropdown per key (#1335, AttackData.gases). Any other
			# dictionary is still not drawn.
			if _is_enum_map(prop):
				add_enum_map(container, label, prop.hint_string,
						func() -> Dictionary: return resource.get(prop.name),
						func(map: Dictionary): write(resource, prop.name, map))
	_tip_rows_from(container, first, tip)


# The one write every reflectively-drawn row goes through (#804), so a panel that must react to a
# field it does not own has ONE signal to listen to. `_adopt` has emitted `changed` since #589 and
# its own comment called it "the hook a panel can redraw off; nothing listens yet" -- the stamp
# grid's anchor caption is the first listener, and it reads `max_range`, three rows above its own.
# A rebuild driven off a row's signal was the alternative and is refused: it frees the SpinBox
# mid-edit, which is #741's trap.
#
# PUBLIC since #825, because the Attack Editor's composite controls (the range toggle, the
# damage/heal/utility choice) write fields no reflective row draws and must land on the same
# signal -- a bespoke control setting the property itself would be a second write door whose edits
# nothing hears.
static func write(resource: Resource, prop_name: String, value: Variant) -> void:
	write_many(resource, {prop_name: value})


# The same door for fields that must land TOGETHER (#1056, a shape's path pair): every value is set
# before `changed` fires once, so no listener reads a half-written pair.
static func write_many(resource: Resource, values: Dictionary) -> void:
	for prop_name: String in values:
		resource.set(prop_name, values[prop_name])
	resource.emit_changed()


# Is this exported Dictionary typed enum -> enum? A typed dictionary reports each half as
# "<TYPE_ id>/<hint id>:<hint string>", the two halves joined by ';' -- the typed array's form twice.
static func _is_enum_map(prop: Dictionary) -> bool:
	var halves: PackedStringArray = String(prop.hint_string).split(";")
	var enum_half := "%d/%d:" % [TYPE_INT, PROPERTY_HINT_ENUM]
	return halves.size() == 2 and halves[0].begins_with(enum_half) and halves[1].begins_with(enum_half)


# An enum -> enum map as a heading and one dropdown per KEY member. The value's first entry (None
# for a Gas.Level) ERASES its key, so the map never stores an entry that says nothing. `read` hands
# back the live map: a write replaces it, so a captured copy would go stale after the first pick.
static func add_enum_map(container: Node, label_text: String, hint_string: String, read: Callable,
		on_change: Callable) -> void:
	var halves := hint_string.split(";")
	var keys := parse_enum_hint(halves[0].substr(halves[0].find(":") + 1))
	var values_hint := halves[1].substr(halves[1].find(":") + 1)
	var off: int = parse_enum_hint(values_hint)[0]["value"]
	var heading := Label.new()
	heading.text = label_text
	container.add_child(heading)
	var current: Dictionary = read.call()
	for entry: Dictionary in keys:
		var key: int = entry["value"]
		add_enum_option(container, "  " + String(entry["name"]), values_hint, int(current.get(key, off)),
				func(picked: int):
					var map: Dictionary = (read.call() as Dictionary).duplicate()
					if picked == off:
						map.erase(key)
					else:
						map[key] = picked
					on_change.call(map))


# Is this exported Array typed Array[<enum>]? Its element arrives as "<TYPE_INT>/<PROPERTY_HINT_ENUM>:
# <names>" -- the typed-array sharp edge below, so the prefix is the test, never a class name.
static func is_enum_array(prop: Dictionary) -> bool:
	return prop.type == TYPE_ARRAY and String(prop.hint_string).begins_with(_enum_prefix())


# Is this exported Dictionary typed enum -> int? An int value half is "<TYPE_INT>:" with no hint.
static func is_enum_number_map(prop: Dictionary) -> bool:
	var halves: PackedStringArray = String(prop.hint_string).split(";")
	return prop.type == TYPE_DICTIONARY and halves.size() == 2 and halves[0].begins_with(_enum_prefix()) \
			and halves[1] == "%d:" % TYPE_INT


static func _enum_prefix() -> String:
	return "%d/%d:" % [TYPE_INT, PROPERTY_HINT_ENUM]


# The {name, value} members of a typed hint's enum half ("2/2:None:0,Wet:1" -> None, Wet).
static func _typed_enum_members(typed_hint: String) -> Array:
	return parse_enum_hint(typed_hint.substr(typed_hint.find(":") + 1))


# What a SET of this enum may be offered: never None (a set holding "nothing" says nothing) and never
# a member `skip` names (retired_values), unless `held` already holds it -- a row never hides what a
# file stores.
static func _offered(members: Array, skip: Array, held: Callable) -> Array:
	return members.filter(func(e: Dictionary) -> bool:
		return held.call(e["value"]) or (e["name"] != "None" and not skip.has(e["value"])))


# An Array[<enum>] as one tick per member (#1532), e.g. the states a reaction adds. A tick writes a
# FRESH copy of the live array -- duplicate() keeps it typed -- in the ENUM's order whatever order the
# ticks were clicked in, so one set always saves the same way. `read` hands back the live array: a
# write replaces it, so a captured copy would go stale after the first tick.
static func add_enum_ticks(container: Node, label_text: String, hint_string: String, read: Callable,
		on_change: Callable, skip: Array = []) -> HBoxContainer:
	var members := _typed_enum_members(hint_string)
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = label_text
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(label)
	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(flow)
	var held: Array = read.call()
	for entry: Dictionary in _offered(members, skip, func(v: int) -> bool: return held.has(v)):
		var value: int = entry["value"]
		var tick := CheckBox.new()
		tick.text = entry["name"]
		tick.button_pressed = held.has(value)
		tick.toggled.connect(func(on: bool) -> void:
			var was: Array = read.call()
			var now: Array = was.duplicate()
			now.clear()
			for member: Dictionary in members:
				var v: int = member["value"]
				if (on if v == value else was.has(v)):
					now.append(v)
			on_change.call(now))
		flow.add_child(tick)
	container.add_child(row)
	return row


# An enum -> int map (#1532), e.g. how many turns each added state lasts: one `Name [n unit] x` entry per
# HELD key, then a dropdown that adds one (at 1) and a dim note saying what an unlisted key means.
# A spin edit writes in place; adding or removing a key redraws the entries DEFERRED, because the
# control that asked is part of what the redraw replaces (#741's trap). `read` hands back the live map.
static func add_enum_number_map(container: Node, label_text: String, hint_string: String, read: Callable,
		on_change: Callable, skip: Array = [], unit := "", add_text := "+ add", note := "") -> HBoxContainer:
	var members := _typed_enum_members(hint_string.split(";")[0])
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = label_text
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(label)
	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(flow)
	var held_box := HFlowContainer.new()
	flow.add_child(held_box)
	var add := OptionButton.new()
	flow.add_child(add)
	if note != "":
		var dim := Label.new()
		dim.text = note
		dim.add_theme_color_override("font_color", Color(0.75, 0.75, 0.75, 1))
		dim.mouse_filter = Control.MOUSE_FILTER_PASS
		flow.add_child(dim)
	var redraw := func(self_ref: Callable) -> void:
		if not is_instance_valid(held_box):
			return
		for child in held_box.get_children():
			held_box.remove_child(child)
			child.queue_free()
		var map: Dictionary = read.call()
		for member: Dictionary in members:
			var key: int = member["value"]
			if not map.has(key):
				continue
			var entry := HBoxContainer.new()
			var name_label := Label.new()
			name_label.text = "   " + String(member["name"])
			name_label.mouse_filter = Control.MOUSE_FILTER_PASS
			entry.add_child(name_label)
			var spin := SpinBox.new()
			spin.min_value = 1
			spin.max_value = 99
			spin.step = 1
			spin.suffix = unit
			spin.value = int(map[key])
			spin.value_changed.connect(func(v: float) -> void:
				var now: Dictionary = (read.call() as Dictionary).duplicate()
				now[key] = int(v)
				on_change.call(now))
			entry.add_child(spin)
			var drop := Button.new()
			drop.text = "x"
			drop.flat = true
			drop.pressed.connect(func() -> void:
				var now: Dictionary = (read.call() as Dictionary).duplicate()
				now.erase(key)
				on_change.call(now)
				self_ref.call_deferred(self_ref))
			entry.add_child(drop)
			held_box.add_child(entry)
		add.clear()
		add.add_item(add_text)
		var addable: Array[int] = []
		for member: Dictionary in _offered(members, skip, func(_v: int) -> bool: return false):
			if not map.has(member["value"]):
				add.add_item(member["name"])
				addable.append(member["value"])
		add.select(0)
		add.set_meta(&"addable", addable)
		if row.tooltip_text != "":
			apply_tooltip(held_box, row.tooltip_text)
	add.item_selected.connect(func(index: int) -> void:
		var addable: Array = add.get_meta(&"addable", [])
		if index < 1 or index > addable.size():
			return
		var now: Dictionary = (read.call() as Dictionary).duplicate()
		now[addable[index - 1]] = 1
		on_change.call(now)
		redraw.call_deferred(redraw))
	redraw.call(redraw)
	container.add_child(row)
	return row


# Is this exported Array an Array[Vector2i]?
#
# **get_property_list reports a typed array's ELEMENT as "<TYPE_ id>:", never as a class name** --
# an Array[Vector2i] comes back "6:", 6 being TYPE_VECTOR2I, with the trailing half carrying the
# element's own hint. #803 compared that against the literal "Vector2i" and therefore matched
# NOTHING: the stamp's coordinate row never drew in the running Attack Editor at all, and the
# stamp was authorable only through Godot's own inspector. Nothing caught it because the tips law
# checks the property TABLE and the live-sync suite drives a scalar -- no case asked whether the
# row existed. That is the "test the wire" law, and #804's grid cases are what now ask it.
static func _is_cell_array(prop: Dictionary) -> bool:
	var hint: String = prop.hint_string
	return hint.get_slice(":", 0) == str(TYPE_VECTOR2I)

# "x,y x,y ...": one pair per cell, whitespace or ';' between pairs, parens tolerated.
static func cells_to_text(cells: Array) -> String:
	var parts: PackedStringArray = []
	for c in cells:
		parts.append("%d,%d" % [c.x, c.y])
	return " ".join(parts)

# A half-typed pair is skipped rather than refused: the row applies on every keystroke, and the
# cell arrives once its second number does.
static func cells_from_text(text: String) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for token in text.replace(";", " ").replace("(", " ").replace(")", " ").split(" ", false):
		var xy := token.split(",")
		if xy.size() != 2 or not xy[0].is_valid_int() or not xy[1].is_valid_int():
			continue
		out.append(Vector2i(int(xy[0]), int(xy[1])))
	return out


# ==============================================================================
#  The cell-stamp grid (#804)
# ==============================================================================

const GRID_CELL_PX := 26
const GRID_MIN_SPAN := 5     # odd, and always leaves one clickable ring around the centre
const GRID_MAX_SPAN := 15
const GRID_STEP := 2         # odd sizes only: a stamp grid must have a centre

const CELL_EMPTY := Color("1b1d22")
const CELL_EMPTY_HOVER := Color("2a2d34")
const CELL_FILLED := Color("4a7fbd")
const CELL_FILLED_HOVER := Color("5b90ce")
const CELL_EDGE := Color("3a3d45")
const CELL_FILLED_EDGE := Color("649ada")
const CELL_CENTRE_EDGE := Color("8b909c")
const CELL_OFFSET_META := &"cell_offset"
const STAMP_TIP_META := &"stamp_tip"

# Which kind of shape the grid is drawing (#1056, #1079): painted tiles, or paths. PATHS exists only
# when the caller names the path fields.
enum GridMode { STAMP, PATHS }


# Does this resource call this field a CENTRED stamp -- offsets around 0,0 (#804)? Asked of the
# resource rather than inferred from Array[Vector2i], because ScenarioUnitEntry.watch_cells is that
# type too and holds ABSOLUTE board cells: a grid centred on 0,0 would be a lie about it. Nothing
# draws that entry reflectively today, and this is what keeps it that way by construction.
# property_tips()'s exact shape -- a static the class declares beside its own @export.
static func _is_grid_field(resource: Resource, prop_name: String) -> bool:
	if not resource.has_method("grid_fields"):
		return false
	var fields: PackedStringArray = resource.call("grid_fields")
	return fields.has(prop_name)


# The sentence under the grid, answered by a RESOURCE: the widget knows how to draw a centred grid,
# and only the content knows what its own centre means. "" if it does not say.
#
# Not necessarily the resource holding the FIELD, which is why add_cell_grid takes a caption source
# (#808): what a stamp's centre means is the ANCHOR rule, and the anchor is derived from the RANGE.
# Since the range moved onto AttackData and the stamp into a shared AttackShape, the shape cannot
# answer for its own grid -- the attack firing it can, and does.
static func _grid_caption(resource: Resource, prop_name: String) -> String:
	if resource == null or not resource.has_method("grid_caption"):
		return ""
	return str(resource.call("grid_caption", prop_name))


# What the arrow over the grid points at, from the same source and for the same reason (#818):
# an anchored shape does not turn, so "forward" is the wrong word for it. ASCII on purpose (see
# add_cell_grid), and the default is what every grid said before a resource had an opinion.
const GRID_UP_DEFAULT := "^ forward"

static func _grid_up_label(resource: Resource, prop_name: String) -> String:
	if resource == null or not resource.has_method("grid_up_label"):
		return GRID_UP_DEFAULT
	return str(resource.call("grid_up_label", prop_name))


static func _cells_of(resource: Resource, prop_name: String) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	cells.assign(resource.get(prop_name))
	return cells


# The smallest odd span that shows every authored cell, floored so there is always a ring to click
# into and capped so no stamp can demand a grid wider than the panel.
static func _stamp_span(cells: Array[Vector2i]) -> int:
	var reach := 0
	for c in cells:
		reach = maxi(reach, maxi(absi(c.x), absi(c.y)))
	return clampi(reach * 2 + 1, GRID_MIN_SPAN, GRID_MAX_SPAN)


# The clickable stamp grid: an odd-sized board of toggle cells around a marked centre, UP forward.
#
# The grid SIZE is the widget's own view and is never stored (dev ruling, 2026-09-06: "the size of
# the widget I'm authoring in, nothing else") -- derived from the shape's own extent, grown by the
# stepper, re-derived whenever the form is rebuilt. It rides a Dictionary rather than a captured
# int because **a GDScript lambda captures by VALUE**: assigning to a captured local would move a
# copy the next press cannot see.
#
# The coordinate line #803 shipped SURVIVES underneath, so a shape can still be copied between
# attacks -- two RENDERS of one store, both writing through _write, never two stores. Setting
# `text` in code does not emit `text_changed`, which is what keeps the two from looping.
#
# NOTHING here rebuilds the form. A cell restyles itself in place; the stepper and the line rebuild
# only the cells, and neither is a cell. That is #741's rule -- a redraw run inside a row's own
# signal tries to free the node that emitted it -- and it is why no path needs a deferral.
#
# PATHS (#1056, #1079): naming a shape's two path fields makes the toggle the shape's KIND -- painted
# tiles OR paths, never both. A path shape lights exactly the tiles its paths visit, a click APPENDS
# to the selected path in click order (never the stamp's reading order), and a PathArrows layer
# draws each path over the grid. Switching kind clears the other kind behind a confirm, and the
# Cells line is a Stamp-mode control, since a path shape has no painted tiles to type.
static func add_cell_grid(container: Node, label_text: String, resource: Resource, prop_name: String,
		caption_source: Resource = null, path_cells_prop := "", path_lengths_prop := "") -> void:
	add_label(container, label_text)
	var captioner: Resource = caption_source if caption_source != null else resource
	var nothing := func() -> void:
		pass
	var state := {
		"mode": GridMode.STAMP,
		"path": 0,
		"stamp_prop": prop_name,
		"cells_prop": path_cells_prop,
		"lengths_prop": path_lengths_prop,
		"relabel": nothing,
		"sync_paths": nothing,
		"arrows": null,
	}
	if _has_path_fields(state) and not _paths_of(resource, state).is_empty():
		state["mode"] = GridMode.PATHS
	state["span"] = _stamp_span(_covered(resource, state))

	var stepper := HBoxContainer.new()
	var minus := Button.new()
	minus.text = "-"
	var size_label := Label.new()
	var plus := Button.new()
	plus.text = "+"
	stepper.add_child(minus)
	stepper.add_child(size_label)
	stepper.add_child(plus)
	container.add_child(stepper)

	if _has_path_fields(state):
		_add_path_controls(container, resource, state)

	# ASCII on purpose: the dev window runs Godot's default theme font, and a missing arrow glyph
	# would draw as a box in the one place the direction has to be unambiguous.
	var forward := Label.new()
	forward.text = _grid_up_label(captioner, prop_name)
	container.add_child(forward)

	# With path fields the grid shares one rect with its arrow layer, so the arrows are placed off the
	# cells' own positions and can never drift from them.
	var grid := GridContainer.new()
	if _has_path_fields(state):
		var stack := MarginContainer.new()
		container.add_child(stack)
		stack.add_child(grid)
		var arrows := PathArrows.new()
		arrows.grid = grid
		stack.add_child(arrows)
		state["arrows"] = arrows
	else:
		container.add_child(grid)

	var caption := Label.new()
	caption.text = _grid_caption(captioner, prop_name)
	container.add_child(caption)

	# The redraw rides the same Dictionary, which is what lets the coordinate line's handler reach a
	# Callable defined after it -- the lookup happens at call time, where capturing it would not.
	var line := add_lineedit(container, "Cells", cells_to_text(_cells_of(resource, prop_name)),
		func(s: String) -> void:
			var typed := cells_from_text(s)
			write(resource, prop_name, typed)
			# GROW only. A stamp mid-edit is briefly smaller than what is being typed, and
			# re-deriving would collapse the grid and re-expand it on the next keystroke.
			state["span"] = maxi(int(state["span"]), _stamp_span(typed))
			state["redraw"].call())
	var edit: LineEdit = line.get_child(1) as LineEdit
	state["line"] = line

	state["relabel"] = func() -> void:
		_relabel_cells(grid, resource, state, line)

	state["redraw"] = func() -> void:
		var span: int = state["span"]
		size_label.text = "%d x %d" % [span, span]
		minus.disabled = span - GRID_STEP < _stamp_span(_covered(resource, state))
		plus.disabled = span >= GRID_MAX_SPAN
		_fill_cell_grid(grid, resource, prop_name, span, edit, state)
		state["relabel"].call()

	minus.pressed.connect(func() -> void:
		state["span"] = maxi(GRID_MIN_SPAN, int(state["span"]) - GRID_STEP)
		state["redraw"].call())
	plus.pressed.connect(func() -> void:
		state["span"] = mini(GRID_MAX_SPAN, int(state["span"]) + GRID_STEP)
		state["redraw"].call())

	# The caption follows the anchor live, off the write hook rather than a poll or a rebuild. The
	# connection is dropped with the label: a lambda has no object to auto-disconnect against, so a
	# rebuilt form would otherwise leave it firing into a freed node.
	#
	# THE ARROW RIDES THE SAME SYNC, and must (#818): both say what the range means, so a caret left
	# on the build-time answer reads "^ forward" over a caption saying the shape never turns, the
	# instant the range spinbox moves off 0. Two renders of one fact, one of them stale -- #308's
	# shape, at the size of a label.
	if caption.text != "":
		var sync := func() -> void:
			caption.text = _grid_caption(captioner, prop_name)
			forward.text = _grid_up_label(captioner, prop_name)
		captioner.changed.connect(sync)
		caption.tree_exiting.connect(func() -> void:
			if captioner.changed.is_connected(sync):
				captioner.changed.disconnect(sync))

	state["redraw"].call()
	state["sync_paths"].call()


# The mode row and the path row (#1056, #1079), built only when the caller names the path fields.
# Neither is ever rebuilt: the picker's items are refilled in place, so no control here is freed by
# its own signal (#741).
#
# The mode toggle is the shape's KIND. Leaving a kind that holds anything asks first, and the toggle
# stays where it was until Yes -- No leaves the shape exactly as it was.
static func _add_path_controls(container: Node, resource: Resource, state: Dictionary) -> void:
	var modes := HBoxContainer.new()
	var group := ButtonGroup.new()
	var stamp_mode := Button.new()
	stamp_mode.text = "Stamp"
	var paths_mode := Button.new()
	paths_mode.text = "Paths"
	for button: Button in [stamp_mode, paths_mode]:
		button.toggle_mode = true
		button.button_group = group
		modes.add_child(button)
	(paths_mode if state["mode"] == GridMode.PATHS else stamp_mode).button_pressed = true
	container.add_child(modes)

	var row := HBoxContainer.new()
	var picker := OptionButton.new()
	var add := Button.new()
	add.text = "+ New path"
	var undo := Button.new()
	undo.text = "Undo step"
	var drop := Button.new()
	drop.text = "Delete path"
	for control: Control in [picker, add, undo, drop]:
		row.add_child(control)
	container.add_child(row)

	# Tipped and then marked, in that order: apply_tooltip stops at a marked node, and the shape row
	# the Attack Editor tips afterwards would otherwise paint its own text over these.
	var tip := property_tip(resource, state["cells_prop"])
	for control: Control in [modes, row]:
		apply_tooltip(control, tip)
		control.set_meta(OWN_TIP_META, true)

	state["sync_paths"] = func() -> void:
		var count := _paths_of(resource, state).size()
		var selected := clampi(int(state["path"]), 0, count)
		state["path"] = selected
		picker.clear()
		for i in count:
			picker.add_icon_item(PathArrows.swatch(i), "Path %d" % (i + 1))
		if selected == count:
			picker.add_icon_item(PathArrows.swatch(count), "Path %d (new)" % (count + 1))
		picker.select(selected)
		var pending := selected == count
		add.disabled = pending
		undo.disabled = pending
		drop.disabled = pending
		row.visible = state["mode"] == GridMode.PATHS

	var refresh := func() -> void:
		state["relabel"].call()
		state["sync_paths"].call()

	# The toggle as the data says it is, without emitting: a ButtonGroup does not unpress a sibling
	# for set_pressed_no_signal, so both buttons are set.
	var show_mode := func(mode: GridMode) -> void:
		stamp_mode.set_pressed_no_signal(mode == GridMode.STAMP)
		paths_mode.set_pressed_no_signal(mode == GridMode.PATHS)

	var become := func(mode: GridMode, cleared: Dictionary) -> void:
		if not cleared.is_empty():
			write_many(resource, cleared)
		state["mode"] = mode
		state["path"] = 0
		show_mode.call(mode)
		var edit := (state["line"] as Node).get_child(1) as LineEdit
		edit.text = cells_to_text(_cells_of(resource, state["stamp_prop"]))
		refresh.call()

	paths_mode.toggled.connect(func(on: bool) -> void:
		if not on or state["mode"] == GridMode.PATHS:
			return
		var painted := _cells_of(resource, state["stamp_prop"])
		if painted.is_empty():
			become.call(GridMode.PATHS, {})
			return
		show_mode.call(GridMode.STAMP)
		confirm(modes, "Switch this shape to Paths? Its %d painted tile%s will be cleared. A path shape's tiles are the ones its paths visit." % [painted.size(), "" if painted.size() == 1 else "s"],
			func() -> void:
				become.call(GridMode.PATHS, {state["stamp_prop"]: [] as Array[Vector2i]})))
	stamp_mode.toggled.connect(func(on: bool) -> void:
		if not on or state["mode"] == GridMode.STAMP:
			return
		var count := _paths_of(resource, state).size()
		if count == 0:
			become.call(GridMode.STAMP, {})
			return
		show_mode.call(GridMode.PATHS)
		confirm(modes, "Switch this shape to Stamp? Its %d path%s will be cleared, and the shape will start empty." % [count, "" if count == 1 else "s"],
			func() -> void:
				become.call(GridMode.STAMP, {
					state["cells_prop"]: [] as Array[Vector2i],
					state["lengths_prop"]: [] as Array[int],
				})))
	picker.item_selected.connect(func(index: int) -> void:
		state["path"] = index
		refresh.call())
	add.pressed.connect(func() -> void:
		state["path"] = _paths_of(resource, state).size()
		refresh.call())
	undo.pressed.connect(func() -> void:
		var paths := _paths_of(resource, state)
		var index := int(state["path"])
		if index >= paths.size():
			return
		var path: Array[Vector2i] = []
		path.assign(paths[index])
		path.pop_back()
		if path.is_empty():
			paths.remove_at(index)
		else:
			paths[index] = path
		_write_paths(resource, state, paths)
		refresh.call())
	drop.pressed.connect(func() -> void:
		var paths := _paths_of(resource, state)
		var index := int(state["path"])
		if index >= paths.size():
			return
		paths.remove_at(index)
		_write_paths(resource, state, paths)
		refresh.call())


static func _has_path_fields(state: Dictionary) -> bool:
	return state["cells_prop"] != "" and state["lengths_prop"] != ""


static func _paths_of(resource: Resource, state: Dictionary) -> Array[Array]:
	var cells: Array[Vector2i] = []
	cells.assign(resource.get(state["cells_prop"]))
	var lengths: Array[int] = []
	lengths.assign(resource.get(state["lengths_prop"]))
	return AttackShape.split_paths(cells, lengths)


# The tiles the grid lights: AttackShape's own answer, asked through the field names this widget
# was handed.
static func _covered(resource: Resource, state: Dictionary) -> Array[Vector2i]:
	var stamp := _cells_of(resource, state["stamp_prop"])
	if not _has_path_fields(state):
		return stamp
	var lengths: Array[int] = []
	lengths.assign(resource.get(state["lengths_prop"]))
	return AttackShape.tiles_of(stamp, _cells_of(resource, state["cells_prop"]), lengths)


# The path pair, set together and announced ONCE: a listener hearing the cells before the lengths
# would read a pair that disagrees.
#
# NEW arrays, never the ones already on the resource, and that is load-bearing: a LibraryField copy
# is a shallow duplicate whose Array fields are the library file's OWN objects. Measured (#1056):
# clearing and refilling them in place reached the shared shape before Update.
static func _write_paths(resource: Resource, state: Dictionary, paths: Array[Array]) -> void:
	write_many(resource, {
		state["cells_prop"]: AttackShape.joined_cells(paths),
		state["lengths_prop"]: AttackShape.joined_lengths(paths),
	})


# A Stamp-mode click: the tile joins or leaves the stamp, stored in reading order so the .tres it
# saves into stays stable rather than following whatever order the cells were clicked in. The STAMP's
# rule, and only the stamp's -- a path keeps its click order.
static func _toggle_stamp_cell(resource: Resource, state: Dictionary, offset: Vector2i, on: bool) -> void:
	var stamp_prop: String = state["stamp_prop"]
	var next: Array[Vector2i] = []
	for c in _cells_of(resource, stamp_prop):
		if c != offset:
			next.append(c)
	if on:
		next.append(offset)
	next.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.y < b.y if a.y != b.y else a.x < b.x)
	write(resource, stamp_prop, next)


# A Paths-mode click: the tile joins the end of the selected path -- or starts one, when the
# selection is the pending "(new)" row. The tile the path just visited is refused (dev, 2026-09-22:
# "it does not make sense to visit the same tile twice in a row"); any earlier one may come again.
static func _append_visit(resource: Resource, state: Dictionary, offset: Vector2i) -> void:
	var paths := _paths_of(resource, state)
	var index := int(state["path"])
	if index < paths.size():
		var current: Array = paths[index]
		if not current.is_empty() and current[-1] == offset:
			return
	if index >= paths.size():
		paths.append([] as Array[Vector2i])
		index = paths.size() - 1
		state["path"] = index
	var path: Array[Vector2i] = []
	path.assign(paths[index])
	path.append(offset)
	paths[index] = path
	_write_paths(resource, state, paths)


# One toggle button per cell of the span, row-major from the FORWARD row (-y) down. Rebuilt whole
# by the stepper and the coordinate line; a click never comes through here.
static func _fill_cell_grid(grid: GridContainer, resource: Resource, prop_name: String, span: int, line: LineEdit, state: Dictionary) -> void:
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	grid.columns = span
	grid.add_theme_constant_override("h_separation", 2)
	grid.add_theme_constant_override("v_separation", 2)
	var half := (span - 1) / 2
	for y in range(-half, half + 1):
		for x in range(-half, half + 1):
			grid.add_child(_cell_button(Vector2i(x, y), resource, prop_name, line, state))


static func _cell_button(offset: Vector2i, resource: Resource, prop_name: String, line: LineEdit, state: Dictionary) -> Button:
	var cell := Button.new()
	cell.toggle_mode = true
	cell.set_meta(CELL_OFFSET_META, offset)
	# Out of the focus chain: a 15x15 grid is 225 stops between two spinboxes, and a stamp is a
	# mouse gesture.
	cell.focus_mode = Control.FOCUS_NONE
	cell.custom_minimum_size = Vector2(GRID_CELL_PX, GRID_CELL_PX)
	cell.toggled.connect(func(on: bool) -> void:
		if state["mode"] == GridMode.PATHS:
			_append_visit(resource, state, offset)
		else:
			_toggle_stamp_cell(resource, state, offset, on)
		state["relabel"].call()
		state["sync_paths"].call()
		line.text = cells_to_text(_cells_of(resource, prop_name)))
	return cell


# Every cell restyled from the resource, in place, and the arrow layer handed what to draw. A cell is
# lit when it is one of the shape's tiles -- the stamp's, or on a path shape the paths' -- and in Paths
# mode its tooltip names every visit; Stamp mode gets the cell's own tooltip back.
static func _relabel_cells(grid: GridContainer, resource: Resource, state: Dictionary, line_row: Control) -> void:
	var covered := _covered(resource, state)
	var has_paths := _has_path_fields(state)
	var paths: Array[Array] = _paths_of(resource, state) if has_paths else ([] as Array[Array])
	var showing_paths: bool = has_paths and state["mode"] == GridMode.PATHS
	for child in grid.get_children():
		var cell := child as Button
		var offset: Vector2i = cell.get_meta(CELL_OFFSET_META)
		var lit := covered.has(offset)
		cell.set_pressed_no_signal(lit)
		if showing_paths:
			var visits := PackedStringArray()
			for p in paths.size():
				var hits := PackedStringArray()
				var path: Array = paths[p]
				for i in path.size():
					if path[i] == offset:
						hits.append(str(i + 1))
				if not hits.is_empty():
					visits.append("Path %d: step %s" % [p + 1, ", ".join(hits)])
			if not cell.has_meta(STAMP_TIP_META):
				cell.set_meta(STAMP_TIP_META, cell.tooltip_text)
			cell.tooltip_text = "\n".join(visits) if not visits.is_empty() else "No path visits this tile."
		elif cell.has_meta(STAMP_TIP_META):
			cell.tooltip_text = cell.get_meta(STAMP_TIP_META)
			cell.remove_meta(STAMP_TIP_META)
		_style_cell(cell, lit, offset == Vector2i.ZERO)
	if has_paths:
		line_row.visible = not showing_paths
	var arrows := state["arrows"] as PathArrows
	if arrows != null:
		arrows.show_paths(paths, int(state["path"]), showing_paths)


# Every state is painted explicitly rather than leaning on the theme's pressed look: a stamp cell
# has to read as filled or empty at a glance, and the CENTRE has to read as the centre in both.
static func _style_cell(cell: Button, filled: bool, centre: bool) -> void:
	var edge := CELL_CENTRE_EDGE if centre else (CELL_FILLED_EDGE if filled else CELL_EDGE)
	var width := 2 if centre else 1
	var base := CELL_FILLED if filled else CELL_EMPTY
	var hover := CELL_FILLED_HOVER if filled else CELL_EMPTY_HOVER
	cell.add_theme_stylebox_override("normal", _cell_box(base, edge, width))
	cell.add_theme_stylebox_override("pressed", _cell_box(base, edge, width))
	cell.add_theme_stylebox_override("hover", _cell_box(hover, edge, width))
	cell.add_theme_stylebox_override("hover_pressed", _cell_box(hover, edge, width))


static func _cell_box(fill: Color, edge: Color, width: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(width)
	box.set_corner_radius_all(2)
	return box

# The picker's "no resource" row -- ItemEditorTool spells the same idea NO_MAIN_KEY for its own
# bespoke picker, and the reason is identical: a field with nothing in it is a state the control
# must be able to both SHOW and SET.
const NO_RESOURCE_KEY := "(none)"

static func _add_resource_swapper(container: Node, resource: Resource, prop: Dictionary, value: Resource, rebuild: Callable) -> void:
	var base_type: String = prop.hint_string
	var candidates := []
	for entry in ProjectSettings.get_global_class_list():
		if entry["base"] == base_type:
			candidates.append(entry)
	# A type with no subclasses is still a type a null field needs to be GIVEN (#803: AttackPattern
	# became the one concrete pattern, and a new attack had no way to get one). Offered only when
	# nothing extends it, so a picker over a family never lists the family's own base.
	if candidates.is_empty():
		for entry in ProjectSettings.get_global_class_list():
			if entry["class"] == base_type:
				candidates.append(entry)
	if candidates.is_empty():
		return
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = prop.name.capitalize()
	var option := OptionButton.new()
	var current_class := ""
	if value != null and value.get_script() != null:
		current_class = value.get_script().get_global_name()
	# (none) is a REAL row, not decoration: a field with no resource is a legitimate authored state
	# (a pattern-less attack reaches bare adjacency, which AttackLint deliberately passes), so the
	# picker has to be able to express it -- ItemEditorTool's NO_MAIN_KEY, for the same reason.
	# Without it a single-candidate field was a DEAD END: add_item auto-selects the first row, so a
	# null value DISPLAYED as set, and re-picking the row already showing emits nothing, leaving no
	# click anywhere in the control that could assign the resource. Found in play (#804 follow-up).
	# (none) IS ROW ZERO, and that ordering is load-bearing rather than cosmetic: add_item silently
	# selects the first row it is given, so putting the empty state first is exactly what makes the
	# control's own auto-selection tell the truth about a null field. Reorder these two lines and
	# the picker goes back to claiming a class is set on a field that has none. An explicit
	# select(0) sat here and was DEAD -- a mutant deleting it changed nothing, which is what named
	# the ordering as the mechanism.
	option.add_item(NO_RESOURCE_KEY)
	for entry in candidates:
		option.add_item(entry["class"])
	for i in candidates.size():
		if candidates[i]["class"] == current_class:
			option.select(i + 1)
	option.item_selected.connect(func(idx):
		resource.set(prop.name, null if idx == 0 else load(candidates[idx - 1]["path"]).new())
		rebuild.call()
	)
	row.add_child(label)
	row.add_child(option)
	container.add_child(row)

static func selected_name(dropdown: OptionButton) -> String:
	if dropdown.selected < 0:
		return ""
	return dropdown.get_item_text(dropdown.selected)

# Update only fires at the LOADED file (dev call 2026-08-11, after an Update aimed at an unloaded
# scenario destroyed it): the tool passes the reason it is blocked, "" = allowed. The tooltip
# carries the reason, so the greyed button and the refused press cannot disagree (#166 shape).
static func refresh_update_button(button: Button, target: String, noun: String, block_reason := "") -> void:
	button.disabled = target == "" or block_reason != ""
	if target == "":
		button.tooltip_text = "Pick a saved %s to overwrite" % noun
	elif block_reason != "":
		button.tooltip_text = block_reason
	else:
		button.tooltip_text = "Overwrite %s" % target

# The unsaved marker (#389), twin of the confirm convention above: a save button says whether there
# is anything to do, as well as asking before it does it. Deliberately NEVER disables -- Save As
# stays legitimate on a clean panel (forking a new mood off an unchanged one), and a disabled Save
# would bury the precise "nothing has moved" answer its handler already gives. It lives here so the
# marker's SPELLING is one thing: three panels each appending their own suffix is how one of them
# ends up saying "(unsaved)".
static func mark_unsaved(button: Button, base_text: String, dirty: bool) -> void:
	button.text = base_text + (" *" if dirty else "")

# Reset-to-saved's half of the marker (#1376), called beside every live page's mark_unsaved so the two
# cannot disagree. Unlike the Save it sits by, it DOES grey out: a clean page has nothing to put back.
static func offer_reset(button: Button, dirty: bool) -> void:
	button.disabled = not dirty

# Delete asks first -- every dev Delete rides confirm_delete (dev call 2026-08-11); the tooltip
# still names the victim.
static func refresh_delete_button(button: Button, target: String, noun: String) -> void:
	button.disabled = target == ""
	if target == "":
		button.tooltip_text = "Pick a saved %s to delete" % noun
	else:
		button.tooltip_text = "Delete %s" % target

# The Yes/No gate destructive dev buttons ride. One-shot ConfirmationDialog transient to the
# dev window; frees itself on either answer. Swap the mechanism here if the OS dialog feels wrong.
static func confirm(host: Control, message: String, on_confirm: Callable) -> ConfirmationDialog:
	var dialog := ConfirmationDialog.new()
	dialog.title = "Are you sure?"
	dialog.dialog_text = message
	dialog.ok_button_text = "Yes"
	dialog.cancel_button_text = "No"
	dialog.confirmed.connect(on_confirm)
	dialog.visibility_changed.connect(func():
		if not dialog.visible:
			dialog.queue_free())
	host.add_child(dialog)
	dialog.popup_centered()
	return dialog

# Every dev Delete rides this (dev call 2026-08-11).
static func confirm_delete(host: Control, victim: String, on_confirm: Callable) -> ConfirmationDialog:
	return confirm(host, "Delete %s? This cannot be undone." % victim, on_confirm)

# Every dev save that OVERWRITES rides this or confirm() directly (#380's convention, dev:
# "anything that can overwrite settings should" ask) -- every tool's Update, plus the Game tab's
# source save and the Tiles tab's tileset save, whose messages are their own shape. Save As is
# the one save that never confirms, because refuse_existing_file makes it structurally unable to
# overwrite. First worn by the Scenario tool's Update (dev call 2026-08-12, after a mis-aimed
# Update destroyed a level the load-gate could not protect -- it WAS the loaded file).
static func confirm_overwrite(host: Control, victim: String, replacement: String,
		on_confirm: Callable) -> ConfirmationDialog:
	return confirm(host, "Overwrite %s with %s? The saved version is lost." % [victim, replacement],
		on_confirm)

# Filenames illegal on Windows -- refuse rather than sanitize (a silently renamed file is the same
# surprise one step later, and every catalog keys on the exact name). '/' is a separate question
# from the caller (#168): it's a real path separator Godot honors everywhere, and the item/attack
# catalogs scan their save folders FLAT (ResourceDir), so a '/' there wouldn't fail -- it would
# silently land the file in a subfolder no scan ever looks in. Scenarios are the opposite:
# ScenarioManager._collect_scenarios recurses, and Scenarios/fixtures/-style names are a real,
# working feature -- allow_slash is how a scenario name opts out of the ban the other two need.
const ILLEGAL_NAME_CHARS := ["\\", ":", "*", "?", "\"", "<", ">", "|"]

static func refuse_illegal_name(name: String, noun: String, status_label: Label = null, allow_slash := false) -> bool:
	var banned := ILLEGAL_NAME_CHARS.duplicate()
	if not allow_slash:
		banned.append("/")
	for c in banned:
		if name.contains(c):
			var msg := "%s names can't contain '%s'" % [noun.capitalize(), c]
			push_warning(msg)
			if status_label != null:
				status_label.text = msg
			return true
	if allow_slash:
		# A permitted '/' still has to spell an honest subfolder: '..' escapes the save root
		# entirely, and an empty/'.' segment (foo//bar, a trailing '/') degenerates the filename.
		# Either way the file lands where no catalog scan looks -- the #168 symptom, one level up.
		for segment in name.split("/"):
			if segment.strip_edges() in ["", ".", ".."]:
				var msg := "%s names can't use '%s' as a folder segment" % [noun.capitalize(), segment]
				push_warning(msg)
				if status_label != null:
					status_label.text = msg
				return true
	return false

# Save As creates, Update overwrites. Refusing a taken name is what keeps them non-overlapping.
# status_label mirrors the same message into the tool window (#168) -- push_warning alone only
# reaches the editor's Output panel, invisible in the running game where these tools actually live.
static func refuse_existing_file(path: String, noun: String, status_label: Label = null) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var msg := "That %s already exists (%s) -- load it and press Update to overwrite" % [noun, path]
	push_warning(msg)
	if status_label != null:
		status_label.text = msg
	return true

# load() serves the resource cache: without claiming the path first, a re-save leaves every later
# load() returning the stale object. No-op when the resource already owns the path. It also preserves
# the uid already in the file's header, which ResourceSaver.save() drops at runtime (#481).
#
# A path has exactly ONE object, and a save writes THROUGH to it (#589). The pool editors stage their
# edits on a duplicate(true), and saving that copy used to take_over_path it -- which clears the
# ORIGINAL's resource_path and evicts it from the cache, leaving the object every board unit, every
# mod's granted_attacks and every template's main_attack still points at alive with the old values.
# Three symptoms, one cause: the board never saw an edit, a RESPAWN never saw it either (the mod is a
# cache hit still holding the orphan, so only a relaunch cleared it), and the path-less orphan
# re-saved INLINE as a sub_resource instead of an ext_resource, forking the content silently.
static func save_over(resource: Resource, path: String, status_label: Label = null) -> bool:
	var degraded := _degraded_block_reason(resource, path)
	if degraded != "":
		push_error(degraded)
		if status_label != null:
			status_label.text = degraded
		return false
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var target := _live_target(resource, path)
	carry_sub_ids(target, path)   # ...and so must its [sub_resource] ids (#1343)
	var prior_uids := uid_map_in_file(path)   # a committed file's uids must survive an overwrite (#481)
	_ensure_header_uid(path, prior_uids)   # ...and a file that never had one gets it minted (#598)
	target.take_over_path(path)
	var err := ResourceSaver.save(target, path)
	if err != OK:
		var msg := "Failed to save %s (error %s)" % [path, err]
		push_error(msg)
		if status_label != null:
			status_label.text = msg
		return false
	if not restore_uids(path, prior_uids):
		if status_label != null:
			status_label.text = "Failed to preserve the UIDs on %s" % path
		return false
	# The refusal above passed, so every property the repair took out was set again: the file is whole,
	# and BoardLint must stop naming it (#1589).
	ContentRepair.forget(path)
	if status_label != null:
		status_label.text = ""   # clears a stale refusal now that a save actually landed
	return true


# What save_over should actually write: the object that already owns `path`, carrying `edited`'s
# values, or `edited` itself when there is nothing to write through to.
#
# Gated on the path being CACHED, because only a cached path can have stale holders -- an uncached
# one is nobody's reference yet, so it stays the cheap take_over_path it always was. The three tools
# that already hand out the live object (the Attack Editor's FAMILY mode, the Item Editor's
# templates, ObjectKnobs' TileSet) land on `live == edited` and are untouched by this.
#
# A SCRIPT mismatch falls back rather than refusing: save_over is not the surface that polices what
# kind of content belongs at a path, and adopting across scripts would set properties the target
# does not have.


# A resource that loaded DEGRADED must not be written back over the file it was degraded from:
# ContentRepair took a dangling reference OUT to get it to parse at all (#608), and saving now makes
# that loss permanent -- the silent class this whole arc is about, arriving by a new door.
#
# Refused only while the gap is STILL THERE. Fill the property in the editor and the save goes
# through, which is how the repair is meant to end: the dev opens the degraded unit, assigns a real
# weapon, saves, and the dangling reference is gone because he replaced it rather than because we
# quietly dropped it.
static func _degraded_block_reason(resource: Resource, path: String) -> String:
	var lost := ContentRepair.dropped_properties(path)
	if lost.is_empty():
		return ""
	var unfilled: Array[String] = []
	for name: String in lost:
		if _is_unset(resource.get(name)):
			unfilled.append(name)
	if unfilled.is_empty():
		return ""
	return "%s loaded without %s, because %s could not be found. Set it before saving, or restore that file -- saving now writes the loss into %s." % [
		path.get_file(), ", ".join(unfilled),
		", ".join(ContentRepair.missing_targets(path)), path.get_file()]


static func _is_unset(value: Variant) -> bool:
	if value == null:
		return true
	if value is Array:
		return (value as Array).is_empty()
	if value is Dictionary:
		return (value as Dictionary).is_empty()
	return false

static func _live_target(edited: Resource, path: String) -> Resource:
	if not ResourceLoader.has_cached(path):
		return edited
	var live := ResourceLoader.load(path)
	if live == null or live == edited or live.get_script() != edited.get_script():
		return edited
	_adopt(live, edited)
	return live


# Godot owns these: take_over_path writes the path, the caller already proved the scripts match, and
# the other two describe the file rather than the content.
const ADOPT_SKIP := ["resource_path", "resource_name", "resource_local_to_scene", "script"]


# Copy `edited`'s stored values onto `live` IN PLACE, so every existing reference sees them.
#
# Through a duplicate(true) SNAPSHOT rather than straight off `edited`: a deep copy leaves path'd
# sub-resources shared, so ext_resource references survive the save, while giving `live` its OWN
# inline ones (an unnamed AttackShape, a nested effect). Assigning `edited`'s objects directly would leave
# the editor's still-open form sharing them, and later keystrokes would then reach the board on
# nested fields but not on scalars -- half-live, which is worse than neither.
#
# Iterates the SNAPSHOT's properties, not `live`'s: the two agree on everything the script declares,
# and where they can differ (metadata) the edited version is the one being saved.
static func _adopt(live: Resource, edited: Resource) -> void:
	var snapshot := edited.duplicate(true)
	for prop in snapshot.get_property_list():
		if prop.name in ADOPT_SKIP or (prop.usage & PROPERTY_USAGE_STORAGE) == 0:
			continue
		live.set(prop.name, snapshot.get(prop.name))
	live.emit_changed()   # the hook a panel can redraw off; nothing listens yet


# The file at `path` as it stands ON DISK (#1376), never the cached object a live edit has already
# moved. IGNORE rather than IGNORE_DEEP: dependencies still come from the cache, so a shared shape or
# texture stays the one object everything holds. Null when there is no file.
static func saved_copy(path: String) -> Resource:
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	return ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)


# Reset-to-saved (#1376), save_over's twin from the other end: put `live` back to what its file says,
# IN PLACE, so every holder sees the reset (#589: a path has one object).
static func revert_to_saved(live: Resource, path: String, status_label: Label = null) -> bool:
	var saved := saved_copy(path)
	if saved == null or saved.get_script() != live.get_script():
		var msg := "Could not read %s back from disk" % path
		push_warning(msg)
		if status_label != null:
			status_label.text = msg
		return false
	_adopt(live, saved)
	return true


# The uid= attributes a .tres carries, keyed by what OWNS each one -- its own header under "_header",
# plus every ext_resource line's uid under the target PATH it names. Never under the line's id=: an
# id is a SLOT in this file, and Godot's saver hands a repointed slot the same id, so an id-keyed map
# put terraces_intro's uid on the line that now named terraces_start (#996). ResourceSaver.save()
# drops ALL of them at runtime, so an overwrite must capture them here and put them back
# (restore_uids). Read from the FILE rather than asked of ResourceLoader.get_resource_uid: that
# consults the uid CACHE, which a save without a uid has already emptied for this path. Lifted from
# tools/lookdev/gen_lookdev_assets.gd and widened to the ext_resource references (#481), so the
# generator and the single dev-tool writer share ONE answer (Law #4).
static func uid_map_in_file(path: String) -> Dictionary:
	var map := {}
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		return map
	for line: String in text.split("\n"):
		if line.begins_with("[gd_resource"):
			var uid := _quoted_attr(line, "uid")
			if uid != "":
				map["_header"] = uid
		elif line.begins_with("[ext_resource"):
			var uid := _quoted_attr(line, "uid")
			var target := _quoted_attr(line, "path")
			if uid != "" and target != "":
				map[target] = uid
	return map


# `key="value"` on a .tres header line, keyed with a LEADING space so `id="` never matches the `id`
# inside `uid="...` (the one attribute pair with that overlap).
static func _quoted_attr(line: String, attr: String) -> String:
	var mark := line.find(' %s="' % attr)
	if mark < 0:
		return ""
	var start := mark + attr.length() + 3
	var end := line.find('"', start)
	return line.substr(start, end - start) if end > start else ""


# The line with its uid= set to `uid`, in the position the editor writes it: last on a gd_resource
# header, right after the type= on an ext_resource line. A present-but-different uid is replaced.
static func _set_uid(line: String, uid: String) -> String:
	var have := _quoted_attr(line, "uid")
	if have == uid:
		return line
	if have != "":
		line = line.replace(' uid="%s"' % have, "")
	if line.begins_with("[gd_resource"):
		return line.replace("]", ' uid="%s"]' % uid)
	var type_close := line.find('"', line.find('type=') + 6)
	return line.insert(type_close + 1, ' uid="%s"' % uid)


# What Godot's own registry says a path's uid is, or "" if nothing claims it. The prior FILE cannot
# answer for a reference this save is the FIRST to write -- #540's atlas is one, and the editor would
# have stamped it on its next save, which is the churn that ticket exists to stop. Registry rather
# than the target's own header: tests/law/test_resource_uid_references.gd asks ResourceUID, so this
# is the same answer the law will grade the line against.


# A resource BORN through the dev tools carries no uid, and never gains one. ResourceSaver.save()
# writes none at runtime (#481), and restore_uids can only put back what the PRIOR file held -- so
# the header uid has no source at all on a file that never had one, while the editor stamps one on
# everything IT writes. Nine of ten authored weapon .tres were uid-less when this landed (#598).
#
# Why it matters: a `path=`-only ext_resource is a reference to a FILENAME. Move the target and
# every holder dangles, which is #596's failure one layer down -- Godot can follow a uid across a
# move and cannot follow a path.
#
# Registry BEFORE minting: if ResourceUID already claims this path, that id IS this file's uid and
# a fresh one would be a second uid for one file. Only a path nothing claims gets a new id.
#
# Scoped to save_over deliberately, NOT to restore_uids: the other caller of that pair is the
# lookdev meshlib generator, whose artifact already carries a uid stamped earlier (#540), so it has
# nothing to mint and no reason to grow the behaviour.
static func _ensure_header_uid(path: String, uids: Dictionary) -> void:
	if uids.get("_header", "") != "":
		return
	var claimed := _registered_uid(path)
	if claimed != "":
		uids["_header"] = claimed
		return
	var id := ResourceUID.create_id()
	ResourceUID.add_id(id, path)
	uids["_header"] = ResourceUID.id_to_text(id)


static func _registered_uid(target_path: String) -> String:
	if target_path == "":
		return ""
	var id := ResourceLoader.get_resource_uid(target_path)
	return "" if id == ResourceUID.INVALID_ID else ResourceUID.id_to_text(id)


# Put the resource's uid= attributes back into the file just saved. ResourceSaver.save() DROPS them
# at runtime -- the running game's ResourceUID holds no registration for the path, so the saver writes
# no uid= on the header OR on the ext_resource lines (or mints a new one for a fresh resource). That
# is how the Carbine main attack lost its uid on an ordinary Update, and how the family template's
# script references lost theirs (#481); take_over_path preserves none of it either.
#
# Text surgery on the header, because there is no save flag for this. The restore compares the uid
# VALUE, not just "is a uid= present", so a saver that mints a DIFFERENT uid (the fresh-resource
# case) is corrected rather than trusted. Returns false only when the file it just wrote cannot be
# read back or reopened.
#
# An ext_resource line's uid belongs to the file at its path=, so the TARGET answers first (its own
# header, sidecar or .import, read from disk -- res:// only; the engine answers INVALID for a user://
# file) and the prior file's uid for that same path is only the fallback for a target that cannot.
# Replaying by slot was how a repointed beat kept the OLD
# timeline's uid -- which Godot resolves BEFORE the path, so the beat played the old file while it
# existed and turned the whole mission into a parse error once it was deleted (#996).
static func restore_uids(path: String, prior: Dictionary) -> bool:
	if prior.is_empty():
		return true   # nothing authored a uid; nothing to preserve
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		push_error("Cannot re-read %s to restore its uids" % path)
		return false
	var lines := text.split("\n")
	var changed := false
	for i in range(lines.size()):
		var line := lines[i]
		var want: String
		if line.begins_with("[gd_resource"):
			want = prior.get("_header", "")
		elif line.begins_with("[ext_resource"):
			var target := _quoted_attr(line, "path")
			want = _registered_uid(target)
			if want == "":
				want = prior.get(target, "")
		else:
			continue
		if want == "" or _quoted_attr(line, "uid") == want:
			continue
		lines[i] = _set_uid(line, want)
		changed = true
	if changed:
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f == null:
			push_error("Cannot reopen %s to restore its uids" % path)
			return false
		f.store_string("\n".join(lines))
		f.close()
	# Tell the ENGINE too, not just the file. ResourceUID is populated from .godot/uid_cache.bin at
	# import, so a header patched afterwards is invisible until someone re-imports -- and
	# tests/law/test_resource_uid_references.gd asks ResourceUID, so it reds against a file that is
	# already correct. Only the file's OWN uid is registered here; the ext_resource uids belong to
	# their targets and are already registered.
	var header_uid: String = prior.get("_header", "")
	if header_uid != "":
		var id := ResourceUID.text_to_id(header_uid)
		if ResourceUID.has_id(id):
			ResourceUID.set_id(id, path)
		else:
			ResourceUID.add_id(id, path)
	return true


# Give `target`'s id-less sub-resources the ids the file at `path` already uses for them, so the save
# keeps them. The text saver seeds its id generator from the save PATH and draws one id per
# sub-resource that has none, in save order, after drawing for every new ext_resource. Everything
# save_over writes arrives id-less (capture builds fresh objects, and _adopt's duplicate(true) copies
# no scene_unique_id), so every id was a draw: a file the writer had not just drawn at this path
# renumbered on its first save, and one new reference renumbered every id after it (#1343).
#
# Matched by POSITION -- the same property, array index or dictionary key, of the same script -- so an
# edited value keeps its id; removing an element mid-array relabels the ones after it. Fills only an
# EMPTY id and never one already in use, so a sub-resource another file owns keeps its own.
static func carry_sub_ids(target: Resource, path: String) -> void:
	var used := {}
	if _sub_id_census(target, used, {}) == 0 or not FileAccess.file_exists(path):
		return
	if not ContentRepair.missing_references(path).is_empty():
		return   # the prior file will not load cleanly; this save draws, as every save used to
	var prior := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	if prior == null or prior.get_script() != target.get_script():
		return
	_carry_stored(prior, target, used, {})


# How many built-in sub-resources under `res` have no id, collecting the ids the rest hold into `used`.
static func _sub_id_census(res: Resource, used: Dictionary, seen: Dictionary) -> int:
	var missing := 0
	for value: Variant in _stored_values(res):
		for sub: Resource in _resources_in(value):
			if seen.has(sub) or not sub.is_built_in():
				continue
			seen[sub] = true
			if sub.get_scene_unique_id() == "":
				missing += 1
			else:
				used[sub.get_scene_unique_id()] = true
			missing += _sub_id_census(sub, used, seen)
	return missing


static func _carry_stored(prior: Resource, fresh: Resource, used: Dictionary, seen: Dictionary) -> void:
	for prop in fresh.get_property_list():
		if (prop.usage & PROPERTY_USAGE_STORAGE) != 0 and prop.name != "script":
			_carry_value(prior.get(prop.name), fresh.get(prop.name), used, seen)


static func _carry_value(prior: Variant, fresh: Variant, used: Dictionary, seen: Dictionary) -> void:
	if prior is Resource and fresh is Resource:
		var from := prior as Resource
		var to := fresh as Resource
		if seen.has(to) or not from.is_built_in() or not to.is_built_in():
			return
		if from.get_script() != to.get_script() or from.get_class() != to.get_class():
			return
		seen[to] = true
		var id := from.get_scene_unique_id()
		if to.get_scene_unique_id() == "" and id != "" and not used.has(id):
			to.set_scene_unique_id(id)
			used[id] = true
		_carry_stored(from, to, used, seen)
	elif prior is Array and fresh is Array:
		for i in mini((prior as Array).size(), (fresh as Array).size()):
			_carry_value(prior[i], fresh[i], used, seen)
	elif prior is Dictionary and fresh is Dictionary:
		for key: Variant in fresh:
			if (prior as Dictionary).has(key):
				_carry_value(prior[key], fresh[key], used, seen)


static func _stored_values(res: Resource) -> Array:
	var out := []
	for prop in res.get_property_list():
		if (prop.usage & PROPERTY_USAGE_STORAGE) != 0 and prop.name != "script":
			out.append(res.get(prop.name))
	return out


# The resources a stored value holds directly: itself, or an Array's / Dictionary's elements, nested.
static func _resources_in(value: Variant) -> Array[Resource]:
	var out: Array[Resource] = []
	if value is Resource:
		out.append(value)
	elif value is Array:
		for e: Variant in value:
			out.append_array(_resources_in(e))
	elif value is Dictionary:
		for key: Variant in value:
			out.append_array(_resources_in(value[key]))
	return out


# True when something still names the file at `path`, after saying who. A dangling ext_resource is
# a hard PARSE error that takes the whole referring file down (#596), so a file in use is refused
# rather than warned about -- asked before the confirm, so the refusal is the whole answer.
static func refuse_delete_in_use(path: String, status_label: Label = null) -> bool:
	var users := ResourceCatalog.users_of(path)
	if users.is_empty():
		return false
	var msg := "%s is used by %s -- re-point them first" % [path.get_file(), ", ".join(users)]
	push_warning(msg)
	if status_label != null:
		status_label.text = msg
	return true

# Removes a saved entry from disk. Most catalogs that list these entries (WeaponCatalog,
# RuneCatalog, TransmutationCatalog, WeaponAttackCatalog, ScenarioManager) re-scan disk per call
# rather than caching, so a caller's own dropdown refresh is enough to drop the deleted entry. A
# cached catalog (TerrainReactionCatalog, JobCatalog, ReactionCatalog) needs its caller to refresh().
static func delete_saved_file(path: String, noun: String, status_label: Label = null) -> bool:
	if path == "":
		var msg := "No %s file on disk to delete" % noun
		push_warning(msg)
		if status_label != null:
			status_label.text = msg
		return false
	var err := DirAccess.remove_absolute(path)
	if err != OK:
		var msg := "Failed to delete %s (error %s)" % [path, err]
		push_error(msg)
		if status_label != null:
			status_label.text = msg
		return false
	if status_label != null:
		status_label.text = ""
	return true
