# The Battle3D shell (#176 stages 4a-4c): the hidden-2D-game-as-authority
# architecture. Hosts the REAL Main.tscn — the full sim runs untouched — while
# BoardMirror/UnitMirror/OverlayMirror render it as an HD-2D diorama.
#
# Stage 4c's hosting (#222): the 2D game IS the UI surface. Its container covers
# the window at native scale with a TRANSPARENT viewport and its board visuals
# hidden, so every Control — menus, cards, the queue panel, the HUD — draws over
# the 3D world and takes PHYSICAL clicks natively: real tooltips, real menu
# placement at the real cursor, the ModalLock click path untouched. Only BOARD
# clicks need translating, and those skip events entirely — the picker calls
# game._on_left_click / _on_right_click, which ARE the dispatchers (game.gd's
# _unhandled_input only derives a cell and calls them). Its own derivation would
# double-act on the same physical click, so game.board_input_delegated silences
# it: one bool, the arc's only game.gd input edit. 4b's whole synthetic-event
# bridge (parse_input_event, the echo tag, the PiP-rect guard) is retired.
#
# Three hosting VIEWS, switched live (F4 / Shift+F4 in dev builds). FLAT_2D is the
# real escape hatch and the embryo of #176's 2D/3D chooser: it does not merely show
# the 2D board, it hands INPUT BACK — un-delegates board clicks, drops the injected
# pointer source, silences this node's picker and stops the rig — because a flat 2D
# game that cannot take its own clicks (or that pans an invisible 3D camera with
# WASD) is not a playable fallback. CORNER is the 4b picture-in-picture, kept only
# as a debug view.
#
# demo_mode = stage-4a behavior: both factions AI, hidden 2D, watch-only.
extends Node3D

enum View {
	HD_2D,    # the 2D game as transparent full-screen UI over the 3D diorama
	FLAT_2D,  # the flat 2D game, full-screen and opaque; the 3D stands down
	CORNER,   # dev debug: the 4b PiP, 2D board visuals and all, 3D still driving
}

# FALSE is the shipping boot: this scene is the game's main_scene now, and the hidden 2D game
# opens Mission Select for itself. Forcing mission_path here would skip the title screen, the
# mission list and Load Game. True is a dev shortcut — jump straight into mission_path.
@export var auto_play := false
@export var demo_mode := false   # true = the 4a diorama demo: AI-vs-AI, hidden 2D, no bridge
@export var mission_path := "res://Scenarios/missions/Prolog.tres"
@export var view: View = View.HD_2D
# How wide the OPENING shot is, in cells, centred on the player's own units. The whole
# board is what the view is BOUNDED by, not what it opens at (dev feel-check 2026-08-14:
# fitting all 64x40 of Prolog opened the game too far out to play from).
@export var opening_view_cells := 18.0
# How far PAST the painted board a click still resolves to a cell (#231). The 2D game
# lets you paint outside the board to grow it, and CameraController.EDIT_MARGIN_CELLS is
# how far it already lets you pan out to do so — this is that same authoring margin, in
# the view that now has to support the same act. Not a new number: match them or say why.
@export var paint_apron_cells: int = CameraController.EDIT_MARGIN_CELLS
# The corner debug view's knobs (aesthetics get a knob, not a guess):
@export var pip_scale := 0.35
@export var pip_margin := Vector2(12.0, 12.0)
# How opaque the plate behind the top-left readouts is (#498). A KNOB rather than a constant
# because "difficult to read" is a contrast complaint and the answer is taste -- but only the
# ALPHA is one: the colour is black because the text is light, and the padding is not a value
# anyone will argue about. Its setter re-applies immediately, or it is a slider that moves
# nothing until the plate happens to be rebuilt (#264's born-dead knob).
#
# PLAIN `@export`, never `@export_range`: KnobSource.DECLARATION_LINE matches `^@export<space>var`,
# so an annotated form has no declaration line to write back and Save would silently find nothing.
# The row's own min/max/step is what builds the panel's slider anyway.
@export var readout_plate_alpha := 0.45: set = _set_readout_plate_alpha
# Breathing room around the widest line, in pixels. Constant: see above.
const READOUT_PLATE_PAD := Vector2(7.0, 5.0)

@onready var _main: Node = $Main
@onready var _board_mirror: BoardMirror = $BoardMirror
@onready var _unit_mirror: UnitMirror = $UnitMirror
@onready var _overlay_mirror: OverlayMirror = $OverlayMirror
@onready var _overlays: BoardOverlays = $BoardOverlays
@onready var _rig: CameraRig3D = $CameraRig
# The AUTHORED orbit binding, captured before anything rewrites it. The brush borrows MIDDLE
# while it is armed and gives this back when it disarms, so orbit_button stays a real
# inspector knob instead of a constant this file re-asserts every frame.
@onready var _orbit_button_default: MouseButton = _rig.orbit_button
# Where the cursor was at the last poll. Seeded from the REAL position so the first frame
# cannot fire a move that never happened and yank the pointer off its starting cell.
@onready var _last_polled_mouse: Vector2 = get_viewport().get_mouse_position()
@onready var _camera: Camera3D = $CameraRig/Pitch/Camera
# The camera at the last poll. The pick depends on the CAMERA as much as on the mouse — pan the
# world under a still cursor and the cell beneath it genuinely changes — so a mouse-only early-out
# leaves the bracket on a cell the pointer has left. True of WASD and of SPACE since 4d; #471's
# return-to-the-acting-unit is what made it frequent enough to be worth fixing. The whole
# TRANSFORM rather than the rig's position, because yaw and zoom move the pick too and both lerp
# for frames after the input that started them.
@onready var _last_polled_camera: Transform3D = _camera.global_transform
@onready var _checkout: Label = $UI/Checkout
@onready var _dev_badge: Label = $UI/DevMode
# ONE plate behind all three, not one each (#498). They are read together and sit in one corner,
# so three plates would give three ragged edges; and the CanvasLayer draws its children in tree
# order, which is the whole reason this is the FIRST child rather than a z_index.
@onready var _plate: Panel = $UI/Plate

var game: Node2D
var _game_container: SubViewportContainer
var _game_view: SubViewport
var _tops: Dictionary[Vector2i, int] = {}
# The shared column floor the mirror last drew against (#319). Held here rather than asked of the
# mirror because the question is "has it MOVED since the last pass", which only a caller that runs
# every frame can answer.
var _floor_row := 0
# The painted footprint, cached beside _tops and written wherever it is (#231): the
# picker needs it grown by the apron on every motion event, and deriving it per pick
# would walk every column of the board each time the mouse moves.
var _board_rect := Rect2i()
# The tear-out lift the effects' cull boxes were last swept with (#1362), so a moved knob re-sweeps.
var _covered_lift := Vector3.ZERO
var _pointer_cell: Vector3i = BoardSpace.NO_CELL
# The staging this poll last drew (#521) -- its own last-drawn key.
var _staged_version := 0
var _staged_drawn: Array[Vector2i] = []
# One GridMap per tile currently in the air (#521 slice B), and the white-out that covers the swap.
# Both are created on demand: a board that never stages pays nothing for either.
var _flight_drawn: Dictionary[Vector2i, GridMap] = {}
var _whiteout: ColorRect = null
# The TEAR-OUT's share of it (#887 gave the channel a second driver). Held rather than pushed
# straight through, because the two levels have to be composed and neither writer may zero the
# other -- see _push_whiteout.
var _transition_flash := 0.0
# The crawl age last pushed at the water shader, so a dormant board pushes nothing per frame. Starts
# at a value no age can be, which is what makes the first frame push the dormant state once.
var _crawl_pushed := -2.0
# The dust a landing throws (#656). Built in _ready rather than on demand, unlike the two above:
# a particle system compiles its shader the first time it draws, and paying that on the first slam
# is a hitch in the one moment this effect exists for.
var _staging_dust: StagingDust = null
var _arc: ArcLightning = null
var _gas: GasMirror = null
var _veins: VeinMirror = null
var _weather: WeatherMirror = null
var _wind: WindMirror = null
var _dust_motes: DustMotes = null
var _brightness := UnitBrightness.new()   # how much light units are owed (#1758)
# Which grid VERTEX the pointer is nearest (#427 slice 4). Stored beside the cell rather than derived
# from it: it changes as the cursor crosses the MIDDLE of a cell, so the cell early-out below would
# freeze it for the whole tile.
var _pointer_vertex := Vector2i.ZERO
# The 2D game's native resolution, read in _ready off the container's authored
# custom_minimum_size (Main.tscn) — the one source of that fact. The PiP pins the
# container SIZE to it (GameView keeps full resolution under stretch) and shrinks
# only the display via scale.
var _pip_native: Vector2 = Vector2(1280.0, 720.0)
# WHICH SHOT OWNS THE CAMERA (#672), and the edge that says when to apply one. It replaced five
# separate latches here -- last frame's playback lock, last frame's span, the solved stage cells,
# the trained subject's id and the round-8 deferral -- each of which half-answered "what is the
# camera doing" and none of which could be asked. See ShotDirector for the table itself.
var _shots := ShotDirector.new()

# The diorama's own surface height, solved ONCE per published stage (#602 round 3). Latched rather
# than tracked because bodies get THROWN during a pass: a live re-solve would find them standing on
# whatever they landed on and walk the whole shot down after them mid-fight. The STAGE shot's own
# arm is the one writer, and the director's edge is what makes it a latch -- two passes staging the
# identical cells still each get their own solve against where the units stand NOW.
var _stage_height := 0.0
# The last depth the fall channel published while its body still existed (#602 round 4). A void
# death frees the unit -- taking the fact with it -- so this is what the shot holds at while the
# burst's cubes fly. Zeroed when the camera is claimed and whenever the show is over; the board-swap
# door is drop_stashed_view's, which cuts the rig's own drop the same frame.
var _held_drop := 0.0
# ...and last frame's death show (#669), so the trace can say when it began and when it cleared.
# A DIFF KEY on another store's fact, which is normally the #308 mistake -- declared here because
# the store it copies is a bool with no richer form, and because its whole failure mode is a
# missing trace row: nothing reads it to decide where the camera goes. It survived #672's table
# because a show BEGINNING while a subject is still followed changes no shot at all, so the shot
# transitions cannot carry this on their own.
var _death_show_seen := false
# THE DEV PAUSE (#705): last frame's Pacing.dev_paused(), so the pause's two edges are seen once, and
# the director's frame as it stood when the dev took the camera -- cut back to on resume, so the
# pass continues exactly as if nobody had touched it. Empty when no pause is holding one.
var _dev_pause_seen := false
var _held_frame: Dictionary = {}
var _dev_pause_label: Label
# ...and what the dev framed while paused (#705 slice 2): key poses for the bug report, cleared by a
# board swap. The pass clock is the "when" each one is stamped with -- scaled seconds since playback
# claimed the camera, so it stands still across a pause the way the pass does.
var _recording := CameraRecording.new()
var _pass_time := 0.0
var _pass_clock_running := false

# THE SHOT CLEARANCE (#1132): which way the battle zoom turns, and what it hides, so nothing stands
# between the lens and the action. The latch is its own; this scene builds the world it reads (the
# mirrors' columns, props and bodies) and pushes what it decides back at them.
var _clearance := ShotClearance.new()
# Was the clearance live last frame -- the gate COMING ON is a fresh shot, since the off edge threw
# away whatever search the last one owed. The aim line it last solved for; the SPAN walker it latched.
var _clearance_on := false
var _clearance_line: Array[Vector2i] = []
var _span_walker_id := 0
# What the trace last said was hidden, so a row is written when the counts move and not every frame.
var _hidden_noted := Vector3i.ZERO


