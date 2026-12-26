extends Node

# The render probe for gas looks (#1538 ozone, #1460 heat haze): loads a real mission into the real
# Battle3D, lays gas on it and saves real frames. Nothing headless can see a shader. It writes nothing
# under res:// and nothing of the player's: persistence is off and boards autosave into `out`.
#
#     godot --audio-driver Dummy --path . res://tools/gas_look_probe/gas_look_probe.tscn -- mode=board \
#         board=Level_1 at=7,12 gas=HEAT_HAZE:1,OZONE:3 zoom=8 out=<dir>
#
#   mode=map     prints the board's terrain, heights and holes
#   mode=board   one 3x2 patch per `gas` entry in a row ("A+B:1" lays both), quiet and mid-strike.
#                also: look=Night, ranges=1 (a real move range and a real attack range beside them),
#                ice=1 (freezes the patches' water), safe=1 (Photosensitivity), alt=1 (the held floor key), motion=1 (a run of frames), units=0
#                set=OZONE/film/0.6;HEAT_HAZE/film_color/ff8030 tries values in memory
#   mode=shock   a real Shock Rod volley, battle zoom and all
#   mode=cost    GPU milliseconds with and without each part

const PATCH := Vector2i(3, 2)

var _scene
var _game
var _args := {}
var _out := "user://gas_look_probe/"


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var kv := arg.split("=", true, 1)
		_args[kv[0]] = kv[1] if kv.size() > 1 else ""
	_out = str(_args.get("out", _out)).trim_suffix("/") + "/"
	DirAccess.make_dir_recursive_absolute(_out)
	TelemetryStore.persistence_enabled = false
	PlayerSettings.persistence_enabled = false
	ReleaseNotes.persistence_enabled = false
	Experiments.persistence_enabled = false
	ScenarioManager.save_dir = _out + "saves/"
	get_tree().root.size = Vector2i(1280, 720)
	if _args.has("safe"):
		PlayerSettings.set_value(PlayerSettings.Setting.PHOTOSENSITIVITY, true)
	_scene = (load("res://Scenes/Battle3D/Battle3D.tscn") as PackedScene).instantiate()
	_scene.auto_play = false
	add_child(_scene)
	await _wait(0.5)
	_game = _scene.game
	await _open("res://Scenarios/missions/%s.tres" % _args.get("board", "Level_1"))
	if _args.has("set"):
		for said: String in str(_args["set"]).split(";"):
			var parts := said.split("/")
			var look := GasLook.for_kind(Gas.Kind[parts[0]])
			var now: Variant = look.get(parts[1])
			look.set(parts[1], Color(parts[2]) if now is Color else type_convert(float(parts[2]), typeof(now)))
			look.emit_changed()
	await call("_mode_" + str(_args.get("mode", "map")))
	get_tree().quit()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _open(mission: String) -> void:
	_scene.load_mission(mission)
	await _wait(0.5)
	Dialogic.end_timeline()
	_game.mission_controller.call("_close_mission_select")
	if _game.mission_controller.get("_deploying"):
		_game.mission_controller.commit_deployment()
	await _wait(1.0)
	if _args.has("look"):
		LookKnobs.apply(_scene, LookKnobs.resolve(_args["look"]))


func _mode_map() -> void:
	var board: BoardContext = _game._board()
	var rect: Rect2i = _game.grid.get_used_rect()
	print("from x ", rect.position.x)
	for y in range(rect.position.y, rect.end.y):
		var row := "%3d " % y
		for x in range(rect.position.x, rect.end.x):
			var cell := Vector2i(x, y)
			var kind := board.terrain_kind_at(cell)
			var c: Vector4i = _game.board_heights.corners_at(cell)
			row += (Terrain.Kind.keys()[kind] as String).substr(0, 3) + str(c.x) \
				+ ("/" if c != Vector4i(c.x, c.x, c.x, c.x) else " ") + " "
		print(row)


func _lay(cells: Array, kind: Gas.Kind, level: int) -> void:
	for cell: Vector2i in cells:
		_game.gas_field.set_level(cell, kind, level)


