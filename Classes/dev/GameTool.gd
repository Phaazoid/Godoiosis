extends VBoxContainer
class_name GameTool

# The dev-tools Game tab (#373): where the game's own presentation constants are tuned AND KEPT.
# MoodsTool's and ObjectTool's sibling, and deliberately the same shape -- rows over a table, a
# baseline that Reset returns to, one Save.
#
# What separates the three is the QUESTION each answers about a tuned value, which is also the
# question that decides where a new knob goes:
#   * one board may differ from another  -> LookKnobs, and a LookPreset a mission wears.
#   * one tile TYPE may differ           -> ObjectKnobs.FIELDS, a TileSet custom-data column.
#   * nobody may ever differ             -> HERE (or ObjectKnobs.KNOBS for world construction),
#                                           written back into the declaration that authors it.
# Everything on this tab is the third kind, which is why there is nothing to save it ONTO: the
# button rewrites the authored default in the owning script. That is one authority, edited in
# place, and the change shows up as an ordinary line in the diff.
#
# Two tables, one Save, for the reason GameKnobs states: a layer's colour is an entry of a const
# table and a reach colour is a static var, so neither is addressable as node:property. The panel
# does not care -- both draw the same row and both land in one edit list.
#
# The host is PUSHED in by DevOverlay.attach_3d_host, never looked up -- the same rule that keeps
# the game subtree free of an upward path to Battle3D, and the reason a flat Main.tscn launch
# reports "no 3D host" instead of failing.

const HEADING_COLOR := Color(1, 0.83, 0.4, 1)   # the Look and Scenario tabs' heading gold
# A NOTE rather than a heading, so it must not read as one -- cool against the headings' gold.
const NOTICE_COLOR := Color(0.62, 0.82, 1.0, 1)
# How many rows the save confirm names before it stops counting them out. A dialog listing sixty is
# one nobody reads, which is the failure this list exists to fix.
const CONFIRM_LIST_MAX := 12
const ZOOM_SETTING := PlayerSettings.Setting.BATTLE_ZOOM_MODE
const PALETTE_SETTING := PlayerSettings.Setting.AIM_PALETTE

var _host: Node3D
var _baseline: Array = []         # per KNOBS index: what is currently ON DISK, i.e. Reset's target
var _class_baseline: Array = []   # the same, per CLASS_KNOBS index
var _tabs: TabContainer
var _tab_rows: Dictionary[String, VBoxContainer] = {}   # tab title -> its row container
var _status: Label
var _save_button: Button
var _reset_button: Button
# Touched since the last save/reset (#389). A FLAG for the marker; the exact answer is re-derived
# where it is cheap -- once per save, from changed_indices()/changed_class_indices().
var _dirty := false

# --- The Playback page's two filters (#520 2b slice 2, dev 2026-08-27) ------------------------
#
# Thirty flat rows was unreadable, and half of them were inert depending on a setting the panel
# never mentioned. So the page shows ONE pacing profile at a time and ONE action at a time, and the
# thing that picks the profile is the real Battle zoom setting -- meaning you always tune the mode
# you are watching, and a row that would move nothing is simply not in front of you.
#
# EVERY ROW IS STILL BUILT; the filter only sets `visible`. That is load-bearing rather than lazy:
# tests/dev/test_game_knobs.gd's panel laws walk the whole tree for a row per knob and never ask
# about visibility, so building on demand would fail them for every row not currently showing.
# TileBrushTool._set_paint_mode is the same idiom one panel over.
var _action_picker: OptionButton
var _zoom_picker: OptionButton   # the battle-zoom mode, polled against the store (see _process)
# The aim-palette notice (#422), polled the same way. NOT a control: the dev tunes the DEFAULT
# palette and the alternatives are authored in source, so there is nothing here to write.
var _palette_notice: Label
# What the notice is currently WORDED for. -1 is "nothing yet", so the first refresh always writes.
var _notice_palette := -1
# The camera-scale notice (#394) and what it is currently worded for. Same poll, different sentence:
# a step never makes a knob INERT here -- it multiplies it -- so what has to be said is that the
# sliders below are the UNSCALED numbers and the board is not showing you them.
var _scale_notice: Label
var _notice_scales := ""
# Every setting row's checkbox, by its Setting (#394). Kept for the same reason the battle-zoom
# picker is: a control on BOTH a dev and a player surface polls the store rather than latching it,
# and the Settings page is a second OS window that can be moved while this one is open.
var _setting_checks: Dictionary[int, CheckBox] = {}
var _shown_action: BaseAction.ActionType = BaseAction.ActionType.ATTACK
# Every control each row put on the page, by its row's tags. Kept because a row is not one node --
# a colour row is several -- so hiding one means hiding the span DevWidgets.add_knob_row returned.
var _filtered: Array = []   # of {"controls": Array[Node], "profile": String, "action": int}