func _ready() -> void:
	game = _main.get_node("GameContainer/GameView/Game")
	_game_container = _main.get_node("GameContainer") as SubViewportContainer
	_game_view = _main.get_node("GameContainer/GameView") as SubViewport
	_pip_native = _game_container.custom_minimum_size
	# The SAME push, one layer down (#240): a bug report names the angle it was seen from.
	# Unconditional, because F3 files a report in demo_mode too.
	game.bug_reporter.view_source = _describe_view
	# ...and the SEQUENCE that got it there (#669), beside it rather than folded into it: the View
	# line answers "what is the camera doing", the trace answers "what did it just do", and the two
	# questions have two homes for the reason the report already keeps View and Look apart.
	game.bug_reporter.trace_source = _describe_trace
	# ...and the dev's own key poses (#705), when there are any: the third camera question, "what
	# should it have done", pushed the same way. The text and the contact sheet are two callables
	# because the report writes them to two files.
	game.bug_reporter.recording_source = _recording.render
	game.bug_reporter.recording_sheet_source = _recording.contact_sheet
	# Where the ground is along a ray (#1280). The rig re-seats its pivot onto it whenever the player's
	# hand takes the camera, so every hand rate is measured against what is on screen.
	_rig.ground_probe = _ground_depth
	# The board's wind (#1286), composed ONCE and handed to everything that drifts with it.
	var wind_source := func() -> Vector2:
		return WindLook.vector(game.scenario_manager.current_wind, game.scenario_manager.current_wind_direction)
	_board_mirror.wind_kind_source = func() -> Wind.Kind: return game.scenario_manager.current_wind
	_board_mirror.wind_source = wind_source   # the plants lean in it
	# The gas store's drawing (#508), resident like the arc. Named, because GameKnobs rows address
	# it -- and built BEFORE the dev window is handed this host, which resolves those rows as it builds.
	_gas = GasMirror.new()
	_gas.name = "GasMirror"
	_gas.field = game.gas_field
	_gas.heights = game.board_heights
	_gas.grid = game.grid
	_gas.camera = _camera
	_gas.sun = $Sun
	_gas.environment = ($WorldEnvironment as WorldEnvironment).environment
	_rig.environment = _gas.environment   # it owns the fog's density (#1766)
	_gas.lights_source = _board_mirror.lights
	_gas.stands_down = func() -> bool: return view == View.FLAT_2D
	game.mission_status_panel.set_hint_live(MissionStatusPanel.GAS_ACTION, _gas.floor_available)
	_gas.overlays = _overlays
	_gas.board_source = func() -> BoardContext: return game.next_round_board()   # the plan's deposits folded (#1430)
	_gas.wind_source = wind_source
	_gas.readouts_source = _unit_mirror.shown_bars
	add_child(_gas)
	# The materia veins (#696): crystals along each vein and the stain under it. Resident like the gas.
	_veins = VeinMirror.new()
	_veins.name = "VeinMirror"
	_veins.field = game.vein_field
	_veins.heights = game.board_heights
	_veins.grid = game.grid
	_veins.stands_down = func() -> bool: return view == View.FLAT_2D
	add_child(_veins)
	# The board's weather (#1260), drawn off the RULE store so it cannot look like one weather and
	# soak like another. Resident like the gas; the cull sweep and the white-out reach it below.
	_weather = WeatherMirror.new()
	_weather.name = "WeatherMirror"
	_weather.weather_source = func() -> Weather.Kind: return game.scenario_manager.current_weather
	_weather.wind_source = wind_source
	_weather.grid = game.grid
	_weather.heights = game.board_heights
	_weather.camera = _camera
	_weather.aim_source = func() -> Vector3: return _rig.global_position
	var environment: Environment = ($WorldEnvironment as WorldEnvironment).environment
	_weather.sky = environment.sky.sky_material as ProceduralSkyMaterial if environment.sky != null else null
	_weather.stands_down = func() -> bool: return view == View.FLAT_2D
	_weather.snow_on_props = _board_mirror.set_snow
	add_child(_weather)
	# The board's wind on its own (#1286): blown specks and cloud shadows, under any weather. After the
	# weather, whose view box and ground mask it reads.
	_wind = WindMirror.new()
	_wind.name = "WindMirror"
	_wind.wind_kind_source = func() -> Wind.Kind: return game.scenario_manager.current_wind
	_wind.wind_source = wind_source
	_wind.weather = _weather
	_wind.stands_down = func() -> bool: return view == View.FLAT_2D
	add_child(_wind)
	# The dust hanging in a clear board's air (#551), how much of it the board's Mood says. Named, because
	# LookKnobs and GameKnobs rows address it.
	_dust_motes = DustMotes.new()
	_dust_motes.name = "DustMotes"
	_dust_motes.weather = _weather
	_dust_motes.stands_down = func() -> bool: return view == View.FLAT_2D
	add_child(_dust_motes)
	var dev_overlay: Node = _main.get_node_or_null("DevOverlay")
	if dev_overlay is Window:
		(dev_overlay as Window).visible = false
	# PUSH the 3D world at the dev window rather than letting it reach up for one (#212): the game
	# subtree keeps no path to this scene, and a flat Main.tscn launch simply never gets a host.
	if dev_overlay is DevOverlay:
		(dev_overlay as DevOverlay).attach_3d_host(self)
	BoardShots.start(self)   # dev only (#1689): Mission Select's board pictures are shot here
	_set_readout_plate_alpha(readout_plate_alpha)
	_build_dev_pause_label()
	_show_checkout()
	game.dev_mode_changed.connect(_show_dev_badge)
	_show_dev_badge(game.dev_mode_enabled)
	if demo_mode:
		_game_container.visible = false
	else:
		# _apply_hosting also assigns input ownership: the 3D pick becomes the pointer
		# source HoverPresenter reads (so hover reaches every cell, not just the ones
		# the hidden camera shows) and the 2D game stops deriving its own board clicks.
		_apply_hosting()
		get_viewport().size_changed.connect(_position_pip)
	_board_mirror.board = $Board
	_board_mirror.staged_board = $StagedBoard
	_board_mirror.hidden_board = _make_hidden_board()
	_unit_mirror.units_root = game.units_root
	_unit_mirror.heights = game.board_heights
	_unit_mirror.hovered_unit_source = _hovered_unit
	_unit_mirror.plan_source = func() -> ResolvedPlan: return game.previewed_plan()
	_unit_mirror.effect_subjects_source = _effect_pass_subjects
	_unit_mirror.end_of_turn_source = _end_of_turn_forecast
	_unit_mirror.home_yaw_source = _rig.home_yaw_degrees
	# Whether a cell's ground is water, for the damp blot (#358): the AUTHORED kind, frozen or not.
	_unit_mirror.water_at = func(cell: Vector2i) -> bool:
		return GridUtils.get_terrain_kind_at_cell(game.grid, cell) == Terrain.Kind.WATER
	# Who is standing IN the water rather than on it, for the basin's wading (#654). One board per frame.
	_unit_mirror.board_source = func() -> BoardContext: return game._board()
	_unit_mirror.snow_source = _weather.unit_snow
	_unit_mirror.breath_source = _weather.breathes
	# The impact wire (#520 diff 2b): the mirror sees the blow land, and this decides what it is
	# worth. It bound straight to _rig.shake until 2c gave a killing blow a second consequence --
	# the freeze -- which is not the rig's to do, so the decision moved here where both are reachable.
	_unit_mirror.report_impact = _on_impact
	# ...and where the bottom of the shot is, so a void death's burst erupts from under the frame
	# the camera is actually holding (#602 round 4). Only this host knows the rig -- same reason
	# report_impact is a callable and not a lookup.
	_unit_mirror.frame_floor = _shot_floor
	_staging_dust = StagingDust.new()
	add_child(_staging_dust)
	# The shock effect (#887), owned exactly as the dust is: resident, its own clock, handed events.
	# It takes its cell -> world answer as a callable for the same reason report_impact is one --
	# only this host knows the mirror, and the answer MOVES when the fight is torn out onto a stage.
	_arc = ArcLightning.new()
	_arc.point_of = _surface_of
	_arc.feet_of = _feet_of
	add_child(_arc)
	_overlay_mirror.game = game
	_overlay_mirror.overlays = _overlays
	_overlay_mirror.unit_mirror = _unit_mirror
	_overlay_mirror.board_mirror = _board_mirror
	game.scenario_manager.board_loaded.connect(_on_board_loaded)
	# The visible camera answers "look at this cell" (#471). Wired unconditionally, beside the other
	# game-tells-us signals: demo_mode has no action ring to fire it, so there is nothing to branch on.
	game.view_focus_requested.connect(_center_rig_on)
	# ...and the blow landing (#887). Through a typed local: `game` is untyped, so the signal would
	# be reached through a Variant. Unconditional like the line above -- demo_mode fights too.
	var executor: OrderExecutor = game.order_executor
	executor.volley_struck.connect(_on_volley_struck)
	if auto_play:
		_start.call_deferred()


func _start() -> void:
	await get_tree().process_frame  # let the hidden Mission Select finish its deferred open
	load_mission(mission_path)
	if demo_mode:
		var both: Array[Team.Faction] = [Team.Faction.PLAYER, Team.Faction.ENEMY]
		game.ai_controller.set_ai_factions(both)  # AI-vs-AI: the diorama plays itself
	# Playable mode leaves the scenario's own ai_factions standing (#150) — the
	# player faction is human, so squadding up is the player's own opening move.


func load_mission(path: String) -> void:
	# The scene knows whether a student is present: demo_mode is watch-only, so the #182 lesson
	# and its dialog stay disarmed (#375).
	game.mission_controller.begin_mission(path, not demo_mode)  # board_loaded does the rest


# Every board swap lands here via ScenarioManager.board_loaded (#222): mission load,
# Load Game (any mission), F2/Restart, Mission Select, sandbox. Rebuild the mirror
# world and drop pointer state aimed at the dead board — _update_pointer's dedup
# would otherwise eat the first repaint on a same-coordinate cell.
#
# HOVER and nothing else: BoardOverlays is partitioned by writer — this file owns the pointer
# bracket, OverlayMirror owns every other layer AND caches what it has pushed there. The
# clear_all() that used to sit here emptied the mirror's layers behind its back, so reloading an
# UNCHANGED board diffed equal and never repainted (#318). Zones were the visible casualty for
# being the only markup static across a whole board.
func _on_board_loaded() -> void:
	# A recording is of the board it was made on (#705): its poses and pass times mean nothing here.
	clear_keyframes()
	rebuild()
	_apply_board_look()   # before fit_camera: the preset carries pitch/FOV, which framing reads
	_dust_motes.redeal()
	fit_camera()
	_pointer_cell = BoardSpace.NO_CELL
	_overlays.clear(BoardOverlays.Layer.HOVER)


# A board wears the look it names (#253 part 2). Deliberately "apply this preset" rather than
# "apply the mission's look": weather (#277) and battle-effect flashes (#278) are meant to drive
# the same seam later, and naming it after its first caller would fork a second applier.
func _apply_board_look() -> void:
	var preset := LookKnobs.resolve(game.scenario_manager.current_look_preset)
	if preset == null:
		return   # resolve already said so loudly; render whatever is loaded rather than crash
	LookKnobs.apply(self, preset)


# Re-stand every prop against its tile's CURRENT fields (#272 slice 2) — the Objects tab's door
# after editing a per-type value. It lives here rather than on the mirror because the grid and the
# heights are this node's to hand over; the mirror is passed them per call and stores neither.
func rebuild_props() -> void:
	_board_mirror.drop_props()
	_board_mirror.drop_lips()
	rebuild()


# The 3D sprite standing in for a unit. A named door rather than letting a caller walk to the
# mirror by node path, since #629's dev key has to reach one from outside this scene entirely.
func sprite_for(unit: Unit) -> UnitSprite3D:
	return _unit_mirror.sprite_for(unit)


func rebuild() -> void:
	var states: TerrainStateManager = game.terrain_states
	var heights: BoardHeights = game.board_heights
	_board_mirror.rebuild(game.grid, heights, states.burning_cells(),
			states.cells_with(Terrain.TileState.COVER))
	_refresh_tops()
	# A rebuild IS the full sync every pending announcement was asking for, so it consumes them
	# rather than leaving the next poll to redo the whole board (#319). The floor is adopted here
	# for the same reason: a board swap moves it, and nothing has drawn against the old one since.
	_floor_row = _board_mirror.floor_row_of(heights)
	game.grid.dirty.clear()
	heights.dirty.clear()


# _tops and _board_rect are one fact in two shapes — never write one without the other. The dust's
# cull box is a THIRD shape of it (#656 round 2), so it is re-derived wherever the rect is written:
# here for a wholesale rebuild, and at the incremental sync's own rect compare for a brush stroke.
func _refresh_tops() -> void:
	_tops = BoardPicker.column_tops_from($Board)
	_board_rect = BoardPicker.used_rect(_tops)
	_cover_effects(_board_volume())


# The live terrain poll (#231). Confined to DEV_MODE on purpose: the sim never paints
# terrain — the only writers are the dev brush and its Resize — so gating here keeps an
# O(board) diff entirely out of the shipping game while still catching every writer,
# including any future one, with no trigger site to remember. (An engine signal was the
# first choice and is not available: TileMapLayer.changed does NOT fire on set_cell /
# erase_cell in 4.7 — measured, with a property write as the control.)
#
# Repainting can add or erase a COLUMN, which is what the picker and the camera bounds
# are derived from — so refresh them with it, or the newly painted cell is unclickable
# and panning stops at the old edge. Bounds only, never a re-frame: the 2D twin
# (CameraController.refresh_bounds) moves limits and never re-aims, and yanking the
# camera mid-stroke is not what painting a tile should do.
# The tear-out's reconcile (#521): when the staged set changes, the cells that CROSSED between the
# board and the diorama have to be re-routed, and the staged lattice moved to its offset.
#
# The UNION of what was staged and what is staged now, because a cell coming HOME is as much a
# change as one going up and neither set alone names it. Gated on a monotonic version rather than a
# diff, DirtyCells.version's shape -- and the previously-staged set is remembered here rather than
# on BoardSpace, because it is this poll's own last-drawn key, not a fact about the board.
# The tear-out transition, driven (#521 slice B). The executor publishes a schedule and awaits its
# total; this advances it and draws the result. Neither side computes a timing the other cannot see.
#
# The whole function is dead unless a flight is running, which is what keeps every other frame -- and
# every headless run, where a flight can never start because the await returns instantly -- exactly
# as it was.
func _drive_transition(delta: float) -> void:
	if not BoardSpace.flight_active():
		if not _flight_drawn.is_empty():
			_clear_flight_maps()
		if _transition_flash > 0.0:
			_transition_flash = 0.0
			_push_whiteout()
		return
	var landed := BoardSpace.advance_flight(delta)
	_puff_landings(landed)
	_sync_flight_maps()
	_drive_transition_camera()
	_drive_whiteout()
	if not landed.is_empty():
		return   # advance_flight bumped the version; _sync_staging re-seats the landed columns


# The dust each landing throws (#656). DIRECTION-BLIND on purpose: a landing is a landing, and
# _surface_of already answers where -- the diorama's surface on the way in, the tile's own socket on
# the way out, the water you see on a basin cell (#1363) -- so neither arm needs a rule of its own.
#
# THE EXIT'S PUFFS ARE CURRENTLY OFF-SCREEN, and that is measured rather than overlooked. #602 round
# 7 keeps the camera up at the diorama through every exit landing (the tiles are watched FALLING,
# and the flash covers the drop home), so a puff forty units below the aim is outside the frustum.
# The ticket asked for the exit; the entry is where the slam can be seen. Left firing on both,
# because the alternative is a fork whose only content is a fact about today's camera.
func _puff_landings(cells: Array[Vector2i]) -> void:
	if cells.is_empty() or _staging_dust == null:
		return
	for cell in cells:
		_staging_dust.puff(_surface_of(cell), StagingDust.burst_key(cell, BoardSpace.staging_version))


# A blow landed. A shock's (#887): the effect owns everything about what a bolt looks like; this owns
# the two facts only the host has -- where a cell IS right now, and the shot's trajectory in world space.
func _on_volley_struck(attack: AttackAction) -> void:
	# Any blow's (#480): a shove's fall keeps its cubes standing until the body lands. Above the arc's
	# early return, so every blow is asked, shock or not.
	_unit_mirror.hold_falls(attack)
	if _arc == null or not ArcLightning.draws(attack):
		return
	_arc.strike(attack, _shot_arc(attack))
	# ...and the same current as a picture the water can read (#887 slice 2). Pushed here rather
	# than by the effect, because the mask has to share the board mask's own rect and BoardMirror is
	# what owns that; the effect only says when and how strong.
	# Asked of the NODE, not of the static, since #900: the attack may author a look that turns the
	# crawl off for this shock alone, and the effect is what has just resolved it.
	if _arc.draws_crawl():
		_board_mirror.push_shock(game.grid, Conduction.steps_of(attack.arc_links))


# Where this cell's surface is DRAWN: the tear-out's offset, so a bolt drawn during a fight lands on
# the diorama and not on the empty socket forty cells below it, and the basin's drop, so it lands on
# the water you see (#1363). Pushed at the effects rather than looked up by them.
func _surface_of(cell: Vector2i) -> Vector3:
	return BoardSpace.surface_point(cell, game.board_heights) + BoardSpace.drawn_offset(cell)


# ...and where a body standing on it is drawn: a wader's feet go below the water by the mirror's own
# wade (#654), so a shock's sparks start where they do on dry ground, up the body (#1363).
func _feet_of(unit: Unit, cell: Vector2i) -> Vector3:
	return _surface_of(cell) - Vector3(0.0, _unit_mirror.wade_at(unit, cell), 0.0)


# The shot's own trajectory, in world space.
#
# COMPUTED HERE RATHER THAN STAMPED AT RESOLVE, which is the one place this arc parts company with
# R3 -- and deliberately, because it is not an OUTCOME. A sight trace is pure geometry over the
# attack, the two cells and the terrain's heights, none of which can change during a pass, so it
# gives the same answer whenever it is asked; stamping it would put a trace on every attack in the
# game to serve the few that are shock.
#
# The STAGING OFFSET is the host's half of it. The trace knows nothing about the tear-out, and the
# aim cell's offset is the whole fight's -- the stage lifts as one body, and both ends of the shot
# are fight cells by construction (an attacker's origin is its post-move cell, which is on stage).
func _shot_arc(attack: AttackAction) -> PackedVector3Array:
	var trace := Reach.sight_trace(attack.fired_attack, attack.origin_cell, attack.target_cell,
			game._board())
	var lift := BoardSpace.staged_offset(attack.target_cell)
	var points := PackedVector3Array()
	for p in trace.points:
		points.append(BoardSpace.trace_point(p) + lift)
	return points


