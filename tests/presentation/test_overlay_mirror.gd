# OverlayMirror (#222): 2D-to-3D overlay parity, driven through the REAL 2D
# triggers (the documented direct-call idiom — mode entries, hover branches, the
# production draw seams) and asserted on BoardOverlays/UnitMirror state. Every
# expectation is hand-derived from the 2D layers (the independent spelling, never
# the mirror's own helpers). Colors and textures are asserted as COPIES of the 2D
# values — the parallel-stacks doctrine — not pinned to numbers here.
#
# Fixture is the Battle3D scene with a hand-built board, the attack-visuals shape:
# clear the boot board, spawn known units, drive a trigger, settle two frames
# (process_frame resumes coroutines BEFORE node _process — one frame is stale).
extends GdUnitTestSuite

const SCENE_PATH := "res://Scenes/Battle3D/Battle3D.tscn"
const H := preload("res://tests/support/squad_fixtures.gd")

const PLAYER := Team.Faction.PLAYER
const ENEMY := Team.Faction.ENEMY

# ONE Battle3D for the whole suite (#622), the shape test_board_mirror carries. The cases are
# untouched -- game, _scene and the three mirror refs still mean what they always did, they are just
# re-pointed at the shared scene each case rather than at a freshly built one.
#
# The old before_test's clear_board() is now the fixture's `prepare` recipe -- it runs once, before
# the baseline is captured, and every reset restores what it produced. Keeping it was not optional
# and the reason is worth recording, because the obvious read is that it is redundant: game._ready
# spawns no sandbox and game_state initialises to IDLE, so the scene is already empty and already
# idle. What clear_board actually buys here is the board_loaded EMISSION -- battle3d._on_board_loaded
# is what rebuilds the mirror, frames the camera and resets the pointer, and with no first load the
# 3D hover wire is never built. Dropping it reddened the crown case in BOTH modes, which is how a
# missing recipe tells itself apart from a leak.
#
# Its hand-rolled SQUAD_RING_ALPHA / KNOCKBACK_MODULATE
# cache-and-restore is gone for a different reason -- SharedBoard restores every knob the tables
# name, and a second answer beside it is Law #4. Its PlayerSettings.reset_for_test() is gone for
# the same reason again; the fixture clears both settings stores per case now. What that comment
# DECLARED is still true and still worth saying: this suite asserts on the board a player who has
# changed nothing sees, and the ALWAYS_SHOW_SQUAD_RINGS branch is pinned next door in
# test_standing_squad_rings (#449).
var _board := SharedBoard.new(SCENE_PATH)
var _scene: Node3D
var game: Node2D
var _overlays: BoardOverlays
var _unit_mirror: UnitMirror
var _mirror: OverlayMirror


func before() -> void:
	await _board.open(self, _clear_the_board)


func _clear_the_board() -> void:
	_board.game.scenario_manager.clear_board()
	_board.game.game_state = _board.game.GameState.IDLE


func before_test() -> void:
	await _board.reset(self)
	_scene = _board.scene
	game = _board.game
	_overlays = _scene.get_node("BoardOverlays") as BoardOverlays
	_unit_mirror = _scene.get_node("UnitMirror") as UnitMirror
	_mirror = _scene.get_node("OverlayMirror") as OverlayMirror


func after_test() -> void:
	await _board.check(self)


func after() -> void:
	_board.close()


func _settle() -> void:
	await await_idle_frame()
	await await_idle_frame()


func _om() -> OverlayManager:
	return game.overlay_manager


# The independent expectation: the 2D layer's cells, hand-lifted to the ROW each one's height puts
# it on, sorted. It said "flat-3D" and hardcoded row 0 until #427 slice 2, which was only ever right
# because a ground cell's top row WAS 0 while a slab was one row deep.
func _lifted(layer_2d: TileMapLayer) -> Array[Vector3i]:
	var heights: BoardHeights = game.board_heights
	var cells: Array[Vector3i] = []
	for cell: Vector2i in layer_2d.get_used_cells():
		cells.append(BoardSpace.of_cell(cell, BoardSpace.top_row_of(heights.elevation_at(cell))))
	cells.sort()
	return cells


# How many fill quads are lying on something other than level ground -- the VISIBLE consequence of a
# tilt, read off the live pool rather than off any helper the mirror also uses.
func _tilted_fills() -> int:
	var tilted := 0
	for child in _overlays.get_children():
		var quad := child as MeshInstance3D
		if quad != null and quad.visible and quad.mesh is PlaneMesh \
				and not quad.basis.y.normalized().is_equal_approx(Vector3.UP):
			tilted += 1
	return tilted


func _sorted_3d(layer: BoardOverlays.Layer) -> Array[Vector3i]:
	var cells := _overlays.cells_of(layer)
	cells.sort()
	return cells


func _spawn(faction: Team.Faction, cell: Vector2i, overrides: Dictionary = {}) -> Unit:
	var unit: Unit = game.spawn_unit(H.make_unit_data(overrides, faction), cell)
	assert_object(unit).is_not_null()   # fixture setup, not the claim under test
	return unit


func _squad_pair() -> Array[Unit]:
	var leader := _spawn(PLAYER, Vector2i(2, 2))
	var member := _spawn(PLAYER, Vector2i(5, 2))
	game.squad_manager.join_squad(member, leader.squad)
	return [leader, member]


# --- Fills -------------------------------------------------------------------------

# The WIRE for #281: BoardOverlays can tilt a fill onto a slope, and OverlayMirror knows the board's
# heights, and neither of those facts puts a tilt on screen unless the mirror actually HANDS the
# heights over. Both ends were correct while nothing connected them is #103's shape exactly, and the
# unit-level cases cannot see it -- they call set_cells themselves.
#
# The ramp is painted into the fixture's own hand-built board, so nothing here reads authored
# content. It is painted BEFORE the mode is entered, which is the plain case; the rise-under-a-drawn
# -fill ordering is #308's, and its own case is below.
func test_a_fill_over_a_ramp_reaches_the_3d_tilted() -> void:
	var pair := _squad_pair()
	var mover: Unit = pair[1]

	# Discover the real range first, then ramp a cell inside it -- picking a cell blind would sit
	# outside the range on any future change to MOV or cohesion and quietly assert nothing.
	game.enter_move_mode(mover)
	await _settle()
	var painted: Array[Vector2i] = _om().move_overlay.get_used_cells()
	assert_bool(painted.size() > 0).override_failure_message(
			"nothing painted -- this case cannot see the wire").is_true()
	game.exit_current_mode()
	await _settle()

	# EAST, on the cell directly east of the mover, so the ONE step onto it runs west-to-east up the
	# slope and costs one movement whatever the range's shape is.
	#
	# It used to take painted[0] blind, which worked only by a looseness #427 slice 3 removed: a ramp
	# is now enterable strictly from its LOW side, because the rule compares the shared EDGE rather
	# than the two cells' low corners. This ramp's east edge sits a level up, and the old rule let a
	# unit step onto it from ground two units beneath. Any cell reached by some other route is
	# therefore no longer guaranteed to stay in range once it becomes a ramp.
	var ramp: Vector2i = mover.movement.cell + Vector2i.RIGHT
	assert_bool(painted.has(ramp)).override_failure_message(
			"the cell east of the mover is not even in range, so this case cannot see the wire"
			).is_true()
	game.board_heights.set_cell(ramp, 0, Terrain.RampRise.EAST)

	game.enter_move_mode(mover)
	await _settle()
	var still_painted: Array[Vector2i] = _om().move_overlay.get_used_cells()
	assert_bool(still_painted.has(ramp)).override_failure_message(
			"the ramped cell fell out of range -- nothing tilted would be drawn").is_true()

	assert_int(_tilted_fills()).override_failure_message(
			"every fill came through level -- the mirror is not handing its heights to set_cells") \
		.is_greater(0)


# #308: the same wire, driven in the order the dev's elevation brush actually produces. A rise
# painted onto a cell whose ELEVATION does not change leaves BoardSpace.of_cell's Vector3i identical,
# so _fill's cell-list diff short-circuits and the quad keeps the tilt it already had. Nothing about
# the cell list can see this -- only the heights store moving can -- which is why the gate reads
# BoardHeights.dirty.version rather than folding the rise into the compared value.
#
# The mode stays OPEN across the paint on purpose: that is what holds the 2D layer's cells fixed.
func test_a_rise_painted_under_a_drawn_fill_re_tilts_it() -> void:
	var pair := _squad_pair()
	var mover: Unit = pair[1]

	game.enter_move_mode(mover)
	await _settle()
	var painted: Array[Vector2i] = _om().move_overlay.get_used_cells()
	assert_bool(painted.size() > 0).override_failure_message(
			"nothing painted -- this case cannot see the gate").is_true()
	assert_int(_tilted_fills()).override_failure_message(
			"a fill was already tilted before the rise -- the case would pass vacuously").is_equal(0)

	# Elevation stays 0, so the cell list the mirror builds is byte-identical to the one it pushed.
	painted.sort()
	game.board_heights.set_cell(painted[0], 0, Terrain.RampRise.EAST)
	await _settle()

	assert_int(_tilted_fills()).override_failure_message(
			"the fill is still level -- a rise-only edit never reached set_cells").is_greater(0)


# --- Standing states -----------------------------------------------------------------

# #308's second surface. _standing_states diffs on the BURNING/COVER cell lists, and a flame does not
# lie on its cell -- it stands on it -- so raising the ground moves it while that list holds still.
# Asserted on the marker's own position against BoardSpace.surface_point, never a pinned number, and
# on the SAME node, since re-seating a survivor must not become free-and-rebuild.
func test_raising_the_ground_under_a_flame_re_seats_it() -> void:
	var ground: Array[Vector2i] = game.grid.get_used_cells()
	assert_bool(ground.size() > 0).override_failure_message(
			"the fixture board has no ground; fire cannot be deposited").is_true()
	ground.sort()
	var cell: Vector2i = ground[0]

	var effect := ResolvedCellEffect.new()
	effect.cell = cell
	effect.states_added.assign([Terrain.TileState.BURNING])
	game.terrain_states.apply(effect)
	await _settle()

	var mirror := _scene.get_node("BoardMirror") as BoardMirror
	var marker := mirror.fire_marker_at(cell)
	assert_object(marker).override_failure_message(
			"no flame was ever stood up -- this case cannot see the gate").is_not_null()
	var before := marker.position
	var id := marker.get_instance_id()

	game.board_heights.set_cell(cell, 4)
	await _settle()

	var after := mirror.fire_marker_at(cell)
	assert_int(after.get_instance_id()).override_failure_message(
			"the flame was rebuilt rather than re-seated").is_equal(id)
	assert_vector(after.position).override_failure_message(
			"the flame is still standing on the old surface").is_not_equal(before)
	assert_vector(after.position).is_equal(BoardSpace.surface_point(cell, game.board_heights))


func test_move_and_invalid_fills_mirror_the_2d_layers() -> void:
	var pair := _squad_pair()
	game.enter_move_mode(pair[1])   # the member: cohesion clips its range -> both layers paint
	await _settle()
	assert_bool(_om().move_overlay.get_used_cells().size() > 0).is_true()
	assert_bool(_om().invalidmove_overlay.get_used_cells().size() > 0).is_true()
	assert_that(_sorted_3d(BoardOverlays.Layer.MOVE)).is_equal(_lifted(_om().move_overlay))
	assert_that(_sorted_3d(BoardOverlays.Layer.INVALID_MOVE)).is_equal(_lifted(_om().invalidmove_overlay))


func test_group_move_paints_green_and_red_in_both_worlds() -> void:
	# A fast leader and a slow member: far leader destinations are unfollowable, so
	# the split genuinely paints both colors (an even pair paints no red at all).
	var leader := _spawn(PLAYER, Vector2i(2, 2), {Stats.Stat.DEX: 40})
	var member := _spawn(PLAYER, Vector2i(5, 2), {Stats.Stat.DEX: 1})
	game.squad_manager.join_squad(member, leader.squad)
	game.enter_group_move_mode(leader)
	await _settle()
	assert_bool(_om().move_overlay.get_used_cells().size() > 0).is_true()
	assert_bool(_om().invalidmove_overlay.get_used_cells().size() > 0).is_true()   # the unfollowable red
	assert_that(_sorted_3d(BoardOverlays.Layer.MOVE)).is_equal(_lifted(_om().move_overlay))
	assert_that(_sorted_3d(BoardOverlays.Layer.INVALID_MOVE)).is_equal(_lifted(_om().invalidmove_overlay))


func test_attack_reach_mirrors_cells_and_heal_color() -> void:
	var attacker := _spawn(PLAYER, Vector2i(2, 2))
	attacker.equipped_weapon = H.make_weapon(3)
	game.enter_attack_mode(attacker)
	await _settle()
	assert_bool(_om().attack_overlay.get_used_cells().size() > 0).is_true()
	assert_that(_sorted_3d(BoardOverlays.Layer.ATTACK)).is_equal(_lifted(_om().attack_overlay))
	assert_that(_overlays.layer_modulate(BoardOverlays.Layer.ATTACK)).is_equal(_om().attack_overlay.modulate)

	game.exit_current_mode()
	attacker.get_equipped_weapon().template.main_attack.heals = true
	game.enter_attack_mode(attacker)
	await _settle()
	# The heal-green arrives as the 2D layer's own modulate, copied — never re-derived.
	assert_that(_om().attack_overlay.modulate).is_equal(OverlayManager.HEAL_ATTACK_MODULATE)
	assert_that(_overlays.layer_modulate(BoardOverlays.Layer.ATTACK)).is_equal(OverlayManager.HEAL_ATTACK_MODULATE)


# A third atlas coord on the 2D layer -- #258's vertically-blocked reach -- must be routed
# EXPLICITLY: the old else branch mirrored any unknown coord as plain red reach, which is exactly
# how the blocked state would have silently vanished in 3D. Its colour is DERIVED (the live reach
# modulate dimmed by one factor), never a second authored colour.
func test_blocked_reach_cells_route_to_their_own_layer() -> void:
	var attacker := _spawn(PLAYER, Vector2i(2, 2))
	attacker.equipped_weapon = H.make_weapon(3)
	(attacker.get_equipped_weapon() as WeaponInstance).template.main_attack.up_tolerance = 1
	var ledge := Vector2i(3, 2)
	game.board_heights.set_cell(ledge, 4)
	game.enter_attack_mode(attacker)
	await _settle()

	# The ledge cell, on the row its own height puts it on.
	var on_the_ledge := BoardSpace.of_cell(ledge, BoardSpace.top_row_of(4))
	var expected: Array[Vector3i] = [on_the_ledge]
	assert_that(_sorted_3d(BoardOverlays.Layer.ATTACK_BLOCKED)).is_equal(expected)
	assert_bool(_sorted_3d(BoardOverlays.Layer.ATTACK).has(on_the_ledge)).is_false()
	assert_int(_sorted_3d(BoardOverlays.Layer.ATTACK).size()) \
		.is_equal(_om().attack_overlay.get_used_cells().size() - 1)
	var m: Color = _om().attack_overlay.modulate
	var dim: float = OverlayManager.BLOCKED_REACH_DIM
	assert_that(_overlays.layer_modulate(BoardOverlays.Layer.ATTACK_BLOCKED)) \
		.is_equal(Color(m.r * dim, m.g * dim, m.b * dim, m.a))


# The sight line (#258) reaches the diorama as a polyline at the trajectory's own heights, gated
# on the store's version (#308's rule), and clears when the trace clears. The world mapping is
# hand-derived here (the independent spelling): rule-height h sits at world surface_y(0) + h * CELL_SIZE.
func test_sight_trace_line_reaches_the_diorama_and_clears() -> void:
	var attacker := _spawn(PLAYER, Vector2i(2, 2))
	var foe := _spawn(ENEMY, Vector2i(3, 2))
	attacker.equipped_weapon = H.make_weapon(3)
	game.enter_attack_mode(attacker)
	game.selected_unit = attacker
	game.hover_presenter._hover_attack_targeting(foe.movement.cell)
	await _settle()

	var trace: Reach.SightTrace = _om().sight_trace
	assert_object(trace).is_not_null()
	var line := _overlays.line_of(BoardOverlays.Layer.SIGHT_TRACE)
	assert_int(line.size()).is_equal(trace.points.size())
	var first: Vector3 = trace.points[0]
	# The trace's y counts height UNITS (#427), and since slice 2 a ROW is that same unit — so the
	# world lift is one multiply off the height-0 surface rather than a divide down from a level.
	assert_that(line[0]).is_equal(Vector3(
		first.x * BoardSpace.CELL_SIZE,
		BoardSpace.surface_y(BoardSpace.top_row_of(0)) + first.y * BoardSpace.ROW_HEIGHT,
		first.z * BoardSpace.CELL_SIZE))

	game.exit_current_mode()
	await _settle()
	assert_int(_overlays.line_of(BoardOverlays.Layer.SIGHT_TRACE).size()).is_equal(0)