func _ready() -> void:
	var buttons := HBoxContainer.new()
	_save_button = _button("Save to source",
		"Write every value you have moved into the declaration that authors it, in the script that\ndeclares it. These are game-wide constants rather than mission mood, so this is the whole way\nto keep one -- the change shows up as an ordinary line in the diff. Editor runs only; res:// is\nread-only in a build.",
		_on_save_pressed)
	buttons.add_child(_save_button)
	_reset_button = _button("Reset",
		"Put every knob back to what is currently saved on disk. Greyed while nothing has moved.",
		_on_reset_pressed)
	buttons.add_child(_reset_button)
	add_child(buttons)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_status)
	# Buttons and status sit ABOVE the sub-tabs and outside them, so they are reachable from every
	# tab -- Save and Reset are panel-wide, not per-group (the Moods tab's dev ask, same answer).
	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tabs.tab_focus_mode = Control.FOCUS_NONE   # only the mouse changes the page (#1184)
	add_child(_tabs)
	for tab_title: String in tab_titles():
		_tab_rows[tab_title] = DevWidgets.add_knob_scroll(_tabs, tab_title)
	DevWidgets.sort_tabs(_tabs)
	# Before any host arrives, and not only on attach: a CLASS knob is readable with no host at all
	# (a static needs nothing but the class), so a panel that had not captured its baseline yet
	# reported all three statics as moved the moment it was built.
	_capture_baselines()
	_rebuild()


# Called by DevOverlay once battle3d hands it the 3D scene. The 2D game boots first (Godot readies
# children before parents), so this tab always builds its no-host state and then rebuilds here.
func attach_host(host: Node3D) -> void:
	_host = host
	_capture_baselines()
	_rebuild()


func has_host() -> bool:
	return _host != null


# Tab titles in GROUP_TABS declaration order, de-duplicated. The strip itself is alphabetical
# (DevWidgets.sort_tabs); the FIRST title here is the tab the page opens on.
static func tab_titles() -> Array[String]:
	var titles: Array[String] = []
	for group: String in GameKnobs.GROUP_TABS:
		var title: String = GameKnobs.GROUP_TABS[group]
		if not titles.has(title):
			titles.append(title)
	return titles


# What is on disk, by definition: nothing has moved a knob yet at attach time, and after a save the
# written ones are re-read so the two agree again.
func _capture_baselines() -> void:
	_baseline = KnobSource.capture_baseline(_host, GameKnobs.KNOBS)
	_class_baseline = GameKnobs.capture_class_baseline(_host)
	_refresh_dirty()


# --- The unsaved marker (#389) --------------------------------------------------------------

func has_unsaved_changes() -> bool:
	return _dirty


func _touch() -> void:
	_dirty = true
	_refresh_save_mark()


# Re-DERIVED rather than cleared: a partial save (some writes failed) leaves real edits behind, and
# quietly adopting them would hide the failure behind a clean-looking panel. Affordable here --
# once per save, never per drag tick.
func _refresh_dirty() -> void:
	_dirty = _host != null and not (changed_indices().is_empty() and changed_class_indices().is_empty())
	_refresh_save_mark()