# WHERE THE CAMERA WATCHES FROM, and the only thing the Experiments flag decides about the ENTRY.
# The travel itself is identical either way -- a tile always runs between its socket and the
# diorama -- so this is a fork about the SHOT, not about the geometry, which is why knobs can tune
# within either arm.
#
# The cut is sanctioned: #520's "the camera should always pan, never teleport" is a rule about the
# map, and the dev carved this transition out of it by name (2026-08-27) -- "we can make an exception
# for the transition from the map view to the battle view".
#
# EVERY CUT LANDS AT THE FLASH'S FIRST FULL-WHITE FRAME (#602 round 7, dev: "the white out should
# always be tied to the last thing that happens, the teleport, no matter what") -- the schedule is
# StagingFlight's, so the flash and the cut read one clock and cannot drift. Snapped, not eased:
# the flash hides a teleport, and an eased 40-unit drop would still be settling as the fade
# revealed it.
func _drive_transition_camera() -> void:
	var elapsed := BoardSpace.flight_elapsed()
	var total := BoardSpace.flight_total()
	# THE EXIT IS ONE TREATMENT FOR BOTH ARMS: the tiles fall bare with the camera up top watching
	# them home (dev's own read of round 4: the falls are right, the drop after them was not), then
	# the flash ramps and the camera comes down under full white.
	if not BoardSpace.flight_entering():
		if StagingFlight.cut_over(elapsed, false, total):
			BoardSpace.drive_camera_lift(Vector3.ZERO, true)
		else:
			BoardSpace.drive_camera_lift(BoardSpace.stage_offset())
		return
	if Experiments.is_on(Experiments.Flag.DIORAMA_CAMERA_CUTS_AHEAD):
		# The cut entry: hold with the intact board while the flash ramps, teleport up under full
		# white, and the fade reveals empty sky before the first tile arrives (TEAR_OUT_EMPTY_SKY
		# ships at the flash's full length for exactly that).
		if StagingFlight.cut_over(elapsed, true, total):
			BoardSpace.drive_camera_lift(BoardSpace.stage_offset(), true)
		else:
			BoardSpace.drive_camera_lift(Vector3.ZERO)
		return
	# Travelling with the tear-out: hold with the board long enough to see the tiles leave, then
	# rise. The hold is a knob whose 0 is exactly the cut's starting position, so the two treatments
	# meet in the middle rather than being separate code. No cut here, so no snap: the rise is the
	# rig's own ease, and the flash covers it from the hold onward (see flash_anchor).
	var hold := maxf(Pacing.TEAR_OUT_CAMERA_HOLD, 0.0)
	if elapsed <= hold:
		BoardSpace.drive_camera_lift(Vector3.ZERO)
		return
	BoardSpace.release_camera_lift()   # hand the height back; the rig eases the rest of the way


# One GridMap per tile in the air. Created on demand and freed the moment it lands, because a cell is
# a COLUMN and only a node transform carries a whole stack -- and because one map is one offset, so
# tiles arriving at different moments cannot share the landed lattice.
# The lattice a hidden column goes to (#1132): the flight maps' recipe, drawn by nobody. Built in code
# beside them rather than authored into Battle3D.tscn, so the editor never has a node of it to save.
func _make_hidden_board() -> GridMap:
	var map := GridMap.new()
	map.name = "HiddenBoard"
	map.mesh_library = $StagedBoard.mesh_library
	map.cell_size = $StagedBoard.cell_size
	map.collision_layer = 0
	map.collision_mask = 0
	map.visible = false
	add_child(map)
	return map


func _sync_flight_maps() -> void:
	var flying := BoardSpace.flying_cells()
	var wanted: Dictionary[Vector2i, bool] = {}
	for cell in flying:
		wanted[cell] = true
		if not _flight_drawn.has(cell):
			var map := GridMap.new()
			map.mesh_library = $StagedBoard.mesh_library
			map.cell_size = $StagedBoard.cell_size
			map.collision_layer = 0
			map.collision_mask = 0
			add_child(map)
			_flight_drawn[cell] = map
			_board_mirror.flight_maps[cell] = map
	for cell: Vector2i in _flight_drawn.keys():
		if not wanted.has(cell):
			_drop_flight_map(cell)
	# The transform is the whole point: the column sits at the diorama's cell coordinates and this
	# is what holds it short of them.
	#
	# ...and what STANDS on the column rides the same line (#893). Here rather than in a poll of its
	# own because this is already the one place that answers "where is this column right now", and a
	# second answer is how a flame ends up on a different schedule from its own ground.
	for cell: Vector2i in _flight_drawn:
		var map: GridMap = _flight_drawn[cell]
		map.position = BoardSpace.stage_offset() + BoardSpace.flight_offset(cell)
		_board_mirror.reseat_cell(cell, game.board_heights)


# The flash that covers the swap. Ramp up, hold, ramp down -- anchored at the transition's
# cut-ward end (#602 round 7): the entry's start, the exit's landing, the travel entry's camera
# hold. The maths and the anchor are StagingFlight's, beside the cut they exist to hide, so the
# two read one clock.
func _drive_whiteout() -> void:
	var cuts: bool = Experiments.is_on(Experiments.Flag.DIORAMA_CAMERA_CUTS_AHEAD)
	var anchor := StagingFlight.flash_anchor(
			BoardSpace.flight_entering(), cuts, BoardSpace.flight_total())
	_transition_flash = StagingFlight.whiteout_level(BoardSpace.flight_elapsed(), anchor)
	_push_whiteout()


# THE WHITE-OUT HAS THREE DRIVERS -- #887 made it two and #1260's storm three -- and this is the only
# place any of them reaches it.
#
# It was built for the tear-out and had exactly one writer, so `_drive_transition`'s idle branch
# could simply push a 0 — which with a second driver is a channel one caller silently clears out
# from under the other (#602's shape, one layer along). Each driver keeps its OWN level and the
# louder wins; a flash that is not running is a 0 rather than an absence, so `max` needs no
# special case and nothing has to be told when the other stops.
#
# MAX rather than a sum, because both are the same physical thing -- the screen going white -- and
# adding them would make a shock struck during a tear-out brighter than either could ever be alone,
# past the cap #217's safe mode is enforcing.
#
# THE BOARD'S OWN FLASHES STOP UNDER ANY MENU OR CARD (#1780): this rect draws over the whole window, so
# they lit the title, whose board is left standing behind it. The tear-out is not gated: it must finish.
func _push_whiteout() -> void:
	var covered: bool = game.menu_is_up() or ModalLock.any_open(get_tree())   # both: the camp is only a card
	var shock := 0.0 if _arc == null or covered else _arc.flash_level()
	var storm := 0.0 if _weather == null or covered else _weather.flash_level()   # the third driver (#1260)
	_apply_whiteout(maxf(maxf(_transition_flash, shock), storm))


# The crawl's clock, into the water shader (#887 slice 2). CHANGE-GATED rather than pushed every
# frame: the dormant answer is a constant -1, so a board nobody has shocked pays one compare here
# and one in the shader, and the transition into dormancy pushes exactly once.
func _drive_crawl() -> void:
	var age := -1.0 if _arc == null else _arc.crawl_age()
	if is_equal_approx(age, _crawl_pushed):
		return
	_crawl_pushed = age
	if _arc == null:
		_board_mirror.push_shock_clock(age, 0.0, 0.0, Color.TRANSPARENT)
		return
	# The life and the ring delay are the EFFECT's answers rather than the statics since #900 -- an
	# attack may author both, and on this frame path there is no attack in hand to resolve from.
	_board_mirror.push_shock_clock(age, _arc.crawl_life_now(), _arc.crawl_step_now(),
			_arc.crawl_tint())


# #217's photosensitivity switch, which every white-out in this arc owes a reading of. The TIMING is
# identical either way, deliberately -- the transition's schedule is shared with the executor, so a
# shorter flash would desync the two -- and what changes is the CURVE and the PEAK: eased instead of
# linear, muted instead of white, and capped well below full.
#
# The cap is a const rather than a knob on purpose. Every other feel value in this slice is tunable,
# but a dev slider that could return this to 1.0 would quietly repeal the accessibility promise it
# exists to keep.
const WHITEOUT_SAFE_PEAK := 0.35
const WHITEOUT_SAFE_TINT := Color(0.72, 0.74, 0.80)


func _apply_whiteout(level: float) -> void:
	if level <= 0.0 and _whiteout == null:
		return
	if _whiteout == null:
		# Built in code rather than authored into the scene: it is a playback EFFECT owned by the
		# transition, not a UI control, and nothing else may address it.
		_whiteout = ColorRect.new()
		_whiteout.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_whiteout.set_anchors_preset(Control.PRESET_FULL_RECT)
		$UI.add_child(_whiteout)
	var safe: bool = PlayerSettings.is_on(PlayerSettings.Setting.PHOTOSENSITIVITY)
	var shown := smoothstep(0.0, 1.0, level) * WHITEOUT_SAFE_PEAK if safe else level
	var tint := WHITEOUT_SAFE_TINT if safe else Color.WHITE
	_whiteout.color = Color(tint.r, tint.g, tint.b, clampf(shown, 0.0, 1.0))
	_whiteout.visible = shown > 0.001


func _drop_flight_map(cell: Vector2i) -> void:
	var map: GridMap = _flight_drawn.get(cell)
	_flight_drawn.erase(cell)
	_board_mirror.flight_maps.erase(cell)
	if map != null:
		map.queue_free()


func _clear_flight_maps() -> void:
	for cell: Vector2i in _flight_drawn.keys():
		_drop_flight_map(cell)


func _sync_staging() -> void:
	if BoardSpace.staging_version == _staged_version:
		return
	_staged_version = BoardSpace.staging_version
	var now := BoardSpace.staged_cells()
	var touched: Dictionary[Vector2i, bool] = {}
	for cell in _staged_drawn:
		touched[cell] = true
	for cell in now:
		touched[cell] = true
	_staged_drawn = now
	$StagedBoard.position = BoardSpace.stage_offset()
	if touched.is_empty():
		return
	var cells: Array[Vector2i] = []
	cells.assign(touched.keys())
	# The props go FIRST: _reconcile_prop leaves a standing one alone when its tile and corners are
	# unchanged, which a tear-out does not touch -- so without this a crate stays on the board its
	# ground just left. The flames re-seat through OverlayMirror's own staging poll.
	for cell in cells:
		_board_mirror.drop_prop_at(cell)
		# ...and a hole's walls, for the identical reason one line up: a tear-out changes where a
		# cell renders without touching anything lip_key is made of (#876).
		_board_mirror.drop_lip_at(cell)
	_board_mirror.sync_cells(game.grid, cells, game.board_heights,
			_board_mirror.floor_row_of(game.board_heights))


# THE WATER BASIN's depth (#654). The knob writes a static that announces nothing, so this polls it and
# publishes a move twice: the shader global for the drop itself, and BoardSpace's version for
# everything placed on a water cell.
func _poll_basin() -> void:
	var drop := BoardSpace.basin_depth()
	if not is_equal_approx(drop, _board_mirror.basin_drop_pushed):
		_board_mirror.push_basin_drop(drop)
		BoardSpace.touch_basin()


# The lift knob moved (#1362): every cull box holds the stage it would lift to, so it has to follow.
func _poll_stage_lift() -> void:
	if not BoardSpace.lift_offset().is_equal_approx(_covered_lift):
		_cover_effects(_board_volume())


func _sync_terrain_while_authoring() -> void:
	if game.game_state != game.GameState.DEV_MODE:
		return
	var grid_dirty: DirtyCells = game.grid.dirty
	var height_dirty: DirtyCells = game.board_heights.dirty
	if not grid_dirty.pending() and not height_dirty.pending():
		return
	var heights: BoardHeights = game.board_heights
	var floor_row: int = _board_mirror.floor_row_of(heights)
	# A LOWERED (or raised) floor moves the bottom of every column on the board, so it is the one
	# edit no cell list can describe -- full sync, same as a bulk write that never had one.
	var whole_board: bool = grid_dirty.all or height_dirty.all or floor_row != _floor_row
	var cells: Array[Vector2i] = grid_dirty.cells()
	cells.append_array(height_dirty.cells())
	grid_dirty.clear()
	height_dirty.clear()
	_floor_row = floor_row

	var before := _board_rect
	if whole_board:
		_board_mirror.sync(game.grid, heights)
		_refresh_tops()
	else:
		_board_mirror.sync_cells(game.grid, cells, heights, floor_row)
		_update_tops(cells, floor_row)
	if _board_rect != before:
		_board_extent_changed()


# The incremental twin of _refresh_tops, and it must keep the SAME invariant that one states:
# _tops and _board_rect are one fact in two shapes, never written apart.
#
# Growing the rect is O(1) (a merge), shrinking is not — a column removed from the middle changes
# nothing, one removed from an edge changes everything — so a removal pays for the full re-derive
# and a paint never does. Getting that backwards leaves panning and picking reaching a stale edge.
func _update_tops(columns: Array[Vector2i], floor_row: int) -> void:
	var shrank := false
	for column in columns:
		var top := BoardPicker.top_of($Board, column, floor_row)
		# NO_COLUMN, never `> 0` (#294): a dipped column's top IS 0, so the old gate sent it down
		# the erase branch — the poll did not merely miss a dip, it removed one already in _tops.
		if top != BoardPicker.NO_COLUMN:
			var known := _tops.has(column)
			_tops[column] = top
			if not known:
				var one := Rect2i(column, Vector2i.ONE)
				# An empty rect is Rect2i(), whose position is the ORIGIN rather than "nowhere", so
				# merging into it would drag every board's bounds back to (0,0).
				_board_rect = one if not _board_rect.has_area() else _board_rect.merge(one)
		elif _tops.erase(column):
			shrank = true
	if shrank:
		_board_rect = BoardPicker.used_rect(_tops)


# Public because the Look tab's Re-fit button calls it (#212): pitch and FOV feed the framing
# maths, which otherwise only runs on a board load, so tuning either leaves the shot stale.
#
# TWO answers to "where does the camera open", declared per Law #4 (#234): an AUTHORED pose on the
# board is AUTHORITATIVE, and _opening_volume below is the fallback for a board that authors none.
# Same shape as the objectives-vs-painted-zones guard in missions.md. Note the board already
# authors how WIDE it opens -- opening_view_cells rides the LookPreset it names -- so an authored
# start is a second influence over a different axis (where/which way/how far), not a duplicate;
# it simply retires the width knob for that board.
func fit_camera() -> void:
	var board := _board_volume()
	_cover_effects(board)
	var start: CameraPose = game.scenario_manager.current_camera_start
	if start != null:
		_rig.pose(start.aim, start.yaw_degrees, start.distance, board)
		return
	_rig.face_scene_yaw()   # before the fit, which reads the camera's own basis
	_rig.frame(_opening_volume(board), board)


# What the Scenario tab's Capture button stores (#234). Here rather than in the dev tab for the
# same reason _describe_view is: only this scene knows what its own rig fields MEAN.
#
# The LIVE pose, never the _target_* twins -- you are capturing the shot you are looking at, not
# the one the smoothing is heading toward.
func capture_camera_start() -> CameraPose:
	var start := CameraPose.new()
	start.aim = _rig.position
	start.yaw_degrees = _rig.rotation_degrees.y
	start.distance = _camera.position.z
	return start