# Tuning a verdict colour (#506) has to repaint a beam that is ALREADY UP, which is the only state
# the dev is ever in while dragging the slider -- both views read these colours when the trace is
# DRAWN, and a trace is only drawn when the hovered aim changes. Driven through the real knob so
# the whole wire is asserted: GameKnobs.write_static -> OverlayManager.restyle_sight_trace ->
# version bump -> this mirror -> the beam's own shader parameter.
func test_tuning_a_verdict_colour_repaints_a_beam_that_is_already_standing() -> void:
	var knob: Dictionary = {}
	for entry: Dictionary in GameKnobs.CLASS_KNOBS:
		if entry.get("static", "") == "CLEAR_COLOR":
			knob = entry
			break
	assert_bool(knob.is_empty()).override_failure_message("no CLEAR_COLOR knob row").is_false()

	var attacker := _spawn(PLAYER, Vector2i(2, 2))
	var foe := _spawn(ENEMY, Vector2i(3, 2))
	attacker.equipped_weapon = H.make_weapon(3)
	game.enter_attack_mode(attacker)
	game.selected_unit = attacker
	game.hover_presenter._hover_attack_targeting(foe.movement.cell)
	await _settle()

	var beam := _overlays._markers[BoardOverlays.Layer.SIGHT_TRACE][0] as MeshInstance3D
	var material := beam.material_override as ShaderMaterial
	var before: Color = SightTrace2D.CLEAR_COLOR
	# Any colour that is not the one standing; the VALUE is never the point.
	var tuned := Color(before.g, before.b, before.r, before.a * 0.5)

	GameKnobs.write_class(_scene, knob, tuned)
	await _settle()
	assert_that(material.get_shader_parameter("beam_color")).is_equal(tuned)

	GameKnobs.write_class(_scene, knob, before)


func test_target_pick_markers_split_from_the_reach_fill() -> void:
	var rescuer := _spawn(PLAYER, Vector2i(2, 2))
	var body := _spawn(PLAYER, Vector2i(3, 2))
	var candidates: Array[Unit] = [body]
	game.enter_target_pick_mode(candidates, func(_u: Unit) -> void: pass)
	await _settle()
	assert_object(rescuer).is_not_null()
	# The 2D draws picks on the ATTACK layer with a different atlas tile; the mirror
	# must split them — markers on TARGET_PICK, nothing on the reach fill.
	var picks := _overlays.markers_of(BoardOverlays.Layer.TARGET_PICK)
	assert_int(picks.size()).is_equal(1)
	assert_that(picks[0]["pos"]).is_equal(Vector3(3.5, 1.0, 2.5))
	# #316: a cut from a coord the atlas lacks used to return a non-null AtlasTexture with an
	# EMPTY region -- invisible, and `is_not_null` alone is exactly what passes against that.
	var pick_art := picks[0]["texture"] as AtlasTexture
	assert_object(pick_art).is_not_null()
	assert_bool(pick_art.region.has_area()).is_true()
	assert_int(_overlays.cells_of(BoardOverlays.Layer.ATTACK).size()).is_equal(0)


# The footprint's cells and steady colour ride the poll, and so does its travel-order flash (#1057
# part 2): each lit quad is the LIVE colour whitened by the 2D's level for that cell -- the diorama has
# no clock of its own. The 2D clock is set rather than waited for, since a frame count cannot land on
# a flash's peak; each poll is driven synchronously so the copy and the read see the same instant.
func test_aim_footprint_and_its_flash_ride_the_poll() -> void:
	var attacker := _spawn(PLAYER, Vector2i(2, 2))
	var foe := _spawn(ENEMY, Vector2i(3, 2))
	attacker.equipped_weapon = H.make_weapon(3)
	attacker.get_equipped_weapon().template.main_attack.targets = EquippableData.TargetMode.BOTH
	game.enter_attack_mode(attacker)
	game.selected_unit = attacker
	game.hover_presenter._hover_attack_targeting(foe.movement.cell)
	await _settle()
	assert_bool(_om().hover_overlay.get_used_cells().size() > 0).is_true()
	assert_that(_sorted_3d(BoardOverlays.Layer.AIM)).is_equal(_lifted(_om().hover_overlay))
	var live: Color = _om().hover_overlay.modulate
	var quad: Vector3i = _lifted(_om().hover_overlay)[0]

	# The top of the first flash.
	_om()._aim_flash.clock = AimFlash2D.FLASH_SECONDS * AimFlash2D.RISE_SHARE
	_mirror._process(0.0)
	var level: float = _om().aim_flash_levels()[foe.movement.cell]
	assert_float(level).is_greater(0.0)   # non-vacuity: the tile really is lit
	assert_that(_overlays.layer_modulate(BoardOverlays.Layer.AIM)).is_equal(live)
	assert_that(_overlays.drawn_color(BoardOverlays.Layer.AIM, quad)).is_equal(AimFlash2D.tint(live, level))

	# The rest before the loop repeats: nothing lit, so the quad is back to the steady colour.
	_om()._aim_flash.clock = AimFlash2D.loop_seconds(0) - 0.01
	_mirror._process(0.0)
	assert_that(_overlays.drawn_color(BoardOverlays.Layer.AIM, quad)).is_equal(live)

	# A WATCH aim flashes from the watch's colour (#591), because the whitening starts from the live
	# fill rather than from the shot's constant.
	_om().set_aim_colors(attacker.get_equipped_weapon().template.main_attack, true)
	var watch: Color = _om().hover_overlay.modulate
	assert_that(watch).is_not_equal(live)
	_om()._aim_flash.clock = AimFlash2D.FLASH_SECONDS * AimFlash2D.RISE_SHARE
	_mirror._process(0.0)
	assert_that(_overlays.drawn_color(BoardOverlays.Layer.AIM, quad)).is_equal(AimFlash2D.tint(watch, level))


# The aim's PAYLOAD tiles (#1058 D2b) ride the same poll onto their own layer: the 2D's inset cells,
# in the footprint's live colour, lit by the same clock one step after the aim (ruling 52).
func test_payload_insets_and_their_flash_ride_the_poll() -> void:
	var attacker := _spawn(PLAYER, Vector2i(2, 2))
	var foe := _spawn(ENEMY, Vector2i(3, 2))
	attacker.equipped_weapon = H.make_weapon(3)
	var main: WeaponAttackData = attacker.get_equipped_weapon().template.main_attack
	main.targets = EquippableData.TargetMode.MAP
	var blast := WeaponAttackData.new()
	blast.power = 1
	blast.targets = EquippableData.TargetMode.MAP
	blast.max_range = 3
	var square: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]
	blast.attack_shape = AttackShape.new()
	blast.attack_shape.stamp = square
	main.payload = blast
	game.enter_attack_mode(attacker)
	game.selected_unit = attacker
	game.hover_presenter._hover_attack_targeting(foe.movement.cell)
	await _settle()
	var payload_2d: TileMapLayer = _om().payload_overlay
	assert_bool(payload_2d.get_used_cells().is_empty()).override_failure_message(
			"the aim drew no payload tiles, so this case proves nothing").is_false()
	assert_that(_sorted_3d(BoardOverlays.Layer.PAYLOAD)).is_equal(_lifted(payload_2d))
	var live: Color = _om().hover_overlay.modulate
	assert_that(_overlays.layer_modulate(BoardOverlays.Layer.PAYLOAD)).is_equal(live)

	var cell: Vector2i = payload_2d.get_used_cells()[0]
	var quad := BoardSpace.of_cell(cell, BoardSpace.top_row_of(game.board_heights.elevation_at(cell)))
	_om()._aim_flash.clock = AimFlash2D.STEP_SECONDS + AimFlash2D.FLASH_SECONDS * AimFlash2D.RISE_SHARE
	_mirror._process(0.0)
	var level: float = _om().aim_flash_levels()[cell]
	assert_float(level).is_greater(0.0)   # non-vacuity: the payload tile really is lit
	assert_that(_overlays.drawn_color(BoardOverlays.Layer.PAYLOAD, quad)).override_failure_message(
			"the diorama's payload tile is not lit with the 2D's flash").is_equal(AimFlash2D.tint(live, level))

	game.exit_current_mode()
	await _settle()
	assert_int(_overlays.cells_of(BoardOverlays.Layer.PAYLOAD).size()).override_failure_message(
			"the payload tiles outlived the aim in the diorama").is_equal(0)


# --- Units -------------------------------------------------------------------------

func test_unit_pulse_reaches_the_mirrored_sprite() -> void:
	var attacker := _spawn(PLAYER, Vector2i(2, 2))
	var foe := _spawn(ENEMY, Vector2i(3, 2))
	attacker.equipped_weapon = H.make_weapon(3)
	game.enter_attack_mode(attacker)
	game.selected_unit = attacker
	game.hover_presenter._hover_attack_targeting(foe.movement.cell)
	await _settle()
	assert_object(foe.visuals.pulse_tween).is_not_null()   # the 2D pulse is live
	# The PRODUCT, sampled at this instant: 2D multiplies the Unit node's faction tint down
	# onto its sprite's pulse, so tint x pulse is what the screen shows (#232). Reading the
	# child alone is the bug that left this foe un-reddened in 3D.
	var live: Color = foe.modulate * foe.visuals.sprite.modulate
	_unit_mirror.reconcile()
	var sprite: UnitSprite3D = _unit_mirror.sprite_for(foe)
	# tint(), not modulate: since #1251 the part above 1.0 rides the material, not the vertex colour.
	assert_that(sprite.tint()).is_equal(live)
	# And the two COMPOSE rather than one replacing the other: a pulsing enemy still reads red.
	assert_bool(sprite.tint().r > sprite.tint().g).override_failure_message(
			"the pulse overwrote the faction tint instead of multiplying with it").is_true()


func test_a_queued_move_mirrors_ghost_hide_and_arrows() -> void:
	var unit := _spawn(PLAYER, Vector2i(2, 2))
	game.enter_move_mode(unit)
	game.selected_unit = unit
	game._on_left_click(Vector2i(3, 2))   # the documented dispatcher idiom: queue the move
	await _settle()
	var move: MoveAction = _om().planned_move_by_unit.get(unit)
	assert_object(move).is_not_null()
	# Ghost at the destination, tinted exactly as 2D tints it; the real sprite hides.
	assert_int(_unit_mirror.ghost_count()).is_equal(1)
	assert_bool(_unit_mirror.sprite_for(unit).visible).is_false()
	# One arrow marker per retained preview sprite, same texture REF, same tint.
	var markers := _overlays.markers_of(BoardOverlays.Layer.PATH_ARROWS)
	assert_int(markers.size()).is_equal(move.preview.size())
	assert_bool(markers.size() > 0).is_true()
	assert_that(markers[0]["texture"]).is_equal(move.preview[0].texture)
	assert_that(markers[0]["modulate"]).is_equal(move.preview[0].modulate)


func test_a_ghost_sorts_where_its_priority_is_actually_read() -> void:
	# #317, found in play: arrows and freeze icons drew over planning ghosts even though every
	# UnitSprite3D carries UNIT_RENDER_PRIORITY. A ghost is TRANSLUCENT, and OPAQUE_PREPASS writes
	# depth only above the prepass threshold — so a ghost wrote none, and priority does not
	# arbitrate outside the alpha queue. Driven through the real ghost path, because the POOL is
	# what shipped wrong; the constructor was always carrying the number.
	var unit := _spawn(PLAYER, Vector2i(2, 2))
	game.enter_move_mode(unit)
	game.selected_unit = unit
	game._on_left_click(Vector2i(3, 2))
	await _settle()
	assert_int(_unit_mirror.ghost_count()).is_equal(1)
	var ghost: UnitSprite3D = _unit_mirror._ghosts[0]
	assert_bool(ghost.modulate.a < 1.0).override_failure_message(
			"the ghost tint is opaque, so this case no longer covers the translucent path").is_true()
	assert_int(ghost.alpha_cut).override_failure_message(
			"a translucent ghost on OPAQUE_PREPASS writes no depth and is not priority-sorted, so "
			+ "board markup draws over it (#317)").is_equal(SpriteBase3D.ALPHA_CUT_DISABLED)
	# ...and the priority now doing the work really does outrank what was drawing over it.
	for layer: BoardOverlays.Layer in [BoardOverlays.Layer.PATH_ARROWS, BoardOverlays.Layer.TERRAIN]:
		var sort: int = BoardOverlays.LAYERS[layer]["sort"]
		assert_int(ghost.render_priority).override_failure_message(
				"layer %d sorts at %d, at or above the ghost" % [layer, sort]).is_greater(sort)


func test_hover_path_preview_mirrors_while_sweeping() -> void:
	var unit := _spawn(PLAYER, Vector2i(2, 2))
	game.enter_move_mode(unit)
	game.selected_unit = unit
	game.hover_presenter._hover_choosing_move(Vector2i(4, 2))
	await _settle()
	var preview: MoveAction = _om().hover_move_preview
	assert_object(preview).is_not_null()
	var markers := _overlays.markers_of(BoardOverlays.Layer.PATH_ARROWS)
	assert_int(markers.size()).is_equal(preview.preview.size())
	assert_bool(markers.size() > 0).is_true()
	var first: Sprite2D = preview.preview[0]
	assert_that(markers[0]["pos"]).is_equal(Vector3(
			first.global_position.x / 16.0, 1.0, first.global_position.y / 16.0))


func test_knockback_preview_mirrors_trail_and_landing_ghost() -> void:
	var foe := _spawn(ENEMY, Vector2i(3, 2))
	var path: Array[Vector2i] = [Vector2i(3, 2), Vector2i(4, 2), Vector2i(5, 2)]
	var shoves: Array = [{"target": foe, "path": path, "to": Vector2i(5, 2)}]
	_om().show_knockback_preview(shoves)   # the one draw seam every shove preview crosses
	await _settle()
	var trails := _overlays.markers_of(BoardOverlays.Layer.KNOCKBACK)
	assert_bool(trails.size() > 0).is_true()
	# The landing ghost joins the unit-mirror pool; the real sprite hides behind it.
	assert_int(_unit_mirror.ghost_count()).is_equal(1)
	assert_bool(_unit_mirror.sprite_for(foe).visible).is_false()


# A fully held shove (#1186) reaches the diorama as ONE mark on its own cell, in the trail's tint and
# with no ghost -- carried there by the trail's own array and parent, which is why the mirror has no
# code for it -- and the preview's clear takes it with the rest.
func test_a_held_shove_mirrors_one_mark_in_the_trail_colour_and_clears_with_it() -> void:
	var foe := _spawn(ENEMY, Vector2i(3, 2))
	var holds: Array[Vector2i] = [Vector2i(3, 2), Vector2i(3, 2)]   # two held hits, one cell
	_om().show_knockback_preview([], holds)
	await _settle()
	var mark: Sprite2D = null
	for node: Node2D in _om().knockback_preview_sprites:
		var sprite := node as Sprite2D
		if sprite != null and sprite.texture == OverlayManager.PATH_HELD:
			mark = sprite
	assert_object(mark).override_failure_message("no hold mark was drawn in 2D").is_not_null()
	var markers := _overlays.markers_of(BoardOverlays.Layer.KNOCKBACK)
	assert_int(markers.size()).is_equal(1)
	if markers.size() == 1 and mark != null:
		var pos: Vector3 = markers[0]["pos"]
		assert_that(Vector2(pos.x, pos.z)).is_equal(mark.global_position / 16.0)
		assert_that(markers[0]["texture"]).is_equal(OverlayManager.PATH_HELD)
		assert_that(markers[0]["modulate"]).is_equal(OverlayManager.KNOCKBACK_MODULATE)
	assert_int(_unit_mirror.ghost_count()).is_equal(0)
	assert_bool(_unit_mirror.sprite_for(foe).visible).is_true()

	_om().clear_knockback_preview()
	await _settle()
	assert_array(_overlays.markers_of(BoardOverlays.Layer.KNOCKBACK)).is_empty()