func _refresh_save_mark() -> void:
	if is_instance_valid(_save_button):
		DevWidgets.mark_unsaved(_save_button, "Save to source", _dirty)
	if is_instance_valid(_reset_button):
		DevWidgets.offer_reset(_reset_button, _dirty)


func baseline_of(index: int) -> Variant:
	if index < 0 or index >= _baseline.size():
		return null
	return _baseline[index]


func class_baseline_of(index: int) -> Variant:
	if index < 0 or index >= _class_baseline.size():
		return null
	return _class_baseline[index]


func changed_indices() -> PackedInt32Array:
	return KnobSource.changed_indices(_host, GameKnobs.KNOBS, _baseline)


func changed_class_indices() -> PackedInt32Array:
	return GameKnobs.changed_class_indices(_host, _class_baseline)


# --- Building the rows ---------------------------------------------------------------------------

# Where a group's rows go. A group missing from GROUP_TABS would otherwise draw nowhere at all, so
# it lands on the first tab and says so rather than vanishing.
func _rows_for_group(group: String) -> VBoxContainer:
	if not GameKnobs.GROUP_TABS.has(group):
		push_error("GameTool: group '%s' has no tab in GROUP_TABS" % group)
		return _tab_rows[tab_titles()[0]]
	return _tab_rows[GameKnobs.GROUP_TABS[group]]


func _rebuild() -> void:
	var showing := _tabs.current_tab   # a Reset must not bounce you off the tab you were tuning
	for rows: VBoxContainer in _tab_rows.values():
		for child in rows.get_children():
			rows.remove_child(child)
			child.queue_free()
	if _host == null:
		DevWidgets.add_label(_tab_rows[tab_titles()[0]],
			"No 3D host attached - the flat 2D game has no markup stack to tune.")
		return
	_filtered.clear()
	_action_picker = null
	_palette_notice = null
	_scale_notice = null
	_notice_scales = ""
	_setting_checks.clear()
	_build_playback_header()
	# GROUP-MAJOR since #1074: one heading per section, then that section's node-property rows and its
	# class-value rows together. A section is a SUBJECT, so it may draw from both tables -- the
	# table-major loop this replaced could not, which is why the reach mark's controls sat on two
	# tabs, and why a group whose rows were not contiguous drew its heading twice.
	var node_rows := _bucket_by_group(GameKnobs.KNOBS)
	var class_rows := _bucket_by_group(GameKnobs.CLASS_KNOBS)
	for group: String in section_order():
		var rows := _rows_for_group(group)
		DevWidgets.add_heading(rows, group)
		_build_group_header(rows, group)
		for knob: Dictionary in node_rows.get(group, []):
			_remember_filter(knob, DevWidgets.add_knob_row(rows, knob, LookKnobs.read(_host, knob),
				func(value: Variant) -> void:
					LookKnobs.write(_host, knob, value)
					_touch(),
				tip_for(knob)))
		for knob: Dictionary in class_rows.get(group, []):
			_build_class_row(rows, knob)
	_apply_playback_filter()
	_tabs.current_tab = clampi(showing, 0, maxi(0, _tabs.get_tab_count() - 1))


# The order the sections are drawn in: GROUP_TABS' own declaration order, which is therefore the order
# inside each tab. Only groups that HAVE a row are listed, and a group no tab
# names is appended at the end rather than dropped -- _rows_for_group then says so, loudly.
static func section_order() -> Array[String]:
	var used := {}
	for knob: Dictionary in GameKnobs.KNOBS + GameKnobs.CLASS_KNOBS:
		used[knob["group"]] = true
	var order: Array[String] = []
	for group: String in GameKnobs.GROUP_TABS:
		if used.has(group):
			order.append(group)
	for group: String in used:
		if not order.has(group):
			order.append(group)
	return order


static func _bucket_by_group(table: Array[Dictionary]) -> Dictionary:
	var buckets := {}
	for knob: Dictionary in table:
		var group: String = knob["group"]
		if not buckets.has(group):
			buckets[group] = []
		(buckets[group] as Array).append(knob)
	return buckets


