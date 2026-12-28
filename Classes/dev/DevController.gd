extends Node
class_name DevController

# Dev-only board manipulation, pulled out of game.gd (#22): unit move/duplicate arming,
# tile-brush paint/erase, and map resize. Holds a back-ref to the Game coordinator for the
# board primitives it needs. Isolating this keeps the shipping coordinator clean and the dev
# glue strippable. Also the one home for the dev KEYS (F1/F2/Shift+F3, #154 -- plain F3 became the
# PLAYER's in #1050; F4, F5 and Space's spawn joined in #1446) -- see handle_dev_key.

enum PendingAction { NONE, MOVE, DUPLICATE }

var game   # the Game coordinator (Node2D); set by game._ready()

# Injectable brush-cell source (#231), the HoverPresenter.pointer_source twin: a host whose
# pointer is NOT this viewport's mouse (the 3D picker) supplies the brush cell directly.
# Applied inside _mouse_cell(), so paint, erase and the ghost poll inherit it from ONE place.
# Unset = the mouse derivation below, i.e. the flat 2D game is untouched.
var cell_source: Callable

# Its corner-mode twin (#427 slice 4): which grid VERTEX the pointer has hold of. A separate source
# rather than a derivation off cell_source, because the answer changes WITHIN a cell -- a host
# supplying only the cell has already thrown away the half of the pointer this needs.
var vertex_source: Callable

var _pending_action: PendingAction = PendingAction.NONE
var _pending_unit: Unit = null
var _brush_painting := false
var _brush_erasing := false
var _brush_ghost: TileMapLayer = null

# The undo history (#391), owned HERE rather than by the Tile Brush panel: the brush's strokes and
# the panel's board-wide buttons are both authoring edits, and the keys reach this node from either
# OS window. The panel is a reader.
var history := BoardHistory.new()
var _stroke_open := false
# Which zoom animation K plays next (#629). Starts before the first so one press plays the first.
var _zoom_animation := -1

# Fires whenever the history moved -- a step recorded, an undo, a redo, a board load. The panel's
# Undo/Redo row greys off this rather than polling, since every writer is right here.
signal history_changed

# --- dev keys ---

# The dev layer sits ABOVE the game rules: ALWAYS keeps these keys alive while ModalLock has the
# Game subtree DISABLED. A freeze stops callbacks, not method calls, so the frozen collaborators
# below still answer.
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# The history belongs to ONE board (#391). game is assigned before add_child, so the manager
	# resolves here; without the wire, undoing after a load pastes the previous board's terrain
	# onto this one -- a stack outliving its subject.
	if game != null and game.scenario_manager != null:
		game.scenario_manager.board_loaded.connect(_on_board_loaded)

func _on_board_loaded() -> void:
	history.reset(game.scenario_manager.capture_board())
	history_changed.emit()

func _input(event: InputEvent) -> void:
	handle_dev_key(event, get_viewport())

# EVERY dev key, in one PUBLIC entry, because this node can only ever hear HALF of them.
#
# The project runs two real OS windows (dev tools unembedded), and a key event reaches only the
# FOCUSED one. This node lives in the game subtree, so F1/F2/Shift+F3 and Z/C were all dead
# whenever the dev-tools window had focus -- which is exactly where authoring puts you: pick a tile from the
# palette, then press Z to turn the rise, and nothing happens until you click the game window back.
# Reported in play against #340 (dev: "maybe the 5th time this issue has bit us").
#
# DevOverlay._input forwards here rather than reimplementing anything: two windows are two INPUT
# SOURCES for one set of bindings, never two sets. Idempotent by construction -- only one window has
# focus, so exactly one caller fires per event.
#
# `window` is the viewport the event arrived in; both entries pass their own (#1446). It answers the
# two questions only a window can. Is someone TYPING there: Godot runs _input BEFORE the GUI, so a
# focused LineEdit/TextEdit shields nothing unasked, and the game window's report note and player
# name fired H/P/N/K until this asked. And where to spend a key that must reach nothing else. Null
# for a caller with no window, a test driving the bindings directly.
func handle_dev_key(event: InputEvent, window: Viewport = null) -> void:
	if not DevTools.enabled():
		return
	if window != null and event is InputEventKey:
		var focused := window.gui_get_focus_owner()
		if focused is LineEdit or focused is TextEdit:
			return   # a SpinBox edits through a LineEdit too, so this covers the level/size fields
	if _handle_spawn_key(event) and window != null:
		window.set_input_as_handled()   # the dev window's focused Button takes SPACE as ui_accept
	if event.is_action_pressed("toggle_dev_overlay"):
		_toggle_dev_overlay()
	elif event.is_action_pressed("dev_reset_scenario"):
		game.scenario_manager.reload_current()
	elif event.is_action_pressed("dev_report_instant"):
		# SHIFT+F3 SINCE #1050, plain F3 having become the player's card. No exact_match needed on
		# THIS side: the event would have to carry the modifier this binding requires, and a plain
		# F3 does not -- it is only the unmodified action that matches a modified press, which is
		# why game.gd's player check is the one that asks for an exact match.
		#
		# The zero-friction path: no card, no note, nothing covering the board, so it is the one
		# caller that lets report() grab its own frame.
		var state_name: String = game.GameState.keys()[game.game_state]
		var reporter: BugReporter = game.bug_reporter
		reporter.report(state_name, BugReporter.Kind.BUG, "", null)
	_handle_pause_key(event)
	_handle_keyframe_key(event)
	_handle_view_key(event)
	_handle_readout_key(event)
	_handle_selector_key(event)
	_handle_zoom_animation_key(event)
	_handle_brush_keys(event)
	_handle_undo_keys(event)