# The honest trail (#259 rework, dev: the arrow should paint "in the air until he would drop,
# then point straight down to his destination"). A shove off a terrace: the flown cell's arrow
# hangs at the LAUNCH cell's level rather than lying on the ground below it, and the drop folds
# the ribbon down -- a half-cell BRIDGE at flight height carrying it from the landing cell's entry
# edge to that cell's CENTRE, then the RAIL falling from there onto the destination surface.
func test_a_cliff_shove_draws_its_trail_in_the_air_with_a_drop_pointer() -> void:
	var origin := Vector2i(3, 2)
	game.board_heights.set_cell(origin, 4)   # the cliff edge; (4,2)/(5,2) stay ground level
	var foe := _spawn(ENEMY, origin)
	var path: Array[Vector2i] = [origin, Vector2i(4, 2), Vector2i(5, 2)]
	var shoves: Array = [{"target": foe, "path": path, "to": Vector2i(5, 2),
			"removed": false, "landing_index": 2}]
	_om().show_knockback_preview(shoves)
	await _settle()

	var flight_y := BoardSpace.surface_transform(origin, game.board_heights).origin.y
	var ground_y := BoardSpace.surface_transform(Vector2i(4, 2), game.board_heights).origin.y
	assert_bool(flight_y > ground_y).override_failure_message(
			"the terrace never rose; the case is vacuous").is_true()
	# The FLOWN cell (4,2): its marker must carry the launch height, not the ground under it.
	var flown_x := (4.0 * 16.0 + 8.0) / 16.0
	var found := false
	for marker: Dictionary in _overlays.markers_of(BoardOverlays.Layer.KNOCKBACK):
		var pos: Vector3 = marker["pos"]
		if absf(pos.x - flown_x) < 0.01 and _is_flat(marker):
			found = true
			assert_float(pos.y).override_failure_message(
					"the flown cell's arrow lies on the ground under the flight (y %f, flight %f)"
					% [pos.y, flight_y]).is_equal_approx(flight_y, 0.001)
	assert_bool(found).override_failure_message("no trail marker over the flown cell").is_true()
	# The drop: ONE vertical rail, starting down at the landing cell's ENTRY EDGE (x = 5.0,
	# z = the cell centre). It falls immediately rather than after crossing half the tile,
	# because the flat arrow it lands on begins at that same edge -- a fold further in leaves
	# that much flat shaft sticking out behind the foot (dev, #431 round 5). Its BAND runs across
	# the trail, the same direction the flat arrows' thickness runs, so the drop reads as the
	# trail continuing. One quad, never a cross: the rig's pitch is fixed, so a vertical quad
	# across the trail never goes edge-on.
	var rails := _rail_markers()
	assert_int(rails.size()).is_equal(1)
	var rail: Dictionary = rails[0]
	var pos: Vector3 = rail["pos"]
	assert_float(pos.x).is_equal_approx(5.0 + OverlayMirror.WALL_CLEARANCE, 0.001)
	assert_float(pos.z).is_equal_approx(2.5, 0.001)
	var basis: Basis = rail["basis"]
	# It spans the whole drop, plus the deliberate overshoot at each end -- a butt joint between
	# two quads meeting at a right angle can leave a sub-pixel sliver where neither covers the
	# corner, and a hair of overlap into art of the same colour cannot.
	assert_float(absf(basis.x.y)).is_equal_approx(
			flight_y - ground_y + OverlayMirror.JOIN_OVERLAP * 2.0, 0.001)
	assert_float(basis.x.x).is_equal_approx(0.0, 0.001)   # rail axis is PURELY vertical
	assert_float(basis.x.z).is_equal_approx(0.0, 0.001)
	assert_float(basis.y.x).is_equal_approx(1.0, 0.001)   # face normal along travel (RIGHT)
	assert_float(basis.y.y).is_equal_approx(0.0, 0.001)
	assert_float(basis.y.z).is_equal_approx(0.0, 0.001)
	assert_float(basis.z.x).is_equal_approx(0.0, 0.001)   # band runs ACROSS the trail
	assert_float(basis.z.y).is_equal_approx(0.0, 0.001)
	assert_float(basis.z.z).is_equal_approx(1.0, 0.001)
	assert_object(rail["texture"]).is_not_null()
	# ONE marker per break, and no companion piece: the fold is at the edge, so there is no half
	# cell left for a bridge to close. Every OTHER knockback marker is a flat trail arrow lying on
	# a cell centre.
	for marker: Dictionary in _overlays.markers_of(BoardOverlays.Layer.KNOCKBACK):
		if marker == rail:
			continue
		var other: Vector3 = marker["pos"]
		assert_float(absf(other.x - floorf(other.x) - 0.5)).override_failure_message(
				"a knockback marker sits off a cell centre at x %f -- a stray drop piece?"
				% other.x).is_less(0.001)
	# The layer's clearance is applied along the marker's own plane NORMAL by the sink, never to
	# the marker data -- so this reads the LIVE quad, and for a vertical rail that normal is the
	# travel direction, i.e. straight out of the cliff face it hangs on.
	var rail_quads: Array[MeshInstance3D] = []
	for child in _overlays.get_children():
		var quad := child as MeshInstance3D
		if quad != null and quad.visible and quad.mesh is PlaneMesh \
				and not quad.basis.y.normalized().is_equal_approx(Vector3.UP):
			rail_quads.append(quad)
	assert_int(rail_quads.size()).is_equal(1)
	assert_float(rail_quads[0].position.z).is_equal_approx(2.5, 0.001)
	# THE JOIN, at BOTH ends. The pointer has to reach the plane each flat arrow was drawn in --
	# never stop short of it, which is a visible break, and never overshoot by more than the
	# deliberate overlap. Only readable on the LIVE quads, because that plane is the layer's own
	# clearance and the sink is what applies it, which is why nothing here caught the lift
	# regression the first two times it shipped (#431).
	var rail_quad := rail_quads[0]
	var rail_top := rail_quad.position.y + absf(rail_quad.basis.x.y) * 0.5
	var rail_foot := rail_quad.position.y - absf(rail_quad.basis.x.y) * 0.5
	var air_quad := _flat_quad_at(flown_x)
	var land_quad := _flat_quad_at(5.5)
	assert_object(air_quad).override_failure_message(
			"no flat arrow over the flown cell to join").is_not_null()
	assert_object(land_quad).override_failure_message(
			"no flat arrowhead on the landing cell to join").is_not_null()
	assert_float(rail_top - air_quad.position.y).override_failure_message(
			"the pointer's top misses the arrow it falls from -- the ribbon breaks at the corner") \
			.is_between(0.0, OverlayMirror.JOIN_OVERLAP + 0.001)
	assert_float(land_quad.position.y - rail_foot).override_failure_message(
			"the pointer's foot misses the arrow it lands on -- the ribbon breaks at the bottom") \
			.is_between(0.0, OverlayMirror.JOIN_OVERLAP + 0.001)
	# ...and it still starts falling AT that corner. The wall clearance keeps it off the coplanar
	# cliff face, but it must stay invisibly small: at the layer lift's own size it would step the
	# top visibly past the edge, which is the same break seen from the side.
	assert_float(rail_quad.position.x - 5.0).override_failure_message(
			"the pointer is not standing at the edge with a hair of wall clearance") \
			.is_between(0.0, 0.01)
	# On the LIVE material (the sink applies these, never the dict): double-sided, because the
	# pointer stands in the world and orbit reaches both its faces -- but it DEPTH-TESTS like
	# every other marker. Skipping the test made it an x-ray, drawn through the platform the
	# camera had panned behind (#431); standing clear of the cliff face is what fixed the
	# z-fight it was papering over.
	var mat := rail_quads[0].material_override as StandardMaterial3D
	assert_bool(mat.no_depth_test).override_failure_message(
			"the drop pointer skips the depth test -- it will draw through platforms").is_false()
	assert_int(mat.cull_mode).is_equal(BaseMaterial3D.CULL_DISABLED)


# The rail's band direction must NOT flip with the travel sign (#431): the flat arrows draw their
# thickness with a fixed orientation, so a band that mirrored for a LEFT shove shifted the rail's
# off-centre sprite a full pixel -- "matches in one direction, off by one in the other" (dev).
# LEFT keeps the same +Z band as RIGHT; only the face normal flips to the travel.
func test_a_left_shove_keeps_the_rail_band_consistent() -> void:
	var origin := Vector2i(5, 2)
	game.board_heights.set_cell(origin, 4)
	var foe := _spawn(ENEMY, origin)
	var path: Array[Vector2i] = [origin, Vector2i(4, 2), Vector2i(3, 2)]
	var shoves: Array = [{"target": foe, "path": path, "to": Vector2i(3, 2),
			"removed": false, "landing_index": 2}]
	_om().show_knockback_preview(shoves)
	await _settle()

	var rails := _rail_markers()
	assert_int(rails.size()).is_equal(1)
	var basis: Basis = rails[0]["basis"]
	assert_float(basis.y.x).is_equal_approx(-1.0, 0.001)   # face normal along travel (LEFT)
	assert_float(basis.y.z).is_equal_approx(0.0, 0.001)
	assert_float(basis.z.z).is_equal_approx(1.0, 0.001)   # band stays +Z, NOT mirrored
	assert_float(basis.z.x).is_equal_approx(0.0, 0.001)
	# LEFT enters the landing cell from the right, so the edge it starts falling at is x = 4.0 --
	# and its wall clearance leans the other way with it, always INTO the cell being fallen to.
	var pos: Vector3 = rails[0]["pos"]
	assert_float(pos.x).is_equal_approx(4.0 - OverlayMirror.WALL_CLEARANCE, 0.001)


# A shove off a cliff that LANDS on a ramp draws the rail (dev, #431): the unit FELL onto the
# slope, so the vertical story is real -- only a slide with no break skips it. Entered from the
# ramp's HIGH shoulder, a whole level below the flight.
func test_a_drop_onto_a_ramp_draws_a_drop_rail() -> void:
	var origin := Vector2i(3, 2)
	game.board_heights.set_cell(origin, 4)
	game.board_heights.set_cell(Vector2i(4, 2), 0, Terrain.RampRise.WEST)
	var foe := _spawn(ENEMY, origin)
	var path: Array[Vector2i] = [origin, Vector2i(4, 2)]
	var shoves: Array = [{"target": foe, "path": path, "to": Vector2i(4, 2),
			"removed": false, "landing_index": 1}]
	_om().show_knockback_preview(shoves)
	await _settle()
	var rails := _rail_markers()
	assert_int(rails.size()).override_failure_message(
			"a drop onto a ramp drew no rail -- the fall is the vertical story").is_equal(1)
	# And its FOOT lands in the plane the slope's own arrow is DRAWN in, at the edge the fall
	# arrives on. Three candidate answers, and only one is right: not the ramp's CENTRE (half a
	# level lower -- the tail of #431 round 5), and not the raw SURFACE at the edge either, because
	# the sink lifts every marker clear of the ground it lies on. Since #432 that lift is a CONSTANT
	# straight up, so the drawn plane is the surface plus it on a slope exactly as on the flat -- a
	# lift that leaned with the normal again would miss this band by most of its own length. Every
	# term derived from the board and the sink.
	var ramp := Vector2i(4, 2)
	var basis: Basis = rails[0]["basis"]
	var foot: float = (rails[0]["pos"] as Vector3).y - absf(basis.x.y) * 0.5
	var surface := BoardSpace.surface_transform(ramp, game.board_heights)
	var lift := _overlays.marker_lift(BoardOverlays.Layer.KNOCKBACK)
	var edge_y := BoardSpace.surface_height_at(ramp, 4.0, 2.5, game.board_heights)
	var drawn_at_edge := edge_y + lift
	assert_bool(edge_y > surface.origin.y).override_failure_message(
			"the ramp's edge and centre are level; the case cannot tell them apart").is_true()
	assert_bool(absf(surface.basis.y.y - 1.0) > 0.01).override_failure_message(
			"the ramp is not sloped; a tilt-dependent lift could not show itself here").is_true()
	assert_float(foot).override_failure_message(
			"the pointer's foot misses the plane the slope's arrow is drawn in") \
			.is_between(drawn_at_edge - OverlayMirror.JOIN_OVERLAP - 0.001, drawn_at_edge + 0.001)


# A pure SLIDE onto a ramp draws no rail -- the flat arrow on the slope is the whole story. The
# unit steps onto the ramp's HIGH shoulder level with its own footing and only then descends, so
# the two surfaces MEET at the shared edge and nothing has broken. No flag says so: the geometry
# does, which is why both sides must be measured AT THE EDGE. Measured at the cell's centre this
# board reads as half a level of fall, because a ramp's centre is half a level under its shoulder
# -- and that is the mutant this case exists to catch.
func test_a_slide_onto_a_ramp_draws_no_drop_rail() -> void:
	var origin := Vector2i(3, 2)
	var ramp := Vector2i(4, 2)
	game.board_heights.set_cell(origin, 2)
	game.board_heights.set_cell(ramp, 0, Terrain.RampRise.WEST)   # high shoulder faces the shove
	var foe := _spawn(ENEMY, origin)
	var flight_y := BoardSpace.surface_transform(origin, game.board_heights).origin.y
	var ramp_centre_y := BoardSpace.surface_transform(ramp, game.board_heights).origin.y
	assert_bool(ramp_centre_y < flight_y).override_failure_message(
			"the ramp's centre is not under the flight; the case cannot catch the mutant").is_true()
	var path: Array[Vector2i] = [origin, ramp]
	var shoves: Array = [{"target": foe, "path": path, "to": ramp,
			"removed": false, "landing_index": 1}]
	_om().show_knockback_preview(shoves)
	await _settle()
	assert_int(_rail_markers().size()).override_failure_message(
			"a slide onto a ramp hung a drop rail -- the slope's flat arrow is the whole story").is_equal(0)


# Cliff -> slide -> drop (the dev's report, #431): a shove that falls onto a ramp, tumbles down it
# and then plummets off its lip breaks TWICE, and both breaks draw. The old gate stamped one flag
# on the ONE cell the flight ended on, so the second drop could not be expressed at all.
func test_a_tumble_that_plummets_draws_a_pointer_at_both_breaks() -> void:
	var origin := Vector2i(2, 2)
	var ramp := Vector2i(3, 2)
	var floor_cell := Vector2i(4, 2)
	game.board_heights.set_cell(origin, 8)
	game.board_heights.set_cell(ramp, 4, Terrain.RampRise.WEST)   # entered at its high shoulder
	game.board_heights.set_cell(floor_cell, 0)                    # the lip: a sheer 2-drop
	var foe := _spawn(ENEMY, origin)
	# Both breaks stated from the board, not from constants: the flight clears the ramp's shoulder,
	# and the ramp's lip hangs over the floor. Either being false makes the case vacuous.
	var flight_y := BoardSpace.surface_transform(origin, game.board_heights).origin.y
	var shoulder_y := BoardSpace.surface_height_at(ramp, 3.0, 2.5, game.board_heights)
	var lip_y := BoardSpace.surface_height_at(ramp, 4.0, 2.5, game.board_heights)
	var floor_y := BoardSpace.surface_transform(floor_cell, game.board_heights).origin.y
	assert_bool(flight_y > shoulder_y).override_failure_message("the flight does not clear the ramp").is_true()
	assert_bool(lip_y > floor_y).override_failure_message("the ramp does not overhang the floor").is_true()

	var path: Array[Vector2i] = [origin, ramp, floor_cell]
	var shoves: Array = [{"target": foe, "path": path, "to": floor_cell,
			"removed": false, "landing_index": 1}]   # the FLIGHT ends on the ramp; the rest tumbles
	_om().show_knockback_preview(shoves)
	await _settle()

	var rails := _rail_markers()
	assert_int(rails.size()).override_failure_message(
			"the tumble's own plummet drew no pointer -- only the flight's landing did").is_equal(2)
	var xs: Array[float] = []
	for marker: Dictionary in rails:
		xs.append((marker["pos"] as Vector3).x)
	xs.sort()
	# Each pointer stands AT the edge it falls over, offset only by the hair of WALL_CLEARANCE that
	# keeps it off the cliff face. This band used to be a whole marker_lift wider, because an end
	# landing on a slope leaned downhill by the ramp normal's horizontal part; #432 took that lean
	# out, so the tight band is the claim now -- it reds if the lift ever leans again. The second
	# term is float slop, not clearance.
	var slack := OverlayMirror.WALL_CLEARANCE + 0.0005
	assert_float(xs[0]).is_between(3.0, 3.0 + slack)   # the fall onto the ramp, at its top edge
	assert_float(xs[1]).is_between(4.0, 4.0 + slack)   # the plummet, at the lip it goes over


# A void removal draws the rail (the arrow curves down into the hole) but no FLAT arrowhead on the
# hole cell itself -- the landing sprite's texture is nulled, and the rail alone says where it went.
# NB the drop's own bridge is flat too, but it sits at the QUARTER point (the entry edge to the
# fold), so the cell-centre test below still means "no arrowhead" and not "no markers at all".
func test_a_void_removal_draws_no_arrowhead_but_a_rail() -> void:
	var origin := Vector2i(3, 2)
	game.board_heights.set_cell(origin, 4)
	var foe := _spawn(ENEMY, origin)
	var path: Array[Vector2i] = [origin, Vector2i(4, 2)]
	var shoves: Array = [{"target": foe, "path": path, "to": Vector2i(4, 2),
			"removed": true, "landing_index": 1}]
	_om().show_knockback_preview(shoves)
	await _settle()

	var rails := _rail_markers()
	assert_int(rails.size()).override_failure_message(
			"a void removal drew no drop rail").is_equal(1)
	# It falls the WHOLE plummet, not one tile into the hole (dev: "for spectacle, it should go
	# down a bunch, offscreen") -- the same distance the sprite itself falls in execution, so the
	# preview cannot promise a shorter drop than playback shows. Asserted against the knob rather
	# than a number: tuning a feel value must never redden the suite.
	var flight_y := BoardSpace.surface_transform(origin, game.board_heights).origin.y
	var lip_y := BoardSpace.surface_height_at(Vector2i(4, 2), 4.0, 2.5, game.board_heights)
	var span := -(rails[0]["basis"] as Basis).x.y
	assert_float(span).override_failure_message(
			"the void pointer stops short of the plummet the unit actually falls") \
			.is_equal_approx(flight_y - lip_y + MovementComponent.VOID_PLUMMET_CELLS
					+ OverlayMirror.JOIN_OVERLAP * 2.0, 0.001)
	var landing_x := (4.0 * 16.0 + 8.0) / 16.0
	var flat_at_hole := 0
	for marker: Dictionary in _overlays.markers_of(BoardOverlays.Layer.KNOCKBACK):
		if _is_flat(marker) and absf((marker["pos"] as Vector3).x - landing_x) < 0.01:
			flat_at_hole += 1
	assert_int(flat_at_hole).override_failure_message(
			"the hole cell drew a flat arrowhead").is_equal(0)