# The opening shot: the player's own units with opening_view_cells of board around them,
# passed as the SHOT while the board is passed as the bounds — so the game opens on the
# squad and zooming out still reaches the far corner.
#
# With nobody placed yet it opens on the DEPLOYMENT zone (#1766), where the party is about to stand,
# at the zone's own ground (the whole board's height would push the camera back for a cliff that is
# not in the shot) and slid back inside the board's edges. The whole board is the last resort: no
# units and no zone (the sandbox, demo_mode).
func _opening_volume(board: AABB) -> AABB:
	var lo := Vector2.INF
	var hi := -Vector2.INF
	var units_root: Node2D = game.units_root
	for child in units_root.get_children():
		var unit := child as Unit
		if unit == null or unit.get_faction() != Team.Faction.PLAYER:
			continue
		var at := Vector2(unit.movement.cell)
		lo = lo.min(at)
		hi = hi.max(at)
	var ground := Vector2(board.position.y, board.end.y)   # lowest, highest
	var on_zone := is_inf(lo.x)
	if on_zone:
		ground = Vector2(INF, -INF)
		for cell: Vector2i in game.zone_manager.cells_of_kind(ZoneManager.Kind.DEPLOYMENT):
			lo = lo.min(Vector2(cell))
			hi = hi.max(Vector2(cell))
			var surface := BoardSpace.surface_point(cell, game.board_heights).y
			ground = Vector2(minf(ground.x, surface), maxf(ground.y, surface))
		if is_inf(lo.x):
			return board
	# Cells span [x, x+1], so an occupied footprint is one wider than its corner spread.
	var span := maxf(opening_view_cells, maxf(hi.x - lo.x, hi.y - lo.y) + 1.0)
	var center := (lo + hi + Vector2.ONE) * 0.5
	if on_zone:
		center.x = _slid_inside(center.x, span, board.position.x, board.end.x)
		center.y = _slid_inside(center.y, span, board.position.z, board.end.z)
	return AABB(
		Vector3(center.x - span * 0.5, ground.x, center.y - span * 0.5),
		Vector3(span, ground.y - ground.x, span))


# The centre nearest `at` that keeps a shot `span` wide between two edges; the middle when it is wider.
static func _slid_inside(at: float, span: float, from: float, to: float) -> float:
	if to - from <= span:
		return (from + to) * 0.5
	return clampf(at, from + span * 0.5, to - span * 0.5)


# Everything that has to be re-derived when the board's EXTENT moves -- a brush stroke growing or
# shrinking the footprint. One door rather than a call per consumer, because the second consumer is
# what proved it was needed: the dust's cull box is invisible when it is wrong (#656 round 2), so a
# site that remembered the camera and forgot the particles would look entirely correct.
func _board_extent_changed() -> void:
	var board := _board_volume()
	_rig.rebound(board)
	_cover_effects(board)


# Every particle effect's cull box follows the board (#656 round 2; tenants since at #887 and #358). Not
# folded into _board_volume(), which is a QUERY -- three callers read it and only two of them mean
# "the extent just moved". One sweep rather than one call per effect, because the question they are
# all being asked is the same one and a new emitter that forgets to subscribe draws NOTHING, which
# is the failure mode with no symptom.
func _cover_effects(board: AABB) -> void:
	_covered_lift = BoardSpace.lift_offset()
	if _staging_dust != null:
		_staging_dust.cover(board)
	if _arc != null:
		_arc.cover(board)
	if _weather != null:
		_weather.cover(board)
	if _wind != null:
		_wind.cover(board)
	if _dust_motes != null:
		_dust_motes.cover(board)
	_unit_mirror.cover_status(board)


# Dev only (#1689): a picture of the WHOLE board with no UI, for Mission Select's gallery. A sixth
# camera door, declared: it frames the board, and runs only while the menu hides it. The picture
# comes from a second camera in an off-screen viewport on the same world, so the menu never blinks.
const SHOT_SIZE := Vector2i(640, 360)
var _shot_view: SubViewport = null
var _shot_camera: Camera3D = null

func shoot_whole_board() -> Image:
	if DisplayServer.get_name() == "headless":
		return null   # frame_post_draw never resumes there
	var board := _board_volume()
	if board.size == Vector3.ZERO:
		return null
	_rig.frame(board, board)
	var draws := 1
	if _shot_view == null:
		draws = 4   # a new viewport's first frames have no sky light yet
		_shot_view = SubViewport.new()
		_shot_view.size = SHOT_SIZE
		_shot_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(_shot_view)
		_shot_camera = Camera3D.new()
		_shot_view.add_child(_shot_camera)
		_shot_camera.current = true
	_shot_camera.global_transform = _camera.global_transform
	_shot_camera.projection = _camera.projection
	_shot_camera.fov = _camera.fov
	_shot_camera.size = _camera.size
	_shot_camera.near = _camera.near
	_shot_camera.far = _camera.far
	_shot_camera.cull_mask = _camera.cull_mask
	_shot_camera.attributes = _shot_attributes()
	for i in draws:
		_shot_view.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
	return _shot_view.get_texture().get_image()


# The play camera's exposure with no depth of field: its focus band is set for play distance.
func _shot_attributes() -> CameraAttributes:
	var practical := _camera.attributes as CameraAttributesPractical
	if practical == null:
		return _camera.attributes
	var copy: CameraAttributesPractical = practical.duplicate()
	copy.dof_blur_near_enabled = false
	copy.dof_blur_far_enabled = false
	return copy


# The volume the camera must see, derived from the picker's column tops rather than the
# 2D grid rect: _tops is the footprint actually RENDERED, and it already carries per
# column heights for the day the sim grows elevation. Cells span [x, x+1].
func _board_volume() -> AABB:
	if _tops.is_empty():
		return AABB()
	# The bbox itself is BoardPicker's — it derives the same one to bound its walk, and
	# two copies of "how big is this board" is exactly the seam Law #4 forbids (#231).
	var rect := _board_rect
	# max_top is a ROW, half a level tall since #427: read as world units, the box stood twice the
	# board's height and the opening shot aimed above it (#1435).
	return AABB(
		Vector3(rect.position.x, 0.0, rect.position.y),
		Vector3(rect.size.x, float(BoardPicker.max_top(_tops)) * BoardSpace.ROW_HEIGHT, rect.size.y))


# What a bug report needs to know about the angle it was seen from (#240), pushed at
# BugReporter in _ready. Composed here rather than shipped out as a bag of numbers: only this
# scene knows what its own rig fields MEAN, and BugReporter.build_report_text stays pure.
#
# The LIVE yaw and distance, never their _target twins: a screenshot caught where the smoothing
# had reached, not where it was heading.
func _describe_view() -> String:
	# ...and the CAMERA CHANNELS (#602 round 6), because five reports of grey void took a session
	# to decode from pixels alone: a stuck lift, a held drop or a frozen clock is a number here and
	# a diagnosis nowhere else. Live/target pairs where a channel eases, so a report says both
	# where the camera IS and where it is trying to be.
	# ...and WHICH HOLDS ARE LIVE, plus where the frame's bottom edge actually is (#669). The
	# channels above say where the camera IS; without these the report cannot say WHY it is stuck
	# there, and "why is it held" was the question every #602 round opened with. The floor is the
	# pair rather than either half: settled alone hides how far the frame still has to descend,
	# live alone is the reading round 8 proved you must not anchor anything to.
	var cam: CameraController = game.camera_controller
	var trained: Unit = cam.follow_unit if is_instance_valid(cam.follow_unit) else null
	return ("%s -- yaw %.0f deg, zoom %.1f, centred on %s [lift %.1f, drop %.1f->%.1f, dist->%.1f, "
			+ "tscale %.2f, staged %d, flight %s] holds: lock %s, death show %s, following %s | "
			+ "floor %.2f live / %.2f settled | clearance turn %+.0f, hidden %d/%d/%d") % [
		View.keys()[view],
		_rig.rotation_degrees.y,
		_camera.position.z,
		BoardSpace.flat(BoardSpace.cell_of(_rig.position)),
		_rig._lift.y,
		_rig._drop, _rig._target_drop,
		_rig._target_distance,
		Engine.time_scale,
		BoardSpace.staged_cells().size(),
		"yes" if BoardSpace.flight_active() else "no",
		"yes" if cam.playback_locked else "no",
		"yes" if _unit_mirror.death_show_live() else "no",
		trained.get_unit_name() if trained != null else "nobody",
		_rig.frame_floor(CameraRig3D.When.LIVE),
		_rig.frame_floor(CameraRig3D.When.SETTLED),
		# ...and what the battle zoom turned and hid to see the action (#1132): columns/props/units.
		_clearance.turn,
		_clearance.hidden.columns.size(), _clearance.hidden.props.size(),
		_clearance.hidden.units.size(),
	]


# The SEQUENCE the View line above cannot carry (#669), pushed at BugReporter in _ready beside it.
#
# Composed here for the reason the view note is -- only this scene knows what its own rig fields
# MEAN -- but the rendering is the trace's own: it holds the entries, so it is what knows how to
# lay them out, and build_report_text stays pure either way.
func _describe_trace() -> String:
	return _rig.trace.render(Time.get_ticks_msec())


# --- Hosting the 2D game (stage 4c) ---------------------------------------------------

# F4's door (DevController._handle_view_key, which both OS windows reach, #1446): to the flat 2D
# game and back, or with `corner` to the corner debug view and back. Dev-only, and above ModalLock
# (#154), because the key's handler is.
func swap_view(corner: bool) -> void:
	if demo_mode:
		return
	if corner:
		view = View.HD_2D if view == View.CORNER else View.CORNER
	else:
		view = View.HD_2D if view == View.FLAT_2D else View.FLAT_2D
	_apply_hosting()


# All of this is RUNTIME, never authored into Main.tscn: the flat 2D game is a
# shipping target of its own and must open exactly as it always has (#176's
# presentation-effects ruling).
func _apply_hosting() -> void:
	_game_container.visible = true
	match view:
		View.CORNER:
			_setup_corner()
		View.FLAT_2D:
			_setup_flat_2d()
		_:
			_setup_fullscreen()
	_apply_input_ownership()


# WHO owns board input, derived from the view rather than tracked separately.
# In FLAT_2D the 2D game is the whole game again: it derives its own clicks, hovers
# off its own mouse, and owns WASD — so the delegation gate, the injected pointer
# sources and the 3D rig all stand down together. Anywhere else the 3D picker drives.
# Hover and the dev brush are two CONSUMERS of one question ("what cell is the 3D
# pointer over"), so they share a single source rather than each deriving their own.
func _apply_input_ownership() -> void:
	var flat: bool = view == View.FLAT_2D
	game.board_input_delegated = not flat
	if flat:
		game.hover_presenter.pointer_source = Callable()
		game.dev_controller.cell_source = Callable()
		game.dev_controller.vertex_source = Callable()
		_pointer_cell = BoardSpace.NO_CELL
		_overlays.clear(BoardOverlays.Layer.HOVER)
	else:
		var pointer_cell: Callable = func() -> Vector2i: return BoardSpace.flat(_pointer_cell)
		game.hover_presenter.pointer_source = pointer_cell
		game.dev_controller.cell_source = pointer_cell
		# The corner tool's own question (#427 slice 4), a THIRD consumer of the same pick. It gets
		# its own source rather than deriving off the cell one, because the answer changes within a
		# cell and a cell has already thrown that away.
		game.dev_controller.vertex_source = func() -> Vector2i: return _pointer_vertex


# The real hosting: the 2D game covers the window at native scale over a
# transparent viewport, with its board visuals hidden — so what shows through is
# the 3D world with the 2D UI on top, and Controls take physical clicks directly.
func _setup_fullscreen() -> void:
	_game_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_game_container.scale = Vector2.ONE
	_game_view.transparent_bg = true
	_set_board_visible(false)


# The escape hatch: the flat 2D game, full-screen and OPAQUE, board and all. The
# 3D world is still there, simply covered — nothing tears down, so F4 back is free.
func _setup_flat_2d() -> void:
	_game_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_game_container.scale = Vector2.ONE
	_game_view.transparent_bg = false
	_set_board_visible(true)


# The 4b picture-in-picture, kept as a dev debug view: the 2D board renders again,
# shrunk into the corner. The container keeps its native SIZE (GameView keeps full
# resolution under stretch) and only the display shrinks via scale.
func _setup_corner() -> void:
	_game_container.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_game_container.size = _pip_native
	_game_container.scale = Vector2(pip_scale, pip_scale)
	_game_view.transparent_bg = false
	_set_board_visible(true)
	_position_pip()


func _position_pip() -> void:
	if view != View.CORNER:
		return
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	_game_container.position = viewport_size - _pip_native * pip_scale - pip_margin


# The board-visual set, hidden as a unit so the 2D layer reads as pure UI.
# MEASURED (#222): `game.visible = false` is NOT the switch — OverlayManager is a
# plain Node, which breaks CanvasItem visibility propagation to the overlay layers
# (they stayed drawn), while the CanvasLayer UI went dark with it. Hence per-node.
# ZoneOverlay and its highlight are skipped: they are authoring-only, owned by
# set_zone_visibility, and a blanket restore would reveal PATROL zones in play.
func _set_board_visible(shown: bool) -> void:
	game.grid.visible = shown
	game.units_root.visible = shown
	game.cursor_controller.visible = shown
	var overlays: OverlayManager = game.overlay_manager
	for child in overlays.get_children():
		var item := child as CanvasItem
		if item == null or item == overlays.zone_overlay or item == overlays.zone_highlight_overlay:
			continue
		item.visible = shown
	# The two authoring-zone layers are skipped above because OverlayManager computes their
	# visibility from BOTH inputs — a blanket true here would reveal PATROL zones in play, and
	# a blanket false would be re-overridden the next time the Tile Brush tab changed. Telling
	# it whether the 2D draws at all is this host's half; it owns the product (#231).
	overlays.set_board_rendering(shown)


# --- The input bridge (stage 4b) -------------------------------------------------------

# The modal freeze must stop the bridge exactly as it stops engine input delivery:
# ModalLock freezes the game subtree, and a freeze stops callbacks, not method calls
# (#154) — so the bridge checks can_process() itself, and the 3D rig's global Input
# polls are frozen alongside (typing into the report card must not pan the rig).
# demo_mode is the carve-out: the bridge is off there, and the end-of-mission banner
# (a modal inside the HIDDEN container) would otherwise freeze the diorama's camera
# forever — 4a kept the rig alive after the battle ended, and so does demo mode.
func _process(_delta: float) -> void:
	# FLAT_2D hands the camera back too: the rig is invisible behind an opaque 2D
	# viewport, and CameraController's WASD poll is global, so leaving it alive would
	# pan both cameras at once off one keypress.
	var live: bool = (demo_mode or game.can_process()) and view != View.FLAT_2D
	_rig.set_process(live)
	_rig.set_process_unhandled_input(live)
	_tick_pass_clock(_delta)
	_sync_terrain_while_authoring()
	_poll_basin()
	_poll_stage_lift()
	_drive_transition(_delta)
	_sync_staging()
	# Narrower than `live`, and deliberately so: while the AI acts or a menu is up the
	# rig must keep SMOOTHING (the mirror below drives it) while refusing the player.
	# Same predicate that refuses their clicks — one question, one answer. `live` joins it because
	# a rig whose input is off cannot hear a release, so a drag held into a freeze is let go here.
	# ...except under a dev pause (#705), which hands the frozen pass's camera to the dev.
	_rig.manual_input_enabled = live and (demo_mode or not game._board_locked_for_player()
			or Pacing.dev_paused())
	# The ZOOM half rejoined the same gate in #602 round 4 (dev, 2026-08-29: "we control the camera,
	# fully. Their zoom gets overridden, period" -- restoring #520's own Done-when after the
	# 2026-08-26 carve-out left the wheel live under playback). One predicate, both halves: whoever
	# owns where the camera looks owns how far out it sits. The player's only way out of a pass is
	# the skip, which is #545's build.
	_rig.zoom_input_enabled = _rig.manual_input_enabled
	_poll_pointer()
	_sync_brush_bindings()
	_sync_brush_ghost()
	_sync_bracket_tint()
	_mirror_camera()
	_keep_units_bright()
	# The shock's flash rides here rather than inside _drive_transition, which returns early the
	# moment no tear-out is flying -- i.e. for every frame a shock is ever struck on. Cheap when
	# nothing is flashing: _apply_whiteout returns on its first line while the level is 0 and the
	# node has never been built.
	if not BoardSpace.flight_active():
		_push_whiteout()
	_drive_crawl()


