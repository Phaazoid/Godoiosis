# The Game tab (#373): the board markup, unit readout and camera handling that left the Moods tab
# when they got a Save. Three kinds of law, and they fail in three different ways.
#
# THE LIVE LAWS come with the knobs from test_moods_tool.gd, unchanged in substance. "Every knob
# resolves" catches a row left pointing at a renamed property. "A written knob survives two frames"
# is the one that matters: a knob may only name a property that is authored and READ, never one the
# game writes back per frame, or the slider moves and silently reverts -- and TWO frames, because
# process_frame resumes this coroutine BEFORE node _process runs, so one await proves nothing about
# what _process does with the value. Both carry the inert-write guard: a nudge that never registered
# would sail through the survival check testing nothing.
#
# THE SAVE LAWS pin what makes writing back legal at all, measured rather than assumed: every
# property knob is declared in its own node's script, the scene overrides none of them, and every
# class knob is findable in the const table or static var it names. If one stops being true, Save
# writes a line nobody reads and the panel reports success.
#
# THE PANEL LAWS are structural: a group with no sub-tab draws nowhere the dev would look, which is
# indistinguishable from the knob not existing.
#
# The host arriving at all is a WIRE, not two ends: the suite instantiates the real Battle3D scene
# and lets battle3d._ready push it, rather than calling attach_host itself.
extends GdUnitTestSuite

# SCENE_PATH stays a STRING: the knob-coverage law below reads the .tscn as TEXT. The scene is
# preloaded separately because a per-test load() reloads the 5 MB mesh library every case (#621).
const SCENE_PATH := "res://Scenes/Battle3D/Battle3D.tscn"
# Knob nodes battle3d BUILDS in _ready rather than the scene authoring them (#508's GasMirror, #551's DustMotes).
const BUILT_IN_CODE := ["GasMirror", "DustMotes"]
const SCENE: PackedScene = preload("res://Scenes/Battle3D/Battle3D.tscn")
const H := preload("res://tests/support/squad_fixtures.gd")   # the guard-link sweep case needs units

var _scene: Node3D
var _game: GameTool
# Every knob here is a STATIC var, i.e. process-global: a case that tunes one leaks into every later
# case AND every later suite in the run. Snapshot and restore per case.
#
# DERIVED from CLASS_KNOBS rather than named, since #450. It was a hand-written list of eight, which
# is a copy of "which statics can this suite move" -- and the suite moves all sixty-three, because
# test_every_static_knob_takes_the_write_its_slider_makes walks the whole table and nudges each one.
# The copy could only ever go stale in the silent direction: adding a knob left its static
# unrestored, and the symptom is another suite behaving oddly much later in the run. The list had
# already grown twice by hand (#101 appended the clock threshold), and this ticket's three arrows
# and shields would have been the third time. Keyed by NAME through read_static/write_static, the
# same pair the panel uses, so there is one answer to how a class knob is read and written.
var _static_snapshot: Dictionary = {}
# ...and the LAYER rows, for the same reason since #1374: a zone kind's colour is class-level, so a case
# that nudges it would leave every later suite drawing zones in it. Every layer row, the simple superset.
var _layer_snapshot: Dictionary = {}


func before_test() -> void:
	_static_snapshot = {}
	for knob: Dictionary in GameKnobs.CLASS_KNOBS:
		if not knob.has("static"):
			continue
		var current: Variant = GameKnobs.read_static(knob["static"])
		if typeof(current) == TYPE_NIL:
			continue   # a missing READ arm is test_every_class_knob_resolves' finding; never write null back
		_static_snapshot[knob["static"]] = current
	var packed := SCENE
	_scene = packed.instantiate() as Node3D
	_scene.auto_play = false   # no board needed: every knob is a scene property or a class value
	get_tree().root.add_child(_scene)
	await await_idle_frame()
	var dev_overlay := _scene.get_node("Main/DevOverlay") as DevOverlay
	_game = dev_overlay.game_tool
	_layer_snapshot = {}
	for knob: Dictionary in GameKnobs.CLASS_KNOBS:
		if knob.has("layer"):
			_layer_snapshot[knob["layer"]] = GameKnobs.read_class(_scene, knob)


func after_test() -> void:
	# BEFORE the scene goes: write_static runs each knob's re-apply sweep, which reaches the live
	# overlay manager through the host.
	for name: String in _static_snapshot:
		GameKnobs.write_static(_scene, name, _static_snapshot[name])
	for knob: Dictionary in GameKnobs.CLASS_KNOBS:
		if knob.has("layer") and _layer_snapshot.has(knob["layer"]):
			GameKnobs.write_class(_scene, knob, _layer_snapshot[knob["layer"]])
	get_tree().root.remove_child(_scene)
	_scene.free()
	# Same reason as the static snapshot above: PlayerSettings._state is process-global, so a case
	# that picked an aim palette would leave every later suite drawing an aim in it (#422).
	PlayerSettings.reset_for_test()


# --- Helpers -------------------------------------------------------------------------------

# Every table whose rows are node:property and are saved into an @export declaration. There are TWO
# since #902 -- ObjectKnobs.GLOBALS holds the seven world-construction rows that moved onto the
# Tiles page -- and the laws that use this are about that SHAPE, not about which page draws a row,
# so they ask both. Deliberately NOT used by the group / row-somewhere / Reset cases below: those
# are about the Game panel itself, and a GLOBALS row is drawn elsewhere and carries no group at all.
func _declaration_tables() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.append_array(GameKnobs.KNOBS)
	out.append_array(ObjectKnobs.GLOBALS)
	return out


func _knob(node: String, prop: String) -> Dictionary:
	for knob: Dictionary in GameKnobs.KNOBS:
		if knob["node"] == node and knob["prop"] == prop:
			return knob
	return {}


func _class_knob(key: String, value: Variant) -> Dictionary:
	for knob: Dictionary in GameKnobs.CLASS_KNOBS:
		if knob.get(key) == value:
			return knob
	return {}


# A different, legal value for whatever kind this knob holds.
func _nudged(knob: Dictionary, value: Variant) -> Variant:
	# An `options` knob is an enum INDEX and carries no min/max to walk, so it has to be answered
	# before the numeric fall-through reaches for them -- the same branch DevWidgets.add_knob_row
	# takes first, and for the same reason.
	if knob.has("options"):
		var options: Array = knob["options"]
		return (int(value) + 1) % options.size()
	match typeof(value):
		TYPE_BOOL:
			return not value
		TYPE_COLOR:
			var color: Color = value
			return Color(color.r, color.g, color.b, fposmod(color.a + 0.3, 1.0))
		TYPE_INT:
			# An int property truncates a fractional nudge, so a tenth of a small range writes the
			# value it already had and a live knob reads as inert. Step at least one.
			var step_whole := maxi(1, roundi((float(knob["max"]) - float(knob["min"])) * 0.1))
			var whole: int = value
			return whole - step_whole if whole + step_whole > int(knob["max"]) else whole + step_whole
		_:
			var low: float = knob["min"]
			var high: float = knob["max"]
			var current: float = value
			var step: float = (high - low) * 0.1
			return current - step if current + step > high else current + step


func _row_for(label_text: String) -> HBoxContainer:
	return _find_row(_game, label_text)


func _find_row(node: Node, label_text: String) -> HBoxContainer:
	for child in node.get_children():
		var box := child as HBoxContainer
		if box != null and box.get_child_count() > 0:
			var label := box.get_child(0) as Label
			if label != null and label.text == label_text:
				return box
		var found := _find_row(child, label_text)
		if found != null:
			return found
	return null