# ...and the removal is the end of the TRAIL, not the end of the FLIGHT (#969). Once a tumble can run
# off into a hole, the hole sits several cells PAST the landing -- and the removal's dressing used to
# be stamped inside the `i == landing` branch, back when a hole could only ever be flown into. Keyed
# there it would hang the plummet off the ramp the flight came down on and leave the hole wearing an
# ordinary arrowhead: the fix drawn onto the wrong cell.
#
# The board is test_a_tumble_that_plummets_draws_a_pointer_at_both_breaks's, with its floor cell
# turned into the hole -- so the two are a pair differing only in `removed`, and the SPANS are what
# separate them. Nothing is painted on the grid: `removed` arrives in the shove dict and _append_drop
# skips the meet test for it, so this is purely a question of which cell got dressed.
func test_a_tumble_into_a_hole_hangs_the_plummet_off_the_holes_own_lip() -> void:
	var origin := Vector2i(2, 2)
	var ramp := Vector2i(3, 2)
	var hole := Vector2i(4, 2)
	game.board_heights.set_cell(origin, 8)
	game.board_heights.set_cell(ramp, 4, Terrain.RampRise.WEST)
	game.board_heights.set_cell(hole, 0)
	var foe := _spawn(ENEMY, origin)
	var path: Array[Vector2i] = [origin, ramp, hole]
	var shoves: Array = [{"target": foe, "path": path, "to": hole,
			"removed": true, "landing_index": 1}]   # the FLIGHT ends on the ramp; the hole is a tumble step
	_om().show_knockback_preview(shoves)
	await _settle()

	var rails := _rail_markers()
	assert_int(rails.size()).override_failure_message(
			"the two breaks did not both draw -- the flight's landing and the run-off are separate")\
			.is_equal(2)
	# The PLUMMET belongs to the hole's own lip, and its length is what says so: from the ramp's
	# overhanging edge down past the hole's mouth by the whole fall the sprite takes. Stamped on the
	# landing instead, this span would be found at the ramp and the hole would carry a short one.
	var at_lip: Dictionary = {}
	for marker: Dictionary in rails:
		if absf((marker["pos"] as Vector3).x - 4.0) < 0.5:
			at_lip = marker
	assert_bool(not at_lip.is_empty()).override_failure_message(
			"no pointer stands at the hole's lip at all").is_true()
	var ramp_lip_y := BoardSpace.surface_height_at(ramp, 4.0, 2.5, game.board_heights)
	var hole_y := BoardSpace.surface_height_at(hole, 4.0, 2.5, game.board_heights)
	var span := -(at_lip["basis"] as Basis).x.y
	assert_float(span).override_failure_message(
			"the pointer at the hole is not the plummet -- the removal was dressed onto the "
			+ "flight's landing cell instead").is_equal_approx(ramp_lip_y - hole_y
					+ MovementComponent.VOID_PLUMMET_CELLS + OverlayMirror.JOIN_OVERLAP * 2.0, 0.001)

	# ...and the arrowhead is missing from the HOLE, not from the ramp the flight landed on.
	var hole_x := (4.0 * 16.0 + 8.0) / 16.0
	var ramp_x := (3.0 * 16.0 + 8.0) / 16.0
	var flat_at_hole := 0
	var flat_at_ramp := 0
	for marker: Dictionary in _overlays.markers_of(BoardOverlays.Layer.KNOCKBACK):
		if not _is_flat(marker):
			continue
		var x := (marker["pos"] as Vector3).x
		if absf(x - hole_x) < 0.01:
			flat_at_hole += 1
		elif absf(x - ramp_x) < 0.01:
			flat_at_ramp += 1
	assert_int(flat_at_hole).override_failure_message(
			"the hole cell kept its arrowhead -- the removal was dressed elsewhere").is_equal(0)
	assert_int(flat_at_ramp).override_failure_message(
			"the ramp the flight landed on lost its arrowhead -- the removal was keyed on the "
			+ "landing index, not the end of the trail").is_greater(0)


# A drop pointer's own axis (basis.x) runs overwhelmingly DOWN; a ground marker's -- flat, or lying
# on a ramp, where the 45-degree tilt makes its horizontal and vertical parts exactly equal -- never
# does. A RATIO rather than "purely vertical", because a pointer whose foot lands on a slope leans
# a fraction off vertical to reach the arrow drawn there, and the two classes are still an order of
# magnitude apart.
func _is_flat(marker: Dictionary) -> bool:
	var x: Vector3 = ((marker.get("basis", Basis.IDENTITY)) as Basis).x
	return absf(x.y) <= Vector2(x.x, x.z).length() * 2.0


# The LIVE flat-lying quad whose centre sits at this x, or null. Flat markers are the ones whose
# plane normal is up; the drop pointer's is not, which is what tells the two apart in the pool.
func _flat_quad_at(x: float) -> MeshInstance3D:
	for child in _overlays.get_children():
		var quad := child as MeshInstance3D
		if quad != null and quad.visible and quad.mesh is PlaneMesh \
				and quad.basis.y.normalized().is_equal_approx(Vector3.UP) \
				and absf(quad.position.x - x) < 0.01:
			return quad
	return null


func _rail_markers() -> Array[Dictionary]:
	var rails: Array[Dictionary] = []
	for marker: Dictionary in _overlays.markers_of(BoardOverlays.Layer.KNOCKBACK):
		if not _is_flat(marker):
			rails.append(marker)
	return rails


# --- Squad + board channels --------------------------------------------------------

func test_squad_lines_and_icons_mirror() -> void:
	var pair := _squad_pair()
	game.draw_squad_cohesion(pair[0].squad, pair[0].movement.cell)
	_om().redraw_squad_unit_icons(pair[0].squad)
	await _settle()
	# The squad's range and tethers are LINES since #1070: one stroke segment per outward edge, lying
	# on the ground at the layer's lift, and one tether per member -- mirrored off the same store.
	assert_bool(_om().squad_outline.size() > 0).override_failure_message(
			"no range stroke was stored -- this case cannot see the wire").is_true()
	assert_int(_overlays.lines_of(BoardOverlays.Layer.COHESION_EDGE).size()) \
		.is_equal(_om().squad_outline.size())
	var lift: float = _overlays.marker_lift(BoardOverlays.Layer.COHESION_EDGE)
	var first: Vector3 = _om().squad_outline[0][0]
	assert_that(_overlays.lines_of(BoardOverlays.Layer.COHESION_EDGE)[0][0]).override_failure_message(
			"the range stroke did not arrive at trace_point plus its own layer lift") \
		.is_equal(BoardSpace.trace_point(first) + Vector3.UP * lift)
	assert_int(_om().squad_tethers.size()).override_failure_message(
			"a two-unit squad has one tether").is_equal(1)
	assert_bool(_overlays.lines_of(BoardOverlays.Layer.TETHERS).size() > 0).override_failure_message(
			"the tether never reached the diorama").is_true()
	# ...HANGING, not lying: a tether carries its own height (the bodies' middles), so it is lifted
	# through trace_point alone and takes no layer lift -- the reach mark's rule, not the stroke's.
	var strokes: Array = _om().squad_tethers[0]["strokes"]
	var tether_start: Vector3 = (strokes[0] as PackedVector3Array)[0]
	assert_that(_overlays.lines_of(BoardOverlays.Layer.TETHERS)[0][0]).override_failure_message(
			"the tether was not lifted through the same space its chord was measured in") \
		.is_equal(BoardSpace.trace_point(tether_start))
	assert_array(_overlays.cone_vertices_of(BoardOverlays.Layer.TETHERS)).override_failure_message(
			"the tether arrived with no arrowhead").is_not_empty()
	# Ring style is the default (#325): one GROUND decal per 2D MEMBER icon, texture AND tint
	# copied off the 2D sprite -- the squad hue is authored 2D-side, and the mirror must never
	# re-derive it. CROWN entries stay off the ground (the bar badge is the leader's mark).
	var member_count := 0
	var textures: Array = []
	var tints: Array = []
	for unit in _om().icons_by_unit:
		for type in _om().icons_by_unit[unit]:
			if type != OverlayIcon.IconType.SQUADMEMBER:
				continue
			member_count += 1
			var sprite: Sprite2D = (_om().icons_by_unit[unit][type] as OverlayIcon).sprite
			textures.append(sprite.texture)
			tints.append(sprite.modulate)
	assert_bool(member_count >= 2).is_true()
	var markers := _overlays.markers_of(BoardOverlays.Layer.GROUND_ICONS)
	assert_int(markers.size()).is_equal(member_count)
	for marker in markers:
		assert_bool(textures.has(marker["texture"])).is_true()
		assert_bool(tints.has(marker["modulate"])).override_failure_message(
				"a ground decal's tint is not the 2D sprite's -- the hue stopped arriving by copy").is_true()
	# The two channels split by TYPE, not by mode (#325 verdict): rings on the ground, the leader's
	# crown over the head. One squad, one leader, so exactly one head marker.
	assert_int(_overlays.markers_of(BoardOverlays.Layer.ICONS).size()).is_equal(1)


# An ENEMY squad's lines reach the diorama in the enemy colour (#1109), and a player's draw after it
# is back in the player's -- read off each mark's VERTEX tint, which is where the colour rides since one
# draw can hold both sides (#1710). The colours are compared to the statics, never to a value.
func test_an_enemy_squads_lines_reach_the_diorama_in_the_enemy_colour() -> void:
	assert_bool(SquadLines2D.ENEMY_TETHER_COLOR.is_equal_approx(SquadLines2D.TETHER_COLOR)) \
		.override_failure_message("the two sides are tuned to one colour -- this case cannot tell them apart") \
		.is_false()
	var enemy_leader := _spawn(ENEMY, Vector2i(2, 2))
	var enemy_member := _spawn(ENEMY, Vector2i(4, 3))
	game.squad_manager.join_squad(enemy_member, enemy_leader.squad)
	var leader := _spawn(PLAYER, Vector2i(3, 2))
	var member := _spawn(PLAYER, Vector2i(5, 2))
	game.squad_manager.join_squad(member, leader.squad)

	game.draw_squad_cohesion(enemy_leader.squad, enemy_leader.movement.cell)
	await _settle()
	assert_bool(_overlays.lines_of(BoardOverlays.Layer.TETHERS).size() > 0).override_failure_message(
			"fixture: the enemy's tether never reached the diorama").is_true()
	for layer: BoardOverlays.Layer in [BoardOverlays.Layer.COHESION_EDGE, BoardOverlays.Layer.TETHERS]:
		_assert_marks_wear(layer, [SquadLines2D.ENEMY_TETHER_COLOR],
				"%s drew an enemy squad in the player's colour" % BoardOverlays.Layer.keys()[layer])

	game.draw_squad_cohesion(leader.squad, leader.movement.cell)
	await _settle()
	for layer: BoardOverlays.Layer in [BoardOverlays.Layer.COHESION_EDGE, BoardOverlays.Layer.TETHERS]:
		_assert_marks_wear(layer, [SquadLines2D.TETHER_COLOR],
				"%s kept the enemy colour for the player's own squad" % BoardOverlays.Layer.keys()[layer])


# One draw of a PLAYER squad and a hostile one (an OTHER unit's aim, #1710) reaches the diorama with
# both colours on the same layers. The draw is called directly; the aim that makes it is
# test_squad_lines_in_play's.
func test_one_draw_of_both_sides_squads_reaches_the_diorama_in_both_colours() -> void:
	var enemy_leader := _spawn(ENEMY, Vector2i(2, 2))
	var enemy_member := _spawn(ENEMY, Vector2i(4, 3))
	game.squad_manager.join_squad(enemy_member, enemy_leader.squad)
	var leader := _spawn(PLAYER, Vector2i(3, 2))
	var member := _spawn(PLAYER, Vector2i(5, 2))
	game.squad_manager.join_squad(member, leader.squad)

	var squads: Array[Squad] = [leader.squad, enemy_leader.squad]
	game.draw_squads_lines(squads)
	await _settle()
	for layer: BoardOverlays.Layer in [BoardOverlays.Layer.COHESION_EDGE, BoardOverlays.Layer.TETHERS]:
		_assert_marks_wear(layer, [SquadLines2D.TETHER_COLOR, SquadLines2D.ENEMY_TETHER_COLOR],
				"%s did not draw both sides' squads in their own colours" % BoardOverlays.Layer.keys()[layer])


# Every stroke on `layer` wears one of `colors` (linearized, as a source_color uniform is), and each of
# them is worn by at least one -- read off the vertex colour the beam shader multiplies in.
func _assert_marks_wear(layer: BoardOverlays.Layer, colors: Array, message: String) -> void:
	var marker := (_overlays._markers[layer] as Array)[0] as MeshInstance3D
	var mesh := marker.mesh as ImmediateMesh
	assert_int(mesh.get_surface_count()).override_failure_message("fixture: %s drew nothing" % message) \
		.is_greater(0)
	assert_that(_overlays.beam_parameter(layer, &"beam_color")).override_failure_message(
			"%s: the material is no longer white, so it tints the vertex colour twice" % message) \
		.is_equal(Color.WHITE)
	var worn: Array[Color] = []
	for s in mesh.get_surface_count():
		var vertex: Color = (mesh.surface_get_arrays(s)[Mesh.ARRAY_COLOR] as PackedColorArray)[0]
		var match_of := -1
		for i in colors.size():
			var want: Color = (colors[i] as Color).srgb_to_linear()
			if absf(vertex.r - want.r) <= 1.5 / 255.0 and absf(vertex.g - want.g) <= 1.5 / 255.0 \
					and absf(vertex.b - want.b) <= 1.5 / 255.0:
				match_of = i
		assert_int(match_of).override_failure_message("%s (a stroke wore %s)" % [message, vertex]) \
			.is_greater_equal(0)
		if match_of >= 0 and not worn.has(colors[match_of]):
			worn.append(colors[match_of])
	assert_int(worn.size()).override_failure_message(message).is_equal(colors.size())


# The dark CASING (#1109 round 2) reaches a REAL squad's lines through the real draw, both sides' -- the
# dev's "both sides" ruling. Compared to the knob, never to a number.
func test_a_squads_lines_reach_the_diorama_cased_on_both_sides() -> void:
	var enemy_leader := _spawn(ENEMY, Vector2i(2, 2))
	var enemy_member := _spawn(ENEMY, Vector2i(4, 3))
	game.squad_manager.join_squad(enemy_member, enemy_leader.squad)
	var leader := _spawn(PLAYER, Vector2i(3, 2))
	var member := _spawn(PLAYER, Vector2i(5, 2))
	game.squad_manager.join_squad(member, leader.squad)
	assert_float(_overlays.squad_casing_width).override_failure_message(
			"fixture: the casing is tuned to nothing, so this case cannot see it").is_greater(0.0)

	for squad_leader: Unit in [enemy_leader, leader]:
		game.draw_squad_cohesion(squad_leader.squad, squad_leader.movement.cell)
		await _settle()
		assert_bool(_overlays.lines_of(BoardOverlays.Layer.TETHERS).size() > 0).override_failure_message(
				"fixture: the tether never reached the diorama").is_true()
		for layer: BoardOverlays.Layer in [BoardOverlays.Layer.COHESION_EDGE, BoardOverlays.Layer.TETHERS]:
			assert_float(float(_overlays.beam_parameter(layer, &"casing_width"))).override_failure_message(
					"%s drew the %s squad's lines with no casing" % [BoardOverlays.Layer.keys()[layer],
						"enemy" if squad_leader == enemy_leader else "player's"]) \
				.is_equal_approx(_overlays.squad_casing_width, 0.0001)


# --- Membership moments (#367) ---------------------------------------------------------------------