# The minimum every unit is kept at (#1758), asked here because this scene alone holds the mood, the weather
# and the camera together. A mirror pushes it; UnitBrightness decides it.
func _keep_units_bright() -> void:
	var environment: Environment = ($WorldEnvironment as WorldEnvironment).environment
	_unit_mirror.light_fill = _brightness.fill(environment, _weather.resting_sky(), _camera.position.z, _weather.grade())
	_unit_mirror.colour_back = UnitBrightness.colour_back(_weather.grade())


# The 3D view follows the action by MIRRORING the 2D camera, which is already the
# authority for where the action is (AIController pans it to each acting squad). No
# second follow seam, and because the 2D camera owns the tween the 3D inherits
# Pacing.AI_SQUAD_PAN exactly — one number, one reader.
#
# playback_locked is the gate, NARROWER than _board_locked_for_player(): the latter also covers
# MENU, and Mission Select opts out of the modal lock, so mirroring there would yank the rig
# to a stale 2D position the moment a menu opened. playback_locked IS the fact "the AI owns
# the 2D camera" — set in the same block as AI_TURN, cleared the moment it returns.
# Re-read every frame, never latched: a turn handoff can re-enter set_playback_locked inside
# the previous turn's stack, so the flag can legitimately flicker for a frame.
#
# Narrower, and since #484 strictly so: the board lock READS this flag, so whenever this gate
# is open _update_pointer's is shut. That is what keeps the two apart, and it has to be
# structural — they write to each other (this READS the 2D camera, _update_pointer WRITES it),
# so a frame running both marches the view to the pan limit on every mouse move. It used to
# rest on game_state carrying AI_TURN for the whole turn, which set_dev_mode falsified.
func _mirror_camera() -> void:
	var cam: CameraController = game.camera_controller
	# WHICH SHOT OWNS THE CAMERA (#672). One solve, one apply site, and every framing decision under
	# playback is a row in ShotDirector's table -- which is the invariant this replaced five
	# hand-ordered edges to buy, and the same one `_apply_position` gives `position`: a new framing
	# rule has nowhere to go except the table, because there is no second line to add code to.
	#
	# The trained subject is read here rather than inside the director because validity is this
	# scene's question: a void plummet ends in die(), and a freed Unit assigned into a typed slot
	# dies on the type-check before any null test can run (#149). The director takes the ID.
	#
	# The death show is read FIRST, since it decides whether an approach may stand in for the follow.
	# Traced ABOVE the gate for the reason the depth below is: the show's flag clears in UnitMirror's
	# own _process, so its END can land after playback has let go, and an edge polled below the return
	# would never see it.
	var show_live: bool = _unit_mirror.death_show_live()
	if show_live != _death_show_seen:
		_death_show_seen = show_live
		_rig.note_event("death show %s" % ("BEGAN" if show_live else "ended"))
	var trained := _shot_subject(cam, show_live)
	var trained_id := trained.get_instance_id() if trained != null else 0
	# The whole table runs ABOVE the early return, because the LOCK IS ITS GATE rather than a row in
	# it: releasing the camera is a shot transition like any other (to NONE), and it is the one that
	# must never be missed.
	var shot_edge := _shots.update(cam.playback_locked, trained_id, cam.shot_cells, cam.framed_span,
			show_live)
	if shot_edge:
		_apply_shot(cam.shot_cells, cam.framed_span, trained)
	# ABOVE the early return, deliberately: how far the ground has been torn out is a fact about the
	# BOARD, not about who owns the camera (#521). The tiles thud back into their sockets INSIDE
	# execute_orders and the lock is put back in the same synchronous stretch, so a poll below the
	# return would never see a frame with the staging cleared and the rig would stay in the sky for
	# ever. The whole stage, never the cell under the camera: the diorama is one thing at one height,
	# and asking per cell would dip the camera every time a pan crossed unstaged ground.
	# ...and it asks where the CAMERA should be, which is the diorama's height at rest and something
	# the transition drives while one is running (#521 slice B). Equal whenever nothing is driving
	# it, so with the battle zoom off, or the flag off, this is bit-for-bit the old poll.
	_rig.lift_to(BoardSpace.camera_lift())
	# ...and when the transition says its drive is a CUT, the eased lift lands NOW (#602 round 7):
	# the flash is at full white for exactly this, and an ease would still be smearing the 40-unit
	# teleport across the fade that reveals it. Idempotent past the first frame -- pinning a channel
	# to the target it is already at moves nothing.
	if BoardSpace.camera_lift_snapped():
		_rig.cut_lift()
	# ...and how far below the board the rig has GOT, published back to playback (#602). ABOVE the
	# gate for the same reason the lift is, and it is the whole point: the climb home finishes after
	# playback lets go, so a poll below the return would freeze on the last value it saw and the
	# exit transition would wait for ever. One of the two facts that travel rig -> playback down this
	# channel; see CameraController.fall_depth for why it has to.
	cam.fall_depth = _rig.drop_depth()
	# ...and the other: whether the rig is still easing toward the shot it was given. A battle-zoom
	# beat waits on it before its hold (#1132 follow-up), so the blow is watched from a camera that has
	# stopped.
	cam.view_arriving = _rig.is_arriving()
	# ABOVE the early return for the same reason, and it is the whole point of the field: the readout
	# has to learn when a pass ENDS, and everything below here stops being polled the moment the lock
	# releases. Mirrored under the return -- where beat_profile sits -- it would hold the last pass's
	# answer and leave every bar on the board up for ever.
	_unit_mirror.cinematic_playback = cam.playback_cinematic
	# THE CLEARANCE'S OFF EDGE (#1132), above the return for the release's reason: whatever the battle
	# zoom turned or hid comes back the frame the lock lets go -- or the beat stops being a battle-zoom
	# beat, or the board takes flight. Below the return it would never see the frame that ends it.
	if not _clearance_live(cam):
		_clearance_on = false
		if _clearance.reset():
			_push_hidden()
	_sync_dev_pause(cam)
	if not cam.playback_locked:
		return
	# The director stands down while the dev holds the camera (#705): every write below is his frame
	# being re-asserted, and the snapshot taken at the pause is what he gets back on resume.
	if Pacing.dev_paused():
		return
	# The 2D camera answers WHERE on the board; the board answers HOW HIGH. It used to keep
	# _rig.position.y, i.e. whatever the opening shot had left there — see _aim_over. Continuous
	# rather than per cell because this is a GLIDING pan: stepping the height at cell boundaries
	# would jolt the whole diorama mid-beat.
	#
	# HELD rather than glided (#520): the 2D camera this mirrors already tweens its own travel, so
	# easing on top of that ease is lag between the action and the frame it is in.
	var flat := BoardSpace.of_pixels(cam.global_position, 0.0)
	var aim := _aim_over(flat.x, flat.z)
	_rig.hold_at(aim)
	# ...and how far the body it is watching sits ABOVE OR BELOW that aim (#602, re-based in round
	# 4). The aim answers where the STAGE is; this channel is what trains the shot's height on the
	# followed body itself -- riding a landing fall all the way down, riding a plummet as far as
	# the follow cap, aiming UP at a subject standing higher than the stage's mean. Handing it the
	# aim's own height is what makes the two channels one shot: camera height = aim - drop = the
	# body's stand height plus the framing lift, whatever either base does.
	_rig.drop_to(_fall_below(cam, aim.y))
	# ...and WHICH PROFILE the beat runs under (#647), mirrored FIRST because all three channels below
	# scale through it. It is what carries COMBAT_ONLY to a rig that has no beat in hand: a plain walk
	# publishes BOARD and the sway, the push-in and the yaw all land at zero strength.
	_rig.beat_profile = cam.beat_profile
	# ...and the 2D camera answers WHERE, while the beat answers FROM WHICH SIDE (#520). Polled
	# beside the position for the same reason it is: this is the one block that already runs every
	# frame under playback. Below the early return deliberately -- the release edge above restores
	# the player's own yaw, and re-aiming after it would undo the return in the same frame.
	# The clearance's turn rides on top (#1132) -- zero unless the side the line picks is blocked.
	_rig.aim_along(cam.directed_line, _clearance.turn)
	# ...and HOW BIG the beat is, the fourth of the same questions (#520 diff 2c). Polled beside the
	# angle rather than edged like the widen below, because it must relax as well as push: a quiet
	# beat publishes 0 and the camera eases back out on its own, with nothing to remember to undo.
	_rig.dolly_to(cam.beat_emphasis)
	# LAST, so every channel the frame wrote is in the settled lens it judges (#1132).
	if _clearance_live(cam):
		_clear_the_shot(cam, trained, shot_edge)


# --- The dev pause (#705) ---------------------------------------------------------------------------

# The pause's two edges, seen once each. Taking the camera snapshots the director's frame; giving it
# back CUTS to that frame -- an ease would have the camera moving as the pass resumes, which #1132
# round 3 forbids -- but only while playback still owns the camera. A pause ended by playback letting
# go (F2, a board swap) has no director to hand back to, so the frame is dropped.
func _sync_dev_pause(cam: CameraController) -> void:
	var paused := Pacing.dev_paused()
	if paused == _dev_pause_seen:
		return
	_dev_pause_seen = paused
	if paused:
		_held_frame = _rig.snapshot_view()
		_rig.note_event("dev pause: took the camera")
	else:
		if cam.playback_locked:
			_rig.return_to_snapshot(_held_frame)
			_rig.note_event("dev pause: back to the director")
		_held_frame = {}
	_refresh_dev_pause_label()


# Scaled seconds since playback claimed the camera, restarted on each claim. On the frame's own delta,
# so it stands still under a dev pause exactly as the pass does -- a key pose's "when" is a moment in
# the FIGHT, not in the dev's session.
func _tick_pass_clock(delta: float) -> void:
	if not game.camera_controller.playback_locked:
		_pass_clock_running = false
		return
	if not _pass_clock_running:
		_pass_clock_running = true
		_pass_time = 0.0
	_pass_time += delta


# N, while paused (#705 slice 2): the camera as the dev has framed it, beside the director's frame the
# pause is holding, stamped with the moment of the fight and what was playing. The screenshot comes a
# frame later, with the PAUSED label out of it -- it is a picture of the framing, not of the tool.
func add_keyframe() -> void:
	if not Pacing.dev_paused():
		return
	var cam: CameraController = game.camera_controller
	var trained := _shot_subject(cam, _unit_mirror.death_show_live())
	var key := _recording.add(_pass_time, ShotDirector.Shot.keys()[_shots.active],
			"" if trained == null else trained.get_unit_name(), _line_names(cam),
			_rig.snapshot_view(), _held_frame)
	if key == null:
		return   # full: the label already says how many there are
	_rig.note_event("dev pause: keyframe K%d" % key.index)
	var readouts := _dev_badge.get_parent() as CanvasLayer
	readouts.visible = false
	key.image = await game.bug_reporter.capture_frame()
	readouts.visible = true
	_refresh_dev_pause_label()


func clear_keyframes() -> void:
	if _recording.is_empty():
		return
	_recording.clear()
	_refresh_dev_pause_label()


func recording() -> CameraRecording:
	return _recording


# The dev-tools Camera page's buttons (#705 slice 3). Jump only while paused: it cuts the camera to the
# pose so the dev can look at it again, and anywhere else the director would take it straight back.
func jump_to_keyframe(index: int) -> bool:
	if not Pacing.dev_paused() or index < 1 or index > _recording.keyframes.size():
		return false
	_rig.return_to_snapshot(_recording.keyframes[index - 1].yours)
	_rig.note_event("dev pause: jumped to K%d" % index)
	return true


func delete_keyframe(index: int) -> void:
	if _recording.remove(index):
		_refresh_dev_pause_label()


# The shot table as the director last solved it, for the Camera page.
func shots() -> ShotDirector:
	return _shots


# The beat's aim line by name, attacker first -- one cell at a time, so the order is the line's own.
func _line_names(cam: CameraController) -> Array[String]:
	var names: Array[String] = []
	for cell in cam.directed_line:
		var cell_line: Array[Vector2i] = [cell]
		for unit in _units_on(cell_line):
			names.append(unit.get_unit_name())
	return names


# --- The shot clearance (#1132) -------------------------------------------------------------------

# The battle zoom only (dev ruling 4): a pass that shows a fight -- #722's published answer -- on a
# beat that plays cinematic, and never while the board is in the air, when the transition owns it.
func _clearance_live(cam: CameraController) -> bool:
	return cam.playback_locked and cam.playback_cinematic \
			and cam.beat_profile == Pacing.Profile.CINEMATIC and not BoardSpace.flight_active()


# One frame of the clearance: a fresh search on every edge, then the cheap hide-only check of the
# angle held.
func _clear_the_shot(cam: CameraController, trained: Unit, shot_edge: bool) -> void:
	# The hold: nothing turns and nothing comes back while the cubes are in the air. ABOVE the edge
	# block, which would renew the close-up's hides on the way in (#1594); the release renews them.
	if _shots.active == ShotDirector.Shot.DEATH_SHOW:
		return
	var line: Array[Vector2i] = cam.directed_line
	var new_line := line != _clearance_line
	if shot_edge or new_line or not _clearance_on:
		_clearance_on = true
		_clearance_line = line.duplicate()
		if _shots.active == ShotDirector.Shot.SPAN:
			_span_walker_id = _walker_id(cam.framed_span)
		if _clearance.renew(new_line):
			_push_hidden()
	if _shots.active == ShotDirector.Shot.WIDE:
		if _clearance.clear_hidden():
			_push_hidden()
		return
	var subjects := _clearance_subjects(cam, trained)
	var extras := _clearance_extras(cam)
	var world := _clearance_world(cam, trained)
	var before := _clearance.turn
	var landing := _landing_aim(cam, trained)
	var lens_of := func(turn: float) -> Vector3:
		return _rig.lens_at(_lens_yaw(line, turn), CameraRig3D.When.SETTLED, landing)
	# THE ANGLE CHANGES ON THE APPROACH AND NOWHERE ELSE (dev, 2026-10-07): only while a playback pan
	# is still carrying the camera to its beat. Once it lands an action is about to play or playing,
	# and a turn then is the mid-blow swing round 3 measured -- so a blocker that arrives later is hidden.
	var can_turn := not is_nan(_rig.directed_yaw(line)) and cam.is_panning()
	if not _clearance.step(world, subjects, extras, lens_of, can_turn):
		return
	if not is_equal_approx(before, _clearance.turn):
		_rig.aim_along(line, _clearance.turn)
		_rig.note_event("clearance: turned %+.0f" % _clearance.turn)
	_push_hidden()