# SPACE spawns while the Spawn page is armed (#1446). It lived in both hosts' _unhandled_input, so it
# was dead from the dev window, where a spawn is set up, and Space clicked that window's focused
# button instead. The hosts keep Space's other meaning, the recentre, and stand it down while
# spawn_armed() is true, so the two stay apart whichever handler hears the press first.
#
# True = the press is SPENT. Every edge of the key belongs to the spawn while armed, so the release
# cannot click a button either; only a fresh press spawns. Refused under a card or a locked board,
# the gates both hosts asked: a spawn is a board edit, and that is what ModalLock exists to stop.
func _handle_spawn_key(event: InputEvent) -> bool:
	var key := event as InputEventKey
	if key == null or key.keycode != KEY_SPACE or not spawn_armed():
		return false
	if ModalLock.any_open(get_tree()) or game._board_locked_for_player():
		return false
	if key.pressed and not key.echo:
		game.dev_overlay.spawn.try_spawn_at(_mouse_cell())
	return true


# F4 swaps the 3D view for the flat 2D game, Shift+F4 for the corner debug view (#1446: from
# battle3d._unhandled_input, dead from the dev window). The view is the host's, so the key reaches it
# the way N reaches the recording. It already sat above ModalLock there (#154), and still does.
func _handle_view_key(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or key.keycode != KEY_F4:
		return
	var overlay: DevOverlay = game.dev_overlay
	var host: Node3D = null if overlay == null else overlay.host_3d
	if host == null:
		return   # a flat Main.tscn launch has no other view to swap to
	host.call(&"swap_view", key.shift_pressed)


# F5 toggles the elevation readout (#257; #1446 moved it from game.gd's _unhandled_input, frozen under
# a modal and dead from the dev window). It works under a card now, like F4: a readout edits nothing.
# The readout draws on the FLAT board, so only where that board is the whole view, which
# board_input_delegated is derived from (battle3d._apply_input_ownership): FLAT_2D, or a bare Main.tscn.
func _handle_readout_key(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or key.keycode != KEY_F5:
		return
	if game.board_input_delegated or game.height_debug_overlay == null:
		return
	var readout: HeightDebugOverlay = game.height_debug_overlay
	readout.toggle()


# P freezes the pass mid-blow and hands the dev the camera (#705), so a shot can be SHOWN rather than
# described. Only while playback owns the board: outside a pass the camera is already his, and there
# is nothing to freeze. The pause itself is Pacing's (one reason in the one time-scale writer); the
# camera's half -- taking it, and cutting back to the director's frame -- is battle3d's.
func _handle_pause_key(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or key.ctrl_pressed or key.shift_pressed:
		return
	if key.physical_keycode != KEY_P:
		return
	if not Pacing.dev_paused() and not game.playback_owns_board():
		return
	Pacing.set_dev_paused(not Pacing.dev_paused())


# N drops a key pose while paused, Shift+N clears them (#705 slice 2). The recording is the 3D host's
# -- it owns the rig, the shot table and the pass clock -- so the key reaches it the way H reaches
# the selector: through the host the dev window was handed, never a path up out of the game subtree.
func _handle_keyframe_key(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or key.ctrl_pressed:
		return
	if key.physical_keycode != KEY_N:
		return
	var overlay: DevOverlay = game.dev_overlay
	var host: Node3D = null if overlay == null else overlay.host_3d
	if host == null:
		return   # a flat Main.tscn launch has no camera to record
	if key.shift_pressed:
		host.call(&"clear_keyframes")
	else:
		host.call(&"add_keyframe")


# H cycles how deep the 3D hover selector reads (#427 slice 2 follow-up). A TOP-LEVEL dev key rather
# than one of the brush keys below, and the distinction is load-bearing: the selector is up in
# ORDINARY PLAY, so requiring an armed terrain brush -- or dev mode at all -- would leave the thing
# it moves visible and the key that moves it dead. Only DevTools.enabled() gates it, which is what
# makes it a tuning door rather than a player control.
#
# It was V until #1368. V is the player's enemy ranges, and neither handler consumes the press, so
# every V did both: the key must be one nothing else live answers to (test_controls_coverage.gd).
#
# Here rather than in battle3d for the two-windows rule: this entry is forwarded from BOTH OS
# windows (DevOverlay._input), and a key handled in the 3D scene alone is dead whenever the dev-tools
# window has focus -- which is exactly where authoring leaves you.
func _handle_selector_key(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or key.ctrl_pressed:
		return
	if key.physical_keycode != KEY_H:
		return
	# Resolved through the KNOB rather than a node path of its own: the Game tab's row edits this
	# same property, and two spellings of where it lives is how a key and a panel come to disagree.
	var overlay: DevOverlay = game.dev_overlay
	var host: Node3D = null if overlay == null else overlay.host_3d
	var overlays := LookKnobs.target_of(host, GameKnobs.SELECTOR_DEPTH) as BoardOverlays
	if overlays == null:
		return   # a flat Main.tscn launch has no 3D selector to deepen
	overlays.selector_depth = BoardOverlays.SelectorDepth.LEVEL \
			if overlays.selector_depth == BoardOverlays.SelectorDepth.HALF \
			else BoardOverlays.SelectorDepth.HALF

# K plays the selected unit's zoom animations, one per press (#629). It exists for the one question
# no test can answer: whether a combat sprite READS at the board's texel density, which is tuned for
# map art. A dev key rather than a panel because there is nothing here to tune yet.
#
# THERE IS NOTHING FOR IT TO FIND TODAY, and that is deliberate rather than rot (#139, 2026-09-14).
# Every zoom set the project had was cut from a Fire Emblem rip, so it went out with the rest of that
# art; the guard below now warns for every unit. This stays because the door is what #603 comes back
# to once #635 builds the timing-authoring tool the dev is waiting on -- the machinery under it
# (SpriteAnimator, UnitSprite3D.play_animation) drives ANY SpriteFrames and is unfed, not dead.
#
# The set is found by CONVENTION -- `Resources/ZoomAnimations/<art family>.tres` -- and NOT off a
# field on UnitData. Where a unit's animations are authored is #603's fork 3 and is deliberately
# unpicked (per weapon family? per unit? one shared vocabulary?), so adding the field now would be
# pre-building a seam whose shape is still an open question. A convention costs nothing to delete.
#
# Here rather than in battle3d for the two-windows rule: this entry is forwarded from BOTH OS
# windows, and a key handled in the 3D scene alone is dead whenever the dev-tools window has focus.
func _handle_zoom_animation_key(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or key.ctrl_pressed:
		return
	if key.physical_keycode != KEY_K:
		return
	var unit: Unit = game.selected_unit
	if unit == null:
		return
	var overlay: DevOverlay = game.dev_overlay
	var host: Node3D = null if overlay == null else overlay.host_3d
	if host == null or not host.has_method("sprite_for"):
		return   # a flat Main.tscn launch has no 3D sprite to animate
	var sprite: UnitSprite3D = host.call("sprite_for", unit)
	if sprite == null:
		return

	# Keyed on the MAP SPRITE, never on the unit's name -- a zoom set is the same ART FAMILY as the
	# map art, so a set for `MapSprites/Warlock.png` is named `ZoomAnimations/Warlock.tres`.
	# A character is NOT its sprite: when this last had art to find, the one unit it could be tried
	# against was named **Celest** and drawn with the Sage art, so keying on display_name found
	# nothing, for every unit, always. The AUTHORED `unit_data.map_sprite` rather than the live
	# Sprite2D's texture, since a family is a fact about the art and must not depend on what the
	# unit is doing.
	var art: Texture2D = null if unit.unit_data == null else unit.unit_data.map_sprite
	var family := "" if art == null else art.resource_path.get_file().get_basename()
	if family.is_empty():
		return
	var path := "res://Resources/ZoomAnimations/%s.tres" % family
	if not ResourceLoader.exists(path):
		push_warning("%s is drawn with '%s', which has no zoom animation set (looked for %s)"
				% [sprite.display_name, family, path])
		return
	var frames: SpriteFrames = load(path)
	var names := frames.get_animation_names()
	if names.is_empty():
		return
	_zoom_animation = (_zoom_animation + 1) % names.size()
	var chosen := StringName(names[_zoom_animation])
	if sprite.play_animation(frames, chosen):
		print("[#629] %s plays '%s' (%.2fs)"
				% [sprite.display_name, chosen, SpriteAnimator.length_of(frames, chosen)])


# Every key the brush's SHAPE answers to. Z / C turn its ramp rise (#260 follow-up) and X cycles
# how far that rise climbs (#427 slice 2) -- so it was named _handle_rise_keys until X made that
# plainly wrong. The Q/E detent idiom applied to authoring, with the rarely-touched steepness off the
# compass keys rather than on them. Every key here needs an ARMED brush, which is what separates them
# from the top-level dev keys above: H is not one of them, because the thing it moves is up in
# ordinary play.
# Hardcoded physical keycodes rather than Input Map actions, matching the Q/E precedent in
# CameraRig3D -- and project.godot is the one file concurrent PRs reliably collide on.
# Here rather than game.gd because that arm dies under a modal (#154), and because these keys are
# dev-layer exactly like F1/F2/Shift+F3.
func _handle_brush_keys(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return   # echo: holding the key must not spin the rise
	if key.ctrl_pressed:
		return   # Ctrl+Z is the board undo (#391) -- it must not ALSO turn the rise
	var brush := _shape_brush()
	if brush == null:
		return
	match key.physical_keycode:
		KEY_Z:
			brush.cycle_rise(-1)
		KEY_X:
			brush.cycle_climb()   # #427 slice 2: between the two turn keys, because it is the same gesture
		KEY_C:
			brush.cycle_rise(1)

# Ctrl+Z / Ctrl+Shift+Z / Ctrl+Y (#391). Hardcoded physical keycodes for the reason the brush keys
# above are: project.godot is the one file concurrent PRs reliably collide on. Both redo spellings,
# because both are muscle memory and the branch costs a line.
#
# Gated on DEV_MODE (inside undo_board/redo_board, history_block_reason) but deliberately NOT on
# brush_armed(): you untick the brush, then think better of the last stroke, and a history reachable
# only while the checkbox is ticked would be shut exactly then.
#
# Both windows reach here through handle_dev_key's focus guard, so Ctrl+Z while typing a scenario
# name stays that field's own text undo, which is right.
func _handle_undo_keys(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or not key.ctrl_pressed:
		return
	match key.physical_keycode:
		KEY_Z:
			if key.shift_pressed:
				redo_board()
			else:
				undo_board()
		KEY_Y:
			redo_board()

func _toggle_dev_overlay() -> void:
	var overlay: DevOverlay = game.dev_overlay
	if overlay == null:
		return
	if not overlay.visible:
		overlay.show_beside()
		game.set_dev_mode(true)
	else:
		game.set_dev_mode(not game.dev_mode_enabled)   # toggle the INTENT, never infer from game_state

# --- unit move / duplicate ---

func arm_move(unit: Unit) -> void:
	_pending_action = PendingAction.MOVE
	_pending_unit = unit

func arm_duplicate(unit: Unit) -> void:
	_pending_action = PendingAction.DUPLICATE
	_pending_unit = unit

func is_armed() -> bool:
	return _pending_action != PendingAction.NONE

func resolve_pending(cell: Vector2i) -> void:
	var unit := _pending_unit
	var action := _pending_action
	_pending_action = PendingAction.NONE   # consume regardless, so we never get stuck armed
	_pending_unit = null
	if not is_instance_valid(unit):
		return
	# The cursor's own rule (#1432): spawn's, plus the plan's destinations. The unit's own cell is
	# occupied, so a Move onto it is a no-op.
	if not RulesService.can_place_at(game._board(), cell):
		return
	match action:
		PendingAction.MOVE:
			unit.movement.set_cell(cell)             # set_cell snaps world position too
			if not RulesService.drowns_in(cell, unit.state, game._board()):
				unit.leave_water()                   # a body dragged ashore is out of the water (#1779)
		PendingAction.DUPLICATE:
			duplicate_unit(unit, cell)
	# Both arms (#1360): a Move changes where an attacker stands, and a Duplicate copies its gear
	# AFTER spawn_unit's own drop. Then the squad's plan, whose orders were authored from the old cell.
	game.drop_threat_field()
	if action == PendingAction.MOVE:
		game._repaint_squad_plan(unit.squad)
	# A dev-armed placement marks the header directly (#259 rework round 2 -- the edit sweep); play
	# marks it through ScenarioManager.play_version since #1182. Reached through the overlay ref the
	# F1 toggle already holds; null in a demo build, where there is no scenario header to tell.
	if game.dev_overlay != null:
		game.dev_overlay.scenario_header.mark_modified()
	game.mission_log.note_dev_intervention()   # #53: a spawn is a board move a replay cannot know about

# Independent copy of `source` at `cell` (#1367): the loader's spawn + apply_unit_state, fed a
# capture of the source -- the one way unit state is copied, which clears the spawn's seeded kit and
# re-links prosthetics by carried instance. UnitData is duplicated so the copy has no character-file
# provenance. Not copied: the cell, the squad (spawn makes a solo one), the placement fields, and
# an armed watch, which is anchored to the source's cell.
func duplicate_unit(source: Unit, cell: Vector2i) -> Unit:
	var data: UnitData = source.unit_data.duplicate(true)
	var copy: Unit = game.spawn_unit(data, cell)
	if copy == null:
		return null
	var entry := ScenarioUnitEntry.new()
	entry.capture_unit_state(source)
	entry.apply_unit_state(copy)
	copy.lapse_watch()
	return copy

# --- tile brush / map resize ---

# Is the brush armed and taking mouse input? Asked by game.gd's 2D input arm, Battle3D's 3D
# arm (#231) and the ghost poll below -- ONE predicate, so a third caller cannot drift a third
# answer. Deliberately NOT paint_mode-aware: every mode paints, only the ghost is TERRAIN-only.
#
# The PAGE clause (2026-08-23) makes a stale `brush_active` unrepresentable rather than merely
# prevented: leaving the Tile Brush page already calls deactivate(), and that stays -- it unticks
# the box for the human -- but the rules now read the STATE instead of trusting an event to have
# fired. Same rule as SPACE one file over: a page's input belongs to the page.
func brush_armed() -> bool:
	if game.game_state != game.GameState.DEV_MODE or game.dev_overlay == null:
		return false
	return game.dev_overlay.showing(game.dev_overlay.tile_brush) \
		and game.dev_overlay.tile_brush.brush_active

# May SPACE spawn right now? DEV_MODE *and* the Spawn page (dev, 2026-08-23: "I should only be able
# to spawn units while the unit spawning window is up"). Both halves, and that is not belt-and-braces:
# Spawn is the overlay's BOOT page, so the page test alone is true before dev mode is ever entered --
# measured, it made SPACE try to spawn during ordinary play instead of recentring the camera.
#
# Here rather than in either handler because there are THREE readers: the spawn key itself
# (_handle_spawn_key) and the two hosts' Space arms, which stand their recentre down on it.
# brush_armed() above combines the same two kinds of fact for the same reason.
func spawn_armed() -> bool:
	if game.game_state != game.GameState.DEV_MODE or game.dev_overlay == null:
		return false
	return game.dev_overlay.showing(game.dev_overlay.spawn)


# Both buttons are hold-to-drag (erase gained it 2026-08-12); paint wins if both are held.
func handle_tile_brush(event) -> void:
	if event is InputEventMouseButton:
		# The wheel is read FIRST and returns (#260), so it can never reach the drag flags below:
		# scrolling to change the level mid-stroke must not end the stroke. Godot emits a press AND
		# a release per notch, hence the pressed gate -- otherwise every notch counts twice.
		if event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if event.pressed and wheel_is_brush_level(event):
				_nudge_elevation(1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1)
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			_brush_painting = event.pressed
			if event.pressed:
				_begin_stroke()
				_paint()
			else:
				_end_stroke()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_brush_erasing = event.pressed
			if event.pressed:
				_begin_stroke()
				_erase()
			else:
				_end_stroke()
	elif event is InputEventMouseMotion:
		if _brush_painting:
			_paint()
		elif _brush_erasing:
			_erase()

# --- undo (#391) ---

# A STROKE is the step: mouse-down to mouse-up, however many cells it crossed and whatever mode it
# was in. The wheel is read and returned before the drag flags above, so changing the paint level
# mid-stroke still cannot end one.
func _begin_stroke() -> void:
	if _stroke_open:
		return   # the other button was already down: one gesture, already open
	_stroke_open = true
	# A dev tool is about to move a board a run may be recording (#53): flag it, so a replay of that
	# run is known-untrustworthy instead of silently diverging. One stroke covers all five paint
	# modes plus Resize Map, Clear Tile States, Step Gas and Clear Gas, which is why it is the
	# honest hook.
	game.mission_log.note_dev_intervention()
	history.begin(game.scenario_manager.capture_board())

# `whole`: the fields a board-wide wipe leaves the authored board holding exactly as shown (#1507).
func _end_stroke(whole: Array[StringName] = []) -> void:
	if _brush_painting or _brush_erasing:
		return   # the other button is still down -- the gesture has not ended yet
	if not _stroke_open:
		return   # a release whose press landed in the other OS window
	_stroke_open = false
	_commit_step(whole)

# A board-wide act is one step exactly as a stroke is; resize_map and clear_tile_states bracket
# themselves with these two. Every authoring write to a store play also writes (tile states, gas) goes
# inside one, or the authored board never sees it and an authored save leaves it out (#1507).
func _commit_step(whole: Array[StringName] = []) -> void:
	if history.commit(game.scenario_manager.capture_board(), _has_ground, whole):
		history_changed.emit()

# WHY the history may not move right now -- "" means it may. Asked INSIDE the two doors below, so the
# keys and the Tile Brush's buttons share it (#1432: the buttons skipped the keys' gate). Outside dev
# mode there is no authoring to undo, and rewinding the board mid-battle would take the fire a played
# round deposited with it.
func history_block_reason() -> String:
	if game == null or game.game_state != game.GameState.DEV_MODE:
		return "Only in dev mode (F1): an undo mid-battle would take back what a played round left on the board."
	return ""

func undo_board() -> bool:
	if history_block_reason() != "":
		return false
	return _restore_step(history.undo())

func redo_board() -> bool:
	if history_block_reason() != "":
		return false
	return _restore_step(history.redo())

# Everything a paint or an erase refreshes at its own site, because an undo can put back anything
# either of them wrote: the board's SHAPE can have moved (an undone resize), the height readout is
# pushed rather than signalled (BoardHeights is a store, not a subject), and the zone picker
# rebuilds itself off zones_changed while its highlight does not. The brush ghost polls, so it
# needs nothing at all.
func _restore_step(snapshot: BoardSnapshot) -> bool:
	if snapshot == null:
		return false
	game.mission_log.note_dev_intervention()   # #1364: an undo is a board edit a replay cannot know about
	game.scenario_manager.restore_board(snapshot)
	game.camera_controller.refresh_bounds(game.grid)
	_refresh_height_readout()
	if game.dev_overlay != null:
		game.dev_overlay.tile_brush.update_zone_highlight()
	history_changed.emit()
	return true

func _mouse_cell() -> Vector2i:
	if cell_source.is_valid():
		var injected: Vector2i = cell_source.call()   # typed local: .call() erases to Variant
		return injected
	return game.grid.local_to_map(game.grid.to_local(game.get_global_mouse_position()))

# Which grid VERTEX the pointer has hold of (#427 slice 4), _mouse_cell's corner-mode twin. The flat
# derivation is the same one one layer down: map_to_local answers the cell's CENTRE, so the offset
# from it lands in -0.5..0.5 and shifts into the 0..1 the rounding rule takes. Terrain.vertex_near is
# what actually rounds, in BOTH views, so a pick and a mouse cannot disagree about which corner is
# grabbed.
func _mouse_vertex() -> Vector2i:
	if vertex_source.is_valid():
		var injected: Vector2i = vertex_source.call()   # typed local: .call() erases to Variant
		return injected
	# Typed out in full: game.gd has no class_name, so every game.* read is Variant and `:=` cannot
	# infer through it.
	var grid: TileMapLayer = game.grid
	var local: Vector2 = grid.to_local(game.get_global_mouse_position())
	var cell: Vector2i = grid.local_to_map(local)
	var uv: Vector2 = (local - grid.map_to_local(cell)) / Vector2(grid.tile_set.tile_size)
	return Terrain.vertex_near(cell, uv.x + 0.5, uv.y + 0.5)

# The ghost POLLS the mouse per frame (HoverPresenter's mechanism), not the event stream:
# while the Dev Tools OS window holds focus, the unfocused game window receives no mouse-motion
# events until a click refocuses it -- the polled selector followed the cursor there while an
# evented ghost sat stale. One driver; the gate mirrors game.gd's brush-input gate, so the
# ghost shows exactly when a click would paint.
func _process(_delta: float) -> void:
	_sync_brush_ghost()
	_sync_height_readout()

# The height readout answers the SAME question the ghost does -- "is the level brush live?" -- so it
# reads the one predicate instead of comparing the paint mode itself (#340). Polled for the same
# reason the ghost is: brush_armed() has three inputs (DEV_MODE, the overlay, the checkbox) and not
# one of them announces, so a push would need a caller at each. set_brush_active early-returns when
# unchanged, so a frame that moved nothing costs one compare. Deliberately OUTSIDE the freeze guard
# above -- a modal drops game_state out of DEV_MODE, and a readout under a card is worth nothing.
func _sync_height_readout() -> void:
	if game == null or game.height_debug_overlay == null:
		return
	game.height_debug_overlay.set_brush_active(elevation_brush_live())

func _sync_brush_ghost() -> void:
	if game == null or game.process_mode == Node.PROCESS_MODE_DISABLED:
		return   # modal freeze: painting is frozen, the ghost holds with it
	var ghost := brush_ghost()
	# The flat view can only draw a TILE, and the answer also carries a level and a rise that 2D has
	# no way to show -- it reads height out as numbers instead (HeightDebugOverlay). Not a second
	# answer: one description, each renderer drawing the half of it it can show.
	#
	# The KIND is asked before the source, and that ordering is load-bearing (#427 slice 4): a VERTEX
	# ghost carries no source, and so does this layer before anything has ever painted -- so a source
	# compare alone reads null == null as a match and draws a tile at the origin.
	if ghost == null or ghost.kind != BrushGhost.Kind.TILE or ghost.source != _brush_ghost:
		hide_brush_ghost()
		return
	update_brush_ghost(ghost.cell)


# The ghost's INTENT, for ANY renderer: what the next click would PRODUCE, or null when it would
# show nothing. A 3D mirror reads THIS and never the 2D ghost's `.visible` -- under a 3D host that
# field has a second writer and a second meaning ("the 2D board draws at all"), which is the
# #232/#238 trap exactly. Ask the question, not the field it happens to live in.
#
# Answered PER MODE (#285). It used to be one TERRAIN-shaped predicate returning a bare cell, and a
# preview carrying a level cannot be described that way. Modes that place nothing (ZONE, STATE) still
# answer null.
#
# TERRAIN now carries the BRUSH's level and rise rather than the cell's (#340) — the two modes became
# one, so the ghost shows the tile you picked at the height you picked, which is what the click does.
# The art comes off the tile-pick layer, as the paint reads it.
func brush_ghost() -> BrushGhost:
	if not brush_armed():
		return null
	var brush: TileBrushTool = game.dev_overlay.tile_brush
	if brush.paint_mode == TileBrushTool.PaintMode.TERRAIN:
		return BrushGhost.make(_mouse_cell(), brush.selected_elevation(), _brush_ghost,
				brush.selected_rise(), brush.selected_climb())
	if brush.paint_mode == TileBrushTool.PaintMode.CORNER:
		return BrushGhost.at_vertex(_mouse_vertex(), brush.selected_elevation())
	return null

# Half-transparent twin of the real paint: a second TileMapLayer on the grid's own tileset, so a
# multi-cell tile (the lantern) previews exactly as set_cell will draw it. Child of the grid --
# same transform, and it freezes with the Game subtree like painting itself does.
func update_brush_ghost(cell: Vector2i) -> void:
	_ensure_brush_ghost()
	if _brush_ghost.tile_set != game.grid.tile_set:
		_brush_ghost.tile_set = game.grid.tile_set
	var brush: TileBrushTool = game.dev_overlay.tile_brush
	if _brush_ghost.visible and _brush_ghost.get_cell_source_id(cell) == brush.selected_source \
			and _brush_ghost.get_cell_atlas_coords(cell) == brush.selected_tile:
		return   # same cell, same pick: skip the per-frame clear/set churn
	_brush_ghost.clear()
	_brush_ghost.set_cell(cell, brush.selected_source, brush.selected_tile)
	_brush_ghost.visible = true

func hide_brush_ghost() -> void:
	if _brush_ghost == null or not _brush_ghost.visible:
		return
	_brush_ghost.clear()
	_brush_ghost.visible = false

func _ensure_brush_ghost() -> void:
	if _brush_ghost != null:
		return
	_brush_ghost = TileMapLayer.new()
	_brush_ghost.name = "BrushGhost"
	_brush_ghost.tile_set = game.grid.tile_set
	_brush_ghost.modulate = Color(1, 1, 1, 0.5)
	_brush_ghost.z_index = 1   # above the board tiles, below units (Unit.BASE_SPRITE_INDEX)
	_brush_ghost.visible = false
	game.grid.add_child(_brush_ghost)

# The brush whose LEVEL the wheel moves, or null when that is not the live tool. The rule it encodes
# is "a control only moves a brush you can SEE": the wheel and the shape keys are unbound everywhere
# else in the 2D game, and a key that does something invisible is worse than one that does nothing.
#
# The gate is TERRAIN since #340, where it was a mode of its own before, and CORNER since #427 slice
# 4 -- the level row is visible in exactly those two, which is the "brush you can see" this predicate
# is really asking about.
func _elevation_brush() -> TileBrushTool:
	if not brush_armed():
		return null
	var brush: TileBrushTool = game.dev_overlay.tile_brush
	if brush.paint_mode == TileBrushTool.PaintMode.TERRAIN \
			or brush.paint_mode == TileBrushTool.PaintMode.CORNER:
		return brush
	return null

# Its SHAPE half, for the Z/X/C keys. One predicate until #427 slice 4, because the level and the
# ramp shape were visible in exactly the same mode; corner mode splits them, since it picks a height
# and authors no cardinal shape at all. Turning an invisible rise picker is precisely the invisible
# key the comment above refuses -- and the level and shape rows are now the answer to two different
# questions, so they get two predicates rather than one that is right about neither.
func _shape_brush() -> TileBrushTool:
	var brush := _elevation_brush()
	if brush == null or brush.paint_mode != TileBrushTool.PaintMode.TERRAIN:
		return null
	return brush

# Does this wheel notch belong to the BRUSH rather than the camera? (#285) ONE answer, because a
# 3D host has to suppress its own zoom on exactly the notches that move the level -- ask twice and
# a notch both raises the brush and zooms the view, which is what shipped before this existed.
# Ctrl hands the notch back to the camera: while the terrain brush is armed the wheel is the level,
# so zoom needs somewhere to live. Modes that never read the wheel (ZONE/STATE) leave zoom alone.
func wheel_is_brush_level(event: InputEventMouseButton) -> bool:
	if not elevation_brush_live() or event.ctrl_pressed:
		return false
	return event.button_index == MOUSE_BUTTON_WHEEL_UP \
			or event.button_index == MOUSE_BUTTON_WHEEL_DOWN


# The same fact asked per FRAME rather than per event: a 3D host has to stand its camera's own
# wheel-zoom down declaratively, because its rig is a child node and sees the event first.
func elevation_brush_live() -> bool:
	return _elevation_brush() != null


# The row a pick resolves against while the brush is authoring at a height (#582), or NO_COLUMN while
# ordinary geometry picking stands. Lives HERE beside brush_ghost() because it is the same question
# that one answers -- what the next click is aimed at -- and a host assembling it out of brush fields
# would be a second place that knows what "the brush's height" means.
#
# UNCONDITIONAL while the level row is up, and that is the correction #585 needed (dev, 2026-08-27:
# "in the tile brush mode, it should only ever be selecting where my ghost tile is"). It shipped as an
# opt-in toggle defaulting to OFF, which left the tool answering "where is the mouse" TWICE: the ghost
# draws at the brush's height and the selector bracket at the picked column's own, so they sat at two
# heights and two screen positions at once. They can only coincide when the PICK is on the plane --
# the bracket reads its height straight off the picked cell -- and only then is the ghost under the
# cursor at all, since the picked column is where the ray crosses. The geometry pick is what displaces
# it. A drag was the other half: reading geometry the drag is MUTATING, the pick slips onto a
# neighbour the moment a cell sinks, and a plane cannot.
#
# Reads elevation_brush_live() rather than the paint mode, so the aim follows the LEVEL row exactly:
# TERRAIN and CORNER, the two modes that ask for a height at all. ZONE and STATE keep geometry
# picking, which is right -- they mark a cell you can SEE and have no height to aim at.
func brush_pick_row() -> int:
	var brush := _elevation_brush()
	if brush == null:
		return BoardPicker.NO_COLUMN
	# A "top row" is the row ABOVE the top cell -- pick_cell's convention, so a surface sits at
	# row * ROW_HEIGHT. column_tops_from spells the same +1.
	return BoardSpace.top_row_of(brush.selected_elevation()) + 1


# The scroll wheel sets the level the elevation brush places at (#260).
func _nudge_elevation(delta: int) -> void:
	var brush := _elevation_brush()
	if brush != null:
		brush.nudge_elevation(delta)

# The mouse position is derived INSIDE each arm rather than once above the match (#427 slice 4):
# CORNER mode addresses a vertex, not a cell, and hoisting one of the two would make the other a
# conversion off an answer that has already dropped what it needs.
func _paint() -> void:
	match game.dev_overlay.tile_brush.paint_mode:
		TileBrushTool.PaintMode.ZONE:
			_paint_zone(_mouse_cell())
		TileBrushTool.PaintMode.STATE:
			_paint_state(_mouse_cell())
		TileBrushTool.PaintMode.TERRAIN:
			_paint_tile(_mouse_cell())
		TileBrushTool.PaintMode.CORNER:
			_paint_corner(_mouse_vertex())
		TileBrushTool.PaintMode.GAS:
			_paint_gas(_mouse_cell())
		TileBrushTool.PaintMode.VEIN:
			_paint_vein(_mouse_cell())

func _erase() -> void:
	match game.dev_overlay.tile_brush.paint_mode:
		TileBrushTool.PaintMode.ZONE:
			_erase_zone(_mouse_cell())
		TileBrushTool.PaintMode.STATE:
			_erase_state(_mouse_cell())
		TileBrushTool.PaintMode.TERRAIN:
			_erase_tile(_mouse_cell())
		TileBrushTool.PaintMode.CORNER:
			_erase_corner(_mouse_vertex())
		TileBrushTool.PaintMode.GAS:
			_erase_gas(_mouse_cell())
		TileBrushTool.PaintMode.VEIN:
			_erase_vein(_mouse_cell())

# One click writes the tile AND where it sits (#340): the ground first, then the height, because
# height goes with the ground (#245/#260) and a store write ahead of the tile would be writing under
# a cell that has none. The old ELEVATION mode's groundless guard is gone with the ordering rather
# than dropped -- this path CREATES the ground it then raises, which is how a new cell is authored.
#
# selected_rise() is already gated to flat tiles, so a rock paints flat however the picker reads.
func _paint_tile(cell: Vector2i) -> void:
	var brush: TileBrushTool = game.dev_overlay.tile_brush
	# selected_alternative() is gated to tiles that author one, so a merge tick left on cannot
	# follow the brush onto a tile that has no such variant.
	game.grid.paint(cell, brush.selected_source, brush.selected_tile, brush.selected_alternative())
	game.board_heights.set_cell(cell, brush.selected_elevation(), brush.selected_rise(),
			brush.selected_climb())
	_refresh_height_readout()
	game.camera_controller.refresh_bounds(game.grid)

func _erase_tile(cell: Vector2i) -> void:
	game.grid.erase(cell)
	# The states go with the ground (#245). The forbid stops NEW deposits on a groundless cell but
	# says nothing about ones already sitting there when the tile is taken away. The REDRAW is not
	# optional either: without it the store is correct and the icon stays on screen, which is how
	# this shipped broken the first time -- the 3D mirror then faithfully mirrors a stale sprite.
	_prune_groundless_stores()
	game.camera_controller.refresh_bounds(game.grid)

# Corner dragging (#427 slice 4). ABSOLUTE, not relative: the wheel picks a height and every point
# the drag touches goes to it, exactly as the cell brush places a level. _paint() re-fires on every
# motion event while the button is held, so a relative "+1" would run away down a stroke, while an
# absolute one drag-paints idempotently -- the same doctrine verticality.md already records for the
# cell brush, one gesture along.
#
# The ground gate is passed down rather than checked here: set_vertex owns which of the four cells
# may be written, and #245 is its rule to keep.
func _paint_corner(vertex: Vector2i) -> void:
	var brush: TileBrushTool = game.dev_overlay.tile_brush
	game.board_heights.set_vertex(vertex, brush.selected_elevation(), _has_ground)
	_refresh_height_readout()

# Right-click pulls the point down as far as the model will legally let it go -- the board floor
# where nothing is in the way, and the clamp's answer where something is. That is the corner reading
# of "take it away", and it is symmetric with paint rather than a second gesture: both write one
# height into one point, and the clamp is what stops the floor from flattening a hill in one click.
func _erase_corner(vertex: Vector2i) -> void:
	game.board_heights.set_vertex(vertex, game.board_heights.lowest_elevation(), _has_ground)
	_refresh_height_readout()

func _has_ground(cell: Vector2i) -> bool:
	return GridUtils.has_ground(game.grid, cell)

func _paint_zone(cell: Vector2i) -> void:
	var zone_name: String = game.dev_overlay.tile_brush.selected_zone_name()
	if zone_name == "":
		return
	game.zone_manager.paint_cell(zone_name, game.dev_overlay.tile_brush.selected_zone_kind(), cell)
	game.overlay_manager.redraw_zones(game.zone_manager, game.mission_controller.hidden_zone_names())
	game.dev_overlay.tile_brush.update_zone_highlight()

# Scoped to the picked zone (overlap, 2026-08-12): erase must be able to carve one zone out from
# under another. No zone picked = no-op, mirroring paint's no-name rule.
func _erase_zone(cell: Vector2i) -> void:
	var zone_name: String = game.dev_overlay.tile_brush.selected_zone_name()
	if zone_name == "":
		return
	game.zone_manager.erase_cell_from(zone_name, cell)
	game.overlay_manager.redraw_zones(game.zone_manager, game.mission_controller.hidden_zone_names())
	game.dev_overlay.tile_brush.update_zone_highlight()

# Dynamic tile-state painting (#174). Writes through TerrainStateManager.apply -- the ONE deposit
# seam -- so a painted BURNING gets the clock of the GROUND it lands on (#890): three turns on
# grass, and none at all on stone, which is how the authored braziers on Prolog's flagstones burn
# forever without a second fire state to spell it.
#
# It paints AT the brush's start (#1484), absolutely: a cell already holding the state takes the
# picked start too, so the same drag authors a start onto fires already standing. set_start_turns
# answers false where nothing moves, so a drag repainting the same start rewinds no clock.
func _paint_state(cell: Vector2i) -> void:
	var brush: TileBrushTool = game.dev_overlay.tile_brush
	var state: Terrain.TileState = brush.selected_tile_state()
	if not game.terrain_states.has_state(cell, state):
		var effect := ResolvedCellEffect.new()
		effect.cell = cell
		effect.states_added.assign([state])
		game.terrain_states.apply(effect)
		game.overlay_manager.redraw_terrain_live(game.terrain_states)
	game.terrain_states.set_start_turns(cell, state, brush.selected_start_turns())

# Elevation + ramp painting (#260). One click writes BOTH fields, because set_cell takes both and a
# cell is one answer. Groundless cells are refused for the same reason a state deposit is (#245):
# height under no tile is invisible junk that would resurrect the moment ground was repainted there.
# Null in a build with dev tools stripped; BoardHeights has no signals to redraw off (it is a data
# store, not a subject), so every writer here pushes.
func _refresh_height_readout() -> void:
	if game.height_debug_overlay != null:
		game.height_debug_overlay.refresh()

# Right-click clears the WHOLE cell's states, mirroring terrain erase.
func _erase_state(cell: Vector2i) -> void:
	var current: Array[Terrain.TileState] = game.terrain_states.states_at(cell)
	if current.is_empty():
		return
	var effect := ResolvedCellEffect.new()
	effect.cell = cell
	effect.states_removed.assign(current)
	game.terrain_states.apply(effect)
	game.overlay_manager.redraw_terrain_live(game.terrain_states)
	
# Brackets itself as ONE undo step (#391), and it is the most destructive thing in the panel: a
# shrink clears the board and repaints a rectangle, stranding every state and height outside it.
func resize_map(width: int, height: int, fill_source: int, fill_tile: Vector2i) -> void:
	width = maxi(1, width)
	height = maxi(1, height)
	_begin_stroke()
	game.grid.reset()
	for x in range(width):
		for y in range(height):
			game.grid.paint(Vector2i(x, y), fill_source, fill_tile)
	# The SECOND way to take ground away (#245), and the one a per-cell clear at the erase site
	# would have missed: shrinking strands every state that sat outside the new rectangle.
	_prune_groundless_stores()
	game.camera_controller.refresh_bounds(game.grid)
	_end_stroke()

# The board-wide state wipe, HERE rather than in the panel (#391) so it can be one undo step -- the
# same split _on_resize_pressed already makes, where the panel owns the confirm and the controller
# owns the board act. The confirm stays: undo is a second net, not a replacement for the first.
func clear_tile_states() -> void:
	_begin_stroke()
	game.terrain_states.clear()
	game.overlay_manager.redraw_terrain_live(game.terrain_states)
	_end_stroke(BoardSnapshot.TILE_STATE_FIELDS)

# The Tile Brush list's Clear (#1484): one authored start off, the state left standing on its ground's
# clock. Here for the same reason as the wipe above, so it is one undo step.
func clear_start_turns(cell: Vector2i, state: Terrain.TileState) -> void:
	_begin_stroke()
	game.terrain_states.set_start_turns(cell, state, 0)
	_end_stroke()

# Everything that sits ON a cell goes with its ground, at both sites ground can leave: tile states
# (#245), elevation (#260), gas (#508) and veins (#696). One sweep, so a further store is a line here
# rather than one more thing each site has to remember. The state redraw is not optional (without it the store is
# right and the icon stays on screen); the height readout's refresh no-ops while it is hidden.
func _prune_groundless_stores() -> void:
	if game.terrain_states.prune_groundless():
		game.overlay_manager.redraw_terrain_live(game.terrain_states)
	var has_ground := func(cell: Vector2i) -> bool: return GridUtils.has_ground(game.grid, cell)
	if game.board_heights.prune_groundless(has_ground):
		_refresh_height_readout()
	game.gas_field.prune_groundless(has_ground)
	game.vein_field.prune_groundless(has_ground)

# Gas painting (#508). ABSOLUTE like the corner tool: every cell a drag crosses goes to the picked
# level of the picked gas, so a stroke repaints idempotently. The store refuses a groundless cell
# (GasField.ground_source) and marks nothing when the value is unchanged.
func _paint_gas(cell: Vector2i) -> void:
	var brush: TileBrushTool = game.dev_overlay.tile_brush
	game.gas_field.set_level(cell, brush.selected_gas_kind(), brush.selected_gas_level())

# Right-drag takes away the PICKED gas only, the zone brush's scoping: a cell can hold several.
func _erase_gas(cell: Vector2i) -> void:
	var brush: TileBrushTool = game.dev_overlay.tile_brush
	game.gas_field.set_level(cell, brush.selected_gas_kind(), Gas.Level.NONE)

# Vein painting (#696): every cell a drag crosses takes the picked kind, overwriting what ran there.
# The store refuses a groundless cell and marks nothing when the value is unchanged.
func _paint_vein(cell: Vector2i) -> void:
	var brush: TileBrushTool = game.dev_overlay.tile_brush
	game.vein_field.set_kind(cell, brush.selected_vein_kind())

# Right-drag takes the vein away, whatever its kind: a cell holds one.
func _erase_vein(cell: Vector2i) -> void:
	game.vein_field.set_kind(cell, Vein.Kind.NONE)

# The brush's Step Gas: the round's gas step (GasField.tick) without the weather's strike, which it
# would steam and never land (#1660), bracketed as one undo step.
func step_gas() -> void:
	_begin_stroke()
	var board: BoardContext = game._board()
	game.gas_field.tick(board, false)
	_end_stroke()

# The board-wide gas wipe, bracketed as one undo step like clear_tile_states.
func clear_gas() -> void:
	_begin_stroke()
	game.gas_field.clear()
	var gas: Array[StringName] = [&"gas"]
	_end_stroke(gas)