# A moment reaches the diorama off the same store the flat view draws, hanging at its chord like the
# tether it stands for -- and part-drawn, its dash measure counts on from the chord's origin, so its
# dashes sit where the whole tether's would. Played with a long reel and aged by hand to mid-reel,
# so the member end has moved and there is an offset to see.
func test_a_tether_moment_hangs_at_its_chord_with_its_dashes_in_place() -> void:
	var saved := SquadLines2D.REEL_IN_SECONDS
	SquadLines2D.REEL_IN_SECONDS = 30.0
	var pair := _squad_pair()
	var links: Array[Dictionary] = [{"from": pair[1].movement.cell, "to": pair[0].movement.cell,
			"moment": SquadLines2D.Moment.REEL_IN, "delay": 0.0}]
	_om().play_tether_moments(links, game._board())
	_om().squad_tether_moments[0]["start_msec"] = Time.get_ticks_msec() - 15000
	await _settle()
	var lines := _overlays.lines_of(BoardOverlays.Layer.TETHER_MOMENT)
	var chord: PackedVector3Array = _om().squad_tether_moments[0]["chord"]
	var marker := _overlays._markers[BoardOverlays.Layer.TETHER_MOMENT][0] as MeshInstance3D
	var uv2: PackedVector2Array = (marker.mesh as ImmediateMesh).surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
	SquadLines2D.REEL_IN_SECONDS = saved

	assert_bool(lines.size() > 0 and lines[0].size() > 0).override_failure_message(
			"the moment never reached the diorama").is_true()
	var origin := BoardSpace.trace_point(chord[0])
	assert_float(lines[0][0].y).override_failure_message("the moment does not hang at its chord's height") \
		.is_equal_approx(origin.y, 0.001)
	var offset := origin.distance_to(lines[0][0])
	assert_float(offset).override_failure_message("fixture: the member end has not moved yet") \
		.is_greater(0.0)
	assert_float(uv2[0].x).override_failure_message(
			"the moment's dashes restarted at its own end instead of counting from the chord's origin") \
		.is_equal_approx(offset, 0.001)


# #367 part 2B, the dev's Z2: a moment whose two ends stand on STAGED ground draws up there with the
# fight, lifted by the staged offset -- not down under the diorama at the board's own height, which is
# where a moment drawn off trace_point alone would play unseen.
func test_a_tether_moment_over_the_staged_fight_draws_lifted_with_it() -> void:
	var saved := SquadLines2D.REEL_IN_SECONDS
	SquadLines2D.REEL_IN_SECONDS = 30.0
	var pair := _squad_pair()
	var links: Array[Dictionary] = [{"from": pair[1].movement.cell, "to": pair[0].movement.cell,
			"moment": SquadLines2D.Moment.REEL_IN, "delay": 0.0}]
	_om().play_tether_moments(links, game._board())
	var lift := Vector3(0.0, BoardSpace.STAGE_LIFT, 0.0)
	var cells: Array[Vector2i] = [pair[0].movement.cell, pair[1].movement.cell]
	BoardSpace.stage(cells, lift)
	await _settle()
	var lines := _overlays.lines_of(BoardOverlays.Layer.TETHER_MOMENT)
	var chord: PackedVector3Array = _om().squad_tether_moments[0]["chord"]
	BoardSpace.clear_staging()
	SquadLines2D.REEL_IN_SECONDS = saved

	assert_bool(lines.size() > 0 and lines[0].size() > 0).override_failure_message(
			"the moment never reached the diorama").is_true()
	assert_float(lift.y).override_failure_message("fixture: the stage lifts nothing").is_greater(0.0)
	assert_float(lines[0][0].y).override_failure_message(
			"a moment over the staged fight drew at the board's height, under the diorama") \
		.is_equal_approx(BoardSpace.trace_point(chord[0]).y + lift.y, 0.01)


# A DRAW-IN stands in for its pair's standing tether: while it grows, the standing one is held back in
# the diorama too (a whole tether under a growing one hides the growth), though the store still holds
# it as the truth -- and once the draw-in has popped, the standing tether is handed back.
func test_a_draw_in_holds_back_its_pairs_standing_tether_then_hands_it_over() -> void:
	var saved := [SquadLines2D.DRAW_IN_SECONDS, SquadLines2D.POP_SECONDS]
	var pair := _squad_pair()
	game.draw_squad_cohesion(pair[0].squad, pair[0].movement.cell)
	await _settle()
	assert_bool(_overlays.lines_of(BoardOverlays.Layer.TETHERS).is_empty()).override_failure_message(
			"fixture: no standing tether to hold back").is_false()

	SquadLines2D.DRAW_IN_SECONDS = 30.0
	var links: Array[Dictionary] = [{"from": pair[1].movement.cell, "to": pair[0].movement.cell,
			"moment": SquadLines2D.Moment.DRAW_IN, "delay": 0.0}]
	_om().play_tether_moments(links, game._board())
	await _settle()
	var held_back := _overlays.lines_of(BoardOverlays.Layer.TETHERS).is_empty()
	var truth := _om().squad_tethers.size()
	var growing := not _overlays.lines_of(BoardOverlays.Layer.TETHER_MOMENT).is_empty()

	SquadLines2D.DRAW_IN_SECONDS = 0.0
	SquadLines2D.POP_SECONDS = 0.0
	await _settle()
	var handed_back := not _overlays.lines_of(BoardOverlays.Layer.TETHERS).is_empty()
	var moment_gone := _overlays.lines_of(BoardOverlays.Layer.TETHER_MOMENT).is_empty()
	SquadLines2D.DRAW_IN_SECONDS = saved[0]
	SquadLines2D.POP_SECONDS = saved[1]

	assert_bool(growing).override_failure_message("the draw-in never reached the diorama").is_true()
	assert_bool(held_back).override_failure_message(
			"the standing tether drew underneath its own draw-in").is_true()
	assert_int(truth).override_failure_message("holding the tether back dropped it from the store's truth") \
		.is_equal(1)
	assert_bool(handed_back).override_failure_message(
			"the standing tether never came back after its draw-in").is_true()
	assert_bool(moment_gone).override_failure_message("the finished moment stayed in the diorama").is_true()


# #1104: a death's pieces reach the diorama on the shard layer, like a break's, and a PULSE's light on
# its own glow layer -- one tapered stroke per light. The light goes out when it arrives, while the
# moment is still live, and everything leaves with the moment. Aged by hand, with a long run and fade.
func test_a_deaths_pieces_and_its_light_reach_the_diorama_and_leave_with_it() -> void:
	var saved := [SquadLines2D.PULSE_SECONDS, SquadLines2D.DEATH_FADE_SECONDS]
	SquadLines2D.PULSE_SECONDS = 10.0
	SquadLines2D.DEATH_FADE_SECONDS = 10.0
	var pair := _squad_pair()
	var links: Array[Dictionary] = [{"from": pair[1].movement.cell, "to": pair[0].movement.cell,
			"moment": SquadLines2D.Moment.PULSE, "delay": 0.0}]
	_om().play_tether_moments(links, game._board())
	var entry: Dictionary = _om().squad_tether_moments[0]
	entry["start_msec"] = Time.get_ticks_msec() - 4000
	await _settle()
	var running_shards := _overlays.lines_of(BoardOverlays.Layer.TETHER_SHARDS).size()
	var running_glow := _overlays.lines_of(BoardOverlays.Layer.TETHER_GLOW)
	entry["start_msec"] = Time.get_ticks_msec() - 12000
	await _settle()
	var arrived_glow := _overlays.lines_of(BoardOverlays.Layer.TETHER_GLOW).size()
	var arrived_live := _om().squad_tether_moments.size()
	entry["start_msec"] = Time.get_ticks_msec() - 25000
	await _settle()
	var ended_shards := _overlays.lines_of(BoardOverlays.Layer.TETHER_SHARDS).size()
	var ended_glow := _overlays.lines_of(BoardOverlays.Layer.TETHER_GLOW).size()
	SquadLines2D.PULSE_SECONDS = saved[0]
	SquadLines2D.DEATH_FADE_SECONDS = saved[1]

	assert_int(running_shards).override_failure_message("the death's pieces never reached the diorama") \
		.is_greater(0)
	assert_int(running_glow.size()).override_failure_message("the pulse's light never reached the diorama") \
		.is_equal(1)
	assert_int(running_glow[0].size()).override_failure_message("the light was not drawn tapered") \
		.is_equal(OverlayMirror.GLOW_TAPER.size())
	assert_int(arrived_live).override_failure_message("fixture: the moment ended with its light").is_equal(1)
	assert_int(arrived_glow).override_failure_message("the light stayed lit after it arrived").is_equal(0)
	assert_int(ended_shards + ended_glow).override_failure_message(
			"the death stayed in the diorama after its moment ended").is_equal(0)


# The tether's arrowhead is sized by ITS OWN knob (dev, 2026-09-22): the diorama's cone scales with
# SquadLines2D.ARROW_WIDTH_SCALE, and the reach mark's CONE_WIDTH_SCALE -- the enemy intent's -- does
# not reach it. Asked as ratios against the drawn geometry, never as the widths themselves.
func test_a_tethers_arrowhead_takes_its_own_width_not_the_reach_marks() -> void:
	var saved_arrow := SquadLines2D.ARROW_WIDTH_SCALE
	var saved_cone := ThreatLines2D.CONE_WIDTH_SCALE
	var pair := _squad_pair()
	game.draw_squad_cohesion(pair[0].squad, pair[0].movement.cell)
	SquadLines2D.ARROW_WIDTH_SCALE = 2.0
	ThreatLines2D.CONE_WIDTH_SCALE = 5.0
	var narrow := await _tether_cone_radius()
	SquadLines2D.ARROW_WIDTH_SCALE = 4.0
	var wide := await _tether_cone_radius()
	ThreatLines2D.CONE_WIDTH_SCALE = 1.0
	var reach_moved := await _tether_cone_radius()
	SquadLines2D.ARROW_WIDTH_SCALE = saved_arrow
	ThreatLines2D.CONE_WIDTH_SCALE = saved_cone

	assert_float(narrow).override_failure_message("the tether drew no arrowhead to measure") \
		.is_greater(0.0)
	assert_float(wide / narrow).override_failure_message(
			"doubling the tether's arrow width did not double its cone") \
		.is_equal_approx(2.0, 0.01)
	assert_float(reach_moved).override_failure_message(
			"the reach mark's cone width moved the tether's arrowhead").is_equal_approx(wide, 0.0001)


# How wide the one tether's cone is drawn right now: its vertices' furthest reach from the axis the
# store says it runs along. Re-derives the tethers first, which is what a knob write does.
func _tether_cone_radius() -> float:
	_om().restyle_squad_lines()
	await _settle()
	var strokes: Array = _om().squad_tethers[0]["strokes"]
	if strokes.size() < 2:
		return 0.0
	var head: PackedVector3Array = strokes[strokes.size() - 1]
	var base := BoardSpace.trace_point(head[0])
	var axis := (BoardSpace.trace_point(head[head.size() - 1]) - base).normalized()
	var radius := 0.0
	for vertex: Dictionary in _overlays.cone_vertices_of(BoardOverlays.Layer.TETHERS):
		var offset: Vector3 = vertex["point"] - base
		radius = maxf(radius, (offset - axis * offset.dot(axis)).length())
	return radius


func test_the_leader_wears_the_crown_over_the_head_and_a_ring_underfoot() -> void:
	var pair := _squad_pair()
	_om().redraw_squad_unit_icons(pair[0].squad)
	await _settle()
	# #325's verdict, and the half that was DEAD between 2026-08-18 and the verdict: the crown is
	# produced in 2D (it always was) and the 3D mirror has to carry it to the head channel. Ring
	# mode used to drop it on the floor of _icons and badge the health bar instead.
	assert_bool(_om().icons_by_unit[pair[0]].has(OverlayIcon.IconType.CROWN)).is_true()
	var crown: Texture2D = OverlayManager.ICON_TEXTURES[OverlayIcon.IconType.CROWN]
	var heads := _overlays.markers_of(BoardOverlays.Layer.ICONS)
	assert_int(heads.size()).override_failure_message(
			"the crown never reached the head channel -- the 3D mirror dropped it").is_equal(1)
	assert_bool(heads[0]["texture"] == crown).is_true()

	# ...and it is NOT also on the ground. The leader still gets a ring there, because they are a
	# member too, so the ground channel holds rings only -- never the crown.
	for marker in _overlays.markers_of(BoardOverlays.Layer.GROUND_ICONS):
		assert_bool(marker["texture"] == crown).override_failure_message(
				"the crown landed on the ground channel as well as the head").is_false()
	assert_int(_overlays.markers_of(BoardOverlays.Layer.GROUND_ICONS).size()).override_failure_message(
			"the leader lost its own membership ring").is_equal(2)


func test_a_ring_on_a_ramp_lies_tilted_with_the_slope() -> void:
	# The #281 wire, extended to the ground-icon channel: a decal on a ramped cell must arrive
	# with a tilted basis, or it hangs level through the slope.
	var pair := _squad_pair()
	game.board_heights.set_cell(pair[0].movement.cell, 0, Terrain.RampRise.EAST)
	_om().redraw_squad_unit_icons(pair[0].squad)
	await _settle()
	var tilted := 0
	for marker in _overlays.markers_of(BoardOverlays.Layer.GROUND_ICONS):
		var lie: Basis = marker["basis"]
		if not lie.y.normalized().is_equal_approx(Vector3.UP):
			tilted += 1
	assert_int(tilted).override_failure_message(
			"every ground decal came through level -- the mirror is not keeping the surface basis").is_greater(0)


func test_a_ring_on_a_corner_cell_carries_the_shape_it_lies_on() -> void:
	# The case above's twin, and it exists because a mutant proved it had to: a corner cell's surface
	# is not a plane, so the basis is IDENTITY there and the FOLD travels as the cell's corners for
	# the renderer's mesh to carry (#427 slice 4 follow-up). Delete that key from OverlayMirror and
	# every case in this file still passes -- the renderer end is pinned in test_board_overlays and
	# the mirror end was not, which is #103's shape exactly.
	var pair := _squad_pair()
	var cell: Vector2i = pair[0].movement.cell
	var corners := Terrain.corners_of_form(0, Terrain.CORNER_NE, Terrain.UNITS_PER_LEVEL)
	game.board_heights.set_corners(cell, corners)
	_om().redraw_squad_unit_icons(pair[0].squad)
	await _settle()
	var folded := 0
	for marker in _overlays.markers_of(BoardOverlays.Layer.GROUND_ICONS):
		if marker.get("corners", Vector4i.ZERO) == corners:
			folded += 1
	assert_int(folded).override_failure_message(
			"no ground decal carried the corner cell's shape -- the mirror is dropping it, so every "
			+ "marker on a corner cell draws flat and cuts through the ground").is_greater(0)


# Since #955 a zone draws as rim marks, not a wash: every cell of a drawn zone wears one, tinted by its
# kind, and a captured zone drops out with its marks.
func test_zone_marks_mirror_and_captured_zones_drop() -> void:
	var zones := {
		"cap": {"kind": ZoneManager.Kind.CAPTURE, "cells": [Vector2i(1, 1), Vector2i(2, 1)]},
		"ext": {"kind": ZoneManager.Kind.EXTRACTION, "cells": [Vector2i(6, 6)]},
	}
	game.zone_manager.load_dict(zones)
	_om().redraw_zones(game.zone_manager)
	await _settle()
	assert_that(_marked_cells(BoardOverlays.Layer.ZONE_CAPTURE)) \
		.is_equal([Vector2i(1, 1), Vector2i(2, 1)] as Array[Vector2i])
	assert_that(_marked_cells(BoardOverlays.Layer.ZONE_EXTRACTION)) \
		.is_equal([Vector2i(6, 6)] as Array[Vector2i])
	# A captured zone stops being drawn (redraw_zones' hidden list), in both views.
	_om().redraw_zones(game.zone_manager, ["cap"])
	await _settle()
	assert_int(_marked_cells(BoardOverlays.Layer.ZONE_CAPTURE).size()).is_equal(0)
	assert_int(_marked_cells(BoardOverlays.Layer.ZONE_EXTRACTION).size()).is_equal(1)


# The cells a kind's rim marks stand on (#955), read off the ZONE_MARKS entries its colour tints.
func _marked_cells(kind_layer: BoardOverlays.Layer) -> Array[Vector2i]:
	var tint := _overlays.layer_modulate(kind_layer)
	tint.a = 1.0
	var cells: Array[Vector2i] = []
	for mark in _overlays.markers_of(BoardOverlays.Layer.ZONE_MARKS):
		if mark["modulate"] == tint:
			var pos: Vector3 = mark["pos"]
			cells.append(Vector2i(floori(pos.x / BoardSpace.CELL_SIZE), floori(pos.z / BoardSpace.CELL_SIZE)))
	cells.sort()
	return cells