# A class knob resolves through a store rather than a property path, so a failure to resolve cannot
# name a node:prop -- it says which knob and which store instead, then draws nothing.
func _build_class_row(rows: VBoxContainer, knob: Dictionary) -> void:
	var value: Variant = GameKnobs.read_class(_host, knob)
	if typeof(value) == TYPE_NIL:
		DevWidgets.add_label(rows, "%s - UNRESOLVED" % knob["label"])
		push_error("GameTool: class knob does not resolve: %s" % knob["label"])
		return
	var controls := DevWidgets.add_knob_row(rows, knob, value,
		func(picked: Variant) -> void:
			GameKnobs.write_class(_host, knob, picked)
			_touch(),
		tip_for(knob))
	_remember_filter(knob, controls)
	_remember_setting(knob, controls)


# The where-does-this-live note is appended per table rather than typed into each tip, so it cannot
# drift out of step with what Save actually writes. GameKnobs owns the whole sentence since #902 --
# the Tiles page draws declaration-backed rows too now, and one wording serves both pages.
func tip_for(knob: Dictionary) -> String:
	return GameKnobs.declaration_tip(knob)


# A setting row's checkbox, kept so _process can reconcile it against the store. Found by TYPE rather
# than by position: add_knob_row picks the widget from the value's kind, so asking for a CheckBox is
# asking the same question it answered.
func _remember_setting(knob: Dictionary, controls: Array[Node]) -> void:
	if not knob.has("setting"):
		return
	for control: Node in controls:
		if control is CheckBox:
			_setting_checks[knob["setting"]] = control as CheckBox
			return


# --- The Playback page's filters (#520 2b slice 2) --------------------------------------------

# The BATTLE ZOOM toggle, at the top of the Playback tab and above every heading in it.
#
# It is not a knob row and cannot be one: a PlayerSettings value has none of KnobSource's three save
# shapes (it is neither an @export default, nor a static var, nor a table entry) and needs no Save
# at all -- the store is its own persistence. This is the first dev tool to write one.
#
# It writes the REAL setting, the same one Pacing.profile_for reads and the same one the pause menu's
# Settings page shows, so the panel cannot drift from what the player gets -- and flipping it here
# really does change your preference. That is the point: the fastest A/B for a pacing value is the one
# that moves the game and the page together.
#
# A THREE-WAY PICKER SINCE #647, and its LABELS ARE THE STORE'S OWN (PlayerSettings.options_of) --
# never a copy typed here. The settings page projects the same list, so the two surfaces cannot
# disagree about what the modes are called any more than about which one is picked.
func _build_playback_header() -> void:
	var rows: VBoxContainer = _tab_rows.get(GameKnobs.PROFILE_TAB)
	if rows == null:
		return
	var labels: Array = PlayerSettings.options_of(ZOOM_SETTING)
	var row := DevWidgets.add_option(rows, "Battle zoom", labels,
		str(labels[PlayerSettings.choice_of(ZOOM_SETTING)]),
		func(picked: String) -> void:
			PlayerSettings.set_choice(ZOOM_SETTING, labels.find(picked))
			_apply_playback_filter())
	_zoom_picker = row.get_child(1) as OptionButton
	DevWidgets.apply_tooltip(row, DevWidgets.wrap_tooltip("THE REAL PLAYER SETTING, not a preview -- the same one the Settings page shows and the one Pacing reads to pick each beat's profile. It also chooses which column of this page you are looking at, so you always tune the mode you are watching. Combat only runs the cinematic over blows and counters alone, so this page shows the cinematic column for it too."))