# WHO THE SHOT IS OF: the followed unit -- or, on a battle-zoom beat, the one the camera is TRAVELLING
# to (#1132 follow-up, dev 2026-10-07: "that first camera zoom should just be going to the correct
# spot to watch the hit"). pan_to holds the follow back until its glide lands, so the follow alone
# started the close-up, its zoom and the clearance's angle only once the camera had arrived -- a
# second movement, and it ran into the blow. Standing in for the follow, the approach IS the shot.
#
# Never while a death show is live: DEATH_SHOW stands only while nobody is followed, and an approach
# counting as one would pull the camera out of the pit with the cubes still in the air (#602 round
# 8). Zoom off and Combat-Only walks keep the follow alone (ruling 4).
func _shot_subject(cam: CameraController, show_live: bool) -> Unit:
	if is_instance_valid(cam.follow_unit):
		return cam.follow_unit
	if show_live or not _clearance_live(cam) or not is_instance_valid(cam.pan_subject):
		return null
	return cam.pan_subject


# Where the shot's aim will REST once the running pan lands, its trained drop applied -- so the
# clearance chooses on the approach's first frame, from where the camera is going rather than from
# where it is passing through. INF with no pan running, which hands lens_at the rig's own targets.
func _landing_aim(cam: CameraController, trained: Unit) -> Vector3:
	if not cam.is_panning():
		return Vector3.INF
	var flat := BoardSpace.of_pixels(cam.pan_destination, 0.0)
	var aim := _aim_over(flat.x, flat.z)
	if trained != null:
		aim.y -= _depth_below(trained, cam, aim.y)
	return aim


# The yaw a candidate turn would settle at, or -- for a beat with no line to turn -- the one the
# camera is already heading for.
func _lens_yaw(line: Array[Vector2i], turn: float) -> float:
	var yaw := _rig.directed_yaw(line, turn)
	return _rig.target_yaw() if is_nan(yaw) else yaw


# What the shot is OF: the fight on a close-up, everyone on the stage, the walker.
#
# A close-up watches BOTH ends of its aim line, not only the one it is trained on (round 4): looking
# at the victim alone, the search happily turned end-on and parked the victim in front of the
# attacker, which is a fight hidden behind a unit from the other direction.
func _clearance_subjects(cam: CameraController, trained: Unit) -> Array[ShotClearance.Body]:
	var units: Array[Unit] = []
	match _shots.active:
		ShotDirector.Shot.TRAINED:
			if trained != null:
				units.append(trained)
			for unit in _units_on(cam.directed_line):
				if not units.has(unit):
					units.append(unit)
		ShotDirector.Shot.STAGE:
			units = _units_on(cam.shot_cells)
		ShotDirector.Shot.SPAN:
			var walker := _unit_by_id(_span_walker_id)
			if walker != null:
				units.append(walker)
	var bodies: Array[ShotClearance.Body] = []
	for unit in units:
		var body := _unit_mirror.body_of(unit)
		if body != null:
			bodies.append(body)
	return bodies


# A SPAN also looks at where the walk ENDS, body-high over that ground, since that end is half of
# what the shot was widened to hold.
func _clearance_extras(cam: CameraController) -> Array[ShotClearance.Target]:
	var extras: Array[ShotClearance.Target] = []
	if _shots.active == ShotDirector.Shot.SPAN and cam.framed_span.size() == 2:
		var cell: Vector2i = cam.framed_span[1]
		var at := _board_mirror.surface_point(cell, game.board_heights) \
				+ Vector3.UP * UnitSprite3D.body_middle()
		extras.append(ShotClearance.Target.new(at, cell, 0))
	return extras


func _clearance_world(cam: CameraController, trained: Unit) -> ShotClearance.World:
	var world := ShotClearance.World.new()
	var floor_row := _board_mirror.floor_row_of(game.board_heights)
	world.column_extent = func(cell: Vector2i) -> Vector2:
		return _board_mirror.drawn_column(cell, floor_row)
	world.prop_box = _board_mirror.prop_box
	for child in game.units_root.get_children():
		var unit := child as Unit
		if unit == null or unit.is_queued_for_deletion():
			continue
		var body := _unit_mirror.body_of(unit)
		if body == null:
			continue
		var here: Array = world.bodies_at.get(body.cell, [])
		here.append(body)
		world.bodies_at[body.cell] = here
	# THE ACTION'S OWN: never hidden, and the ground under them never hidden either. The trained
	# subject, whoever stands on the beat's aim line, and on a walk everyone WALKING -- plus everyone
	# on stage when the STAGE is the shot, since they are then what it is of.
	#
	# Every walker, not only the one the span frames (dev, 2026-10-07): once readouts counted, a
	# squadmate walking in front of the framed walker was hidden mid-stride.
	#
	# Not everyone on stage on a CLOSE-UP (round 4): the tear-out keeps the stage published through
	# every beat, so that clause made each bystander the action too, every block came out
	# unclearable and nothing could ever be hidden -- the dev's "battles hiding behind units". A
	# bystander may now be hidden; the ground under it stays protected, so a hidden column never
	# leaves a unit we can still see standing on air.
	var actors: Array[Unit] = []
	if trained != null:
		actors.append(trained)
	actors.append_array(_units_on(cam.directed_line))
	if _shots.active == ShotDirector.Shot.STAGE:
		actors.append_array(_units_on(cam.shot_cells))
	if _shots.active == ShotDirector.Shot.SPAN:
		var walker := _unit_by_id(_span_walker_id)
		if walker != null:
			actors.append(walker)
		for child in game.units_root.get_children():
			var unit := child as Unit
			if unit != null and unit.movement.moving:
				actors.append(unit)
	for unit in actors:
		world.participants[unit.get_instance_id()] = true
		world.protected[UnitMirror.cell_under(unit)] = true
	for unit in _units_on(cam.shot_cells):
		world.protected[UnitMirror.cell_under(unit)] = true
	if _shots.active == ShotDirector.Shot.SPAN and cam.framed_span.size() == 2:
		world.protected[cam.framed_span[1]] = true
	return world


# Push the latch's hidden sets at the two mirrors, and say so in the trace when the counts move.
func _push_hidden() -> void:
	var hidden := _clearance.hidden
	_unit_mirror.camera_hidden = hidden.units.duplicate()
	_board_mirror.set_camera_hidden(hidden.columns, hidden.props, game.grid, game.board_heights,
			_board_mirror.floor_row_of(game.board_heights))
	var counts := Vector3i(hidden.columns.size(), hidden.props.size(), hidden.units.size())
	if counts != _hidden_noted:
		_hidden_noted = counts
		_rig.note_event("clearance: hiding %d cols / %d props / %d units" % [counts.x, counts.y,
				counts.z])


# The units standing on any of these cells -- the ONE answer to "who is on stage" (#1132 lifted it out
# of _solve_stage_height, which asked it inline). Over cell_under, the cell a sprite is drawn over.
func _units_on(cells: Array[Vector2i]) -> Array[Unit]:
	var wanted: Dictionary[Vector2i, bool] = {}
	for cell in cells:
		wanted[cell] = true
	var out: Array[Unit] = []
	if wanted.is_empty():
		return out
	for child in game.units_root.get_children():
		var unit := child as Unit
		if unit != null and wanted.has(UnitMirror.cell_under(unit)):
			out.append(unit)
	return out


# The walker a SPAN frames: whoever stands where the walk starts, or -- if it has already set off --
# whoever is bound for where it ends.
func _walker_id(span: Array[Vector2i]) -> int:
	if span.size() != 2:
		return 0
	for child in game.units_root.get_children():
		var unit := child as Unit
		if unit != null and UnitMirror.cell_under(unit) == span[0]:
			return unit.get_instance_id()
	for child in game.units_root.get_children():
		var unit := child as Unit
		if unit != null and unit.movement.cell == span[1]:
			return unit.get_instance_id()
	return 0


func _unit_by_id(id: int) -> Unit:
	if id == 0:
		return null
	var found := instance_from_id(id)
	return found as Unit if is_instance_valid(found) else null


# The ONE place a distance or a framing is written under playback (#672). Every arm is a row of
# ShotDirector's table, so a new framing rule has nowhere to go but that table -- the same guarantee
# `CameraRig3D._apply_position` gives `position`, and the reason the ungated-mover bug class that
# cost the #602 arc eight rounds is now a thing you would have to go out of your way to write.
#
# EDGE-DRIVEN, never per frame: update() answers false while nothing has moved. Both framings here
# would misbehave under a per-frame apply -- widen_to_fit solves against the camera's live basis, so
# a fit would breathe as the yaw eased, and the stage's height LATCH exists precisely so a body
# thrown mid-fight cannot walk the whole shot down after it (#602 round 3).
func _apply_shot(cells: Array[Vector2i], span: Array[Vector2i], trained: Unit) -> void:
	# Claiming the camera. BEFORE the framing below, or the stash keeps the reset rather than the
	# player's own view. One transition serves every case the dev named (dev, 2026-08-26): a pass
	# claims and releases inside execute_orders, an AI turn holds it across the whole turn, and the
	# post-turn pass (#534) claims it again after that.
	if _shots.previous == ShotDirector.Shot.NONE and _shots.active != ShotDirector.Shot.NONE:
		_rig.stash_view()
		# Square-on for the enemy phase (dev call 2026-08-14), on the EDGE into the turn rather than
		# every frame: idempotent either way today, but the moment orbit is allowed to stay live
		# under an AI turn a per-frame snap would fight the player's own drag.
		_rig.align_to_detent()
		# A fresh pass holds no leftover fall: a held depth belongs to the show that latched it.
		_held_drop = 0.0
	# BEFORE the framing, so the row carries the channels the transition fired AT rather than the
	# ones it produced -- #669's rule, and the half round 8 needed.
	_rig.note_event(_shots.transition_note(
			trained.get_unit_name() if trained != null else "nobody"))

	match _shots.active:
		ShotDirector.Shot.NONE:
			# Handing the camera back: the climb out, the pan home, the player's own distance.
			_rig.restore_view()
		ShotDirector.Shot.DEATH_SHOW:
			# HOLD -- the one framing that writes nothing (#602 round 8, dev: "the camera should
			# never look at where it forms, only the upward directed results of the explosion
			# should be visible"). A subject that died into a void keeps its trained frame until
			# the last cube lands, because a farther camera's frame bottom is DEEPER and dollying
			# out walks that edge down onto the bar assembling under it. The release is not skipped
			# -- it fires as the transition OUT of this shot, once the show clears.
			pass
		ShotDirector.Shot.TRAINED:
			# The close-up the dev asked for: a beat's subject, or a body mid-tumble.
			_rig.set_zoom(Pacing.TRAINED_DISTANCE)
		ShotDirector.Shot.STAGE:
			# One height solve and one framing per published stage (#602 round 4). The executor
			# publishes BEFORE its pan, so the whole approach aims at the stage rather than hugging
			# the ground under the moving centre.
			_rig.set_zoom(_rig.playback_distance)
			_stage_height = _solve_stage_height(cells)
			_rig.widen_to_fit(_shot_volume(cells))
		ShotDirector.Shot.SPAN:
			# Both ends of a walk (#520): the shot opens wide enough to hold where they set off and
			# where they are going.
			_rig.set_zoom(_rig.playback_distance)
			_rig.widen_to_fit(_span_volume(span))
		ShotDirector.Shot.WIDE:
			# The director's own base (#520) -- and since #602 round 4 that is what it IS, rather
			# than a one-time reset the player zooms away from: the wheel is dead under playback.
			_rig.set_zoom(_rig.playback_distance)


func _unhandled_input(event: InputEvent) -> void:
	if demo_mode:
		return
	var key := event as InputEventKey
	# In FLAT_2D the flat game owns its own clicks — picking here would double-act,
	# the mirror image of the bug game.board_input_delegated exists to prevent.
	# The board lock joins it: while an AI turn, a menu or the end banner is up, the
	# click handlers below refuse anyway, so pointing would only paint a bracket over
	# a board nobody can touch. (Mission Select opts OUT of the modal lock, so
	# can_process() does not cover this — measured.)
	if view == View.FLAT_2D or not game.can_process() or game._board_locked_for_player():
		return
	# UI consumed the event before it reached here (the container forwards physical
	# clicks into the 2D game natively). What arrives is board pointing.
	var motion := event as InputEventMouseMotion
	var click := event as InputEventMouseButton
	# The pointer moves BEFORE anything else consumes the event. DevController.cell_source
	# reads _pointer_cell, so a brush routed ahead of this would paint the cell the cursor
	# just LEFT — one cell of lag, smeared down the whole stroke.
	if motion != null:
		if _rig.is_orbiting():   # a drag is camera work, not pointing
			return
		_update_pointer(motion.position)
	elif click != null and click.pressed:
		_update_pointer(click.position)  # a click is also a point — robust when no motion preceded it
	# Armed, the brush owns the mouse outright — the same precedence game.gd gives it above
	# its own board handlers, so RMB erases here instead of cancelling. BOTH button edges go
	# through: paint and erase are hold-to-drag, and forwarding presses only would strand the
	# drag flag TRUE and paint for ever.
	if (motion != null or click != null) and game.dev_controller.brush_armed():
		if _handle_brush_zoom(click):
			return
		game.dev_controller.handle_tile_brush(event)
		return
	if motion != null:
		return
	if key != null and key.pressed and key.keycode == KEY_SPACE:
		_handle_space()
		return
	if click == null:
		return
	if click.button_index == MOUSE_BUTTON_RIGHT:
		_handle_cancel_button(click)
		return
	if click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		_click_pointer_cell(click.shift_pressed)


# Ctrl+wheel zooms while the elevation brush owns the plain wheel (#285). The rig cannot answer
# this one itself: _sync_brush_bindings has stood its wheel down for the duration, because it is a
# CHILD of this node and sees _unhandled_input FIRST — consuming the event up here lands after the
# zoom has already happened (measured, and it is why the obvious fix is not the one that shipped).
# Returns true when the notch was spent here.
func _handle_brush_zoom(click: InputEventMouseButton) -> bool:
	if click == null or not click.pressed or not click.ctrl_pressed:
		return false
	if not game.dev_controller.elevation_brush_live():
		return false
	if click.button_index == MOUSE_BUTTON_WHEEL_UP:
		_rig.zoom_by(-1)
	elif click.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		_rig.zoom_by(1)
	else:
		return false
	return true


# Cancel fires on PRESS — the meaning right-click carries everywhere else in the game —
# UNLESS right-click is also the orbit button, in which case it has to wait for the
# release to know whether the gesture was a click or a drag. Branching here rather than
# hard-coding either means orbit_button is a real inspector knob: flip it and both
# behaviours follow.
func _handle_cancel_button(click: InputEventMouseButton) -> void:
	if _rig.orbit_button != MOUSE_BUTTON_RIGHT:
		if click.pressed:
			_cancel()
		return
	if not click.pressed and _rig.last_gesture_was_click():
		_cancel()