# #736. UNGATED, deliberately — the opposite of the patrol case directly below, and the two exist
# side by side so the difference is stated rather than implied: the gate keeps AI internals out of
# play, and where the player may stand is the opposite of a secret. What ends a deployment zone is
# the same `hidden` list a claimed capture point uses, driven by MissionController once a turn has
# begun — so if this ever needs a gate, something has gone wrong upstream.
func test_a_deployment_zone_mirrors_without_the_authoring_gate() -> void:
	game.zone_manager.load_dict({
		"landing": {"kind": ZoneManager.Kind.DEPLOYMENT, "cells": [Vector2i(4, 2), Vector2i(5, 2)]},
	})
	_om().redraw_zones(game.zone_manager)

	_om().set_zone_visibility(false)   # the play view: patrol scaffolding is DOWN here
	await _settle()
	assert_that(_marked_cells(BoardOverlays.Layer.ZONE_DEPLOYMENT)).override_failure_message(
			"a painted deployment zone is invisible in 3D").is_equal(
		[Vector2i(4, 2), Vector2i(5, 2)] as Array[Vector2i])

	# ...and the hidden list is what takes it away, not a visibility flag.
	_om().redraw_zones(game.zone_manager, ["landing"])
	await _settle()
	assert_int(_marked_cells(BoardOverlays.Layer.ZONE_DEPLOYMENT).size()).is_equal(0)



func test_the_patrol_zone_and_picked_highlight_mirror_only_while_visible() -> void:
	# #231's whole point. PATROL is the tile brush's DEFAULT kind and had no 3D twin, so
	# zone painting in the 3D view drew nothing. Mirroring its cells alone is the opposite
	# error: the 2D shows that layer only while the Tile Brush tab is up, so an ungated
	# mirror leaks authoring scaffolding into the play view.
	game.zone_manager.load_dict({
		"patrol": {"kind": ZoneManager.Kind.PATROL, "cells": [Vector2i(3, 4), Vector2i(3, 5)]},
	})
	_om().redraw_zones(game.zone_manager)
	_om().redraw_zone_highlight([Vector2i(3, 4)])
	var patrol := _om().zone_overlay as TileMapLayer
	var highlight := _om().zone_highlight_overlay

	_om().set_zone_visibility(true)
	await _settle()
	assert_that(_sorted_3d(BoardOverlays.Layer.ZONE_PATROL)).override_failure_message(
			"a painted patrol zone is invisible in 3D").is_equal(_lifted(patrol))
	assert_bool(_overlays.cells_of(BoardOverlays.Layer.ZONE_PATROL).size() > 0).override_failure_message(
			"the case proves nothing — nothing was painted").is_true()
	assert_that(_sorted_3d(BoardOverlays.Layer.ZONE_HIGHLIGHT)).is_equal(_lifted(highlight))

	_om().set_zone_visibility(false)
	await _settle()
	assert_int(_overlays.cells_of(BoardOverlays.Layer.ZONE_PATROL).size()).override_failure_message(
			"patrol zones leaked into the play view").is_equal(0)
	assert_int(_overlays.cells_of(BoardOverlays.Layer.ZONE_HIGHLIGHT).size()).is_equal(0)
	# The 2D still HOLDS the cells — it is visibility that changed, not the data. Without
	# this the case would pass against a mirror that merely lost the zone.
	assert_bool(patrol.get_used_cells().size() > 0).override_failure_message(
			"the 2D dropped the cells, so the gate was never tested").is_true()


func test_the_2d_zone_layers_stay_dark_in_3d_while_the_mirror_draws_them() -> void:
	# Found in play: authoring zones drew TWICE in the 3D view — flat 2D tiles overlaid on
	# screen plus the 3D fills — because _set_board_visible deliberately skipped those two
	# layers (before the mirror existed they were the only way to see zones at all).
	#
	# The fix has to keep both halves true at once, which is why `.visible` cannot be the
	# gate: it is false in this host by design. The mirror reads the authoring INTENT.
	game.zone_manager.load_dict({
		"patrol": {"kind": ZoneManager.Kind.PATROL, "cells": [Vector2i(2, 2)]},
	})
	_om().redraw_zones(game.zone_manager)
	_om().set_zone_visibility(true)
	await _settle()

	var patrol := _om().zone_overlay as TileMapLayer
	assert_bool(patrol.visible).override_failure_message(
			"the flat 2D zone layer is drawing over the diorama").is_false()
	assert_int(_overlays.cells_of(BoardOverlays.Layer.ZONE_PATROL).size()).override_failure_message(
			"hiding the 2D layer took the 3D mirror down with it").is_equal(1)

	# FLAT_2D hands the board back, and the 2D layer must return — the intent never changed.
	_scene.view = _scene.View.FLAT_2D
	_scene._apply_hosting()
	await _settle()
	assert_bool(patrol.visible).override_failure_message(
			"the 2D zone layer never came back in the flat view").is_true()


func test_terrain_icons_mirror_with_the_standing_state_exception() -> void:
	game.terrain_states.load_state_dict({
		Vector2i(1, 1): [Terrain.TileState.FROZEN],
		Vector2i(2, 1): [Terrain.TileState.BURNING],
		Vector2i(4, 1): [Terrain.TileState.COVER],
		Vector2i(6, 1): [Terrain.TileState.SCORCHED],
	})
	_om().redraw_terrain_live(game.terrain_states)
	await _settle()
	# SCORCHED mirrors as a flat icon; a state BoardMirror draws a 3D form of does NOT (the flame +
	# light IS fire; the mud bumps ARE cover, #326; the ice IS frozen, #1630).
	var fire: Texture2D = OverlayManager.TERRAIN_STATE_ICONS[Terrain.TileState.BURNING]
	var scorch: Texture2D = OverlayManager.TERRAIN_STATE_ICONS[Terrain.TileState.SCORCHED]
	var live := _overlays.markers_of(BoardOverlays.Layer.TERRAIN)
	assert_int(live.size()).override_failure_message(
			"a state with a standing 3D form is also lying flat on the tile").is_equal(1)
	assert_that(live[0]["texture"]).is_equal(scorch)
	# The PREVIEW keeps fire and cover: a pending ignite or Burrow has no 3D preview, so the ghosted
	# icon is the only warning the player gets. A pending freeze has one (test_ice_surface).
	_om().show_terrain_preview([
		{"cell": Vector2i(3, 1), "state": Terrain.TileState.BURNING},
		{"cell": Vector2i(5, 1), "state": Terrain.TileState.COVER},
	])
	await _settle()
	var preview := _overlays.markers_of(BoardOverlays.Layer.TERRAIN_PREVIEW)
	assert_int(preview.size()).is_equal(2)
	assert_that(preview[0]["texture"]).is_equal(fire)
	assert_that(preview[0]["modulate"]).is_equal(OverlayManager.TERRAIN_PREVIEW_MODULATE)
	assert_that(preview[1]["texture"]).is_equal(
			OverlayManager.TERRAIN_STATE_ICONS[Terrain.TileState.COVER])


func test_exit_current_mode_clears_the_mirrored_layers() -> void:
	var pair := _squad_pair()
	game.enter_move_mode(pair[1])
	await _settle()
	assert_bool(_overlays.cells_of(BoardOverlays.Layer.MOVE).size() > 0).is_true()
	game.exit_current_mode()
	await _settle()
	assert_int(_overlays.cells_of(BoardOverlays.Layer.MOVE).size()).is_equal(0)
	assert_int(_overlays.cells_of(BoardOverlays.Layer.INVALID_MOVE).size()).is_equal(0)
	assert_int(_overlays.cells_of(BoardOverlays.Layer.AIM).size()).is_equal(0)
	assert_int(_overlays.markers_of(BoardOverlays.Layer.TARGET_PICK).size()).is_equal(0)


# --- Board reload (#318) ------------------------------------------------------------

# battle3d._on_board_loaded used to empty EVERY 3D layer while the mirror's push cache went on
# saying it had already drawn them. apply_scenario is synchronous end to end, so the mirror never
# observes the intermediate empty — it sees the same cells before and after, diffs equal, and the
# wiped layer stays wiped for the life of the board. Zones (their rim marks since #955) are the
# visible casualty for being the only markup static across a whole board; a gameplay layer
# self-heals within a click or two.
#
# Asserting the settled end state of a FIRST load passes against that bug (the cache starts empty),
# so this reloads an UNCHANGED board through the real funnel: capture_scenario -> apply_scenario ->
# board_loaded -> battle3d. The zones are hand-built rather than read off a mission, so nothing here
# pins authored content — they round-trip through ScenarioData.zones like any other board content.
func test_a_reload_of_an_unchanged_board_leaves_the_zone_marks_drawn() -> void:
	game.zone_manager.load_dict({
		"cap": {"kind": ZoneManager.Kind.CAPTURE, "cells": [Vector2i(1, 1), Vector2i(2, 1)]},
	})
	_om().redraw_zones(game.zone_manager)
	await _settle()
	var drawn := _mark_positions(BoardOverlays.Layer.ZONE_MARKS)
	assert_array(drawn).override_failure_message(
			"nothing was drawn before the reload, so the reload could not lose it").is_not_empty()

	var manager: ScenarioManager = game.scenario_manager
	manager.apply_scenario(manager.capture_scenario("reload-test"))
	await _settle()
	# The store kept them, or the 3D would be right to be empty -- assert the authority first.
	var kept: Array = _om().drawn_zones.map(func(zone: Dictionary) -> String: return zone["name"])
	assert_array(kept).override_failure_message(
			"the zone store lost the zones on reload, which is a different bug").contains(["cap"])
	assert_that(_mark_positions(BoardOverlays.Layer.ZONE_MARKS)).override_failure_message(
			"the board reloaded and its zones never came back in 3D").is_equal(drawn)


# Where a marker layer's entries stand, sorted, so two draws of the same marks compare equal.
func _mark_positions(layer: BoardOverlays.Layer) -> Array[Vector3]:
	var at: Array[Vector3] = []
	for mark in _overlays.markers_of(layer):
		at.append(mark["pos"])
	at.sort()
	return at



# Move the pointer the way the picker does, so everything past this line is the real hover wire:
# battle3d hands the cell to HoverPresenter, which resolves the unit and creates the icons.
func _point_at(cell: Vector2i) -> void:
	var heights: BoardHeights = game.board_heights
	_scene._pointer_cell = BoardSpace.of_cell(cell, BoardSpace.top_row_of(heights.elevation_at(cell)))


func test_with_rings_off_hovering_any_squadmate_crowns_the_leader_and_clears_on_the_way_out() -> void:
	# The TIMING half of #325's verdict, in the dev's own words: the crown "stays over the squad
	# leader whenever you are hovering over any squad member, like it did before". Nothing asserted
	# that end to end before -- get_squad_icons was never the thing that broke, the 3D mirror was,
	# and a case that draws the icons by hand cannot tell the two apart.
	#
	# The clearing half is TRUE ONLY WITH STANDING RINGS OFF, which before_test declares (#449):
	# with them on the crown stands with them, and that branch is pinned in test_standing_squad_rings.
	var pair := _squad_pair()
	_point_at(pair[1].movement.cell)   # the MEMBER, not the leader
	await _settle()

	var crown: Texture2D = OverlayManager.ICON_TEXTURES[OverlayIcon.IconType.CROWN]
	var heads := _overlays.markers_of(BoardOverlays.Layer.ICONS)
	assert_int(heads.size()).override_failure_message(
			"hovering a squadmate did not put a crown over the leader").is_equal(1)
	assert_bool(heads[0]["texture"] == crown).is_true()

	# It is over the LEADER, not the unit under the cursor.
	var leader_anchor := BoardSpace.surface_point(pair[0].movement.cell, game.board_heights)
	assert_float(heads[0]["pos"].x).is_equal_approx(leader_anchor.x, 0.01)
	assert_float(heads[0]["pos"].z).override_failure_message(
			"the crown is over the hovered member, not the leader").is_equal_approx(leader_anchor.z, 0.01)

	# Somewhere on the board with nobody on it. DERIVED, never a literal: hover draws nothing OFF
	# the painted board (update_hover_visuals returns early on a tileless cell), so "look away" has
	# to land on a real tile -- and which tiles exist is authored content this suite must not pin.
	var empty := GridUtils.NO_CELL
	for cell: Vector2i in game.grid.get_used_cells():
		if game.unit_at_pointer(cell) == null:
			empty = cell
			break
	assert_bool(empty != GridUtils.NO_CELL).override_failure_message(
			"the fixture board has no empty tile to look away at").is_true()
	_point_at(empty)
	await _settle()
	assert_int(_overlays.markers_of(BoardOverlays.Layer.ICONS).size()).override_failure_message(
			"the crown outlived the hover that raised it").is_equal(0)


# --- The crown stands on the head, and the Squad Up count beside it (#1070) -------------

# The crown's CENTRE as drawn, off the one head marker -- through billboard_point, because that is where
# BoardOverlays hangs every billboard -- and how far below that centre its visible INK stops. The ink,
# not the canvas: the art carries transparent rows under the crown, and those overlapping a readout is
# nothing anybody can see. BoardMirror.opaque_bounds is the one answer to where art's ink is.
func _crown() -> Dictionary:
	var heads := _overlays.markers_of(BoardOverlays.Layer.ICONS)
	assert_int(heads.size()).override_failure_message("no crown over the leader").is_equal(1)
	var art: Texture2D = OverlayManager.ICON_TEXTURES[OverlayIcon.IconType.CROWN]
	var image := art.get_image()
	if image.is_compressed():
		image.decompress()
	var ink := BoardMirror.opaque_bounds(image, Rect2i(Vector2i.ZERO, image.get_size()))
	var pixel := _overlays.billboard_pixel_size
	return {"centre": _overlays.billboard_point(heads[0]["pos"]),
			"ink_below_centre": (float(ink.end.y) - art.get_height() * 0.5) * pixel,
			"half_width": art.get_width() * 0.5 * pixel}


# A leader whose readout is TALL -- several rows of HP and a status row on top -- which is exactly what
# ran up through the crown when it hung a fixed height off the tile (dev, 2026-09-23: "It sometimes
# dips into it and intersects").
func _tall_leader_pair() -> Array[Unit]:
	var leader := _spawn(PLAYER, Vector2i(2, 2), {Stats.Stat.MHP: 35})
	leader.add_element_state(Elemental.State.WET)
	var member := _spawn(PLAYER, Vector2i(5, 2))
	game.squad_manager.join_squad(member, leader.squad)
	return [leader, member]


func test_the_crown_stands_clear_of_its_leaders_readout() -> void:
	var pair := _tall_leader_pair()
	var leader: Unit = pair[0]
	_point_at(leader.movement.cell)
	await _settle()
	var bar := _unit_mirror.bar_for(leader)
	assert_bool(bar != null and bar.visible).override_failure_message(
			"fixture: hovering the leader put no readout up").is_true()
	var readout_top := bar.position.y + bar.top_extent()
	var crown := _crown()
	# Non-vacuity: with the readout down the crown rests just over the art, and this readout reaches
	# past that -- so a crown that did not lift would be inside it.
	var ground := BoardSpace.surface_point(leader.movement.cell, game.board_heights).y
	var resting_bottom: float = ground + _unit_mirror.sprite_for(leader).art_top_height() \
			+ _overlays.billboard_lift - crown["ink_below_centre"]
	assert_float(readout_top).override_failure_message("fixture is vacuous: this readout does not reach "
			+ "where the crown rests, so a crown that never lifted would pass").is_greater(resting_bottom)

	assert_float((crown["centre"] as Vector3).y - crown["ink_below_centre"]).override_failure_message(
			"the crown runs into the top of its leader's health readout").is_greater(readout_top)


# The dev's ruling: the crown sits just over the head and LIFTS while a readout shows -- not parked
# above the tallest readout the unit could ever wear.
func test_the_crown_drops_back_over_the_head_when_the_readout_goes() -> void:
	var pair := _tall_leader_pair()
	_point_at(pair[0].movement.cell)   # the leader: its readout is up
	await _settle()
	var lifted: float = (_crown()["centre"] as Vector3).y
	_point_at(pair[1].movement.cell)   # the member: the crown stays, the leader's readout goes
	await _settle()
	assert_bool(_unit_mirror.bar_for(pair[0]).visible).override_failure_message(
			"fixture: the leader's readout is still up while hovering the member").is_false()
	assert_float((_crown()["centre"] as Vector3).y).override_failure_message(
			"the crown stayed up where the readout was").is_less(lifted)


# Beside the crown, at the crown's own height, and in the view plane -- far enough out to clear it.
func test_the_squad_up_count_sits_beside_the_crown() -> void:
	var pair := _squad_pair()
	_om().show_squad_count(pair[0])
	_point_at(pair[1].movement.cell)   # a squadmate, so the crown is up to measure against
	await _settle()
	assert_bool(_unit_mirror.squad_count_shown()).override_failure_message(
			"the count never reached the diorama").is_true()
	assert_str(_unit_mirror.squad_count_text()).is_equal(_om().squad_count_text())
	var crown := _crown()
	var centre: Vector3 = crown["centre"]
	assert_bool(_unit_mirror.squad_count_anchor().is_equal_approx(centre)).override_failure_message(
			"the count is not anchored on the crown").is_true()
	var placed := _unit_mirror.squad_count_position()
	assert_float(placed.y).override_failure_message("the count is not level with the crown") \
			.is_equal_approx(centre.y, 0.001)
	var sideways := Vector2(placed.x - centre.x, placed.z - centre.z).length()
	assert_float(sideways).override_failure_message("the count sits on top of the crown") \
			.is_greater(crown["half_width"])

	_om().clear_squad_count()
	await _settle()
	assert_bool(_unit_mirror.squad_count_shown()).override_failure_message(
			"the count outlived its clear").is_false()