# DEV CONTROLS AND PLAYER CONTROLS MAY NEVER DISAGREE (dev, 2026-08-28) -- so the picker follows the
# store rather than only writing to it. The pause menu's Settings page is reachable while this window
# is up (they are two OS windows, both on screen), and before #647 changing the setting there left
# this control showing the old value AND the wrong column of knobs: you would be tuning CINEMATIC_*
# rows while the game ran BOARD, which is the born-dead slider the filter exists to prevent.
#
# A POLL rather than a changed signal, which is the store's own doctrine ("callers poll it") and needs
# no new seam. It is one int per frame, and it re-runs the filter only on an actual move.
func _process(_delta: float) -> void:
	# #422 rides the same poll for the same reason, and BEFORE the zoom guard rather than after it:
	# a page with no battle-zoom picker built still has aim rows that a palette can make inert.
	_refresh_palette_notice()
	_refresh_scale_notice()
	_refresh_setting_rows()
	if _zoom_picker == null:
		return
	var live := PlayerSettings.choice_of(ZOOM_SETTING)
	if _zoom_picker.selected == live:
		return
	_zoom_picker.select(live)
	_apply_playback_filter()


# THE STORE IS THE TRUTH, this panel only shows it (#394, the #647 ruling applied to a checkbox). The
# pause menu's Settings page is a second OS window and can be moved while this one is open, so a
# latched control would go stale exactly when the two are on screen together. `set_pressed_no_signal`
# or the reconcile writes back into the store on a frame nobody touched it.
func _refresh_setting_rows() -> void:
	for setting: int in _setting_checks:
		var box: CheckBox = _setting_checks[setting]
		var live := bool(PlayerSettings.value_of(setting))
		if box.button_pressed != live:
			box.set_pressed_no_signal(live)


# A section's own control, drawn under its heading. Actions has the picker that decides which verb's
# rows are on the page (ObjectTool's per-type dropdown, one panel over); Aiming has a NOTICE rather
# than a control -- see below.
func _build_group_header(rows: VBoxContainer, group: String) -> void:
	if group == GameKnobs.AIM_GROUP:
		_build_palette_notice(rows)
		return
	if group == GameKnobs.CAMERA_GROUP:
		_build_scale_notice(rows)
		return
	if group != GameKnobs.ACTION_GROUP:
		return
	var labels: Array = []
	for type: BaseAction.ActionType in GameKnobs.tunable_actions():
		labels.append(GameKnobs.action_label(type))
	var picker := DevWidgets.add_option(rows, "Action", labels,
		GameKnobs.action_label(_shown_action),
		func(picked: String) -> void:
			_shown_action = GameKnobs.action_for_label(picked)
			_apply_playback_filter())
	_action_picker = picker.get_child(1) as OptionButton


# What this row is tagged with, kept so the filter can find it again. Untagged rows are not stored
# at all -- there is nothing to decide about them, and they must never be hidden.
func _remember_filter(knob: Dictionary, controls: Array[Node]) -> void:
	if controls.is_empty():
		return
	var profile: String = knob.get("profile", "")
	var action: int = knob.get("action", -1)
	if profile.is_empty() and action < 0:
		return
	_filtered.append({"controls": controls, "profile": profile, "action": action})


# Show the column the live setting names, and the verb the picker names. Sets `visible` and nothing
# else: every row stays in the tree (see the note on _filtered).
func _apply_playback_filter() -> void:
	# WHICH COLUMN you are looking at. Asked of the MODE, not of a beat (#647): COMBAT_ONLY runs the
	# cinematic over blows and counters, so its rows are the ones worth tuning -- only OFF puts the
	# plain board's numbers in front of you.
	var cinematic := Pacing.zoom_mode() != PlayerSettings.BattleZoom.OFF
	for entry: Dictionary in _filtered:
		var profile: String = entry["profile"]
		var action: int = entry["action"]
		var shown := true
		if not profile.is_empty():
			shown = shown and (profile == "cinematic") == cinematic
		if action >= 0:
			shown = shown and action == _shown_action
		for control: Node in entry["controls"]:
			var drawn := control as CanvasItem
			if drawn != null:
				drawn.visible = shown