func _read_file(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	return file.get_as_text()


# --- The live laws -------------------------------------------------------------------------

func test_battle3d_hands_the_game_tab_its_host() -> void:
	assert_bool(_game.has_host()).is_true()


# --- H cycles the hover selector's depth (#427 slice 2 follow-up; V until #1368) -----
#
# Here rather than in test_height_brush.gd because the key needs the REAL 3D scene: it resolves the
# overlays through GameKnobs.SELECTOR_DEPTH, the same entry the panel row edits, so a case driving a
# bare brush would prove nothing about the thing it moves.

func _key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	return event


func _overlays_3d() -> BoardOverlays:
	return _scene.get_node("BoardOverlays") as BoardOverlays


func test_h_cycles_the_selector_depth_with_dev_mode_OFF() -> void:
	# The gate that makes it a play key. The selector is up in ordinary play, so a key requiring an
	# armed terrain brush -- or dev mode at all -- would leave the thing visible and the key dead.
	var game: Node2D = _scene.get_node("Main/GameContainer/GameView/Game")
	var dev_on: bool = game.dev_mode_enabled
	assert_bool(dev_on).override_failure_message(
			"the case is not testing what it claims: dev mode is already on").is_false()
	var before: BoardOverlays.SelectorDepth = _overlays_3d().selector_depth

	game.dev_controller.handle_dev_key(_key(KEY_H))

	assert_int(_overlays_3d().selector_depth).override_failure_message(
			"H did not reach the selector outside dev mode").is_not_equal(before)


func test_h_reaches_the_selector_from_the_dev_tools_window_too() -> void:
	# The two-windows rule, which has bitten five times: a key reaches only the FOCUSED OS window, so
	# a binding handled in the game subtree alone is dead exactly where authoring leaves you. This
	# drives the overlay's own arm, so the FORWARD is asserted rather than assumed.
	var dev_overlay := _scene.get_node("Main/DevOverlay") as DevOverlay
	var before: BoardOverlays.SelectorDepth = _overlays_3d().selector_depth

	dev_overlay._input(_key(KEY_H))

	assert_int(_overlays_3d().selector_depth).override_failure_message(
			"H pressed in the dev-tools window never reached the selector").is_not_equal(before)


# #1368: the selector key used to be V, which is also the player's enemy-ranges key, so in a dev
# build every V did both. The press is read from the Input Map rather than spelled, so it follows a
# rebinding of the ranges.
func test_the_enemy_ranges_key_leaves_the_selector_alone() -> void:
	var game: Node2D = _scene.get_node("Main/GameContainer/GameView/Game")
	var bindings := InputMap.action_get_events("toggle_enemy_ranges")
	assert_bool(bindings.is_empty()).override_failure_message(
			"toggle_enemy_ranges has no binding to press").is_false()
	var before: BoardOverlays.SelectorDepth = _overlays_3d().selector_depth
	for binding: InputEvent in bindings:
		var press := binding.duplicate() as InputEventKey
		if press == null:
			continue
		press.pressed = true
		game.dev_controller.handle_dev_key(press)
		assert_int(_overlays_3d().selector_depth).override_failure_message(
				"the enemy-ranges key (%s) also moved the selector depth" % press.as_text()) \
			.is_equal(before)


func test_every_knob_resolves_against_the_real_scene() -> void:
	var unresolved: Array[String] = []
	for knob: Dictionary in _declaration_tables():
		if typeof(LookKnobs.read(_scene, knob)) == TYPE_NIL:
			unresolved.append("%s:%s" % [knob["node"], knob["prop"]])
	assert_array(unresolved).override_failure_message(
		"Knobs pointing at nothing: %s" % ", ".join(unresolved)).is_empty()


func test_every_class_knob_resolves() -> void:
	var unresolved: Array[String] = []
	for knob: Dictionary in GameKnobs.CLASS_KNOBS:
		if typeof(GameKnobs.read_class(_scene, knob)) == TYPE_NIL:
			unresolved.append(knob["label"])
	assert_array(unresolved).override_failure_message(
		"Class knobs pointing at nothing: %s" % ", ".join(unresolved)).is_empty()


func test_a_written_knob_survives_the_next_frame() -> void:
	var wanted: Array = []
	var inert: Array[String] = []
	for knob: Dictionary in _declaration_tables():
		var value: Variant = LookKnobs.read(_scene, knob)
		if typeof(value) == TYPE_NIL:
			continue
		LookKnobs.write(_scene, knob, _nudged(knob, value))
		# Compare against what the property ACCEPTED, never against what was asked for: engine
		# floats are single-precision, so a double asked for and the float stored differ in the
		# last bits and every one of these would read as a revert.
		var stored: Variant = LookKnobs.read(_scene, knob)
		if stored == value:
			inert.append("%s:%s" % [knob["node"], knob["prop"]])
			continue
		wanted.append({"knob": knob, "want": stored})
	# A knob whose nudge never registered would sail through the survival check below without
	# testing anything -- a set_indexed that silently does nothing looks identical to a value that
	# held. Fail on it separately rather than letting it hide.
	assert_array(inert).override_failure_message(
		"Knobs that did not take a write at all: %s" % ", ".join(inert)).is_empty()
	await await_idle_frame()
	await await_idle_frame()
	var reverted: Array[String] = []
	for entry: Dictionary in wanted:
		var knob: Dictionary = entry["knob"]
		if LookKnobs.read(_scene, knob) != entry["want"]:
			reverted.append("%s:%s" % [knob["node"], knob["prop"]])
	assert_array(reverted).override_failure_message(
		"Knobs the game writes back (a slider here would lie): %s" % ", ".join(reverted)).is_empty()


# The same law for the layer half, and the reason that list is measured rather than chosen.
# set_layer_modulate REPLACES a layer's albedo, so a layer something drives per frame would take a
# knob that silently reverts -- OverlayMirror._process is exactly what has to get a turn here.
func test_a_tuned_layer_colour_survives_the_mirror_poll() -> void:
	var wanted: Array = []
	var inert: Array[String] = []
	for knob: Dictionary in GameKnobs.CLASS_KNOBS:
		if not knob.has("layer"):
			continue   # the static half is asserted by the case below
		var before: Color = GameKnobs.read_class(_scene, knob)
		GameKnobs.write_class(_scene, knob,
			Color(before.r, before.g, before.b, fposmod(before.a + 0.3, 1.0)))
		var stored: Variant = GameKnobs.read_class(_scene, knob)
		if LookKnobs.same_value(stored, before):
			inert.append(knob["label"])
			continue
		wanted.append({"knob": knob, "want": stored})
	assert_array(inert).override_failure_message(
		"Layer knobs that did not take a write at all: %s" % ", ".join(inert)).is_empty()
	await await_idle_frame()
	await await_idle_frame()
	var reverted: Array[String] = []
	for entry: Dictionary in wanted:
		var knob: Dictionary = entry["knob"]
		if not LookKnobs.same_value(GameKnobs.read_class(_scene, knob), entry["want"]):
			reverted.append(knob["label"])
	assert_array(reverted).override_failure_message(
		"Layers the mirror writes back (a knob here would lie): %s" % ", ".join(reverted)).is_empty()


# ...and the STATIC half, which nothing asserted until #534 -- the comment above claimed it was
# covered and it was not. A CLASS_KNOBS row needs a hand-written arm in BOTH read_static and
# write_static; with only the read arm the row resolves, the panel draws it, the slider MOVES, and
# nothing happens. test_every_class_knob_resolves sees the read half only, and the reset case below
# writes them all but passes on one knob taking, so a single dead arm hides in it.
#
# Found by a surviving mutant while adding #534's two Playback rows: deleting write_static's
# ENVIRONMENT_HOLD arm left the whole suite green.
func test_every_static_knob_takes_the_write_its_slider_makes() -> void:
	var inert: Array[String] = []
	for knob: Dictionary in GameKnobs.CLASS_KNOBS:
		if not knob.has("static"):
			continue   # the layer half is the case above, which also has the mirror to survive
		var before: Variant = GameKnobs.read_class(_scene, knob)
		if typeof(before) == TYPE_NIL:
			continue   # a missing READ arm is test_every_class_knob_resolves' finding, not this one
		GameKnobs.write_class(_scene, knob, _nudged(knob, before))
		if LookKnobs.same_value(GameKnobs.read_class(_scene, knob), before):
			inert.append(knob["label"])
	# Through the panel's own Reset, the way test_reset_puts_every_knob_and_colour_back does it:
	# after_test snapshots seven OverlayManager statics and nothing else, so a tuned Pacing value
	# left behind here would ride into every suite after it in the run.
	_game._on_reset_pressed()
	await await_idle_frame()
	assert_array(inert).override_failure_message(
		"Static knobs whose slider moves nothing (no write_static arm): %s" % ", ".join(inert)) \
		.is_empty()


# ATTACK has no 3D-only value: the mirror pushes the 2D's modulate into the 3D every poll, so the
# knob's real target is the 2D static var and BOTH stacks move. Asserted end to end.
func test_the_attack_reach_knob_moves_both_stacks() -> void:
	var knob := _class_knob("static", "ATTACK_MODULATE")
	var tuned := Color(0.2, 0.4, 0.9, 0.6)
	GameKnobs.write_class(_scene, knob, tuned)
	assert_that(OverlayManager.attack_reach_color(null)).is_equal(tuned)   # the authority
	var om: OverlayManager = _scene.game.overlay_manager
	assert_that(om.attack_overlay.modulate).is_equal(tuned)                # the 2D, refreshed
	await await_idle_frame()
	await await_idle_frame()
	var overlays := _scene.get_node("BoardOverlays") as BoardOverlays
	assert_that(overlays.layer_modulate(BoardOverlays.Layer.ATTACK)).is_equal(tuned)   # the 3D


# The panel's own WIRE. Every other case calls the table's write directly, so without this the rows
# could be built completely disconnected and the whole suite would stay green -- two ends, no wire.
func test_dragging_a_slider_moves_the_live_property() -> void:
	var knob := _knob("BoardOverlays", "billboard_lift")
	var row := _row_for(knob["label"])
	assert_object(row).is_not_null()
	var slider := row.get_child(1) as HSlider
	var before: float = LookKnobs.read(_scene, knob)
	slider.value = before + 0.05
	assert_float(LookKnobs.read(_scene, knob)).is_equal_approx(before + 0.05, 0.0005)


# The same wire for a class knob, which reaches its value through a store rather than a property --
# a row that draws the right number and drives nothing would look identical.
func test_dragging_the_ring_alpha_slider_moves_the_static() -> void:
	var row := _row_for("Ring opacity")
	assert_object(row).is_not_null()
	var slider := row.get_child(1) as HSlider
	slider.value = 0.42
	assert_float(OverlayManager.SQUAD_RING_ALPHA).is_equal_approx(0.42, 0.0001)


# The mission clock's threshold (#101) needs a RE-APPLY, unlike most statics here: the status panel
# is push-refreshed from MissionController's write points, so with nothing happening on the board --
# which is exactly when this slider is being dragged -- the row would keep its old tint. #324's
# rule, and the failure mode is a slider that moves a value nobody can see move.
func test_moving_the_clock_threshold_repaints_a_countdown_already_on_screen() -> void:
	var game_2d: Node2D = _scene.game
	var mission: MissionController = game_2d.mission_controller
	mission.lose_conditions.assign(
		[MissionRules.LoseCondition.ROUND_LIMIT] as Array[MissionRules.LoseCondition])
	mission.round_limit = 3
	MissionStatusPanel.URGENT_ROUNDS = 0   # three rounds left is calm at this threshold
	game_2d.refresh_mission_status()
	var calm := _clock_row_color(game_2d)

	GameKnobs.write_static(_scene, "URGENT_ROUNDS", 3)   # ...and urgent at this one

	assert_bool(_clock_row_color(game_2d).is_equal_approx(calm)) \
		.override_failure_message("the static moved but the row did not repaint -- the slider does nothing until the next turn") \
		.is_false()


func test_moving_the_guard_link_inset_moves_an_arrow_already_on_the_board() -> void:
	# The clock case above, one knob along, and the reason it needed writing: EVERY other guard knob
	# re-TINTS, so `restyle_*` covers them, but the inset MOVES a sprite and its sweep is the game's
	# own redraw. Falsified 2026-08-26 by deleting that sweep arm -- all 31 cases stayed green, which
	# is #264's born-dead slider surviving the suite that exists to catch it. Nothing generic can:
	# `test_every_static_knob_takes_the_write_its_slider_makes` proves the STATIC moves, never that
	# anything on screen followed. A knob whose re-apply is bespoke needs a case of its own.
	var game_2d: Node2D = _scene.game
	for x in range(4):
		game_2d.grid.set_cell(Vector2i(x, 0), 0, Vector2i(5, 0))
	await await_idle_frame()
	var blocker: Unit = game_2d.spawn_unit(H.make_unit_data({}, Team.Faction.PLAYER), Vector2i(1, 0))
	var ward: Unit = game_2d.spawn_unit(H.make_unit_data({}, Team.Faction.PLAYER), Vector2i(2, 0))
	assert_object(ward).override_failure_message("fixture failed to spawn the pair").is_not_null()
	blocker.arm_guard(ward, blocker.get_guard_range())
	game_2d.refresh_guard_markers()
	var links: Array[Sprite2D] = game_2d.overlay_manager.guard_link_sprites
	assert_int(links.size()).override_failure_message(
		"fixture drew no link, so this case cannot speak for the sweep").is_equal(2)
	var before: Vector2 = links[1].global_position

	GameKnobs.write_static(_scene, "GUARD_LINK_HEAD_INSET", 0.0)

	# Re-read the store: the sweep REDRAWS rather than nudging, so the old sprites are freed.
	var after: Array[Sprite2D] = game_2d.overlay_manager.guard_link_sprites
	assert_int(after.size()).override_failure_message("the sweep tore the link down and left it down").is_equal(2)
	assert_bool(after[1].global_position.is_equal_approx(before)) \
		.override_failure_message("the static moved but the arrowhead did not -- the slider does nothing until the next pass") \
		.is_false()


func _clock_row_color(game_2d: Node2D) -> Color:
	var panel: MissionStatusPanel = game_2d.mission_status_panel
	for child in panel._rows.get_children():
		var label: Label = child as Label
		if label.text.begins_with("Time"):
			return label.modulate
	fail("no clock row on the mission-status panel -- the fixture never rendered one")
	return Color.BLACK


# --- The panel laws ------------------------------------------------------------------------

# --- The Playback page's filters (#520 2b slice 2) --------------------------------------------
#
# The page shows one pacing profile and one action at a time. What makes that safe is that every row
# is still BUILT and only `visible` moves -- the panel laws below walk the whole tree for a row per
# knob and never ask about visibility, so a filter that skipped building would fail them for every
# row not currently showing. These cases pin BOTH halves: hidden, and still there.

# The battle-zoom mode picker, asserted into existence rather than assumed: add_option builds an
# HBox of [Label, OptionButton], so the row lookup finds it by its label like every knob row.
func _zoom_picker() -> OptionButton:
	var row := _row_for("Battle zoom")
	assert_object(row).override_failure_message(
			"the Playback page has no battle-zoom row at all").is_not_null()
	var picker := row.get_child(1) as OptionButton
	assert_object(picker).override_failure_message(
			"the battle-zoom row is not a picker -- a three-way setting cannot be a checkbox").is_not_null()
	return picker


func _checkbox_for(text: String) -> CheckBox:
	return _find_checkbox(_game, text)


func _find_checkbox(node: Node, text: String) -> CheckBox:
	for child in node.get_children():
		var box := child as CheckBox
		if box != null and box.text == text:
			return box
		var found := _find_checkbox(child, text)
		if found != null:
			return found
	return null


func _row_visible(label_text: String) -> bool:
	var row := _row_for(label_text)
	assert_object(row).override_failure_message(
			"'%s' has no row in the panel at all -- the filter is not building it" % label_text).is_not_null()
	return row.visible


func test_the_zoom_picker_writes_the_real_player_setting() -> void:
	# Not a preview and not a panel-local copy: the same store Pacing.profile_for reads, so the
	# page cannot drift from what the player gets.
	var was := PlayerSettings.choice_of(PlayerSettings.Setting.BATTLE_ZOOM_MODE)
	var picker := _zoom_picker()
	# The COUNT rather than the labels: the list is the store's, and asserting the words here would
	# be the copy the panel deliberately does not keep.
	assert_int(picker.item_count).override_failure_message(
			"the picker does not offer every mode the store declares").is_equal(
			PlayerSettings.options_of(PlayerSettings.Setting.BATTLE_ZOOM_MODE).size())

	var target: int = PlayerSettings.BattleZoom.COMBAT_ONLY
	picker.select(target)
	picker.item_selected.emit(target)
	assert_int(PlayerSettings.choice_of(PlayerSettings.Setting.BATTLE_ZOOM_MODE)).override_failure_message(
			"picking a mode did not move the setting the game reads").is_equal(target)

	PlayerSettings.set_choice(PlayerSettings.Setting.BATTLE_ZOOM_MODE, was)


# THE WIRE, not the two ends (#647, dev ruling 2026-08-28): the pause menu's Settings page and this
# panel are two OS windows showing one value, and before this the panel latched its control at build
# time. The COLUMN half is the one that bites -- a stale picker is cosmetic, a stale filter has you
# tuning CINEMATIC_* rows while the game runs BOARD.
func test_the_dev_picker_follows_a_change_made_anywhere_else() -> void:
	PlayerSettings.set_choice(PlayerSettings.Setting.BATTLE_ZOOM_MODE, PlayerSettings.BattleZoom.ALWAYS)
	await await_idle_frame()

	# Written straight to the store, exactly as the settings page writes it -- nothing here touches
	# the panel, which is the whole point.
	PlayerSettings.set_choice(PlayerSettings.Setting.BATTLE_ZOOM_MODE, PlayerSettings.BattleZoom.OFF)
	await await_idle_frame()

	assert_int(_zoom_picker().selected).override_failure_message(
			"the dev picker still shows the old mode after the setting moved elsewhere").is_equal(
			PlayerSettings.BattleZoom.OFF)
	assert_bool(_row_visible("Base beat: your own Execute")).override_failure_message(
			"the picker followed but the COLUMN did not -- the panel is showing rows that move nothing") \
		.is_true()


func test_the_profile_filter_shows_one_column_and_hides_the_other() -> void:
	# Named rows on purpose: these two are the same dial under each profile, which is the pair the
	# dev could not read as a pair. Both must EXIST either way; only one is on screen.
	PlayerSettings.set_choice(PlayerSettings.Setting.BATTLE_ZOOM_MODE, PlayerSettings.BattleZoom.OFF)
	_game._apply_playback_filter()
	assert_bool(_row_visible("Base beat: your own Execute")).override_failure_message(
			"the board column is hidden while the board profile is live").is_true()
	assert_bool(_row_visible("Base beat")).override_failure_message(
			"the cinematic base beat is on screen while the zoom is off -- it moves nothing there").is_false()

	PlayerSettings.set_choice(PlayerSettings.Setting.BATTLE_ZOOM_MODE, PlayerSettings.BattleZoom.ALWAYS)
	_game._apply_playback_filter()
	assert_bool(_row_visible("Base beat")).is_true()
	assert_bool(_row_visible("Base beat: your own Execute")).override_failure_message(
			"the board column survived into the cinematic page").is_false()


func test_the_action_picker_shows_one_verb_at_a_time() -> void:
	_game._shown_action = BaseAction.ActionType.ATTACK
	_game._apply_playback_filter()
	assert_bool(_row_visible("Hold: an attack")).is_true()
	assert_bool(_row_visible("Linger: an attack")).override_failure_message(
			"an action's two rows did not travel together").is_true()
	assert_bool(_row_visible("Hold: a rescue")).override_failure_message(
			"every verb is on the page at once -- the picker filters nothing").is_false()

	_game._shown_action = BaseAction.ActionType.RESCUE
	_game._apply_playback_filter()
	assert_bool(_row_visible("Hold: a rescue")).is_true()
	assert_bool(_row_visible("Hold: an attack")).is_false()


# THE HALF THAT PROTECTS THE PANEL LAWS, and the reason the filter hides rather than skips: a hidden
# row is still a row. Falsified by building only the matching rows, which reds
# test_every_knob_has_a_row_somewhere_in_the_panel for every verb the picker is not showing.
func test_a_filtered_out_row_still_exists_in_the_panel() -> void:
	_game._shown_action = BaseAction.ActionType.ATTACK
	_game._apply_playback_filter()
	assert_object(_row_for("Hold: a rescue")).override_failure_message(
			"a filtered-out row was never built -- every panel law that walks the tree for it now fails") \
		.is_not_null()


# An UNTAGGED row belongs to no column and no verb, so no filter may ever touch it.
func test_an_untagged_playback_row_is_never_hidden() -> void:
	for mode in [PlayerSettings.BattleZoom.OFF, PlayerSettings.BattleZoom.COMBAT_ONLY,
			PlayerSettings.BattleZoom.ALWAYS]:
		PlayerSettings.set_choice(PlayerSettings.Setting.BATTLE_ZOOM_MODE, mode)
		_game._shown_action = BaseAction.ActionType.REV
		_game._apply_playback_filter()
		assert_bool(_row_visible("Hold: a unit goes down")).override_failure_message(
				"an Outcomes row was hidden by a filter it carries no tag for").is_true()


func test_every_knob_group_has_a_sub_tab() -> void:
	var orphans: Array[String] = []
	for knob: Dictionary in GameKnobs.KNOBS + GameKnobs.CLASS_KNOBS:
		var group: String = knob["group"]
		if not GameKnobs.GROUP_TABS.has(group) and not orphans.has(group):
			orphans.append(group)
	assert_array(orphans).override_failure_message(
		"Knob groups with no sub-tab (their rows would vanish): %s" % ", ".join(orphans)).is_empty()


func test_every_knob_has_a_row_somewhere_in_the_panel() -> void:
	var missing: Array[String] = []
	for knob: Dictionary in GameKnobs.KNOBS + GameKnobs.CLASS_KNOBS:
		if typeof(_value_of(knob)) == TYPE_BOOL:
			continue   # checkboxes are not HBox-with-label rows
		if _row_for(knob["label"]) == null:
			missing.append(knob["label"])
	assert_array(missing).override_failure_message(
		"Knobs with no row drawn anywhere: %s" % ", ".join(missing)).is_empty()


# ASK THE ONE QUESTION -- "is this addressed as node:prop?" -- rather than enumerating the kinds
# CLASS_KNOBS can hold. It listed `layer` and `static`, so #394's third kind fell through to
# LookKnobs.read, came back null, and the checkbox skip above never fired: a real setting row was
# reported as a knob with no row. An enumeration of kinds is a copy of read_class's own fork and
# goes stale every time that table learns something (Law #4, in a test helper).
func _value_of(knob: Dictionary) -> Variant:
	return LookKnobs.read(_scene, knob) if knob.has("node") else GameKnobs.read_class(_scene, knob)


func test_every_knob_has_a_tooltip() -> void:
	var untipped: Array[String] = []
	for knob: Dictionary in _declaration_tables() + GameKnobs.CLASS_KNOBS:
		if String(knob.get("tip", "")).strip_edges() == "":
			untipped.append(knob["label"])
	assert_array(untipped).override_failure_message(
		"Knobs with no tooltip: %s" % ", ".join(untipped)).is_empty()


# A tooltip is a plain Label with no autowrap, so an unwrapped one runs off the screen. The GLOBALS
# rows are measured through the LONGER of the two save-button names, since that is the sentence they
# actually wear on the Tiles page -- the shorter one would pass a line the real page wraps.
func test_no_tooltip_line_runs_too_long() -> void:
	var wide: Array[String] = []
	for knob: Dictionary in GameKnobs.KNOBS + GameKnobs.CLASS_KNOBS:
		for line: String in _game.tip_for(knob).split("\n"):
			if line.length() > 90:   # the wrapper targets 74; this catches a wrap that never ran
				wide.append(knob["label"])
				break
	for knob: Dictionary in ObjectKnobs.GLOBALS:
		for line: String in GameKnobs.declaration_tip(knob, "Save game-wide defaults").split("\n"):
			if line.length() > 90:
				wide.append(knob["label"])
				break
	assert_array(wide).override_failure_message(
		"Tooltips with an unwrapped line: %s" % ", ".join(wide)).is_empty()


# A slider has mouse_filter STOP, so Godot asks IT for the tooltip and never walks up to the label.
func test_the_tooltip_reaches_the_slider_you_hover() -> void:
	var knob := _knob("BoardOverlays", "billboard_lift")
	var slider := _row_for(knob["label"]).get_child(1) as HSlider
	assert_str(slider.tooltip_text).is_equal(_game.tip_for(knob))
	assert_str(slider.tooltip_text).is_not_empty()


# A colour knob is four sliders and a swatch, not a picker: ColorPickerButton froze the dev window
# solid the first time one was opened (dev, 2026-08-14). This tab is where every markup colour lives
# now, so the ban needs its law here rather than only next door.
func test_the_panel_builds_no_colorpicker_widgets() -> void:
	var offenders: Array[String] = []
	_walk_for_pickers(_game, offenders)
	assert_array(offenders).override_failure_message(
		"ColorPicker widgets in the Game tab (these freeze the dev window): %s"
		% ", ".join(offenders)).is_empty()


func _walk_for_pickers(node: Node, offenders: Array[String]) -> void:
	for child in node.get_children(true):   # include internal children
		if child is ColorPicker or child is ColorPickerButton:
			offenders.append("%s (%s)" % [child.name, child.get_class()])
		_walk_for_pickers(child, offenders)


func test_a_tab_with_no_host_degrades_instead_of_crashing() -> void:
	var lonely := GameTool.new()
	add_child(lonely)
	assert_bool(lonely.has_host()).is_false()
	assert_array(lonely.changed_indices()).is_empty()
	assert_array(lonely.changed_class_indices()).is_empty()
	lonely.queue_free()


# --- The save laws -------------------------------------------------------------------------
#
# Nothing here writes to disk. Each case asks the rewriter whether it COULD find what Save would
# aim at, against the real source -- which is the whole assumption, and the one that rots silently.

func test_every_knob_is_declared_in_the_script_its_node_carries() -> void:
	for knob: Dictionary in _declaration_tables():
		var path := KnobSource.script_path_for(_scene, knob)
		assert_str(path).override_failure_message(
			"no script on node '%s' -- '%s' has nowhere to save to" % [knob["node"], knob["label"]]).is_not_empty()
		var prop := KnobSource.declaration_prop(knob)
		var rewritten := KnobSource.rewrite_declaration_default(_read_file(path), prop, "1.0")
		assert_str(rewritten).override_failure_message(
			"'%s' names %s:%s, but %s declares no default for %s -- Save would write nothing and report success"
				% [knob["label"], knob["node"], knob["prop"], path, prop]).is_not_empty()


# The other half, for the table that has no node to ask: a layer's entry and a static's declaration
# both have to still be there, in the file GameKnobs names.
func test_every_class_knob_is_findable_in_the_file_it_names() -> void:
	var overlays := _read_file(GameKnobs.OVERLAYS_SCRIPT)
	var manager := _read_file(GameKnobs.OVERLAY_MANAGER_SCRIPT)
	assert_str(overlays).override_failure_message(
		"could not read %s -- this law would pass vacuously" % GameKnobs.OVERLAYS_SCRIPT).is_not_empty()
	assert_str(manager).override_failure_message(
		"could not read %s -- this law would pass vacuously" % GameKnobs.OVERLAY_MANAGER_SCRIPT).is_not_empty()
	# DERIVED from class_edits rather than re-enumerating the kinds. It WAS an if/else over `static`
	# and `layer`, so #394's third kind fell into the layer branch and asked BoardOverlays about a
	# Setting. Asking the SAVE what it would write is the same question the panel's button asks, so a
	# fourth kind arrives here already covered -- and one with no arm below rewrites nothing and reds.
	var indices := PackedInt32Array()
	for i in GameKnobs.CLASS_KNOBS.size():
		indices.append(i)
	var edits := GameKnobs.class_edits(_scene, indices)
	assert_int(edits.size()).override_failure_message(
			"class_edits skipped rows -- this law would pass vacuously over them").is_equal(
			GameKnobs.CLASS_KNOBS.size())
	for an_edit: Dictionary in edits:
		var path: String = an_edit["path"]
		var source := _read_file(path)
		assert_str(source).override_failure_message(
			"could not read %s -- this law would pass vacuously" % path).is_not_empty()
		var name: String = an_edit["name"]
		var literal: String = an_edit["literal"]
		var rewritten := ""
		match an_edit["kind"]:
			KnobSource.Kind.DECLARATION:
				rewritten = KnobSource.rewrite_declaration_default(source, name, literal)
			KnobSource.Kind.LAYER_COLOR:
				rewritten = KnobSource.rewrite_layer_color(source, name, literal)
			KnobSource.Kind.SETTING_DEFAULT:
				rewritten = KnobSource.rewrite_setting_default(source, name, literal)
		assert_str(rewritten).override_failure_message(
			"'%s' has no %s left to write in %s -- Save would report success having written nothing"
				% [an_edit["label"], name, path.get_file()]).is_not_empty()


# The half the two laws above cannot see: they ask whether the rewriter FINDS a declaration, never
# whether what it leaves behind still parses. Both failures are silent and the second is worse --
# Save reports success and the script stops loading.
#
# The live case, measured while #506 was being built: `DECLARATION_LINE` carries a `: set = _name`
# SUFFIX but has no clause for an inline `set(value):` BLOCK, so a block-form declaration matches
# anyway and the trailing colon is eaten as part of the value. `x := 0.06:` becomes `x := 0.99`,
# the block beneath it is orphaned, and BoardOverlays.gd -- which the whole 3D stack hangs off --
# is a parse error the first time a knob on it is tuned and saved. Nothing else in the suite could
# have caught it; the findable law passes, because the rewriter did find something.
#
# Rewriting with each knob's OWN literal rather than a stand-in: `var x: Color = 1.0` is a type
# error rather than a syntax one, and this law is about what Save actually writes.
func test_a_saved_knob_leaves_its_script_still_parsing() -> void:
	for knob: Dictionary in _declaration_tables():
		var path := KnobSource.script_path_for(_scene, knob)
		if path.is_empty():
			continue   # the findable law above owns that failure; do not report it twice
		var prop := KnobSource.declaration_prop(knob)
		# The DECLARATION's own value, not the knob's. A knob may name a component of one
		# (`shadow_offset:y`), and writing that float over the whole `Vector3` declaration is a type
		# error rather than the syntax fault this law is about -- it would fail on knobs that are
		# perfectly fine.
		var target := LookKnobs.target_of(_scene, knob)
		var literal := DevWidgets.literal_for(target.get(prop))
		var rewritten := KnobSource.rewrite_declaration_default(_read_file(path), prop, literal)
		if rewritten.is_empty():
			continue
		var script := GDScript.new()
		script.source_code = _without_class_name(rewritten)
		assert_int(script.reload()).override_failure_message(
			("saving '%s' would leave %s unparseable -- check how %s is declared "
			+ "(an inline `set(value):` block loses its colon; use `: set = _name`)")
				% [knob["label"], path.get_file(), prop]).is_equal(OK)


# Parsing a real script's text as an anonymous GDScript refuses outright -- "Class X hides a global
# script class" -- so the registered name comes out first. It is the one line that cannot take part
# in the corruption being checked for, and dropping it leaves the whole body, declarations and
# blocks included, to be judged exactly as written.
func _without_class_name(source: String) -> String:
	var kept := PackedStringArray()
	for line in source.split("\n"):
		if not line.strip_edges().begins_with("class_name "):
			kept.append(line)
	return "\n".join(kept)


# The measured assumption the whole tab rests on. An override authored in the scene WINS over the
# script default, so the moment one exists Save writes a line the game never reads -- and the only
# symptom would be the dev tuning the same value twice.
func test_the_scene_overrides_no_game_knob_property() -> void:
	var scene := _read_file(SCENE_PATH)
	assert_str(scene).override_failure_message(
		"could not read %s -- this law would pass vacuously" % SCENE_PATH).is_not_empty()
	for knob: Dictionary in _declaration_tables():
		if BUILT_IN_CODE.has(knob["node"]):
			# No scene block, so nothing can override it -- but it must still exist, or a misspelt
			# name would sail through here.
			assert_object(_scene.get_node_or_null(NodePath(knob["node"]))).override_failure_message(
				"battle3d builds no node '%s'" % knob["node"]).is_not_null()
			continue
		var section := _node_section(scene, knob["node"])
		assert_bool(section.is_empty()).override_failure_message(
			"Battle3D.tscn has no node '%s'" % knob["node"]).is_false()
		var override := RegEx.create_from_string(
			"(?m)^%s[ \\t]*=" % KnobSource.declaration_prop(knob))
		assert_object(override.search(section)).override_failure_message(
			"Battle3D.tscn overrides %s:%s -- the script default Save writes is no longer what the game reads"
				% [knob["node"], knob["prop"]]).is_null()


# The lines belonging to one [node ...] block, up to the next one.
#
# "." is the ROOT, matching LookKnobs.target_of -- a knob's `node` has two readers and they have to
# spell the same vocabulary, or a legal value silently reads as "no such node" here and the law
# reports a missing node instead of the override it exists to find (#498, the first row to use it).
# The root has no name this can search for, but a .tscn always writes it as the FIRST [node block.
func _node_section(scene: String, node_name: String) -> String:
	if node_name == ".":
		var root := scene.find("[node name=\"")
		if root < 0:
			return ""
		var after_root := scene.find("\n[", root + 1)
		return scene.substr(root, -1 if after_root < 0 else after_root - root)
	var start := scene.find("[node name=\"%s\"" % node_name)
	if start < 0:
		return ""
	var next := scene.find("\n[", start + 1)
	return scene.substr(start, -1 if next < 0 else next - start)


# What Save would actually emit, without emitting it: the edits are built and inspected rather than
# applied. This is where a knob that moved tables, or a colour knob aimed at the wrong file, shows
# up as a line pointed somewhere nobody reads.
func test_a_moved_knob_builds_an_edit_aimed_at_its_own_declaration() -> void:
	var knob := _knob("BoardOverlays", "billboard_lift")
	LookKnobs.write(_scene, knob, 1.42)
	var moved := _game.changed_indices()
	assert_array(moved).is_not_empty()
	var edits := KnobSource.declaration_edits(_scene, GameKnobs.KNOBS, moved, GameKnobs.KNOB_SOURCE)
	var found := {}
	for an_edit: Dictionary in edits:
		found[an_edit["name"]] = an_edit
	assert_bool(found.has("billboard_lift")).is_true()
	var billboard: Dictionary = found["billboard_lift"]
	assert_str(billboard["path"]).is_equal(GameKnobs.OVERLAYS_SCRIPT)
	assert_str(billboard["literal"]).is_equal("1.42")


func test_a_moved_layer_colour_builds_an_edit_aimed_at_the_layers_table() -> void:
	var knob := _class_knob("layer", BoardOverlays.Layer.MOVE)
	GameKnobs.write_class(_scene, knob, Color(1, 1, 0, 0.35))
	var edits := GameKnobs.class_edits(_scene, _game.changed_class_indices())
	assert_array(edits).is_not_empty()
	var move_edit := {}
	for an_edit: Dictionary in edits:
		if an_edit["name"] == "MOVE":
			move_edit = an_edit
	assert_dict(move_edit).override_failure_message(
		"the moved MOVE fill built no edit at all").is_not_empty()
	assert_str(move_edit["path"]).is_equal(GameKnobs.OVERLAYS_SCRIPT)
	assert_int(move_edit["kind"]).is_equal(KnobSource.Kind.LAYER_COLOR)
	assert_str(move_edit["literal"]).is_equal("Color(1.0, 1.0, 0.0, 0.35)")


# A reach colour is a static, so its edit is a DECLARATION aimed at the other file -- the one place
# the two class kinds visibly diverge, and the one most likely to be wired to the wrong file.
func test_a_moved_reach_colour_builds_a_declaration_edit_on_the_overlay_manager() -> void:
	var knob := _class_knob("static", "ATTACK_MODULATE")
	GameKnobs.write_class(_scene, knob, Color(0.2, 0.4, 0.9, 0.6))
	var edits := GameKnobs.class_edits(_scene, _game.changed_class_indices())
	var reach := {}
	for an_edit: Dictionary in edits:
		if an_edit["name"] == "ATTACK_MODULATE":
			reach = an_edit
	assert_dict(reach).override_failure_message(
		"the moved attack reach colour built no edit at all").is_not_empty()
	assert_str(reach["path"]).is_equal(GameKnobs.OVERLAY_MANAGER_SCRIPT)
	assert_int(reach["kind"]).is_equal(KnobSource.Kind.DECLARATION)


# --- Reset ---------------------------------------------------------------------------------

func test_nothing_is_reported_changed_until_something_moves() -> void:
	assert_array(_game.changed_indices()).is_empty()
	assert_array(_game.changed_class_indices()).is_empty()


func test_reset_puts_every_knob_and_colour_back() -> void:
	for knob: Dictionary in GameKnobs.KNOBS:
		var value: Variant = LookKnobs.read(_scene, knob)
		if typeof(value) != TYPE_NIL:
			LookKnobs.write(_scene, knob, _nudged(knob, value))
	for knob: Dictionary in GameKnobs.CLASS_KNOBS:
		var value: Variant = GameKnobs.read_class(_scene, knob)
		if typeof(value) != TYPE_NIL:
			GameKnobs.write_class(_scene, knob, _nudged(knob, value))
	assert_array(_game.changed_indices()).is_not_empty()
	assert_array(_game.changed_class_indices()).is_not_empty()
	_game._on_reset_pressed()
	assert_array(_game.changed_indices()).is_empty()
	assert_array(_game.changed_class_indices()).is_empty()
	await await_idle_frame()   # the rebuild's detached rows, or they read as orphans


# --- Saves ask first (#380's convention) -----------------------------------------------------
#
# The Game tab's save writes SOURCE FILES and the Objects tab's writes the shared tileset, so both
# ask before a byte moves -- the same convention every Update and Delete already carries, asserted
# per button in test_dev_tool_overwrite_guards.gd. These two live here because their fixtures need
# the Battle3D host that suite deliberately does not load. No case emits `confirmed`.

func _find_dialog(host: Node) -> ConfirmationDialog:
	for child in host.get_children():
		if child is ConfirmationDialog:
			return child as ConfirmationDialog
	return null


func test_save_to_source_asks_before_writing() -> void:
	var knob := _knob("BoardOverlays", "billboard_lift")
	var path := KnobSource.script_path_for(_scene, knob)
	var before := FileAccess.open(path, FileAccess.READ).get_as_text()
	LookKnobs.write(_scene, knob, 1.42)

	_game._on_save_pressed()

	assert_object(_find_dialog(_game)).is_not_null()
	# Nothing written while the question is open -- byte-identical, not just same mtime.
	assert_str(FileAccess.open(path, FileAccess.READ).get_as_text()).is_equal(before)
	assert_array(_game.changed_indices()).is_not_empty()   # still reported moved, not adopted


func test_save_cancel_writes_nothing_and_the_dialog_frees() -> void:
	var knob := _knob("BoardOverlays", "billboard_lift")
	var path := KnobSource.script_path_for(_scene, knob)
	var before := FileAccess.open(path, FileAccess.READ).get_as_text()
	LookKnobs.write(_scene, knob, 1.42)
	_game._on_save_pressed()
	var dialog := _find_dialog(_game)
	assert_object(dialog).is_not_null()

	dialog.canceled.emit()
	dialog.hide()
	await await_idle_frame()

	assert_str(FileAccess.open(path, FileAccess.READ).get_as_text()).is_equal(before)
	assert_object(_find_dialog(_game)).is_null()


func test_a_save_with_nothing_moved_never_reaches_a_dialog() -> void:
	_game._on_save_pressed()

	assert_object(_find_dialog(_game)).is_null()
	assert_str(_game._status.text).is_not_empty()


func test_save_object_fields_asks_before_writing() -> void:
	var objects := _tiles_page()
	assert_bool(objects.has_host()).is_true()

	objects._on_save_fields_pressed()

	assert_object(_find_dialog(objects)).is_not_null()


func test_saving_the_game_wide_defaults_asks_before_writing() -> void:
	var objects := _tiles_page()
	var knob: Dictionary = ObjectKnobs.GLOBALS[0]
	objects._write_global(knob, _nudged(knob, LookKnobs.read(_scene, knob)))

	objects._on_save_globals_pressed()

	assert_object(_find_dialog(objects)).override_failure_message(
		"a save that rewrites a declaration every board reads went straight to disk").is_not_null()


func test_a_defaults_save_with_nothing_moved_never_reaches_a_dialog() -> void:
	var objects := _tiles_page()

	objects._on_save_globals_pressed()

	assert_object(_find_dialog(objects)).is_null()
	assert_str(objects._status.text).is_not_empty()


# --- The game-wide defaults on the Tiles page (#902) -------------------------------------------

# THE WIRE. A row drawn on a page nobody has proved reaches the property is two correct ends with
# nothing between them (#103), and this one cannot go through _write_field -- that rebuilds the
# whole page per write and would free the slider under the dragging mouse.
func test_a_global_row_moves_the_live_property() -> void:
	var objects := _tiles_page()
	var knob: Dictionary = _global("tuft_scale")
	var before: Variant = LookKnobs.read(_scene, knob)
	var wanted: Variant = _nudged(knob, before)

	objects._write_global(knob, wanted)

	assert_float(LookKnobs.read(_scene, knob)).override_failure_message(
		"the Tiles page's global row never reached BoardMirror -- the slider moves and the board does not"
		).is_equal_approx(wanted, 0.0001)
	assert_bool(objects.has_unsaved_changes()).override_failure_message(
		"a moved game-wide default left the page reading as saved").is_true()


# Reset is the only way back once these rows left the Game tab, so losing it would strand a value
# with no door home at all.
func test_reset_puts_a_moved_default_back() -> void:
	var objects := _tiles_page()
	var knob: Dictionary = _global("tuft_scale")
	var before: Variant = LookKnobs.read(_scene, knob)
	objects._write_global(knob, _nudged(knob, before))

	objects._on_reset_globals_pressed()

	assert_float(LookKnobs.read(_scene, knob)).override_failure_message(
		"Reset did not put the game-wide default back").is_equal_approx(before, 0.0001)
	assert_bool(objects.has_unsaved_changes()).is_false()
	# Reset redraws the page, and _rebuild queue_frees every row it replaces -- deferred, so without
	# a frame they are counted as orphans (the standing gdUnit4 workaround).
	await await_idle_frame()


# The GAME-WIDE sentence has ONE home (GameKnobs.declaration_tip) and both pages read it, so a
# reworded warning cannot reach one page and not the other. Only the button name differs.
func test_a_global_row_wears_the_game_wide_warning() -> void:
	var knob: Dictionary = _global("tuft_density")
	var tip := GameKnobs.declaration_tip(knob, "Save game-wide defaults")

	assert_str(tip).override_failure_message(
		"a game-wide row on a tile's page does not say it is game-wide").contains("GAME-WIDE")
	assert_str(tip).override_failure_message(
		"the warning names the Game tab's button, which this page does not have"
		).contains("Save game-wide defaults")


# --- The ground rules reach the live board (#902) -----------------------------------------------

# game.gd wires terrain_states.fuel_source ONCE at boot, closing over the reaction list AS IT WAS
# THEN. So a ground that has just become fuel -- or stopped being it -- is invisible to the running
# fire until the source is composed again: a born-dead control otherwise (#264's shape).
#
# It lives here rather than beside the rest of #902's ground cases because it needs a HOST: the flat
# Main.tscn has no 3D scene, so the Tiles page there degrades to "no 3D host" and every wire through
# it answers vacuously.
func test_a_tick_rewires_the_live_board() -> void:
	var panel := _tiles_page()
	var game: Node2D = _scene.get_node("Main/GameContainer/GameView/Game")
	var grass := _paint_a_grass_cell(game)
	# A SENTINEL the re-wire must REPLACE, rather than comparing the source before and after. That
	# compare proves nothing and passes whatever the code does: a GDScript lambda compares by its
	# CAPTURED VALUES, and two fuel_source_for calls capture the same grid and two reaction arrays
	# holding the same objects, so they test EQUAL however often the source is recomposed. Measured
	# 2026-09-12 -- the identity version of this case went red against correct code.
	game.terrain_states.fuel_source = func(_cell: Vector2i) -> TerrainReaction: return null
	assert_object(game.terrain_states.fuel_source.call(grass)).override_failure_message(
		"the sentinel did not take, so this case cannot tell a re-wire from no re-wire").is_null()

	panel._after_ground_change("x")   # the door a tick's create and delete both end on

	assert_object(game.terrain_states.fuel_source.call(grass)).override_failure_message(
		"a tick left the board reading the fuel source it had at boot, so a ground that just became "
		+ "fuel -- or stopped being it -- goes on behaving the old way until a relaunch"
		).is_not_null()


# The terrain catalog CACHES its scan (#1213), and this page is the one runtime writer that changes
# which reaction files exist. Driven through the real door a tick's create and delete both end on,
# so no file is written: what is asserted is that the folder is read AGAIN, not what it holds.
func test_a_ground_change_makes_the_terrain_catalog_read_its_folder_again() -> void:
	var panel := _tiles_page()
	var _filled := TerrainReactionCatalog.get_all()
	var before := TerrainReactionCatalog.scans

	panel._after_ground_change("x")

	assert_int(TerrainReactionCatalog.scans).override_failure_message(
		"a tick's create or delete left the catalog answering from the list it cached before the file "
		+ "changed, so the board and the page go on seeing the old ground until a relaunch"
		).is_greater(before)
	await await_idle_frame()   # the rebuild's detached rows, or they read as orphans


func _paint_a_grass_cell(game: Node2D) -> Vector2i:
	for entry: Dictionary in ObjectKnobs.authorable_tiles(game.grid.tile_set):
		if GridUtils.terrain_kind_of(entry["data"]) != Terrain.Kind.GRASS:
			continue
		var cell := Vector2i(0, 0)
		game.grid.paint(cell, entry["source_id"], entry["coords"])
		return cell
	fail("the sheet declares no grass tile, so this case is vacuous")
	return Vector2i.ZERO


func _tiles_page() -> ObjectTool:
	var dev_overlay := _scene.get_node("Main/DevOverlay") as DevOverlay
	return dev_overlay.object_tool


func _global(prop: String) -> Dictionary:
	for knob: Dictionary in ObjectKnobs.GLOBALS:
		if knob["prop"] == prop:
			return knob
	return {}


# --- Sections by subject (#1074) -------------------------------------------------------------

# A SECTION IS DRAWN ONCE, whichever table its rows are stored in. The dev: "the dev tools need more
# headers in the Game area. Those sets of controls are a bit dense right now." So the panel builds
# GROUP-major, and a section may gather node-property rows and class-value rows under one heading --
# the reach mark's width and its colour, say. The table-major builder this replaced drew such a
# section twice, and already drew "The tear-out" twice because its rows were not contiguous.
func test_every_section_heading_is_drawn_exactly_once() -> void:
	var counts := {}
	_count_headings(_game, counts)
	var wrong: Array[String] = []
	for group: String in GameTool.section_order():
		var drawn: int = counts.get(group, 0)
		if drawn != 1:
			wrong.append("%s x%d" % [group, drawn])
	assert_array(wrong).override_failure_message(
			"Sections not drawn exactly once: %s" % ", ".join(wrong)).is_empty()


func _count_headings(node: Node, counts: Dictionary) -> void:
	for child in node.get_children():
		var label := child as Label
		if label != null and label.has_theme_color_override("font_color") \
				and label.get_theme_color("font_color") == DevWidgets.HEADING_COLOR:
			counts[label.text] = int(counts.get(label.text, 0)) + 1
		_count_headings(child, counts)


# --- The movement grid (#1074) -----------------------------------------------------------------

# A grid knob regenerates the art in BOTH views. MoveGrid is one rule each view rasterizes into a
# texture of its own, so a re-apply that reached only one would be a slider that moves the diorama
# and leaves the flat view (or the reverse) on the old grid -- and nothing in either view's own case
# could see it, because each is right about itself.
func test_a_movement_grid_knob_repaints_both_views() -> void:
	var overlays := GameKnobs.overlays_of(_scene)
	var manager := GameKnobs.overlay_manager_of(_scene)
	overlays.grid_texture()   # the diorama builds its grid lazily -- stand one up to be restyled
	assert_object(manager.move_grid_texture()).override_failure_message(
			"the flat view generated no grid, so this case cannot see its claim").is_not_null()
	var knob := _class_knob("static", "GRID_FILL_ALPHA")

	GameKnobs.write_class(_scene, knob, 0.1)
	GameKnobs.write_class(_scene, knob, 0.9)
	assert_float(_centre_alpha(overlays.grid_texture())).override_failure_message(
			"the diorama's grid kept its old inner fill").is_equal_approx(0.9, 0.01)
	var source := manager.move_overlay.tile_set.get_source(0) as TileSetAtlasSource
	assert_float(_centre_alpha(source.texture)).override_failure_message(
			"the flat view's tileset kept its old inner fill").is_equal_approx(0.9, 0.01)


# ...and the payload inset (#1058 D2b), for the same reason: InsetSquare is one rule each view
# rasterizes into a texture of its own. Asked at a texel inside the margin the new share opens.
func test_the_payload_inset_knob_repaints_both_views() -> void:
	var overlays := GameKnobs.overlays_of(_scene)
	var manager := GameKnobs.overlay_manager_of(_scene)
	overlays.inset_texture()   # built lazily, like the grid -- stand one up to be restyled
	assert_object(manager.payload_inset_texture()).override_failure_message(
			"the flat view generated no inset, so this case cannot see its claim").is_not_null()
	var knob := _class_knob("static", "PAYLOAD_INSET")

	GameKnobs.write_class(_scene, knob, 0.0)
	GameKnobs.write_class(_scene, knob, 0.4)
	assert_float(_edge_alpha(overlays.inset_texture())).override_failure_message(
			"the diorama's payload square kept its old size").is_equal(0.0)
	assert_float(_edge_alpha(manager.payload_inset_texture())).override_failure_message(
			"the flat view's payload square kept its old size").is_equal(0.0)


# A texel a quarter of the way in: inside any square a share of 0 leaves, outside one 0.4 leaves.
func _edge_alpha(texture: Texture2D) -> float:
	var img := texture.get_image()
	return img.get_pixel(img.get_width() / 4, img.get_height() / 2).a


func _centre_alpha(texture: Texture2D) -> float:
	var img := texture.get_image()
	return img.get_pixel(img.get_width() / 2, img.get_height() / 2).a


# --- The aim-palette notice (#422) ---------------------------------------------------------

func test_the_panel_says_when_a_palette_has_made_the_aim_knobs_inert() -> void:
	# The dev's colour knobs write the DEFAULT palette (his call, 2026-09-01: the alternatives are
	# authored in source and nowhere else). So while the player is on another palette, the three aim
	# rows in the Aiming section move a value the board is not currently reading -- #264's
	# born-dead slider, except CORRECT, which is exactly why it has to be said rather than fixed.
	#
	# POLLED, not latched, and that is the half worth pinning: the settings page is a SECOND OS
	# WINDOW and can be moved while this one is open, which is the live bug #647's ruling was made
	# about. A notice built once would be right until the moment it mattered.
	PlayerSettings.reset_for_test()
	var notice: Label = _game._palette_notice
	assert_object(notice).override_failure_message(
			"the Aiming section built no palette notice at all").is_not_null()
	assert_bool(notice.visible).override_failure_message(
			"the notice is showing while the player is on the Default palette, which the knobs DO reach"
			).is_false()

	PlayerSettings.set_choice(PlayerSettings.Setting.AIM_PALETTE,
			PlayerSettings.AimPalette.HIGH_CONTRAST)
	await await_idle_frame()
	await await_idle_frame()

	assert_bool(notice.visible).override_failure_message(
			"a palette went live and the panel never said the aim knobs had stopped reaching the board"
			).is_true()
	# The store's OWN label, never a copy typed here -- the rule the battle-zoom picker follows.
	var labels: Array = PlayerSettings.options_of(PlayerSettings.Setting.AIM_PALETTE)
	assert_str(notice.text).override_failure_message(
			"the notice does not name the palette the player is actually on").contains(
			str(labels[PlayerSettings.AimPalette.HIGH_CONTRAST]))


# --- A player setting shown on this tab (#394) ----------------------------------------------

func test_a_setting_row_follows_the_store_rather_than_latching_it() -> void:
	# The #647 ruling on a checkbox: the pause menu's Settings page is a SECOND OS WINDOW and can be
	# moved while this one is open, so a control built once goes stale exactly when both are on
	# screen. What is asserted is the POLL -- the store is written from outside the panel entirely.
	PlayerSettings.reset_for_test()
	var setting := PlayerSettings.Setting.UNHOVERED_BAR_NUMBERS
	var box: CheckBox = _game._setting_checks.get(setting)
	assert_object(box).override_failure_message(
			"the Game tab built no control for the unhovered-bar-numbers setting").is_not_null()
	assert_bool(box.button_pressed).override_failure_message(
			"the row did not start on the store's own value").is_equal(
			bool(PlayerSettings.value_of(setting)))

	PlayerSettings.set_on(setting, not PlayerSettings.is_on(setting))
	await await_idle_frame()
	await await_idle_frame()

	assert_bool(box.button_pressed).override_failure_message(
			"the setting moved elsewhere and this panel went on showing the old value"
			).is_equal(PlayerSettings.is_on(setting))

func test_a_setting_row_writes_the_real_preference() -> void:
	# The other direction, and the reason there is no panel-local copy: pressing here changes what
	# the PLAYER has set, which is what "one value, one store" means for a control on two surfaces.
	PlayerSettings.reset_for_test()
	var setting := PlayerSettings.Setting.UNHOVERED_BAR_NUMBERS
	var box: CheckBox = _game._setting_checks.get(setting)
	assert_object(box).is_not_null()
	var want := not PlayerSettings.is_on(setting)

	box.button_pressed = want   # what a click does -- through the control's own state
	await await_idle_frame()

	assert_bool(PlayerSettings.is_on(setting)).override_failure_message(
			"the dev checkbox moved and the player's setting did not").is_equal(want)


# --- The ask NAMES what it is about to write (#394) ------------------------------------------

func test_the_save_confirm_names_the_rows_it_would_write() -> void:
	# A count alone was enough while this panel was the only writer of every row it can save. A
	# SETTING row breaks that: the pause menu's Settings page writes the same store, so a preference
	# flipped THERE reads as changed here and would ride into the next Save as the shipped default --
	# and #380's ask-first cannot do its job while it only says how many.
	PlayerSettings.reset_for_test()
	var setting := PlayerSettings.Setting.UNHOVERED_BAR_NUMBERS
	var knob := _class_knob("setting", setting)
	assert_bool(knob.is_empty()).override_failure_message(
			"no CLASS_KNOBS row names the unhovered-bar-numbers setting").is_false()

	# Written from OUTSIDE the panel entirely -- the whole point is that this row can move without
	# anyone touching the Game tab.
	PlayerSettings.set_on(setting, not PlayerSettings.is_on(setting))
	_game._on_save_pressed()

	var dialog := _find_dialog(_game)
	assert_object(dialog).override_failure_message("the save never reached its confirm").is_not_null()
	assert_str(dialog.dialog_text).override_failure_message(
			"the ask does not say WHICH rows it would write, so a preference set on the Settings page "
			+ "would become the shipped default unannounced").contains(String(knob["label"]))

	dialog.canceled.emit()
	dialog.hide()
	await await_idle_frame()

func test_the_save_confirm_stops_counting_rows_out_past_a_dozen() -> void:
	# A dialog listing sixty labels is one nobody reads, which is the failure the list exists to fix.
	# Driven through the real formatter rather than the panel: reaching thirteen moved rows by hand
	# would be pinning which knobs happen to be tunable, not the wrapping rule.
	var many := PackedInt32Array()
	for i in mini(GameTool.CONFIRM_LIST_MAX + 3, GameKnobs.KNOBS.size()):
		many.append(i)
	assert_int(many.size()).override_failure_message(
			"KNOBS is too short for this case to mean anything").is_greater(GameTool.CONFIRM_LIST_MAX)

	var text := _game._moved_labels(many, PackedInt32Array())
	assert_int(text.split("\n").size()).override_failure_message(
			"the list did not cap at CONFIRM_LIST_MAX plus its own summary line").is_equal(
			GameTool.CONFIRM_LIST_MAX + 1)
	assert_str(text).contains("and %d more" % (many.size() - GameTool.CONFIRM_LIST_MAX))


# --- The Camera page says what the player's steps are scaling (#394) -------------------------

func test_the_camera_page_is_quiet_while_every_step_is_normal() -> void:
	# The ordinary case. A step never makes a camera knob INERT -- it multiplies it -- so there is
	# nothing to say until one is off Normal, and a permanent line would be noise on every page load.
	PlayerSettings.reset_for_test()
	await await_idle_frame()
	await await_idle_frame()
	var notice: Label = _game._scale_notice
	assert_object(notice).override_failure_message(
			"the Camera handling group built no scale notice at all").is_not_null()
	assert_bool(notice.visible).override_failure_message(
			"the notice is showing while every camera step is Normal").is_false()

func test_the_camera_page_names_the_step_and_its_factor() -> void:
	# POLLED, like the palette notice and the zoom picker: the Settings page is a second OS window.
	# What is asserted is the store's OWN title and CameraRig3D's OWN factor reaching the label --
	# neither is copied into the panel, so neither can drift.
	PlayerSettings.reset_for_test()
	var setting := PlayerSettings.Setting.MOUSE_SENSITIVITY
	PlayerSettings.set_choice(setting, PlayerSettings.Scale.FASTER)
	await await_idle_frame()
	await await_idle_frame()

	var notice: Label = _game._scale_notice
	assert_bool(notice.visible).override_failure_message(
			"a camera step went off Normal and the panel never said the rows below are scaled"
			).is_true()
	assert_str(notice.text).override_failure_message(
			"the notice does not name the setting doing the scaling").contains(
			PlayerSettings.title_of(setting))
	assert_str(notice.text).override_failure_message(
			"the notice does not name the factor the board is applying").contains(
			String.num(CameraRig3D.scale_of(setting), 2))

	PlayerSettings.reset_for_test()
	await await_idle_frame()
	await await_idle_frame()
	assert_bool(notice.visible).override_failure_message(
			"the notice stayed up after every step went back to Normal").is_false()