# --- Guard ward marker (#414) -------------------------------------------------------

# The channel wire: an armed Guard's ground mark has to REACH the 3D view, because that is what the
# game boots into — a mark that only exists in the hidden 2D board is a mark nobody sees. The
# 2D-side store is pinned in tests/flow/test_guard_lifecycle_wires.gd; this is the other half, and
# it is exactly the split that made the marker look "not showing up" in play.
func test_an_armed_guards_ground_mark_reaches_the_3d_ward_channel() -> void:
	var pair := _squad_pair()
	pair[0].arm_guard(pair[1], pair[0].get_guard_range())
	game.refresh_guard_markers()
	await _settle()

	var ward_art: Texture2D = OverlayManager.ICON_TEXTURES[OverlayIcon.IconType.GUARD_WARD]
	var found := 0
	for marker in _overlays.markers_of(BoardOverlays.Layer.GUARD_ICONS):
		if marker["texture"] == ward_art:
			found += 1
	assert_int(found).override_failure_message(
			"the Guard's ward mark never reached its 3D channel — 3D is the view the game boots into"
			).is_equal(1)   # the WARD alone since #450; the blocker's end is the link below


# The link's half of the same wire (#450). Its own case rather than an assertion inside the one
# above, because the two halves reach 3D through DIFFERENT mirror branches — the shield rides
# _icons off icons_by_unit, the arrows ride _guard_links off guard_link_sprites — so a missing
# branch takes exactly one of them out and the other keeps passing.
func test_an_armed_guards_link_reaches_the_3d_view() -> void:
	# Its own ADJACENT pair rather than _squad_pair, whose two units stand three cells apart: the
	# link is drawn across one orthogonal step only, so that fixture correctly draws none. The
	# shield case above can use it because a shield asks nothing about the gap.
	var blocker := _spawn(PLAYER, Vector2i(2, 2))
	var ward := _spawn(PLAYER, Vector2i(3, 2))
	game.squad_manager.join_squad(ward, blocker.squad)
	blocker.arm_guard(ward, blocker.get_guard_range())
	game.refresh_guard_markers()
	await _settle()

	# Two sprites for a one-step trail: the start tile under the blocker, the arrowhead on the ward.
	assert_int(game.overlay_manager.guard_link_sprites.size()).override_failure_message(
			"the 2D never drew the link, so this case cannot speak for the mirror").is_equal(2)
	assert_int(_overlays.markers_of(BoardOverlays.Layer.GUARD_LINK).size()).override_failure_message(
			"the blocker→ward link never reached 3D — the board there still cannot say which unit "
			+ "is covering which").is_equal(2)


# The other side of that limit, and the reason it is a rule rather than an accident: the arrow atlas
# has no tile for a diagonal or a gap, so _path_arrow_texture answers PATH_ERROR for both. A pair a
# shove has dragged apart (or an authored guard_range above 1) therefore keeps its SHIELD and draws
# no link, rather than laying a row of error tiles across the board. It goes red the day someone
# widens the trail without deciding what a long link looks like.
func test_a_queued_guards_ghost_reaches_both_3d_channels() -> void:
	# The ghost rides the SAME two layers as the armed pair (#450 part 2) -- it is the same mark
	# saying "not yet", so a layer of its own would be a second plane for one question. It reaches
	# them through the same two mirror branches, which is why one case can speak for both.
	var blocker := _spawn(PLAYER, Vector2i(2, 2))
	var ward := _spawn(PLAYER, Vector2i(3, 2))
	game.squad_manager.join_squad(ward, blocker.squad)
	game.overlay_manager.show_guard_preview([{"blocker": blocker, "ward": ward}])
	await _settle()

	assert_int(_overlays.markers_of(BoardOverlays.Layer.GUARD_ICONS).size()).override_failure_message(
			"the ghosted shield never reached 3D").is_equal(1)
	assert_int(_overlays.markers_of(BoardOverlays.Layer.GUARD_LINK).size()).override_failure_message(
			"the ghosted link never reached 3D").is_equal(2)


# The watch's twin of the case above (#591), and parity is MANDATORY here rather than nice:
# standing-reactions.md rules the watched footprint gameplay information, both directions, no #292
# asymmetry — and a plan-time watch is the same information one tense earlier. It rides the ARMED
# mark's own layer for the same reason the ghosted shield rides the shield's.
func test_a_queued_watchs_ghost_reaches_the_3d_watch_layer() -> void:
	var cells: Array[Vector2i] = [Vector2i(2, 2), Vector2i(3, 2)]
	game.overlay_manager.show_watch_preview(cells)
	await _settle()

	assert_int(game.overlay_manager.watch_preview_sprites.size()).override_failure_message(
			"the 2D never drew the ghost, so this case cannot speak for the mirror").is_equal(2)
	assert_int(_overlays.markers_of(BoardOverlays.Layer.WATCH_ICONS).size()).override_failure_message(
			"a declared watch is invisible in the 3D view while the flat board shows it — the "
			+ "#292 asymmetry standing-reactions.md forbids for exactly this markup").is_equal(2)


# An armed watch and a queued one share the channel, so the mirror has to carry BOTH — and it reads
# the ghost's alpha off the sprite rather than re-deriving it, which is what stops the two views
# disagreeing about how faint "not yet" looks.
func test_the_armed_marks_and_the_ghosts_share_the_watch_layer_without_evicting_each_other() -> void:
	game.overlay_manager.watch_cells = [Vector2i(1, 1)] as Array[Vector2i]
	game.overlay_manager.show_watch_preview([Vector2i(3, 3)] as Array[Vector2i])
	await _settle()

	var markers: Array = _overlays.markers_of(BoardOverlays.Layer.WATCH_ICONS)
	assert_int(markers.size()).override_failure_message(
			"one kind of watch mark evicted the other in 3D").is_equal(2)
	var alphas: Array[float] = []
	for marker: Dictionary in markers:
		alphas.append((marker["modulate"] as Color).a)
	alphas.sort()
	assert_bool(alphas[0] < alphas[1]).override_failure_message(
			"the promised mark reached 3D as loud as the standing one").is_true()


func test_a_pair_further_than_one_step_keeps_its_shield_and_draws_no_link() -> void:
	var pair := _squad_pair()   # three cells apart, which is exactly the case under test
	pair[0].arm_guard(pair[1], pair[0].get_guard_range())
	game.refresh_guard_markers()
	await _settle()

	assert_int(_overlays.markers_of(BoardOverlays.Layer.GUARD_ICONS).size()).override_failure_message(
			"the ward lost its shield too — the gap is the LINK's limit, not the mark's").is_equal(1)
	assert_array(game.overlay_manager.guard_link_sprites).override_failure_message(
			"a link was drawn across a gap the arrow atlas cannot spell, so it is PATH_ERROR tiles") \
		.is_empty()


# The Z-FIGHT, as a rule rather than a bug report. A layer IS a plane (_lift_of is
# fill_lift + sort * lift_step), so two markers that share a cell AND a sort are coplanar by
# construction and flicker. The ward mark and the squad ring share cells constantly — a blocker
# wears both — so they must never share a sort. Found in play, 2026-08-21.
func test_the_ward_mark_and_the_squad_ring_are_on_different_planes() -> void:
	var ring_sort: int = BoardOverlays.LAYERS[BoardOverlays.Layer.GROUND_ICONS]["sort"]
	var ward_sort: int = BoardOverlays.LAYERS[BoardOverlays.Layer.GUARD_ICONS]["sort"]
	assert_int(ward_sort).override_failure_message(
			"the ward mark shares a sort with the squad ring, so the two lift to the same plane "
			+ "and z-fight on any cell that carries both").is_not_equal(ring_sort)
	assert_float(_overlays.marker_lift(BoardOverlays.Layer.GUARD_ICONS)).override_failure_message(
			"same lift, so same plane — the sorts differ but the planes did not"
			).is_not_equal(_overlays.marker_lift(BoardOverlays.Layer.GROUND_ICONS))


# A ward mark can also share a cell with an aim fill, a target-pick marker, an arrow or a sight
# trace, so its sort has to be free of EVERY other layer's, not just the ring's. This is the rule
# that says why 8 and not 4 -- and it goes red the day someone else takes the slot.
#
# Widened to the LINK by #450 rather than copied for it: the arrow lands on the very cells the
# shield does, so both channels ask the identical question and one loop is the one answer. Checking
# each against every other layer covers the pair against each other too.
func test_both_guard_channels_sorts_are_unshared() -> void:
	var guard_layers: Array[BoardOverlays.Layer] = [
		BoardOverlays.Layer.GUARD_ICONS, BoardOverlays.Layer.GUARD_LINK]
	for guard_layer in guard_layers:
		for layer in BoardOverlays.LAYERS:
			if layer == guard_layer:
				continue
			assert_int(BoardOverlays.LAYERS[layer]["sort"]).override_failure_message(
					"%s now shares %s's sort — they will lift to one plane and z-fight"
					% [BoardOverlays.Layer.keys()[layer], BoardOverlays.Layer.keys()[guard_layer]]
				).is_not_equal(BoardOverlays.LAYERS[guard_layer]["sort"])


# The link draws OVER the shield, in both views (#450). 2D settles it by tree order -- the arrows'
# overlay is a later sibling than the icons' at the same z_index -- so 3D has to be told, and the
# two views disagreeing is the #292 drift this pins. Reverse both together or neither.
func test_the_guard_link_sorts_above_the_shield_it_points_at() -> void:
	assert_int(BoardOverlays.LAYERS[BoardOverlays.Layer.GUARD_LINK]["sort"]).override_failure_message(
			"the 3D draws the link under the shield while the 2D draws it over — one arrowhead, "
			+ "two answers").is_greater(BoardOverlays.LAYERS[BoardOverlays.Layer.GUARD_ICONS]["sort"])


# The SIZE law, and the reason this channel needs one at all: BoardOverlays sizes a ground quad as
# texture pixels / ART_PIXELS_PER_CELL, so 16px of art is exactly ONE cell. A 32px marker is a
# FOUR-cell decal sprawling over its neighbours — which is what shipping the Utumno tile at its
# native size did. Every board icon must be authored at the cell size, not the sheet's.
func test_every_board_icon_is_authored_at_one_cell() -> void:
	for type in OverlayManager.ICON_TEXTURES:
		var art: Texture2D = OverlayManager.ICON_TEXTURES[type]
		var cells: Vector2 = art.get_size() / BoardOverlays.ART_PIXELS_PER_CELL
		assert_that(cells).override_failure_message(
				"%s is %s px, i.e. %s cells wide in 3D — board icons are authored at %d px"
				% [OverlayIcon.IconType.keys()[type], str(art.get_size()), str(cells),
					int(BoardOverlays.ART_PIXELS_PER_CELL)]
			).is_equal(Vector2.ONE)


# The CENTRING law, the other half of the size one. A ground marker is drawn centred on its cell,
# so art that does not sit centred on its own canvas lands off-centre on the board -- which is what
# the first cut of the ward shield did (its art centred on (8.5, 6.5) against the ring's (7.5, 7.5),
# i.e. a pixel right and a pixel up, spotted by eye in play).
#
# CROWN is exempt and that is the point of the split: it is a head billboard, so where it sits
# vertically is its own business, not the cell's centre.
func test_every_ground_marker_is_centred_on_its_canvas() -> void:
	for type in [OverlayIcon.IconType.SQUADMEMBER, OverlayIcon.IconType.GUARD_WARD]:
		var art: Image = (OverlayManager.ICON_TEXTURES[type] as Texture2D).get_image()
		var centre := _solid_centre(art)
		var canvas := (Vector2(art.get_width(), art.get_height()) - Vector2.ONE) / 2.0
		assert_that(centre).override_failure_message(
				"%s's art centres on %s, but its canvas centres on %s -- it will draw off-centre "
				% [OverlayIcon.IconType.keys()[type], str(centre), str(canvas)]
				+ "on every cell it marks").is_equal(canvas)


# The bounding box of what is actually SOLID, centred. Alpha above 0.5 rather than above 0, because
# a smooth downscale leaves a faint halo on the border that would drag the box out to the canvas
# edge and make every icon look perfectly centred (measured: 29 of 256 px on the ward shield).
func _solid_centre(art: Image) -> Vector2:
	var min_p := Vector2i(9999, 9999)
	var max_p := Vector2i(-1, -1)
	for y in art.get_height():
		for x in art.get_width():
			if art.get_pixel(x, y).a > 0.5:
				min_p = Vector2i(mini(min_p.x, x), mini(min_p.y, y))
				max_p = Vector2i(maxi(max_p.x, x), maxi(max_p.y, y))
	return (Vector2(min_p) + Vector2(max_p)) / 2.0


# --- The shove trail's own colour (2026-08-21) ----------------------------------------------

# A predicted shove and an authored move used to draw IDENTICALLY -- show_knockback_preview passed
# Color.WHITE and _arrow_modulate returns Color.WHITE for a valid planned move -- so the board said
# the same thing about a unit's own order and about what was about to be done to it.
#
# The assertion is a RELATIONSHIP, never the hue: KNOCKBACK_MODULATE is a tuning value on the Game
# tab and pinning its components here would red the moment the dev drags the slider.
func test_a_shove_trail_does_not_wear_a_planned_moves_colour() -> void:
	var foe := _spawn(ENEMY, Vector2i(3, 2))
	var path: Array[Vector2i] = [Vector2i(3, 2), Vector2i(4, 2), Vector2i(5, 2)]
	_om().show_knockback_preview([{"target": foe, "path": path, "to": Vector2i(5, 2)}])
	await _settle()

	var move := MoveAction.new()
	move.is_valid = true
	move.is_trailing = false
	var authored: Color = _om()._arrow_modulate(move)   # the planned-move tint, derived not typed
	assert_that(OverlayManager.KNOCKBACK_MODULATE).override_failure_message(
			"a shove draws in the same colour as an order the player authored"
			).is_not_equal(authored)

	var trails := _overlays.markers_of(BoardOverlays.Layer.KNOCKBACK)
	assert_bool(trails.size() > 0).override_failure_message(
			"no knockback markers reached 3D; the case is vacuous").is_true()
	for marker: Dictionary in trails:
		assert_that(marker["modulate"]).override_failure_message(
				"a knockback marker reached 3D wearing the planned-move colour").is_not_equal(authored)


# The drop pointer (#431) hardcoded its own Color.WHITE, so tuning the trail would have left the
# pointer behind -- one shove drawn in two colours, which reads as a bug rather than as a knob. It
# copies the sprite it hangs from now, the way every other flat marker already does.
func test_the_drop_pointer_wears_the_trail_it_hangs_from() -> void:
	var origin := Vector2i(3, 2)
	game.board_heights.set_cell(origin, 4)   # a cliff, so there is a break to point at
	var foe := _spawn(ENEMY, origin)
	var path: Array[Vector2i] = [origin, Vector2i(4, 2), Vector2i(5, 2)]
	_om().show_knockback_preview([{"target": foe, "path": path, "to": Vector2i(5, 2),
			"removed": false, "landing_index": 2}])
	await _settle()

	var pointers := 0
	for marker: Dictionary in _overlays.markers_of(BoardOverlays.Layer.KNOCKBACK):
		if _is_flat(marker):
			continue   # the pointer is the one whose plane is NOT lying on the ground
		pointers += 1
		assert_that(marker["modulate"]).override_failure_message(
				"the drop pointer kept a colour of its own while the trail moved"
				).is_equal(OverlayManager.KNOCKBACK_MODULATE)
	assert_bool(pointers > 0).override_failure_message(
			"the cliff drew no drop pointer; the case is vacuous").is_true()


# #476: a null default on get_meta is a NO-OP -- Godot treats it exactly like no default and
# raises when the key is absent, so the guard that exists to handle the meta-less first trail
# cell is what error-spammed the log, once per such cell per frame. The guard must ask has_meta
# first. This case pins the ERROR CHANNEL rather than the early return -- the return happens
# either way, so the log is the only observable difference. gdUnit4's assert_error registers an
# OS logger with both report flags forced true, so the engine's ERR_FAIL_V_MSG lands in its
# entries and is_success() fails on it.
func test_the_drop_pointer_guard_stays_silent_on_the_meta_less_first_cell() -> void:
	var sprite := Sprite2D.new()
	await assert_error(func (): _mirror._append_drop([], sprite)).is_success()
	sprite.free()