# The pointer POLLS the mouse as well as riding motion events — the 2D ghost's lesson, found
# in play again here (#231). While the Dev Tools OS window holds focus the game window receives
# no motion events at all, so an event-only pointer sits STALE until a click refocuses: no tile
# highlight, no brush ghost, until you click the window twice. DevController's ghost already
# polls for exactly this and its comment says so; the 3D pointer had re-derived the event-only
# version and brought the bug back with it.
#
# The event path in _unhandled_input STAYS — it has to run before the brush routing inside the
# same frame, or a drag paints the cell the cursor just left. So this is a FALLBACK, not a
# second authority, and the cursor-moved check is what keeps it one: an unconditional poll
# re-answers the pointer every frame from a source the event path may legitimately disagree
# with, which reds test_pointing_snaps_the_hidden_camera_to_the_hovered_cell and
# test_the_3d_camera_follows_the_ai_camera the moment it is written that way (measured).
# 2D has no such tension because DevController._mouse_cell() reads the mouse LIVE and caches
# nothing; the 3D pointer is a cache, so it needs the guard.
func _poll_pointer() -> void:
	if demo_mode or view == View.FLAT_2D:
		return
	if not game.can_process() or game._board_locked_for_player():
		return
	if _rig.is_orbiting():   # a drag is camera work, not pointing — same rule the events use
		return
	var mouse: Vector2 = get_viewport().get_mouse_position()
	var camera_now := _camera.global_transform
	if mouse == _last_polled_mouse and camera_now == _last_polled_camera:
		return
	_last_polled_mouse = mouse
	_last_polled_camera = camera_now
	_update_pointer(mouse)


# The hover bracket goes RED over anything the 2D calls invalid (#245, asked for in play after the
# groundless-state forbid started refusing paints SILENTLY). It MIRRORS CursorController's state
# rather than deciding for itself: the 2D already answers "is the thing under the pointer valid"
# — in dev mode, unwalkable or occupied — and a groundless cell is unwalkable, which is exactly the
# refusal that prompted this. Re-deriving it here would be a second answer free to disagree with
# the cursor sitting right next to it, which is the #232 shape.
func _sync_bracket_tint() -> void:
	if demo_mode:
		return
	var invalid: bool = game.cursor_controller.state == CursorController.CursorState.INVALID
	var restore: Color = _overlays.authored_color(BoardOverlays.Layer.HOVER)
	var color: Color = _overlays.invalid_bracket_color if invalid else restore
	_overlays.set_layer_modulate(BoardOverlays.Layer.HOVER, color)   # skip-if-equal inside


# The 3D half of the brush preview. POLLED off the brush's own intent, never hooked at the
# paint site — the mirror stack's zero-hooks doctrine, and the same call PR 1 made for terrain.
# The 2D ghost keeps running underneath as the tile source; it simply draws under a hidden board
# here, which is why this asks brush_ghost() and not that layer's `.visible`. Since #285 that
# answer is per MODE, so an ELEVATION preview — a block at the level the wheel is set to — comes
# through the same call rather than needing a second one.
func _sync_brush_ghost() -> void:
	if demo_mode or view == View.FLAT_2D:
		_board_mirror.hide_brush_ghost()   # the flat view has the 2D ghost for this
		return
	var ghost: BrushGhost = game.dev_controller.brush_ghost()
	if ghost == null:
		_board_mirror.hide_brush_ghost()
		return
	_board_mirror.show_brush_ghost(ghost)


# The brush erases on RIGHT, so orbit steps aside to MIDDLE while it is armed — 2D and 3D keep
# identical bindings (dev ruling), and 2D's brush already owns RMB. The BINDING is declarative
# every frame, and no edge-detection is needed for it: the rig's setter early-outs on an unchanged
# write and releases a live drag on a real one, which is exactly why that setter exists. The four
# last-drawn fields that used to sit here belonged to the top-bar help line, which #816 deleted --
# they existed to keep a 140-character string off the per-frame path, and with no string to build
# there is nothing left to debounce.
func _sync_brush_bindings() -> void:
	if demo_mode:
		return   # no 2D game to ask
	var armed: bool = game.dev_controller.brush_armed()
	# The elevation brush paints at the WHEEL's level (#260), so the camera gives the wheel up for
	# as long as that mode is live — scoped to it, because the other three paint modes never read
	# the wheel and would be losing zoom for nothing. Ctrl+wheel is where zoom goes meanwhile.
	var wheel_is_level: bool = game.dev_controller.elevation_brush_live()
	_rig.orbit_button = MOUSE_BUTTON_MIDDLE if armed else _orbit_button_default
	_rig.wheel_zoom_enabled = not wheel_is_level


# WHICH CHECKOUT is on screen (#295) — several agents move the dev's working tree, so the build he
# is playing is a fact worth reading rather than remembering. It was a LABEL OF ITS OWN rather than a
# field of the top-bar help line, and #816 deleting that line is what a separate label bought: this
# survived it untouched. Set once — describe() names the checkout this build was LOADED from,
# and re-reading per frame would answer about the tree instead, which is a different question.
#
# This UI CanvasLayer sits above the 2D game's container in all three hosting views, so the
# readout survives F4 into FLAT_2D (#292 parity). Hidden, not blanked, outside a dev build.
func _show_checkout() -> void:
	var stamp := Checkout.describe()
	_checkout.visible = stamp != ""
	_checkout.text = stamp
	_fit_readout_plate()


# IS DEV MODE ON — the badge is PRESENT or it is not, so there is no off-state to misread. Reads
# the INTENT off game.dev_mode_changed, never game_state == DEV_MODE: that one is derived and
# drops out the moment any other mode is entered, so a badge on it would blink off mid-click.
#
# A label of its own for _show_checkout's reason, and it outlived the help line the same way: this
# CanvasLayer draws above the 2D game's container in every hosting view, so one node covers HD_2D
# and FLAT_2D alike (#292).
func _show_dev_badge(active: bool) -> void:
	_dev_badge.visible = active
	_fit_readout_plate()


# The dev pause's readout (#705), one row under the badge and in its style -- a duplicate of it, so
# the two cannot drift apart. Built in code rather than authored into Battle3D.tscn beside them,
# because its text says which keys work, and that belongs with the code that binds them.
const DEV_PAUSE_TEXT := "⏸ PAUSED · P resume · N key pose · Shift+N clear"
const DEV_PAUSE_COLOR := Color(1.0, 0.8, 0.3, 1.0)

func _build_dev_pause_label() -> void:
	_dev_pause_label = _dev_badge.duplicate() as Label
	_dev_pause_label.name = "DevPause"
	_dev_pause_label.position.y += _dev_badge.size.y
	_dev_pause_label.add_theme_color_override(&"font_color", DEV_PAUSE_COLOR)
	_dev_pause_label.text = DEV_PAUSE_TEXT
	_dev_pause_label.visible = false
	_dev_badge.get_parent().add_child(_dev_pause_label)


# What the label says and whether it shows: up while paused, with the key poses counted once there
# are any. The one writer of it, so the pause's edges and N cannot disagree about it.
func _refresh_dev_pause_label() -> void:
	var count := _recording.keyframes.size()
	var text := DEV_PAUSE_TEXT
	if count > 0:
		text += " · %d/%d recorded" % [count, CameraRecording.MAX_KEYFRAMES]
	_dev_pause_label.text = text
	_dev_pause_label.visible = Pacing.dev_paused()
	_fit_readout_plate()


func dev_pause_label() -> Label:
	return _dev_pause_label


# The plate is fitted to the TEXT, not to the labels (#498). Each label is authored 900px wide, which
# means their rects say nothing about where the words end -- a plate sized to them would be a bar
# across most of the screen. So the width comes from the font measuring each live string, and the
# height from the authored rows, which is what keeps their spacing. Hidden when nothing is showing,
# since an empty plate is a smudge in the corner.
#
# Called from both writers rather than polled: either can change what is on screen (the checkout
# hides outside a dev build, the badge toggles with dev mode), and a plate sized on a stale set is
# the artifact this is fixing.
func _fit_readout_plate() -> void:
	var bounds := Rect2()
	var found := false
	for label: Label in [_checkout, _dev_badge, _dev_pause_label]:
		if not label.visible or label.text.is_empty():
			continue
		var font := label.get_theme_font(&"font")
		var width: float = font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
				label.get_theme_font_size(&"font_size")).x
		var line := Rect2(label.position, Vector2(width, label.size.y))
		bounds = line if not found else bounds.merge(line)
		found = true
	_plate.visible = found
	if not found:
		return
	_plate.position = bounds.position - READOUT_PLATE_PAD
	_plate.size = bounds.size + READOUT_PLATE_PAD * 2.0


# Writes THROUGH to the stylebox rather than storing and hoping: a knob whose value is only read
# where the plate is built moves nothing until the next rebuild. Guarded because an @export setter
# runs at instantiation, before @onready assigns the node -- _ready re-applies it for that case.
func _set_readout_plate_alpha(value: float) -> void:
	readout_plate_alpha = value
	if _plate == null:
		return
	var box := _plate.get_theme_stylebox(&"panel") as StyleBoxFlat
	if box != null:
		box.bg_color.a = value


# SPACE means two things, and dev mode wins — exactly how game.gd's own SPACE arm resolves
# it (#231). The 3D view is not a reason for a key to mean something different than it does
# in the flat one. The spawn half is DevController's since #1446 (so the dev window reaches it, off
# the same cell_source this host feeds), and this arm only stands the recentre down for it.
# SPACE spawns only while the SPAWN PAGE is showing (dev, 2026-08-23) — it was gated on DEV_MODE
# alone, so pressing space while brushing spawned a unit. spawn_armed() is the one answer.
func _handle_space() -> void:
	if game.dev_controller.spawn_armed():
		return   # armed, SPACE is the dev layer's spawn (DevController.handle_dev_key, #1446)
	_center_on_pointer()


# SPACE recentres the diorama on whatever the pointer is over — the 3D answer to the 2D
# camera's centre-on-mouse, which the delegation gate makes unreachable in this host.
# Kept here so game.gd's one bool stays the arc's only edit to its input path.
func _center_on_pointer() -> void:
	if _pointer_cell == BoardSpace.NO_CELL:
		return
	_center_rig_on(BoardSpace.flat(_pointer_cell))


# THE recentre, and the one answer to "put the rig over this cell": SPACE above, and everything that
# arrives as game.view_focus_requested -- #471's return to the acting unit, the doors that open a ring
# beside its unit (a queue row, the squad cycle, a queued move), an objectives row. A GLIDE since #520 --
# all of it is board play, which is exactly the scope the dev put the never-teleport rule at
# (2026-08-27: "that only applies while we're on the map"). It snapped until then because the rig smoothed yaw and
# distance but not position; now it smooths all three.
#
# The HEIGHT comes from the cell, and that is the whole of the fix the dev's Level_1 report forced
# (2026-08-23). surface_point is the cell-shaped door onto the same surface plane _aim_over
# evaluates continuously — one authority, two entry points BoardSpace already ships (#273 / #259),
# and it is the seam UnitMirror places the sprite with, so the camera looks where the unit IS.
#
# BoardSpace.surface_point, NEVER BoardMirror's: the mirror's twin adds the STAGED offset, and the
# rig already lifts through its own lift channel, so the mirror's point would lift it twice while the
# board is torn out. That cannot arise here anyway: every caller is refused while playback owns the
# board (SPACE by _unhandled_input's lock check, an order commit or a queued move by there being no
# pass running to make one during, a queue row, the squad cycle and an objectives-panel row by asking
# the lock themselves -- that last panel stays up through the pass, #955 part 3), and playback is the
# only thing that stages anything.
func _center_rig_on(cell: Vector2i) -> void:
	_rig.glide_to(BoardSpace.surface_point(cell, game.board_heights))


# THE aim point for a continuous world x/z — the AI pan's twin of _center_rig_on, which has a cell.
#
# Read this against CameraRig3D._aim_at, which lifts the OPENING shot to the top of the whole board
# volume so the pitch looks down at the surface rather than through it. That is right for FRAMING a
# board and wrong for LOOKING AT something standing on one, and until 2026-08-23 nothing ever
# re-derived it: every recentre kept _rig.position.y, so on Level_1 (columns to level 4, and an
# authored start that froze aim.y = 5) the camera aimed four cells into the air above whatever it
# had been pointed at. Invisible on a flat board, which is why Prolog never showed it.
func _aim_over(x: float, z: float) -> Vector3:
	# WHILE A FIGHT IS ON STAGE THE HEIGHT IS THE STAGE'S, NOT THE GROUND'S (2026-08-29, found in
	# play). The lift channel has always said this -- "the whole stage, never the cell under the
	# camera" -- and round 3 applied it to the aim. Round 4 moved the read to the PUBLISHED stage,
	# cam.shot_cells, which the executor sets before its pan: gated on BoardSpace._staged (filled
	# only at stage()) the approach still hugged the terrain under the moving centre, scaling a
	# cliff face on the way in and whiting out against it. The lift the fighters are framed with is
	# added HERE, over a raw solved mean, so the fall channel can reason about the same base.
	var cam: CameraController = game.camera_controller
	if not cam.shot_cells.is_empty():
		return Vector3(x, _stage_height + Pacing.STAGE_AIM_LIFT * BoardSpace.CELL_SIZE, z)
	var cell := Vector2i(floori(x), floori(z))
	return Vector3(x, BoardSpace.surface_height_at(cell, x, z, game.board_heights), z)


# The one height the diorama sits at: the RAW mean of the ground under the UNITS ON STAGE -- the
# framing lift goes on in _aim_over (dev, 2026-08-29: *"the units need to be at the center"*).
#
# It was the mean of every STAGED CELL for one round and that is wrong in a specific way.
# BeatSheet._gather_cells puts the whole KNOCKBACK PATH on stage -- correct for the ground, since a
# shoved body has to land on something -- so a shove off a pillar tears out the pillar top AND every
# plain cell the body flew across, and averaging that ground drags the shot down between them. The
# camera ended up staring at the pillar's wall with the fight above the frame, and the further a body
# was thrown the worse it got. What the shot is about is where the PEOPLE are.
#
# SOLVED ONCE PER PUBLISH, at the _mirror_camera edge (dev's pick: *stage height held, dip for a
# fall* -- the latch law cost two surviving mutants in round 3, and the round-4 trained shot is
# what made the dip half real). What the latch buys: bodies get THROWN during a pass, and a live
# re-solve would find them standing on whatever ground they landed on and walk the whole diorama's
# shot down after them, mid-fight. The trained shot follows its OWN subject through exactly that --
# the latch keeps everyone else's throw from dragging the establishing base along.
#
# Reads the GROUND under each unit rather than their stand height because the stage's height is a
# property of the ground, not of who happens to be standing on it -- and at the publish edge nothing
# is falling yet, so no case can tell the two apart. Kept for what it MEANS.
#
# The FALLBACK is the staged ground itself, for a pass whose stage nobody is standing on -- a
# cell-effect deposit, or a body freed between the resolve and this frame. Non-empty cells are the
# caller's contract (the edge only solves a published stage).
func _solve_stage_height(cells: Array[Vector2i]) -> float:
	var heights: BoardHeights = game.board_heights
	var total := 0.0
	var counted := 0
	for unit in _units_on(cells):
		total += BoardSpace.surface_point(UnitMirror.cell_under(unit), heights).y
		counted += 1
	if counted == 0:
		for cell in cells:
			total += BoardSpace.surface_point(cell, heights).y
		counted = cells.size()
	return total / float(counted)