# WHY A KNOB HERE CAN DO NOTHING, said out loud (#422). A player's aim palette overrides the three
# aim rows in this group, and the dev's knobs write the DEFAULT palette alone (his call, 2026-09-01:
# the alternatives are authored in source and nowhere else). So while a non-default palette is live,
# dragging those three moves a value the board is not currently reading -- #264's born-dead slider,
# except that here it is CORRECT and only needs saying.
#
# A LABEL, never a control. Offering a picker here would put a second writer on a player setting,
# which is exactly what the #647 ruling refuses; the player's own Settings page is where it moves.
#
# Built unconditionally and hidden, rather than built on demand: this page's own filter idiom, and
# what keeps the panel laws in tests/dev/test_game_knobs.gd able to walk a complete tree.
# WHAT THE BOARD IS ACTUALLY DOING WITH THESE NUMBERS (#394). A player's camera step MULTIPLIES the
# rows below rather than replacing them, so unlike the palette notice above nothing here is inert --
# every slider still reaches the board. What needs saying is the other half: while a step is off
# Normal you are tuning a base you are not feeling, and a value that felt right to you ships x0.6 or
# x1.6 away from what a Normal player gets.
#
# Built unconditionally and hidden, this page's own filter idiom -- see _build_palette_notice.
func _build_scale_notice(rows: VBoxContainer) -> void:
	_scale_notice = Label.new()
	_scale_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_scale_notice.add_theme_color_override("font_color", NOTICE_COLOR)
	rows.add_child(_scale_notice)
	_notice_scales = ""
	_refresh_scale_notice()


# One clause per row that is off Normal, using the store's OWN titles and CameraRig3D's own factor --
# never a copy of either. Silent while every step is Normal, which is the ordinary case.
func _refresh_scale_notice() -> void:
	if _scale_notice == null:
		return
	var parts: PackedStringArray = PackedStringArray()
	for setting: PlayerSettings.Setting in GameKnobs.CAMERA_SCALE_SETTINGS:
		var factor := CameraRig3D.scale_of(setting)
		if is_equal_approx(factor, 1.0):
			continue
		var labels: Array = PlayerSettings.options_of(setting)
		parts.append("%s x%s (%s)" % [PlayerSettings.title_of(setting), String.num(factor, 2),
				str(labels[PlayerSettings.choice_of(setting)])])
	var live := ", ".join(parts)
	# VISIBILITY BEFORE THE DIFF. The diff exists to skip rebuilding the string every frame, and at
	# BUILD time `live` and `_notice_scales` are both "" -- so behind the early-out the label kept a
	# Label's default visible=true and the notice showed on a page with nothing to say.
	_scale_notice.visible = not parts.is_empty()
	if live == _notice_scales:
		return
	_notice_scales = live
	if parts.is_empty():
		return
	_scale_notice.text = ("Your own settings are scaling these rows: %s. The sliders below are the "
			+ "UNSCALED values you author, so what you tune here is not what you are feeling.") % live


func _build_palette_notice(rows: VBoxContainer) -> void:
	_palette_notice = Label.new()
	_palette_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_palette_notice.add_theme_color_override("font_color", NOTICE_COLOR)
	rows.add_child(_palette_notice)
	_notice_palette = -1
	_refresh_palette_notice()


# The palette's NAME comes from the store's own labels, never a copy typed here -- the rule the
# battle-zoom picker follows one section up, for the same reason: two surfaces naming the modes
# differently is the drift the ruling is about.
func _refresh_palette_notice() -> void:
	if _palette_notice == null:
		return
	var picked := PlayerSettings.choice_of(PALETTE_SETTING)
	if picked == _notice_palette:
		return
	_notice_palette = picked
	_palette_notice.visible = picked != PlayerSettings.AimPalette.DEFAULT
	if not _palette_notice.visible:
		return
	var labels: Array = PlayerSettings.options_of(PALETTE_SETTING)
	_palette_notice.text = ("Aim colours: the player is on %s. The reach and footprint rows below "
			+ "tune the DEFAULT palette, so the board will not follow them until Aim colours is "
			+ "back on Default. %s is authored in OverlayManager.AIM_PALETTES.") % [
			str(labels[picked]), str(labels[picked])]