# The knob has to move a preview that is ALREADY up, or it is a slider that appears to do nothing
# until the next shove (#324's lesson, and the reason restyle_squad_markers exists next door).
func test_tuning_the_shove_colour_moves_a_preview_already_on_the_board() -> void:
	var foe := _spawn(ENEMY, Vector2i(3, 2))
	var path: Array[Vector2i] = [Vector2i(3, 2), Vector2i(4, 2), Vector2i(5, 2)]
	_om().show_knockback_preview([{"target": foe, "path": path, "to": Vector2i(5, 2)}])
	await _settle()

	var before: Color = OverlayManager.KNOCKBACK_MODULATE
	OverlayManager.KNOCKBACK_MODULATE = Color(before.r, before.g, before.b, before.a * 0.5)
	_om().restyle_knockback_trail()
	await _settle()

	for marker: Dictionary in _overlays.markers_of(BoardOverlays.Layer.KNOCKBACK):
		assert_that(marker["modulate"]).override_failure_message(
				"a standing shove preview kept the old colour after the knob moved"
				).is_equal(OverlayManager.KNOCKBACK_MODULATE)


# The ghost that stands in for a SHOVED unit was invisible to the queue-row highlight: the real
# sprite is hidden (set_projected), but has_projected_unit only knew about the MOVE ghost store, so
# HoverPresenter._highlight_unit fell through to UnitVisuals.set_highlighted and wrote its modulate
# to a node nothing draws -- in the flat view and the diorama alike.
func test_a_shoved_units_ghost_can_be_highlighted() -> void:
	var foe := _spawn(ENEMY, Vector2i(3, 2))
	var path: Array[Vector2i] = [Vector2i(3, 2), Vector2i(4, 2), Vector2i(5, 2)]
	_om().show_knockback_preview([{"target": foe, "path": path, "to": Vector2i(5, 2)}])
	await _settle()

	assert_bool(foe.visuals.projected).override_failure_message(
			"the shove never hid the real sprite; the case is vacuous").is_true()
	assert_bool(_om().has_projected_unit(foe)).override_failure_message(
			"the board is standing a ghost in for this unit but will not admit it"
			).is_true()

	_om().set_projected_unit_highlighted(foe, true)
	var ghost: Sprite2D = _om().knockback_ghost_by_unit[foe]
	assert_that(ghost.modulate).override_failure_message(
			"highlighting a shoved unit moved nothing the player can see"
			).is_equal(OverlayManager.projected_highlight())

	_om().set_projected_unit_highlighted(foe, false)
	assert_that(ghost.modulate).is_equal(OverlayManager.PROJECTED_MODULATE)


# --- The enemy threat view (#710) ------------------------------------------------------------

# The threat fill and the leash reveal are 2D layers the mirror copies -- cells AND tint, since
# both colours are knobs now -- and the leash rides the picked-zone highlight WITHOUT the
# authoring gate, while the patrol layer itself stays authoring-only.
func test_an_enemys_field_and_leash_mirror_in_play_and_the_patrol_layer_does_not() -> void:
	game.zone_manager.load_dict({
		"post": {"kind": ZoneManager.Kind.PATROL, "cells": [Vector2i(4, 3), Vector2i(5, 3)]},
	})
	_om().redraw_zones(game.zone_manager)
	var sentry := _spawn(ENEMY, Vector2i(4, 3))
	sentry.equipped_weapon = H.make_weapon(3)
	sentry.squad.archetype = AIArchetype.Type.SENTRY
	sentry.squad.zone_name = "post"
	sentry.squad.home_cell = sentry.movement.cell
	_om().set_zone_visibility(false)
	game.hover_presenter.update_hover_visuals(sentry.movement.cell)
	await _settle()
	assert_that(_sorted_3d(BoardOverlays.Layer.THREAT)).is_equal(_lifted(_om().threat_overlay))
	assert_bool(_overlays.cells_of(BoardOverlays.Layer.THREAT).size() > 0).override_failure_message(
			"the case proves nothing -- no threat field was drawn").is_true()
	assert_that(_overlays.layer_modulate(BoardOverlays.Layer.THREAT)).is_equal(OverlayManager.THREAT_MODULATE)
	assert_that(_sorted_3d(BoardOverlays.Layer.ZONE_HIGHLIGHT)).is_equal(_lifted(_om().zone_highlight_overlay))
	assert_bool(_overlays.cells_of(BoardOverlays.Layer.ZONE_HIGHLIGHT).size() > 0).override_failure_message(
			"the leash never reached the diorama -- the highlight is still gated on authoring").is_true()
	assert_that(_overlays.layer_modulate(BoardOverlays.Layer.ZONE_HIGHLIGHT)).is_equal(OverlayManager.ZONE_HIGHLIGHT_MODULATE)
	assert_int(_overlays.cells_of(BoardOverlays.Layer.ZONE_PATROL).size()).override_failure_message(
			"the patrol layer leaked into play alongside the leash").is_equal(0)
	game.hover_presenter.update_hover_visuals(Vector2i(2, 2))
	await _settle()
	assert_int(_overlays.cells_of(BoardOverlays.Layer.THREAT).size()).is_equal(0)
	assert_int(_overlays.cells_of(BoardOverlays.Layer.ZONE_HIGHLIGHT).size()).is_equal(0)


# ...and YOUR unit's reach is the same copy one layer up (#1066) -- the half of the readout a
# friendly had nothing at all for. Its own case rather than a clause on the one above, because a
# hovered enemy and a hovered friendly are two branches and neither draws the other's layer.
#
# Driven from a SELECTION rather than a hover since #1069: the red moved off hover entirely, so a
# case that still hovered would be asserting the mirror copies an empty layer.
func test_a_selected_friendlys_reach_mirrors_in_play() -> void:
	var friend := _spawn(PLAYER, Vector2i(2, 2))
	friend.equipped_weapon = H.make_weapon(3)
	game._click_idle(friend.movement.cell)
	await _settle()
	assert_that(_sorted_3d(BoardOverlays.Layer.REACH)).is_equal(_lifted(_om().reach_overlay))
	assert_bool(_overlays.cells_of(BoardOverlays.Layer.REACH).size() > 0).override_failure_message(
			"the case proves nothing -- no reach was drawn").is_true()
	assert_that(_overlays.layer_modulate(BoardOverlays.Layer.REACH)).is_equal(OverlayManager.REACH_MODULATE)
	game.exit_current_mode()
	await _settle()
	assert_int(_overlays.cells_of(BoardOverlays.Layer.REACH).size()).override_failure_message(
			"the red outlived the selection it belongs to").is_equal(0)


# The exact tier's lines AND their numbers reach the diorama on one version (they are one readout),
# the label text copied verbatim and its colour taken from the 2D renderer's own statics.
# The focus stroke (slice 4) mirrors on the intent lines' exact shape, with one difference: an
# intent HANGS at eye height and carries its own altitude, while this LIES on the ground and takes
# the layer's lift -- which for a LINE is the one thing set_lines does not add for itself.
func test_the_focus_outline_reaches_the_diorama_lying_on_the_ground() -> void:
	var foe := _spawn(ENEMY, Vector2i(4, 3))
	foe.equipped_weapon = H.make_weapon(3)
	foe.squad.archetype = AIArchetype.Type.HOLD
	game.hover_presenter.update_hover_visuals(foe.movement.cell)
	await _settle()

	var stored: Array[PackedVector3Array] = _om().focus_outline
	assert_int(stored.size()).override_failure_message(
			"no stroke was stored -- this case cannot see the wire").is_greater(0)
	var lifted := _overlays.lines_of(BoardOverlays.Layer.ENEMY_FOCUS_EDGE)
	assert_int(lifted.size()).is_equal(stored.size())

	var lift: float = _overlays.marker_lift(BoardOverlays.Layer.ENEMY_FOCUS_EDGE)
	var first: Vector3 = stored[0][0]
	assert_that(lifted[0][0]).override_failure_message(
			"the stroke did not arrive at trace_point plus its own layer lift").is_equal(Vector3(
		first.x * BoardSpace.CELL_SIZE,
		BoardSpace.surface_y(BoardSpace.top_row_of(0)) + first.y * BoardSpace.ROW_HEIGHT + lift,
		first.z * BoardSpace.CELL_SIZE))

	game.hover_presenter.update_hover_visuals(Vector2i(0, 0))
	await _settle()
	assert_int(_overlays.lines_of(BoardOverlays.Layer.ENEMY_FOCUS_EDGE).size()).override_failure_message(
			"the stroke outlived the pointer in the diorama").is_equal(0)


# The aim's source outline (#699) reaches the diorama on the focus stroke's lift, ONE layer carrying every
# element at once: each edge wears its own element's colour, so a fire vein's box and a river's differ.
# The store is written directly here because it is this wire's input; tests/runes/test_source_edges.gd
# drives the aim that writes it.
func test_the_source_outline_reaches_the_diorama_in_each_elements_colour() -> void:
	var fire: Array[Elemental.Element] = [Elemental.Element.FIRE]
	var water: Array[Elemental.Element] = [Elemental.Element.WATER]
	var sources: Dictionary[Vector2i, Array] = {Vector2i(1, 1): fire, Vector2i(4, 2): water}
	_om().show_source_edges(sources, game._board())
	await _settle()

	var groups: Array[Dictionary] = _om().source_edges
	assert_int(groups.size()).override_failure_message("fixture: the store holds no two groups").is_equal(2)
	var lifted := _overlays.lines_of(BoardOverlays.Layer.SOURCE_EDGE)
	assert_int(lifted.size()).is_equal(8)   # four edges round each of the two cells
	var lift: float = _overlays.marker_lift(BoardOverlays.Layer.SOURCE_EDGE)
	var first: Vector3 = (groups[0]["segments"] as Array)[0][0]
	assert_that(lifted[0][0]).override_failure_message(
			"the stroke did not arrive at trace_point plus its own layer lift").is_equal(
			BoardSpace.trace_point(first) + Vector3.UP * lift)

	var marker := (_overlays._markers[BoardOverlays.Layer.SOURCE_EDGE] as Array)[0] as MeshInstance3D
	var mark := 0
	for group: Dictionary in groups:
		var want := ElementPalette.color_for_element(group["element"]).srgb_to_linear()   # linearized, as beam_color is
		for _segment in group["segments"]:
			var colors: PackedColorArray = (marker.mesh as ImmediateMesh).surface_get_arrays(mark)[Mesh.ARRAY_COLOR]
			assert_int(colors.size()).override_failure_message("edge %d drew no vertices" % mark).is_greater(0)
			for c: Color in colors:
				assert_bool(absf(c.r - want.r) <= 1.5 / 255.0 and absf(c.g - want.g) <= 1.5 / 255.0
						and absf(c.b - want.b) <= 1.5 / 255.0).override_failure_message(
						"edge %d wore %s, not its element's %s" % [mark, c, want]).is_true()
			mark += 1

	_om().clear_source_edges()
	await _settle()
	assert_int(_overlays.lines_of(BoardOverlays.Layer.SOURCE_EDGE).size()).override_failure_message(
			"the stroke outlived its aim in the diorama").is_equal(0)


# The aim's reach brackets (#1319) reach the diorama as the store's cells on their own bracket layer, in
# the element's colour at the flat view's level: no clock on this side. The store is written directly
# here because it is this wire's input; tests/runes/test_source_reach.gd drives the aim that writes it.
func test_the_reach_brackets_reach_the_diorama_at_the_flat_views_level() -> void:
	var was_period := SourceReach2D.REACH_FLASH_PERIOD
	var was_low := SourceReach2D.REACH_FLASH_LOW
	var was_still := PlayerSettings.is_on(PlayerSettings.Setting.PHOTOSENSITIVITY)
	SourceReach2D.REACH_FLASH_PERIOD = 2.0
	SourceReach2D.REACH_FLASH_LOW = 0.25
	PlayerSettings.set_on(PlayerSettings.Setting.PHOTOSENSITIVITY, false)
	var cells: Array[Vector2i] = [Vector2i(2, 2), Vector2i(2, 1), Vector2i(3, 2)]
	_om().show_source_reach(cells, Elemental.Element.FIRE)
	await _settle()

	assert_int(_overlays.cells_of(BoardOverlays.Layer.SOURCE_REACH).size()).override_failure_message(
			"the reach's cells never reached the diorama").is_equal(cells.size())
	var flat: SourceReach2D = _om().get_node("SourceReach2D")
	var tint := ElementPalette.color_for_element(Elemental.Element.FIRE)

	flat.clock = 0.0
	_mirror._process(0.0)
	var bright: Color = _overlays.layer_modulate(BoardOverlays.Layer.SOURCE_REACH)
	flat.clock = 1.0
	_mirror._process(0.0)
	var dim: Color = _overlays.layer_modulate(BoardOverlays.Layer.SOURCE_REACH)

	PlayerSettings.set_on(PlayerSettings.Setting.PHOTOSENSITIVITY, was_still)
	SourceReach2D.REACH_FLASH_PERIOD = was_period
	SourceReach2D.REACH_FLASH_LOW = was_low
	assert_that(Color(bright, 1.0)).override_failure_message("the brackets wore %s, not fire's" % bright) \
		.is_equal(Color(tint, 1.0))
	assert_float(bright.a).is_equal_approx(tint.a, 0.001)
	assert_float(dim.a).override_failure_message("the diorama did not follow the flat view's dim") \
		.is_equal_approx(tint.a * 0.25, 0.001)

	_om().clear_source_reach()
	await _settle()
	assert_int(_overlays.cells_of(BoardOverlays.Layer.SOURCE_REACH).size()).override_failure_message(
			"the brackets outlived their aim in the diorama").is_equal(0)


# The REACH lines (#1069, slice 1's channel re-pointed) reach the diorama -- lifted through the
# same trace_point the focus stroke above is, and taken down with the gesture that drew them.
func test_reach_lines_reach_the_diorama_and_leave_with_the_gesture() -> void:
	var foe := _spawn(ENEMY, Vector2i(3, 2))
	foe.equipped_weapon = H.make_weapon(3)
	foe.squad.archetype = AIArchetype.Type.HOLD
	game.show_reach_lines_at(Vector2i(2, 2))
	await _settle()

	var stored: Array = _om().reach_line_marks
	assert_int(stored.size()).override_failure_message(
			"nobody was found reaching that cell -- this case cannot see the wire").is_equal(1)
	var lifted := _overlays.lines_of(BoardOverlays.Layer.REACH_LINES)
	# One MARK arrives as two strokes since #1059 -- the bowed arc and the cone at your end -- and
	# both have to be lifted, or the cone is drawn flat on the board while the arc hangs.
	assert_int(lifted.size()).override_failure_message(
			"the mark did not arrive as an arc and a cone").is_equal(2)
	var arc: PackedVector3Array = stored[0][0]
	var first: Vector3 = arc[0]
	assert_that(lifted[0][0]).is_equal(Vector3(
		first.x * BoardSpace.CELL_SIZE,
		BoardSpace.surface_y(BoardSpace.top_row_of(0)) + first.y * BoardSpace.ROW_HEIGHT,
		first.z * BoardSpace.CELL_SIZE))

	# ...and the SOLID cone with them, which the flat store has no equivalent of at all: the 2D view
	# draws that stroke as a filled polygon where the diorama replaces it with geometry.
	assert_array(_overlays.cone_vertices_of(BoardOverlays.Layer.REACH_LINES)) \
		.override_failure_message("the mark's cone arrived as a ribbon rather than a solid").is_not_empty()

	_om().clear_reach_lines()
	await _settle()
	assert_int(_overlays.lines_of(BoardOverlays.Layer.REACH_LINES).size()).override_failure_message(
			"the marks outlived the move gesture in the diorama").is_equal(0)


# The MOVE-HOVER stand-in (#1069) reaches the diorama. Its own store, so _ghost_sync had to be
# taught to walk it -- and nothing in the flat view can see that omission, since the 2D sprite is
# built either way. A mutant dropping the second loop leaves every 2D case green.
func test_the_move_hover_ghost_reaches_the_diorama() -> void:
	var friend := _spawn(PLAYER, Vector2i(2, 2))
	await _settle()
	var before := _unit_mirror.ghost_count()

	game.enter_move_mode(friend)
	game.selected_unit = friend
	game.hover_presenter.update_hover_visuals(Vector2i(4, 2))
	await _settle()
	assert_int(_om().hover_ghost_sprites.size()).override_failure_message(
			"the flat view drew no stand-in, so this case cannot see the mirror").is_equal(1)
	assert_int(_unit_mirror.ghost_count()).override_failure_message(
			"the move-hover stand-in never reached the diorama -- _ghost_sync walks only the "
			+ "queued-move store").is_equal(before + 1)
	# ...and the real sprite is still on screen, unlike every other ghost's subject.
	assert_bool(_unit_mirror.sprite_for(friend).visible).override_failure_message(
			"the hover ghost hid the real body in the diorama").is_true()

	game.exit_current_mode()
	await _settle()
	assert_int(_unit_mirror.ghost_count()).override_failure_message(
			"the stand-in outlived the gesture in the diorama").is_equal(before)