# ...and the vertical half the aim above cannot answer (#602, re-based in round 4): how far above
# or below the aim to take the shot so it is TRAINED on the body the camera is following -- riding
# a landing fall all the way to the ground, riding a void plummet as far as the follow cap and no
# further, aiming up at a subject standing higher than the stage's mean. In world units, signed.
#
# The fall is UnitMirror.fall_depth's own, never re-derived -- that node places the sprite from
# the same arithmetic, so the shot and the body cannot end up at different heights, and a second
# spelling of exactly this fall is what #472 was filed for. Negative depth (a body in the air over
# a hole, holding its lip's height) rides the shot UP the same way, uncapped: only the descent has
# a follow limit, because only a death fall has no end to ride to.
#
# HANDED THE AIM'S OWN HEIGHT, this frame's, because the depth is a difference of the two bases the
# shot is actually built from: camera height = aim - drop, so drop = aim - (body + lift) makes the
# camera sit at the body plus the framing lift EXACTLY, whatever either base does. The round-2
# spelling measured the fall from the surface under the unit instead -- its own base -- which
# agreed with the aim's base only on flat ground; on a fight staged above the pit the two differed
# by the whole cliff, and the burst it anchored was never on screen (the pillar board, found in
# play). A base-step under the unstaged aim eases through this channel as a transient rather than
# cancelling exactly; the staged aim -- every showpiece -- is flat, so the ride there is exact.
#
# The follow cap is the body's own surface minus the knob: only a plummet descends below its
# surface, so a landing fall never meets it and rides free, which is the round-4 ruling ("a close
# up of that unit's tumble, all the way through").
#
# The guard is is_instance_valid BEFORE the typed read (#149): a void plummet ends in die(), and a
# freed Unit assigned into a typed slot dies on the type-check before any null test can run. A
# freed body hands the answer to the death show's hold.
func _fall_below(cam: CameraController, aim_y: float) -> float:
	if not is_instance_valid(cam.follow_unit):
		return _death_show_depth()
	var depth := _depth_below(cam.follow_unit, cam, aim_y)
	_held_drop = depth
	return depth


# The arithmetic alone, with no hold written (#1132 follow-up): the shot clearance asks it of where a
# pan will LAND, before that body is followed, and a second spelling of it is how the two would part.
func _depth_below(watched: Unit, cam: CameraController, aim_y: float) -> float:
	var heights: BoardHeights = game.board_heights
	var surface := BoardSpace.surface_point(UnitMirror.cell_under(watched), heights).y
	var fall := minf(UnitMirror.fall_depth(watched, heights),
			Pacing.CLIFF_FOLLOW_MAX * BoardSpace.CELL_SIZE)
	var lift := Pacing.STAGE_AIM_LIFT * BoardSpace.CELL_SIZE \
			if not cam.shot_cells.is_empty() else 0.0
	return aim_y - (surface - fall + lift)


# What the fall channel answers once its body is gone (#602 round 4): a void death frees the unit
# mid-shot, and the camera used to start climbing the same frame the burst fired -- racing, and at
# any recover rate beating, the very show the hold at the bottom exists for. So the shot HOLDS the
# last depth the body published for as long as the burst's cubes are in the air, and only then
# hands the channel its zero. The claim edge and drop_stashed_view (the board-swap door) both
# zero the held value, so neither a new pass nor a new board inherits a dead show's pit.
func _death_show_depth() -> float:
	if _unit_mirror.death_show_live():
		return _held_drop
	_held_drop = 0.0
	return 0.0


# Where the bottom of the shot is, in world y -- the anchor a void death's burst erupts from,
# handed to UnitMirror as a callable (#602 round 4). The frame's own bottom edge is the rig's to
# answer, so this is the frame the player is watching, not a re-derivation of where it ought to be.
#
# BELOW THE EDGE, not below the centre (#602 round 6, dev: "it needs to form off screen, and
# explode upwards into view"). Round 4 anchored one and a half cells under the frame's CENTRE,
# which at this game's narrow fov is inside the frame -- the burst's staggered march visibly
# assembled a full health grid on screen before a cube launched. The margin keeps the assembling
# grid under the edge; the death burst's own launch power carries the cubes up into view.
#
# ...and below the SETTLED edge, not the live one (#602 round 8): a body can die while the drop is
# still easing toward its held depth, and an anchor measured off the live frame leaves the frame
# still descending onto it. SETTLED composes from the rig's TARGETS -- the deepest this frame can
# get -- see CameraRig3D.frame_floor and the When enum above it.
#
# The offset is a CONST, not a knob, on WHITEOUT_SAFE_PEAK's reasoning: every other feel value in
# this arc is tunable, but a slider that could push the death show out of shot -- or back INTO the
# frame to assemble -- would quietly repeal the invariant this round exists to keep (dev,
# 2026-08-29: "I'll *always* want the death cubes in shot").
const PLUMMET_BURST_UNDER := 0.5

func _shot_floor() -> float:
	return _rig.frame_floor(CameraRig3D.When.SETTLED) - PLUMMET_BURST_UNDER * BoardSpace.CELL_SIZE


# The box a framed span (#520) must fit inside: the two cells' own surface points, through the same
# seam UnitMirror stands a sprite with, so a walk that climbs is framed on the height it really
# ends at. The rig grows it by its own fit margin -- only this scene knows the cells, only the rig
# knows fov, aspect and pitch (Law #4: pass, don't look up).
func _span_volume(span: Array[Vector2i]) -> AABB:
	var heights: BoardHeights = game.board_heights
	return AABB(BoardSpace.surface_point(span[0], heights), Vector3.ZERO) \
			.expand(BoardSpace.surface_point(span[1], heights))


# ...and the whole STAGE's box (#602 round 4), for the WIDE shot: every staged cell's surface
# point, not two corners -- a stage is not a span, and the tallest ground in the middle of one is
# exactly what a corner pair misses. Small by nature (a fight's cells), so the loop is nothing.
func _shot_volume(cells: Array[Vector2i]) -> AABB:
	var heights: BoardHeights = game.board_heights
	var box := AABB(BoardSpace.surface_point(cells[0], heights), Vector3.ZERO)
	for cell in cells:
		box = box.expand(BoardSpace.surface_point(cell, heights))
	return box


func _update_pointer(screen_pos: Vector2) -> void:
	var cell := _pick(screen_pos)
	# The VERTEX is answered ABOVE the early-out, and that placement is the whole of #471's law
	# applied here: an early-out is a copy of the render key on the INPUT side, so a poll has to
	# compare every input its answer depends on. The corner tool's answer changes halfway ACROSS a
	# cell, so the cell compare below would pin the marker to whichever corner it first landed on.
	# Everything under it is genuinely cell-keyed and stays there.
	_pointer_vertex = _vertex_under(screen_pos, cell)
	if cell == _pointer_cell:
		return
	_pointer_cell = cell
	if cell == BoardSpace.NO_CELL:
		_overlays.clear(BoardOverlays.Layer.HOVER)
		return
	_overlays.set_cells(BoardOverlays.Layer.HOVER, [cell])
	# The hidden 2D camera still has one live consumer: the hover card parks itself
	# by mapping a WORLD position through the 2D canvas transform, so the camera has
	# to be showing the hovered cell or the card parks against a stale view. Skipped
	# while the board is locked — an AI turn owns the camera (pan_to/follow).
	if not game._board_locked_for_player():
		game.camera_controller.snap_to_position(GridUtils.cell_world(game.grid, BoardSpace.flat(cell)))


# game._on_left_click / _on_right_click ARE the dispatchers — game.gd's own
# _unhandled_input just derives a cell and calls them, and every test in the repo
# drives them this way (tests/README.md). Delivering the picked cell directly is
# both simpler and exact: no viewport-mouse round trip to get wrong.
func _click_pointer_cell(shift_held := false) -> void:
	if _pointer_cell == BoardSpace.NO_CELL:
		return
	# The game refuses clicks while the board is locked (AI turn / mission over /
	# menu — game.gd's one predicate; read it, don't re-derive it). Calling the
	# dispatcher directly bypasses game.gd's own copy of this gate, so it moves here
	# rather than disappearing. It also covers the MENU case the can_process() gate
	# cannot: Mission Select opts OUT of the modal lock, so the game is unfrozen.
	if game._board_locked_for_player():
		return
	game._on_left_click(BoardSpace.flat(_pointer_cell), shift_held)


# Which unit the pointer resolves to, for UnitMirror's health readout (#229). Deliberately the
# SAME expression HoverPresenter._process runs — the 2D stays the one authority on what the
# pointer is over, and any other way of asking (nearest sprite, a 3D ray against units) would be
# a second answer free to disagree with the one a CLICK uses. Note it reads through
# unit_at_pointer, so it answers at the PROJECTED cell, which is what the readout anchors to.
#
# Wired in _ready rather than in _apply_hosting: it holds in FLAT_2D too, where last_hovered_cell
# comes off the 2D mouse instead of the 3D pick. Nothing renders the diorama there, so the bar is
# simply unseen rather than needing a branch.
func _hovered_unit() -> Unit:
	var presenter: HoverPresenter = game.hover_presenter
	var hovered: Unit = game.unit_at_pointer(presenter.last_hovered_cell)
	return hovered


# Who the health bars' end-of-turn effect pass is about (#534). A separate question from the previewed
# plan (game.previewed_plan) because that phase has none -- read off the rows it is walking
# (OrderExecutor.effect_pass_hits).
func _effect_pass_subjects() -> Dictionary[int, bool]:
	var subjects: Dictionary[int, bool] = {}
	for hit: TileHitAction in game.order_executor.effect_pass_hits:
		if is_instance_valid(hit.actor):
			subjects[hit.actor.get_instance_id()] = true
	return subjects


# What the end of the active side's turn will do, for the health bars (#1428). While that pass plays,
# the list it is walking, HELD: re-asked live once a burn lands, a unit still in the fire would show a
# second burn -- #354's rule, one phase along. Otherwise the side's forecast with the previewed plan
# played (TurnBoundary.forecast): the plan's rows for whom it speaks for, the live board's for the rest.
func _end_of_turn_forecast() -> Array[TileHitAction]:
	var running: Array[TileHitAction] = game.order_executor.effect_pass_hits
	if not running.is_empty():
		return running
	var turns: TurnManager = game.turn_manager
	return TurnBoundary.forecast(game._all_units(), game.terrain_states, game.gas_field,
			game.scenario_manager.current_weather, turns.active_faction(), game.previewed_plan())


func _cancel() -> void:
	if game._board_locked_for_player():
		return
	# Mirrors game.gd's own RMB arm: cancel is position-blind, and DEV_MODE keeps
	# right-click for the tile brush.
	if game.game_state != game.GameState.DEV_MODE:
		game._on_right_click()


# ONE pick, whichever question is live (#582). The brush's aim-at-height mode replaces the geometry
# walk here rather than beside it, so cell_source, pointer_source and _vertex_under keep reading the
# single _pointer_cell below -- hover, the ghost, paint, erase and the corner tool cannot come to
# different conclusions about where the mouse is, which is the whole reason this funnel exists.
func _pick(screen_pos: Vector2) -> Vector3i:
	var row: int = game.dev_controller.brush_pick_row()
	if row != BoardPicker.NO_COLUMN:
		return BoardPicker.pick_at_height(_camera, screen_pos, row, _paint_plane())
	return BoardPicker.pick_at(_camera, screen_pos, _tops, _paint_plane())


# Which grid vertex a pick is nearest (#427 slice 4). The picker answers a CELL, so the sub-cell half
# is recovered by dropping the same ray onto that cell's top plane and reading where it lands.
#
# APPROXIMATE on sloped ground and deliberately so: the plane is the cell's top face, which for a
# ramp is its high edge rather than its actual surface, so a grazing view can pull the reading toward
# the uphill corner by a fraction of a cell. It is exact on flat ground — which is what a hill is
# built out of — the marker shows the answer before any click commits it, and the alternative is a
# per-form ray/triangle intersection in the hot pointer path for a dev tool.
func _vertex_under(screen_pos: Vector2, cell: Vector3i) -> Vector2i:
	if cell == BoardSpace.NO_CELL:
		return _pointer_vertex
	var column := BoardSpace.flat(cell)
	var origin := _camera.project_ray_origin(screen_pos)
	var dir := _camera.project_ray_normal(screen_pos)
	if is_zero_approx(dir.y):
		return _pointer_vertex   # looking along the surface: no crossing to read
	var hit := origin + dir * ((BoardSpace.surface_y(cell.y) - origin.y) / dir.y)
	return Terrain.vertex_near(column,
			hit.x / BoardSpace.CELL_SIZE - float(column.x),
			hit.z / BoardSpace.CELL_SIZE - float(column.y))


# Where a click still lands with no block under it (#231): the painted board plus the
# authoring apron, so an erased cell stays clickable and painting can still grow the
# board outward the way the 2D view allows.
func _paint_plane() -> Rect2i:
	return _board_rect.grow(paint_apron_cells)


# How far along a ray the ground is, INF where it meets none: the rig's ground probe (#1280). The
# board's own pick, with the pan limit as its floor plane, so the probe answers anywhere the aim may
# legally be -- past the stage edge it lands on the ground level a missing column already stands for.
#
# WHILE A FIGHT IS ON STAGE THE GROUND IS THE STAGE (#1375): only the staged columns, a lift up, with
# the floor plane at the stage's own level beside them. Asked of the board, a dev-paused wheel notch
# looked straight through the diorama and seated the pivot on the board forty cells under it.
func _ground_depth(origin: Vector3, direction: Vector3) -> float:
	if direction.y >= 0.0:
		return INF
	var bound := _rig.pan_limit
	var plane := Rect2i(Vector2i(bound.position.floor()), Vector2i(bound.size.ceil())) \
			if bound.has_area() else _paint_plane()
	var tops := _tops
	var lift := Vector3.ZERO
	if BoardSpace.staging_active():
		lift = BoardSpace.stage_offset()
		var staged: Dictionary[Vector2i, int] = {}
		for column in BoardSpace.staged_cells():
			if _tops.has(column):
				staged[column] = _tops[column]
		tops = staged
	var cell := BoardPicker.pick_cell(origin - lift, direction, tops, plane)
	if cell == BoardSpace.NO_CELL:
		return INF
	return (BoardSpace.surface_y(cell.y) + lift.y - origin.y) / direction.y


# What a landed blow is worth (#520 diff 2b jolt, 2c freeze). The mirror observes the instant and
# names its KIND; the amplitudes and the freeze length are Pacing's, and choosing between them is
# this node's, because the rig owns one of the two consequences and the world owns the other.
#
# GATED ON PLAYBACK OWNING THE CAMERA, and the freeze is why. A jolt is already safe on its own --
# the rig's flourish channel is dead unless the view is borrowed -- but a time freeze is global, so
# ungated a die() from any source (a dev-tool kill, a board teardown) would stop the game dead. Same
# question the flourish gate asks, asked one layer up because the answer has to reach further.
func _on_impact(kind: int) -> void:
	if not game.camera_controller.playback_locked:
		return
	if kind == UnitMirror.Impact.DOWN:
		_rig.shake(Pacing.SHAKE_DOWN)
		# Fire-and-forget: the freeze runs on real time and ends itself, and awaiting it here would
		# stall the mirror's own reconcile inside a frozen frame.
		# The beat's OWN profile (#647), read off the published channel rather than a global -- an
		# impact is by definition a combat beat, so COMBAT_ONLY freezes here exactly as ALWAYS does,
		# but saying so through the publish keeps one answer instead of a second rule that agrees.
		Pacing.hitstop(self, Pacing.HITSTOP_DOWN * Pacing.hitstop_of(game.camera_controller.beat_profile))
		return
	_rig.shake(Pacing.SHAKE_HIT)