func _block(at: Vector2i, size: Vector2i) -> Array:
	var out := []
	for j in size.y:
		for i in size.x:
			out.append(at + Vector2i(i, j))
	return out


func _look_at(aim: Vector2, distance: float) -> void:
	var rig: CameraRig3D = _scene._rig
	var cell := Vector2i(aim)
	rig.hold_at(Vector3(aim.x, BoardSpace.surface_point(cell, _game.board_heights).y + 0.3, aim.y))
	rig.set_zoom(distance)
	rig._camera.position.z = rig._target_distance


# A frame with the gas's clock at exactly `t`. The mirror's own _process is off while the probe shoots, so
# nothing moves the clock but this.
func _grab_at(t: float) -> Image:
	var gas: GasMirror = _scene._gas
	gas.set_process(false)
	await get_tree().process_frame
	await get_tree().process_frame
	gas._time = t
	gas._process(0.0)
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()


func _spawn(who: String, cell: Vector2i, faction: Team.Faction) -> Unit:
	var data := (load("res://Resources/Units/%s.tres" % who) as UnitData).duplicate(true) as UnitData
	data.faction = faction
	return _game.spawn_unit(data, cell)


# A moment when some cluster of these cells is freshly struck (or, `lit` false, all are long dark).
func _moment(cells: Array, lit: bool) -> float:
	var t := 20.0
	while t < 220.0:
		var any := 0.0
		for cell: Vector2i in cells:
			any = maxf(any, GasMirror.flash_level(GasMirror._cluster_of(cell), t))
		if any > 0.75 if lit else any < 0.01:
			return t
		t += 0.02
	return 20.0


func _cell_arg(key: String, fallback: Vector2i) -> Vector2i:
	if not _args.has(key):
		return fallback
	var parts: PackedStringArray = str(_args[key]).split(",")
	return Vector2i(int(parts[0]), int(parts[1]))


func _mode_board() -> void:
	var at := _cell_arg("at", Vector2i(7, 12))
	var all := []
	var striking := []
	var patches: PackedStringArray = str(_args.get("gas", "HEAT_HAZE:1,HEAT_HAZE:2,HEAT_HAZE:3")).split(",")
	for i in patches.size():
		var cells := _block(at + Vector2i(i * (PATCH.x + int(_args.get("gap", "1"))), 0), PATCH)
		var spec := patches[i].split(":")
		for said in spec[0].split("+"):
			if said == "NONE":
				continue
			_lay(cells, Gas.Kind[said], int(spec[1]))
			if said == "OZONE":
				striking.append_array(cells)
		all.append_array(cells)
		if _args.get("units", "1") == "1":
			_spawn("Rebecca" if i % 2 == 0 else "Aldin", cells[1], Team.Faction.PLAYER)
	if _args.has("ice"):
		for cell: Vector2i in all:
			if _game._board().terrain_kind_at(cell) == Terrain.Kind.WATER:
				var effect := ResolvedCellEffect.new()
				effect.cell = cell
				effect.states_added.assign([Terrain.TileState.FROZEN])
				_game.terrain_states.apply(effect)
	var ranged: Unit = null
	if _args.has("ranges"):
		ranged = _spawn("Ross", _cell_arg("mover", at + Vector2i(1, 4)), Team.Faction.PLAYER)
	var span := Vector2(all[-1] + Vector2i.ONE - at)
	var aim := Vector2(at) + span * 0.5 + Vector2(0, float(_args.get("down", "0")))
	var zoom := float(_args.get("zoom", "8"))
	var said_name := str(_args.get("name", _args.get("board", "Level_1")))
	if _args.has("alt"):
		Input.action_press(GasMirror.FLOOR_ACTION)
	var modes := ["", "move", "attack", "threat"] if ranged != null else [""]
	for shown: String in modes:
		_game.clear_selection()
		_game.overlay_manager.clear_selection_overlays()
		if shown == "move":
			_game.select_unit(ranged, ranged.movement.cell)
			_game.enter_move_mode(ranged)
		elif shown == "attack":
			_game.select_unit(ranged, ranged.movement.cell)
			_game.enter_attack_mode(ranged)
		elif shown == "threat":
			_game.overlay_manager.show_threat(_game.get_move_range(_game.compute_move_range(ranged), ranged))
		_look_at(aim, zoom)
		await _wait(0.3)
		for moment: String in (["quiet", "hit"] if not striking.is_empty() else ["quiet"]):
			var t := _moment(striking, moment == "hit") + (0.02 if moment == "hit" else 0.0)
			(await _grab_at(t)).save_png("%s%s%s_%s.png" % [_out, said_name, "_" + shown if shown != "" else "", moment])
	if _args.has("motion"):
		var from := _moment(striking, true) - 0.2 if not striking.is_empty() else 20.0
		for i in 20:
			(await _grab_at(from + i * 0.07)).save_png("%s%s_m%02d.png" % [_out, said_name, i])