func _button(text: String, tooltip: String, on_pressed: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.tooltip_text = tooltip
	button.pressed.connect(on_pressed)
	return button


# --- The handoff ---------------------------------------------------------------------------------

# Asks first (#380's convention: anything that can overwrite settings does). The gates run BEFORE
# the dialog, so a no-op save never reaches one.
func _on_save_pressed() -> void:
	if _host == null:
		_status.text = "No 3D host attached - nothing to save."
		return
	var moved := changed_indices()
	var moved_class := changed_class_indices()
	if moved.is_empty() and moved_class.is_empty():
		_status.text = "Nothing has moved off what is saved."
		return
	DevWidgets.confirm(self,
		"Write %d changed value(s) into the scripts that declare them? The old defaults are replaced.\n\n%s"
			% [moved.size() + moved_class.size(), _moved_labels(moved, moved_class)],
		func() -> void: _save_confirmed(moved, moved_class))


# WHAT is about to be written, by NAME (#394). A count alone was enough while this panel was the only
# writer of every row it can save -- "changed off baseline" meant "you dragged it here". A SETTING row
# breaks that equivalence: the pause menu's Settings page writes the same store, so a preference
# flipped THERE reads as a changed row here and rides into the next Save as the shipped default, with
# the ask unable to say so. Naming the rows is the general answer rather than a clause about settings,
# since it is #380's ask-first doing its job for every kind at once.
#
# ONE PER LINE: ConfirmationDialog's text does not autowrap, so a joined run would leave its tail off
# the side of the dialog -- which is the same failure as not naming them at all.
func _moved_labels(moved: PackedInt32Array, moved_class: PackedInt32Array) -> String:
	var labels: PackedStringArray = PackedStringArray()
	for i: int in moved:
		labels.append(String(GameKnobs.KNOBS[i]["label"]))
	for i: int in moved_class:
		labels.append(String(GameKnobs.CLASS_KNOBS[i]["label"]))
	if labels.size() <= CONFIRM_LIST_MAX:
		return "\n".join(labels)
	var shown := labels.slice(0, CONFIRM_LIST_MAX)
	shown.append("...and %d more" % (labels.size() - CONFIRM_LIST_MAX))
	return "\n".join(shown)


func _save_confirmed(moved: PackedInt32Array, moved_class: PackedInt32Array) -> void:
	var report := GameKnobs.save_to_source(_host, moved, moved_class)
	# The baseline follows what LANDED, never what was asked for: a knob whose write failed is still
	# unsaved, and quietly adopting it would hide the failure behind an unchanged-looking panel.
	# Which baseline moves comes off the edit's own source tag -- the two tables share an index
	# space, so a bare number could move the wrong row's.
	for landed: Dictionary in report["saved"]:
		var i: int = landed["index"]
		if landed["source"] == GameKnobs.CLASS_SOURCE:
			_class_baseline[i] = GameKnobs.read_class(_host, GameKnobs.CLASS_KNOBS[i])
		else:
			_baseline[i] = LookKnobs.read(_host, GameKnobs.KNOBS[i])
	var parts: PackedStringArray = PackedStringArray()
	var written: PackedStringArray = report["written"]
	var failed: PackedStringArray = report["failed"]
	if not written.is_empty():
		parts.append("Saved: %s" % ", ".join(written))
	if not failed.is_empty():
		parts.append("FAILED: %s" % ", ".join(failed))
	_refresh_dirty()   # the truth after a partial save, not a blind clear
	_status.text = " | ".join(parts)


func _on_reset_pressed() -> void:
	if _host == null:
		return
	for i in GameKnobs.KNOBS.size():
		var saved: Variant = baseline_of(i)
		if typeof(saved) != TYPE_NIL:
			LookKnobs.write(_host, GameKnobs.KNOBS[i], saved)
	for i in GameKnobs.CLASS_KNOBS.size():
		var saved_class: Variant = class_baseline_of(i)
		if typeof(saved_class) != TYPE_NIL:
			GameKnobs.write_class(_host, GameKnobs.CLASS_KNOBS[i], saved_class)
	_rebuild()   # redraw every widget off the restored values -- one path, every widget kind
	_refresh_dirty()
	_status.text = "Back to what is saved on disk."