# A REAL shock: a Shock Rod swung at a soaked foe, arcing to the soaked foe beside it. The gas is whatever
# the pass leaves; nothing here lays it.
func _mode_shock() -> void:
	var at := _cell_arg("at", Vector2i(8, 12))
	var foe := _spawn("Bandit", at + Vector2i(2, 0), Team.Faction.ENEMY)
	var second := _spawn("Bandit", at + Vector2i(3, 0), Team.Faction.ENEMY)
	foe.add_element_state(Elemental.State.WET)
	second.add_element_state(Elemental.State.WET)
	var hero := _spawn("Ross", at + Vector2i(1, 0), Team.Faction.PLAYER)
	hero.equipped_weapon = WeaponInstance.make(load("res://Resources/Weapons/Prototypes/Shock Rod.tres"))
	_lay(_block(at + Vector2i(1, -1), Vector2i(4, 3)), Gas.Kind.HEAT_HAZE, 2)
	_lay(_block(at + Vector2i(1, -1), Vector2i(4, 3)), Gas.Kind.OZONE, 1)
	_game.squad_manager.active_squad = hero.squad
	var action := AttackAction.declare(hero, hero.movement.cell, foe.movement.cell)
	print("queued ", _game.squad_manager.queue_action(hero.squad, action), " ", action.validation_errors)
	_game.order_executor.execute_orders(hero)
	await _wait(float(_args.get("wait", "3.5")))   # past the zoom's own opening
	for i in 26:
		await _wait(0.25)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_out + "shock_%02d%s.png" % [i, "_staged" if BoardSpace.staging_active() else ""])


# What each part costs the GPU: interleaved round by round so another program's load lands on all of them.
func _mode_cost() -> void:
	var rid := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	get_tree().root.size = Vector2i(1920, 1080)
	await _wait(0.3)
	var haze := GasLook.for_kind(Gas.Kind.HEAT_HAZE)
	var bend := haze.shimmer
	var at := _cell_arg("at", Vector2i(13, 6))
	for shot: Array in [["12 tiles close", Vector2i(4, 3), 6.0], ["60 tiles close", Vector2i(10, 6), 6.0],
			["60 tiles out", Vector2i(10, 6), 999.0]]:
		var cells := _block(at, shot[1])
		_game.gas_field.clear()
		_look_at(Vector2(at) + Vector2(shot[1]) * 0.5, shot[2])
		await _wait(0.1)
		var ms := {"none": [], "still haze": [], "haze": [], "ozone": [], "both": [], "steam": []}
		for turn in 4:
			for state: String in ms:
				_game.gas_field.clear()
				if state.contains("haze") or state == "both":
					_lay(cells, Gas.Kind.HEAT_HAZE, 3)
				if state == "ozone" or state == "both":
					_lay(cells, Gas.Kind.OZONE, 3)
				if state == "steam":
					_lay(cells, Gas.Kind.STEAM, 3)
				haze.shimmer = 0.0 if state == "still haze" else bend
				haze.emit_changed()
				for i in 8:
					await RenderingServer.frame_post_draw
				for i in 10:
					await RenderingServer.frame_post_draw
					ms[state].append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
		var line := "COST %s:" % shot[0]
		for state: String in ms:
			ms[state].sort()
			line += "  %s %.2f" % [state, ms[state][ms[state].size() / 2]]
		print(line)
