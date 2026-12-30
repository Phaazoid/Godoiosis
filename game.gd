extends Node2D

# Input/game-state coordinator — the root node of the game scene (game.tscn), instanced inside
# the GameView SubViewport (CLAUDE.md "Sharp edges"). Owns the GameState machine and routes
# clicks into the right mode handler; PICKING_TARGET is the one generic "pick a highlighted
# unit" mode (rescue/squad-up/join-squad all ride it via enter_target_pick_mode) —
# ATTACK_TARGETING and the CHOOSING_MOVE/GROUP_MOVE cell-pickers stay their own modes on
# purpose (see CLAUDE.md's Actions bullet). The seam most cross-system wiring hangs off of.
#
# Reorganized 2026-07-26 into the sections marked below. Three collaborators were split out;
# each is built in _build_collaborators and holds a back-ref here (the DevController pattern):
#   MainActionMenu (ui/)     — every menu: what's offered, how it's drawn, where a pick goes
#   HoverPresenter (board/)  — mouse position -> cursor, overlays, row highlight
#   OrderExecutor (actions/) — running a squad's plan, and the Crisis/downed fallout it makes
#
# Still the heaviest file in the project. Prefer moving domain logic out to the system that
# owns it when you touch this, rather than adding here.

@onready var grid : BoardGrid = $Grid
@onready var units_root: Node2D = $Units
# Units that EXIST but are not on the board (#738) -- the roster a mission offers, minus whoever has
# been deployed. They are real Unit nodes on purpose: every readout the pre-mission screen needs
# takes a WIELDER (EquippableData.can_equip, get_live_abilities, the whole base -> limb -> jobs ->
# effects -> gear chain), and a second implementation reading UnitInstance directly would drift the
# first time a stat source is added. Unit._ready guards ONLY its grid setup behind `if pending_grid`,
# so everything below that line -- initialize(), _seed_starting_kit(), sprites -- runs regardless.
#
# NOT under units_root, and that is the whole rule. Nine readers across six files take that node to
# mean "a unit on the board": _all_units (-> BoardContext -> the #96 defeat floor, present_factions,
# AI targeting, cohesion), get_unit_at_cell, capture_scenario, clear_board, UnitMirror, three in
# battle3d, and SpawnTool's name uniquifier. Undeployed units there means the last player unit on the
# board is never the last one, so the mission can neither be lost nor left.
#
# ...but INSIDE the board's teardown, which is the other half: clear_board frees these beside the
# deployed ones, or a board swap strands them pointing at a board that no longer exists (#107).
#
# `visible = false` in the .tscn is load-bearing rather than tidy: a Unit is a Node2D carrying real
# sprites, so ten of them parked here draw stacked at the origin in the flat 2D view. The 3D side is
# safe by construction -- UnitMirror scans units_root -- which is exactly why the 2D twin is easy to
# miss.
#
# WHAT AN UNDEPLOYED UNIT MAY BE ASKED. Wielder-taking predicates, and nothing squad- or cell-shaped:
# it has no Squad (deploy_unit is what registers one) and its movement.cell is a meaningless zero.
# Unit.get_projected_destination already guards the squad-less window it calls "spawn_unit's one-line
# window"; is_leader() and the action_queue reads do not. #740's card grid is the first thing that
# will call methods on these, and this line is what should keep it from growing null guards.
@onready var reserve_root: Node2D = $Reserve
@onready var turn_manager = $TurnManager
@onready var turn_banner = $TurnBanner
@onready var ui_layer: CanvasLayer = $UILayer
# Every ModalCard mounts here, a CanvasLayer over the wheel and the dialogue (#1034). Built in code
# so its number lives only in UiLayers.
var card_layer: CanvasLayer
@onready var unit_info_panel: Control = $UILayer/UnitInfoPanelControl
@onready var hover_info_panel: Control = $UILayer/HoverInfoPanelControl
@onready var dev_overlay: DevOverlay = _find_dev_overlay()
@onready var overlay_manager: OverlayManager = $OverlayManager
@onready var squad_manager: SquadManager = $SquadManager
@onready var squad_action_queue_control: SquadActionQueueControl = $UILayer/SquadActionQueueControl
@onready var mission_status_panel: MissionStatusPanel = $UILayer/MissionStatusPanel
@onready var end_turn_button: EndTurnButton = $UILayer/EndTurnButton
@onready var cursor_controller: CursorController = $CursorController
@onready var camera_controller: CameraController = $CameraController
@onready var scenario_manager: ScenarioManager = $ScenarioManager

enum GameState {
	IDLE,
	TILE_SELECTED,
	ATTACK_TARGETING,
	CHOOSING_MOVE,
	CHOOSING_GROUP_MOVE,
	BETWEEN_TURNS,
	DEV_MODE,
	PICKING_TARGET,
	# Never read this member to ask "is the board locked?" -- ask _board_locked_for_player(), which
	# also reads camera_controller.playback_locked. game_state is transient and gets rested on _base_state()
	# mid-AI-turn (set_dev_mode, clear_board); the flag is what actually spans the turn (#484).
	AI_TURN,
	MISSION_OVER,
	MENU,
	# The pre-mission phase (#739): the board is loaded and standing, the roster is drawn, and
	# nobody's turn has started. Deliberately NOT part of _board_locked_for_player() -- the phase
	# has its own clicks, and _unhandled_input returns on that predicate before it reaches any of
	# them. What stops the action ring from opening on a deployed unit is that _click_idle is the
	# only arm that opens it, and this state has an arm of its own.
	PRE_MISSION
}

var game_state: GameState = GameState.IDLE
# The dev INTENT changed. ONE notification path for it: set_dev_mode used to push straight into
# dev_overlay.sync_dev_mode_button, and a second consumer (the 3D badge) would have made that push
# one of two ways the same fact travels. Both listeners connect; nothing polls.
signal dev_mode_changed(active: bool)
signal unit_selected(unit: Unit)   # fired at the one select write point (select_unit); #182 lesson triggers
# "The view should be looking at this cell" (#471), answered by whichever camera is actually on
# screen. A SIGNAL because the game subtree keeps no path to the 3D host that renders it -- the
# same PUSH #212 made for the dev window, for the same reason.
signal view_focus_requested(cell: Vector2i)
# A gear ACT the player made (#53 slice 2), from either door that makes one: the inspect dock, and an
# aim that commits to another carried weapon's attack (#929). The recorder and the dev header listen
# HERE rather than to the dock, so the second door is not a second wire to remember.
signal loadout_acted(unit: Unit, verb: String, index: int)
# Dev INTENT (the toggle), written only by set_dev_mode. game_state == DEV_MODE is where the board
# RESTS right now; the two split (declared, Law #4) because transient flows -- loads, turn handoffs,
# mission ends -- reset game_state, and the board must return to _base_state() so dev mode survives
# them (2026-08-11: every dev-window Load silently dropped the board to IDLE under an ON toggle).
var dev_mode_enabled := false
# A 3D host (#222) delivers picked board cells straight to _on_left_click/_on_right_click,
# so _unhandled_input's own cell derivation must stand down or the click acts twice. Set by
# Battle3D at boot; false everywhere else, which is what keeps the flat 2D game untouched.
var board_input_delegated := false
var last_clicked_cell: Vector2i = GridUtils.NO_CELL
# Set once at selection, never re-derived from a cell (#107). Cleared in exit_current_mode, NOT in
# clear_selection — that runs on every menu PICK, i.e. on the way INTO a mode.
var selected_unit: Unit = null
# Destinations the whole squad can follow a leader to; built by either move mode when the selected
# unit LEADS somebody, cleared on exit. EMPTY means "nowhere", not "unset", so there is no
# recompute-if-empty fallback -- and the two modes ask the same question for the same reason, which
# is why this is not named after group move any more (#1069).
var leader_followable: Dictionary = {}
# ...and, for every destination the leader could WALK to, which members it would strand there (#1070):
# empty for a followable cell. Built by the same sweep as leader_followable and cleared beside it --
# what turns a refused tile's tethers red, and what tells a click on one to shake rather than leave.
var leader_stranding: Dictionary = {}
# ...and in Group Move, the leader's own compute_move_range that sweep was built from, so the hover
# need not search again per cell (docs/performance.md, 2026-10-23). A copy: nothing moves while the
# mode is up, so it is stale exactly when leader_followable is, and the click and the commit still
# search fresh. Built by enter_group_move_mode, cleared beside them.
var group_move_range: Dictionary = {}
# ...and in Move, the selected unit's own compute_move_range, so the hover need not search per cell
# (docs/performance.md, 2026-10-24). Keyed, unlike Group Move's: a member's leash hangs off its leader's
# PROJECTED cell, a plan fact rather than a board one, so move_mode_range_for searches again whenever
# [unit, RulesService.leash_centre] differs. The click still searches fresh. Built by enter_move_mode,
# cleared beside the others.
var move_mode_range: Dictionary = {}
var _move_mode_range_key: Array = []
var target_pick_cells: Array[Vector2i] = []   # candidates while PICKING_TARGET; read by HoverPresenter
var _target_pick_callback: Callable           # func(cell: Vector2i) -> void
# Bumped by every enter_cell_pick_mode. _click_picking_target snapshots it around the callback so a
# pick that CHAINS another one (rescue: body -> tile, #116) is not torn down the instant it opens.
# Deliberately not a game_state compare -- a chained pick leaves the state identical.
var _pick_generation := 0

# Collaborators built in _build_collaborators (not placed in game.tscn — each needs its
# back-ref set before anything touches it).
var dev_controller: DevController
var ai_controller: AIController
var scenario_director: ScenarioDirector   # fires authored DialogBeats (#182)
var terrain_states: TerrainStateManager
var board_heights: BoardHeights   # per-cell elevation + ramps (#257); RefCounted, so not a child
var gas_field: GasField   # the atmosphere: how much of each gas every cell holds (#508); RefCounted
var vein_field: VeinField   # the materia veins (#696); RefCounted
var height_debug_overlay: HeightDebugOverlay   # F5 readout, dev builds only; deleted when art lands
var zone_manager: ZoneManager
var main_action_menu: MainActionMenu
var hover_presenter: HoverPresenter
var squad_tether_presenter: SquadTetherPresenter   # membership changes -> tether moments (#367)
# THE T KEY AND ITS WHOLE CYCLE ARE GONE (#1069). #710 slice 3 gave the intent readout a
# {NONE, INTENTS, EVERYTHING} cycle so a player could turn it off; #1069 retired the readout itself,
# on the dev's ruling that the lines should answer who can REACH a cell rather than who intends
# what, and should only be up while a move is being chosen. A channel that is only up during a
# gesture needs no key to turn it off, so the cycle, its debounce timer and its Input Map action all
# went with it. `AIController.preview_turn` and `ThreatIntent` are deliberately KEPT -- the dev:
# "don't get rid of the intent logic, we might end up using it somewhere else" -- so what was
# deleted is a readout, not a prediction.
var ranges_shown := false     # the V toggle (slice 3): every enemy's move + reach tones, FE-style
# Which enemies stay drawn once the pointer leaves them, by instance id -- see toggle_enemy_pin.
# They outlive the pointer and a queued order, but NOT the V key going off (2026-09-18).
var pinned_enemies: Dictionary[int, bool] = {}
var _threat_field: ThreatField = null   # built lazily by threat_field(); dropped by every door that moves the plan or a unit, and by its stamp for terrain
var _threat_board_key: Array = []   # the board stores' versions _threat_field was built on (#1360)
var _zone_edits := 0   # zones_changed, counted: ZoneManager keeps no version of its own (#1360)
var mission_controller: MissionController
var order_executor: OrderExecutor
var bug_reporter: BugReporter
var mission_log: MissionLog   # the playtest recorder (#53); writes down what the others decide
var telemetry_uploader: TelemetryUploader   # ships a sealed run to the intake (#53 slice 5)
var audio_director: AudioDirector   # the one place a sound is played (#136)
var music_director: MusicDirector   # ...and the one place a TRACK is chosen (#136 slice 3)
var playback_control: PlaybackControl   # fast-forward, skip and the playback speed setting (#545)

# ==============================================================================
#  Lifecycle
# ==============================================================================

func _ready() -> void:
	# THE RUNS NOBODY CLOSED (#53 slice 4b). A process killed mid-mission left a folder with no
	# ending, and a launch is the only moment anything can finish one. FIRST, and ahead of
	# _build_collaborators: this must never meet a run this process is about to open.
	MissionLog.sweep_unsealed()
	_build_ui_layers()
	_build_collaborators()
	# ...AND THEN SEND THEM (#53 slice 5), in that order and for that reason: the sweep is what
	# turns a killed run into a complete record, so sending first would ship the fragment. This is
	# also the RETRY -- an offline session or a 500 resolves itself at the next launch, which is why
	# there is no retry ledger anywhere.
	telemetry_uploader.send_pending()

	# SubViewports default to LINEAR filtering and per-node texture_filter only patches part of
	# the tree — set the viewport default instead (CLAUDE.md "Sharp edges"). Do not undo.
	RenderingServer.viewport_set_default_canvas_item_texture_filter(get_viewport().get_viewport_rid(), RenderingServer.CANVAS_ITEM_TEXTURE_FILTER_NEAREST)

	_wire_signals()
	camera_controller.game = self   # so its WASD poll and pan wall can see board_input_delegated (#176 4d, #974)
	camera_controller.refresh_bounds(grid)
	# The front door (#96 slice 2). TestBoard is no longer spawned at boot — it is a row on the
	# menu now. Lock the board synchronously, but DEFER opening the screen by a frame: during
	# _ready the SubViewport container hasn't sized its viewport yet, and a full-rect Control
	# built against a 0x0 rect lays itself out in the corner.
	game_state = GameState.MENU
	mission_controller.open_mission_select.call_deferred()

# Null in a demo build. DevTools decides, so this never depends on when the overlay frees itself.
#
# RELATIVE, not "/root/Main/DevOverlay": the game is hosted under Battle3D now, where Main sits
# at /root/Battle3D/Main and the absolute path resolved to nothing — F1 silently did nothing in
# the 3D build. Walking up from Game (GameView -> GameContainer -> Main) asks the same question
# without caring where Main is mounted.
func _find_dev_overlay() -> DevOverlay:
	if not DevTools.enabled():
		return null
	return get_node_or_null("../../../DevOverlay")

# Both UI layers take their numbers from UiLayers, so the whole stack is stated in one table. Before
# anything else is built: the title screen and the first-launch notice are cards.
func _build_ui_layers() -> void:
	ui_layer.layer = UiLayers.LAYER_HUD
	card_layer = CanvasLayer.new()
	card_layer.name = "CardLayer"
	card_layer.layer = UiLayers.LAYER_CARDS
	add_child(card_layer)

func _build_collaborators() -> void:
	dev_controller = DevController.new()
	dev_controller.game = self
	add_child(dev_controller)

	ai_controller = AIController.new()
	ai_controller.game = self
	add_child(ai_controller)

	scenario_director = ScenarioDirector.new()
	scenario_director.game = self
	add_child(scenario_director)   # after @onready: _ready here connects turn_manager / squad_manager

	terrain_states = TerrainStateManager.new()
	terrain_states.name = "TerrainStateManager"
	# A tile state needs a tile under it (#245). Reads `grid` live rather than capturing it, so a
	# board swap cannot leave the rule judging against the previous scenario's terrain.
	terrain_states.ground_source = func(cell: Vector2i) -> bool: return GridUtils.has_ground(grid, cell)
	# What fire consumes here, so a deposited state gets its GROUND's clock (#890). Holds the grid
	# NODE, which is never reassigned and is repainted in place by a board swap, so this reads the
	# new scenario's terrain for the same reason the rule above does.
	terrain_states.fuel_source = TerrainReactionCatalog.fuel_source_for(grid)
	add_child(terrain_states)

	board_heights = BoardHeights.new()   # no add_child: RefCounted, and it needs nothing from the tree
	gas_field = GasField.new()   # the same: a RefCounted store, built beside its structural twin
	gas_field.ground_source = terrain_states.ground_source   # gas needs ground, by the tile states' own rule
	vein_field = VeinField.new()   # a vein needs ground too, by the same rule
	vein_field.ground_source = terrain_states.ground_source

	if DevTools.enabled():
		height_debug_overlay = HeightDebugOverlay.new()
		height_debug_overlay.name = "HeightDebugOverlay"
		height_debug_overlay.grid = grid
		height_debug_overlay.heights = board_heights
		grid.add_child(height_debug_overlay)   # child of the grid so map_to_local needs no conversion

	zone_manager = ZoneManager.new()
	zone_manager.name = "ZoneManager"
	add_child(zone_manager)

	main_action_menu = MainActionMenu.new()
	main_action_menu.game = self
	add_child(main_action_menu)

	order_executor = OrderExecutor.new()
	order_executor.game = self
	add_child(order_executor)

	mission_controller = MissionController.new()
	mission_controller.game = self
	mission_controller.mission.zones = zone_manager   # the one zone store, built above (#46)
	# A claim's game reactions hang off the state, which a CaptureAction holds in place of this node (#46).
	mission_controller.mission.zone_captured.connect(mission_controller._on_zone_captured)
	add_child(mission_controller)
	# The pre-mission briefing's one wire (#882): the phase holds its loadout screen back until the
	# director has stopped talking. Connected here rather than in either node's _ready, because the
	# director is built well above and MissionController has no _ready of its own.
	scenario_director.went_quiet.connect(mission_controller._on_director_quiet)

	hover_presenter = HoverPresenter.new()
	hover_presenter.game = self
	add_child(hover_presenter)

	squad_tether_presenter = SquadTetherPresenter.new()
	squad_tether_presenter.game = self
	add_child(squad_tether_presenter)   # after @onready: _ready here connects squad_manager

	bug_reporter = BugReporter.new()
	bug_reporter.game = self
	add_child(bug_reporter)

	mission_log = MissionLog.new()
	mission_log.game = self
	add_child(mission_log)   # after @onready: _ready here connects turn_manager / squad_manager

	telemetry_uploader = TelemetryUploader.new()
	telemetry_uploader.game = self
	add_child(telemetry_uploader)   # AFTER mission_log: its _ready connects to run_sealed

	audio_director = AudioDirector.new()
	audio_director.game = self
	add_child(audio_director)   # AFTER order_executor: its _ready connects to volley_struck

	music_director = MusicDirector.new()
	music_director.game = self
	add_child(music_director)   # AFTER mission_controller: its reconcile reads mission_select_is_up

	playback_control = PlaybackControl.new()
	playback_control.game = self
	add_child(playback_control)   # AFTER scenario_director: a skip asks whether a dialog is up

	aim_strip = AimStrip.open(self)   # the aim names itself (#929); hidden until an aim opens
	aim_strip.talking_source = scenario_director.is_talking
	aim_strip.cycle_requested.connect(cycle_aimed_attack)   # its arrows are the F keys' door

func _wire_signals() -> void:
	turn_manager.turn_started.connect(_on_turn_started)
	turn_manager.round_completed.connect(_on_round_completed)

	# Cohesion reads live terrain (#151): _board builds a FRESH BoardContext per call, so a melted
	# ice tile is seen by the very next validation. Never hand it a stored board.
	squad_manager.board_source = _board

	squad_manager.squad_action_cancelled.connect(_on_unit_action_cancelled)
	squad_manager.squad_action_queued.connect(_on_unit_action_queued)
	scenario_manager.board_loaded.connect(drop_threat_field)   # a new board is a new field (#710)
	# COUNTED, not dropped on (#1360): clear_board empties the zones before it takes the squads and
	# units out, so a synchronous repaint here would build a field on a half-torn board.
	zone_manager.zones_changed.connect(func() -> void: _zone_edits += 1)
	scenario_manager.board_loaded.connect(camera_controller.refresh_bounds.bind(grid))   # ...and new pan bounds (#974)
	squad_manager.squad_became_active.connect(_on_squad_became_active)
	squad_manager.squad_became_empty.connect(_on_squad_has_no_actions)
	squad_manager.active_squad_changed.connect(_on_active_squad_changed)   # End Turn hides mid-queue (#541)

	# Standing squad rings follow membership (#423 slice 1). squad_created covers every LEAVE as
	# well as every birth -- leave_squad ends in create_squad -- so the two ejection sweeps that
	# nobody authored need no signal of their own.
	squad_manager.squad_created.connect(func(_s: Squad): refresh_squad_rings())
	squad_manager.squad_deleted.connect(func(_s: Squad): refresh_squad_rings())
	squad_manager.squad_member_joined.connect(func(_s: Squad, _u: Unit): refresh_squad_rings())
	# The per-squad redraw clears the whole channel, so it has to know the standing set too.
	overlay_manager.standing_rings_drawer = draw_standing_rings

	# A LOADOUT EDIT MOVES THE QUEUE'S NUMBERS, so it has to re-resolve like any other edit (Law #2).
	# The inspect panel's verbs mutate the unit on the spot -- Equip swaps which weapon a queued
	# attack fires with, Use attunes a caster (#697) -- and until this wire existed the rows kept
	# showing damage from before the change, right up until the next queue edit happened to refresh
	# them. refresh_action_queue already refuses to re-derive mid-pass (#361), so this is safe on
	# every edge the panel can be open on.
	unit_info_panel.loadout_changed.connect(func() -> void:
		refresh_action_queue(squad_manager.active_squad))
	# The dock's gear acts join the game's one channel (#929 gave it a second door).
	unit_info_panel.loadout_acted.connect(loadout_acted.emit)
	# A gear act is play: the dev header's "(modified)" counts it (#1182).
	loadout_acted.connect(func(_u: Unit, _verb: String, _i: int) -> void:
		scenario_manager.note_play())
	# The dock's Inspect (#1152): the item's own card, READ-ONLY -- fitting a mod is a pre-mission act,
	# and a battle has no mod pool to offer, hence the empty one.
	unit_info_panel.detail_requested.connect(func(item: Item, owner: Unit) -> void:
		var no_pool: Array[WeaponModData] = []
		ItemDetail.open(self, item, owner, no_pool, Callable(), true))
	# The info card's tile face reads the one tile-facts builder (#1105), handed over rather than
	# looked up so the card never learns what a game is. It closes with the dock: a tile card beside
	# the dock was opened with it.
	hover_info_panel.tile_source = func(cell: Vector2i) -> TileReadout.Readout:
		return TileReadout.read(self, cell)
	hover_info_panel.tile_sections_source = func(cell: Vector2i) -> Array[TileReadout.Section]:
		return TileReadout.compose(self, cell)
	# ...and whether a dialogue holds the bottom strip, which the card leaves to it (#1033). The
	# director's own answer, the one the playback skip already asks.
	hover_info_panel.dialogue_source = scenario_director.is_talking
	unit_info_panel.closed.connect(hover_info_panel.clear)

	squad_action_queue_control.execute_requested.connect(_on_queue_execute_requested)
	squad_action_queue_control.cancel_requested.connect(_on_queue_cancel_requested)
	squad_action_queue_control.reorder_requested.connect(_on_queue_reorder)
	squad_action_queue_control.row_clicked.connect(_on_queue_row_clicked)
	squad_action_queue_control.ground_grid = grid
	squad_action_queue_control.row_hover_changed.connect(hover_presenter.on_queue_row_hover_changed)
	mission_status_panel.drawn_zone_kinds = overlay_manager.drawn_zone_kinds
	mission_status_panel.set_hint_live(MissionStatusPanel.RANGES_ACTION, has_previewable_enemy)
	mission_status_panel.zone_row_hovered.connect(hover_presenter.on_objective_row_hover_changed)
	mission_status_panel.zone_row_clicked.connect(look_at_next_zone)
	end_turn_button.end_turn_requested.connect(_on_end_turn_button_pressed)

	# HoverPresenter connects its own handlers in its _ready, so this one runs after them.
	hover_presenter.hovered_unit_changed.connect(overlay_manager.on_hovered_unit_changed)
	# A queued attack's mark goes when its own blow lands (#1247) -- every attack in the game passes
	# through volley_struck, aims, counters and a walk's triggered shots alike.
	order_executor.volley_struck.connect(overlay_manager.retire_strike)

# ==============================================================================
#  Input
# ==============================================================================

# Dev keys (F1/F2/Shift+F3, F5, Space's spawn) are NOT here -- they live on DevController, which is
# exempt from the modal freeze and hears both OS windows. A dev key added back here would silently die
# whenever a card is up or the dev-tools window has focus.
func _input(event: InputEvent) -> void:
	# The modal check is belt-and-braces since #131: a modal disables the Game subtree (ModalLock), and
	# a disabled node receives no input at all, so this handler is already silent while one is up. Kept
	# because it states the intent at the gate rather than relying on a consequence of the freeze.
	if event.is_action_pressed("ui_cancel") and not ModalLock.any_open(get_tree()):
		# ONE RULE (#723, dev 2026-09-07): Esc opens the pause menu whenever a board exists, and at
		# the title screen it does nothing. It used to fork on _board_locked_for_player() and open a
		# BUG-defaulted report card on the far side, which covered FOUR situations rather than the
		# one that comment described -- the title screen, the pre-mission screen, a finished board
		# being inspected, and an AI turn. Only the last of those was ever "a moment the pause menu
		# cannot serve", and it is served now: playback parks on a card (see Pacing.beat) and the
		# rows that cannot be honoured mid-pass grey themselves (see PauseMenu).
		#
		# The report card keeps three doors -- the pause menu's own row, the title screen's Send
		# Feedback button, and F3 -- so nothing lost a way in; Esc stopped being one of them.
		#
		# THE PREDICATE IS NOT NARROWED. menu_is_up() and _board_locked_for_player() are right about
		# every one of their nine other readers; this single reader was the wrong one. Asking
		# MissionController which SCREEN is up is a different question, not a second answer.
		if not mission_controller.mission_select_is_up():
			_open_pause_menu()

	# The phase's one exit (#739). It lives HERE rather than in _unhandled_input beside the board
	# keys, and that is not a preference: a 3D host sets board_input_delegated, and _unhandled_input
	# returns on it before reaching anything below. Its own action rather than ui_accept, which is
	# Enter AND Space, and Space is the camera recentre.
	if event.is_action_pressed("commit_deployment") and not ModalLock.any_open(get_tree()):
		mission_controller.confirm_and_commit()   # #774: the key asks too, or it walks around the card
	# The board preview and back (#740). Here beside commit for the same reason: _unhandled_input
	# stands down under a 3D host, and this key has to work from both views.
	if event.is_action_pressed("toggle_deployment_view") and not ModalLock.any_open(get_tree()):
		mission_controller.toggle_deployment_menu()
	# The FE range view (#710 slice 3). Here beside the two above for the same reason: both views.
	# Its own key and no longer beside a second one -- the reach LINES answer a question a key cannot
	# usefully ask, so since #1069 they ride the move gesture instead (see show_reach_lines_at).
	if event.is_action_pressed("toggle_enemy_ranges") and not ModalLock.any_open(get_tree()) \
			and not _board_locked_for_player():
		toggle_enemy_ranges()
	# F / Shift+F cycle the selected squad member (#1038), here for the same both-views reason -- and,
	# while aiming, the attack being aimed (#929): the squadmate cycle refuses mid-aim, so the one key
	# never means both. EXACT match for F3's reason: without it the Shift+F press also matches plain F
	# and cycles both ways.
	if not ModalLock.any_open(get_tree()):
		var step := 0
		if event.is_action_pressed("select_next_squadmate", false, true):
			step = 1
		elif event.is_action_pressed("select_previous_squadmate", false, true):
			step = -1
		if step != 0 and game_state == GameState.ATTACK_TARGETING:
			cycle_aimed_attack(step)
		elif step != 0:
			cycle_squad_member(step)
		# T turns the tile card to its next section (#1324): it shows one at a time. Here for F's
		# both-views reason; only while a tile card is up, so the key means nothing otherwise.
		if event.is_action_pressed("cycle_tile_card", false, true) and hover_info_panel.is_showing_tile():
			hover_info_panel.cycle_tile_section()
			get_viewport().set_input_as_handled()

	# THE PLAYER'S REPORT KEY (#1050). Here rather than in _unhandled_input for the reason Esc and
	# the two above are: a 3D host sets board_input_delegated and _unhandled_input returns on it
	# before reaching anything, and the 3D view is the only one a player ever sees.
	#
	# EXACT_MATCH, which no other check on this page asks for. `is_action_pressed(action, allow_echo,
	# exact_match)` IGNORES additional modifiers by default, so a Shift+F3 press matches the plain-F3
	# binding too -- and Shift+F3 is the dev's note-less instant report (DevController). Without the
	# third argument one keypress fires both: the card opens AND a report files behind it.
	#
	# Deliberately NOT gated on _board_locked_for_player(): a pass playing back at you is exactly
	# when something looks wrong, and the pause menu is already reachable there (#723).
	if event.is_action_pressed("report_bug", false, true) and not ModalLock.any_open(get_tree()):
		open_report_card(BugReporter.Kind.BUG)

func _unhandled_input(event: InputEvent) -> void:
	# A 3D host (#222) picks board cells itself and calls _on_left_click/_on_right_click
	# directly, so this derivation would act a SECOND time on the same physical click --
	# at whatever cell the hidden 2D camera happens to be showing. Set by Battle3D only;
	# the flat 2D game never touches it. Still above the dev-brush and SPACE arms, but the
	# REASON changed with #231: those used to be unreachable in 3D because the view had no
	# dev tools at all. It has them now -- the 3D host routes both arms itself, off its own
	# picker's cells -- so this gate standing down is what stops the two paths acting twice
	# on one physical event. It is no longer "the 3D view hides the dev overlay".
	if board_input_delegated:
		return

	if dev_controller.brush_armed():
		if event is InputEventMouseButton or event is InputEventMouseMotion:
			dev_controller.handle_tile_brush(event)
			return

	if _board_locked_for_player():
		return

	if event is InputEventMouseButton and event.pressed:
		var clicked_cell: Vector2i = grid.local_to_map(grid.to_local(get_global_mouse_position()))
		if event.button_index == MOUSE_BUTTON_LEFT:
			_on_left_click(clicked_cell, event.shift_pressed)
		elif event.button_index == MOUSE_BUTTON_RIGHT and game_state != GameState.DEV_MODE:
			_on_right_click()

	# Armed, SPACE is the dev layer's spawn (DevController.handle_dev_key, #1446), which both windows
	# reach; this arm keeps only the recentre.
	if event is InputEventKey and event.pressed and event.keycode == Key.KEY_SPACE \
			and not dev_controller.spawn_armed():
		camera_controller.center_on_position(get_global_mouse_position())

# Esc during play. MENU locks the board while the card is up; the prior state is restored on
# Resume so an in-progress aim survives the pause.
func _open_pause_menu() -> void:
	# An open wheel closes first (#1034, dev ruling): three rows below tear the board down, and a ring
	# frozen under the card would come back over the new board holding a freed unit. FIRST, because
	# closing it clears the selection, which writes game_state -- landing after MENU, it would rest the
	# board under the open card and _restore_state would then skip the restore.
	main_action_menu.close_ring()
	var prior: GameState = game_state
	# READ BEFORE THE WRITE BELOW (#723): playback_owns_board() asks about game_state, so once MENU
	# lands here an AI turn no longer looks like one and the card would grey nothing. The card is
	# TOLD rather than left to ask a store its own opener has just moved.
	var mid_pass: bool = playback_owns_board()
	game_state = GameState.MENU
	# Grabbed here, before the card draws: a report opened FROM the pause menu wants a picture of
	# the board, not of the pause menu. Locking first means the extra frame is not interactive.
	var frame: Image = await bug_reporter.capture_frame()
	var choice: PauseMenu.Choice = await PauseMenu.show_menu(self, mission_controller.can_restart(),
		ScenarioManager.any_save_exists(), mid_pass)
	match choice:
		PauseMenu.Choice.RESTART:
			game_state = GameState.IDLE
			mission_controller.restart_mission()
		PauseMenu.Choice.SAVE_GAME:
			var _saved: int = await SaveLoadScreen.show_screen(self, SaveLoadScreen.Mode.SAVE)
			# Same restore-before-reopen rule as GLOSSARY/REPORT below.
			_restore_state(prior)
			_open_pause_menu()
		PauseMenu.Choice.LOAD_GAME:
			# confirm_load: unlike the title screen, loading here discards live progress.
			var slot: int = await SaveLoadScreen.show_screen(self, SaveLoadScreen.Mode.LOAD, true)
			if slot >= 0:
				# The RESTART shape. Belt-and-braces: resume_from_slot's own clear_board ->
				# exit_current_mode re-derives the state either way, synchronously.
				game_state = GameState.IDLE
				mission_controller.resume_from_slot(slot)
			else:
				_restore_state(prior)
				_open_pause_menu()
		PauseMenu.Choice.TITLE:
			mission_controller.abandon_mission()
		PauseMenu.Choice.QUIT:
			# A DELIBERATE EXIT IS ITS OWN OUTCOME (#53 slice 4b), and this door needs its own seal:
			# quit() ends the loop without a window close, so MissionLog's close-request handler --
			# which catches Alt-F4 -- never fires here. Sealing twice would be harmless anyway; seal
			# returns immediately on a run that is already closed.
			mission_log.seal(MissionLog.Ending.QUIT)
			get_tree().quit()
		PauseMenu.Choice.GLOSSARY:
			await GlossaryScreen.show_screen(self)
			# Same restore-before-reopen rule as REPORT below: reopening with MENU stashed as
			# `prior` would leave the board locked for good on Resume.
			_restore_state(prior)
			_open_pause_menu()
		PauseMenu.Choice.SETTINGS:
			await SettingsScreen.show_screen(self)
			# PlayerSettings has no changed signal by design, so the ring setting is applied
			# where the player hands the board back rather than by polling for it.
			refresh_squad_rings()
			# GLOSSARY's shape exactly, restore included -- a settings page is another read-only
			# detour that must hand the player back to the menu they opened it from.
			_restore_state(prior)
			_open_pause_menu()
		PauseMenu.Choice.REPORT:
			# The state named is the one from BEFORE the pause, not MENU: a report should say what
			# the player was doing when they reached for it.
			await bug_reporter.open_card(GameState.keys()[prior], BugReporter.Kind.BUG, frame)
			# Restore before reopening, or the second card captures MENU as its prior and Resume
			# leaves the board locked for good.
			_restore_state(prior)
			_open_pause_menu()   # back to the menu they came from, not straight into the board
		_:
			_restore_state(prior)

# Hand the board back to what it was doing before the card -- UNLESS something else has written the
# state since (#723).
#
# The blind write was safe only while Esc could not reach a running board. It can now: during an AI
# turn the pass parks on the card rather than ending, but it does not have to park -- a pass on its
# last beat, or an end_turn that lands between beats, finishes underneath the menu and writes its
# own state. Restoring a stale AI_TURN over that is the "leaves the board locked for good" failure
# the GLOSSARY and REPORT arms already carry warnings about, arriving by a different road.
#
# MENU is the tell because _open_pause_menu wrote it on the way in and nothing else does while a
# card is up. Still MENU means the restore is ours to make; anything else means someone with a
# fresher answer got there first, and the reopen path below will read THAT as its own prior.
func _restore_state(prior: GameState) -> void:
	if game_state == GameState.MENU:
		game_state = prior

# game.gd owns the GameState enum, so it is the one place that can name the current state for a
# report. Every surface that is not the pause menu comes through here (#131).
func open_report_card(default_kind: BugReporter.Kind) -> void:
	bug_reporter.open_card(GameState.keys()[game_state], default_kind)

# The mission-end banner's form (#1052), handed to the same exchange a card runs. Named here for the
# reason above; the banner is up, so the state it names is MISSION_OVER.
func serve_report_form(form: ReportForm, frame: Image) -> void:
	bug_reporter.serve(form, GameState.keys()[game_state], frame)

# One handler per mode, mirroring HoverPresenter's branches. Each is responsible for leaving
# the mode it handles (exit_current_mode), so the dispatcher stays a plain table.
func _on_left_click(cell: Vector2i, shift_held := false) -> void:
	hover_presenter.update_hover_visuals(cell)

	# Shift+click PINS an enemy's ranges, and CONSUMES the click (#710 slice 3). Above the state
	# dispatch, because _click_idle on an enemy selects it and opens its action menu -- the hotseat
	# allowance -- and pinning is not a selection. Only where a click means "look at that": the
	# modes below own their click outright, so Shift is ignored inside an aim or a target pick.
	if shift_held and (game_state == GameState.IDLE or game_state == GameState.PRE_MISSION):
		var subject: Unit = unit_at_pointer(cell)
		if subject != null and Team.is_enemy(Team.Faction.PLAYER, subject.get_faction()):
			toggle_enemy_pin(subject)
			return

	match game_state:
		GameState.IDLE:
			_click_idle(cell)
		GameState.CHOOSING_MOVE:
			_click_choosing_move(cell)
		GameState.CHOOSING_GROUP_MOVE:
			_click_choosing_group_move(cell)
		GameState.DEV_MODE:
			_click_dev_mode(cell)
		GameState.ATTACK_TARGETING:
			_click_attack_targeting(cell)
		GameState.PICKING_TARGET:
			_click_picking_target(cell)
		GameState.PRE_MISSION:
			_click_pre_mission(cell)

# Right-click carries TWO meanings, and the open mode wins (#228, dev call): it leaves whatever
# is open -- an aim, a move pick, a target pick -- and only from a board already at rest does it
# undo the last order. One button unwinding in the exact reverse order the player built it up,
# and it can never eat a queued order out from under someone mid-aim. Position-blind either way.
# Both callers gate on _board_locked_for_player (_unhandled_input, battle3d._cancel), so this is
# unreachable during an AI turn -- do not add a third guard here.
#
# MOVES get one extra rung in between (#417 round 2, dev call): a queued move re-opens its
# planning rather than being deleted, so the press cycles move queued -> planning -> nothing.
# The second press needs no code -- planning already spent the order on entry.
#
# And a READOUT is a rung too (#1105): at rest, a tile card or the Inspect dock is what is open, so
# the press closes it and stops. A tile card comes up on every empty-tile click, and dismissing one
# must never cost the player an order.
#
# An open matchup card (#1629) is the first rung, in any state: the press closes it and stops.
func _on_right_click() -> void:
	if squad_action_queue_control.close_matchup():
		return
	if game_state == _base_state() and (hover_info_panel.is_showing_tile() or unit_info_panel.is_showing()):
		hover_info_panel.clear()
		unit_info_panel.clear()
		return
	# Read BEFORE leaving, since exit_current_mode is what returns the board to rest.
	var was_at_rest := game_state == _base_state()
	_leave_mode()
	unit_info_panel.clear()   #TODO Add close button to this panel
	if was_at_rest:
		_pop_last_gesture()

# Leave whatever mode is open, as a right-click does. A queue-row click (#1122) and Execute (#1556)
# leave one the same way.
func _leave_mode() -> void:
	if game_state == GameState.CHOOSING_MOVE:
		overlay_manager.clear_planned_path(selected_unit)
	exit_current_mode()

# The LIFO undo. Thin caller by design (Law #4): every removal goes through the queue panel's own
# cancel, so the move-before-main cascade, the plan revalidate and the hold-only deactivation are
# ITS answers, not a second set beside them. The has() guard is real, not belt-and-braces --
# cancelling the last real order fires revert_if_only_hold, which clears the whole queue out from
# under this loop, and a stale entry would otherwise re-queue a hold and reactivate the squad.
func _pop_last_gesture() -> void:
	var squad: Squad = squad_manager.active_squad
	if squad == null:
		return
	var gesture := squad_manager.last_gesture_actions(squad)
	var replan := _lone_queued_move(gesture)
	if replan != null:
		select_unit(replan.actor, replan.actor.movement.cell)
		begin_move_planning(replan.actor)
		return
	for action in gesture:
		if squad.action_queue.has(action):
			_on_queue_cancel_requested(action)

# The newest gesture when it is one unit's OWN move -- the only shape right-click re-plans instead
# of undoing. A formation stays one decision and pops whole; re-planning one is the ring's Group
# Move, which spends the queued formation itself (#461, begin_group_move_planning).
func _lone_queued_move(gesture: Array[BaseAction]) -> MoveAction:
	if gesture.size() != 1:
		return null
	var move := gesture[0] as MoveAction
	if move == null or move.is_hold_position:
		return null
	return move

# Clicking a unit selects it and opens its action menu. Controlling enemies is deliberately
# still allowed here for hotseat/testing; the AI_TURN lock above is what stops it in play.
# The phase's own click (#739), and the reason "a click on a deployed unit must not open the action
# ring" needs no gate anywhere: _click_idle is the only arm that opens the battle ring, and this
# state never reaches it. What a unit gets instead is the PHASE ring -- squad verbs, Undeploy,
# Inspect -- built by the same MainActionMenu.build_tree, so the squad flow is the one that already
# exists rather than a second one authored for a screen.
#
# An empty DEPLOYMENT cell offers the units still in reserve, which is the dev's own description:
# "click a blank spot and click add, and get a dropdown of all deployable units to bring one in."
# A click anywhere else rests the board, so a mis-click closes whatever was open, and shows the
# clicked tile's card (#1105).
func _click_pre_mission(cell: Vector2i) -> void:
	var target := unit_at_pointer(cell)
	if target != null:
		select_unit(target, cell)
		show_selected_reach(target)
		main_action_menu.show_main_menu(target, get_viewport().get_mouse_position())
		return
	if mission_controller.can_deploy_another() and mission_controller.open_deployment_cells().has(cell):
		hover_info_panel.clear()
		main_action_menu.show_deploy_menu(cell, get_viewport().get_mouse_position())
		return
	clear_selection()
	show_tile_card(cell)

func _click_idle(cell: Vector2i) -> void:
	var target := unit_at_pointer(cell)
	if target == null:
		show_tile_card(cell)
		return
	open_unit_ring(target, cell, get_viewport().get_mouse_position())

# Select a unit and open its ring at `at`. Its doors: a board click, a queue-row click (#1122), the
# F / Shift+F squad cycle (#1038), and a move just queued (#421).
# `cell` is where the cursor sits in TILE_SELECTED -- the unit's projected cell, which is what a
# board click resolved it from.
func open_unit_ring(unit: Unit, cell: Vector2i, at: Vector2i) -> void:
	select_unit(unit, cell)
	game_state = GameState.TILE_SELECTED
	show_selected_reach(unit)
	main_action_menu.show_main_menu(unit, at)

# The camera goes to the unit and its ring opens BESIDE it: the squad cycle, a queue-row click and a move
# just queued. Never on mid-screen, where the glide puts the unit itself (dev, 2026-12-29: "directly
# over the character you're trying to look at"). One spot for all three, wherever the unit was.
func _glide_and_open_ring(unit: Unit) -> void:
	focus_view_on(unit)
	var beside := Vector2(ActionMenuController.BESIDE_UNIT_OFFSET, 0.0)
	open_unit_ring(unit, unit.get_projected_destination(),
			Vector2i(get_viewport().get_visible_rect().size / 2.0 + beside))

# THE INFO CARD (#1105, dev: "Nothing on hover, at all... Clicking a tile brings up the full tile for
# it"). One card, the last request wins; these are its three openers.

# A clicked tile's card. The same tile again closes it, and a click off the map closes it too.
func show_tile_card(cell: Vector2i) -> void:
	if grid.get_cell_tile_data(cell) == null or hover_info_panel.is_showing_tile_at(cell):
		hover_info_panel.clear()
		return
	hover_info_panel.show_tile(cell, GridUtils.cell_world(grid, cell), _card_left_x())

# The unit card while that unit's ring is up. With the dock already showing this unit, the dock IS
# its card, and whatever sits beside it stays.
func show_unit_card(unit: Unit) -> void:
	if unit_info_panel.is_showing_unit(unit):
		return
	hover_info_panel.show_unit(unit, unit.global_position, _card_left_x(), _board())

# The ring's Inspect: the unit in the dock, and the tile it stands on in the card beside it.
func inspect_unit(unit: Unit) -> void:
	unit_info_panel.set_unit(unit, _dock_can_act(unit), _board())
	hover_info_panel.show_tile_of(unit, _card_left_x())

# May the dock CHANGE what `unit` carries (#1351)? A unit you command, and never while playback owns the
# board (the half the queue doors refuse on) or the pre-mission phase is open, whose gear is Loadout's
# to judge on the pre-mission screen. The dock only reads there.
func _dock_can_act(unit: Unit) -> bool:
	return can_control(unit) and not playback_owns_board() and not mission_controller.is_deploying()

# Re-ask that for the unit the dock holds, at the edges of the facts it reads: the playback lock's one
# writer (CameraController.set_playback_locked) and the phase flag's setter. AI_TURN needs no edge: it
# is only entered beside a playback claim, and end_turn clears the dock before an AI turn can end.
func refresh_dock_gate() -> void:
	if unit_info_panel.is_showing():
		unit_info_panel.set_can_act(_dock_can_act(unit_info_panel.current_unit))

# The card parks right of an open dock rather than under it (#68).
func _card_left_x() -> int:
	if unit_info_panel.is_showing():
		return int(unit_info_panel.panel_width()) + 8
	return HoverInfoPanelControl.MARGIN

# WHAT A SELECTED UNIT THREATENS FROM WHERE IT STANDS (#1069, dev: "Selecting a unit, though (for
# us, bringing up the radial menu, and also choosing a move, etc), brings up the unit's attack
# radius from the unit's tile").
#
# It is painted at the CLICK rather than by the ring, because opening the ring draws no overlays of
# its own -- what is on screen while it is up is whatever the last hover left, and TILE_SELECTED's
# hover branch clears nothing and draws nothing. Taking it down needs no door either: every close,
# pick or back-out, runs MainActionMenu._on_menu_cancelled -> clear_selection ->
# clear_selection_overlays, which already owns this layer.
#
# THE PROJECTED CELL, NOT THE BODY'S, because enter_attack_mode already reads
# get_projected_destination() as its own reach origin: a unit with a queued move attacks from where
# it will stand, and the ring's red and the aim's red have to be one answer about one unit.
func show_selected_reach(unit: Unit) -> void:
	if unit == null or not is_instance_valid(unit):
		return
	# NOT FOR AN ENEMY, which a plain click also selects -- the hotseat allowance means the ring
	# opens on anybody. #710 slice 3's ruling holds here exactly as it does on hover: an enemy is
	# read in the ENEMY's own vocabulary, which is the one unbroken purple field, and painting your
	# red over one would be a second picture of the same fact in the colour that means "yours".
	if Team.is_enemy(Team.Faction.PLAYER, unit.get_faction()):
		return
	show_player_reach(unit, unit.get_projected_destination())


# THE select write point (#107) -- the selection is stored, never re-derived from a cell. Its doors:
# a click on the board, right-click re-opening a queued move's planning, a queue-row click, the
# F / Shift+F squad cycle (#1038), and a move just queued (#421).
func select_unit(unit: Unit, cell: Vector2i) -> void:
	last_clicked_cell = cell
	selected_unit = unit
	unit_selected.emit(unit)   # ScenarioDirector's lesson listens (#182)


# F / Shift+F (#1038): the next or previous member of the selected unit's squad, selected the way a
# queue-row click selects one -- the camera goes to them and their ring opens. With nobody selected
# it starts on the first squad that can still act this turn. Only at rest: under a half-made gesture
# (a move being planned, an aim, a pick) the gesture belongs to the unit that started it.
func cycle_squad_member(step: int) -> void:
	if _board_locked_for_player():
		return
	if game_state != GameState.IDLE and game_state != GameState.TILE_SELECTED:
		return
	var next := next_squad_member(_cycle_anchor(), step)
	if next == null:
		return
	main_action_menu.close_ring()
	_leave_mode()
	_glide_and_open_ring(next)


# Who the cycle starts from: the selected unit, while it is still one the player could command.
# selected_unit outlives a closed ring (clear_selection leaves it), which is what lets F carry on
# from the last unit you had up.
func _cycle_anchor() -> Unit:
	if not is_instance_valid(selected_unit):
		return null
	var unit: Unit = selected_unit
	if unit.squad == null or not unit.is_active() or not can_control(unit):
		return null
	return unit


# The squad's standing members in its own order, `step` along from `anchor`, wrapping. No anchor
# starts on the leader of the first squad still able to act -- the order the AI walks them in.
func next_squad_member(anchor: Unit, step: int) -> Unit:
	if anchor == null:
		var squads := AIController.actable_squads(turn_manager.active_faction(), squad_manager)
		return squads[0].leader if not squads.is_empty() else null
	var members: Array[Unit] = []
	for member in anchor.squad.get_members():
		if is_instance_valid(member) and member.is_active():
			members.append(member)
	if members.is_empty():
		return null
	var at := maxi(members.find(anchor), 0)
	return members[posmod(at + step, members.size())]


# F / Shift+F WHILE AIMING (#929): the next or previous attack this unit could aim, across every
# weapon it carries (Unit.aim_options), wrapping. The aim is re-entered on it so its reach repaints,
# and the hover re-asks what it would do. Nothing is equipped until the click. Handed the gate's own
# ground and bodies (candidate_board, candidate_bodies), so a carving that would fizzle from here is never
# offered for a click the queue gate would refuse.
func cycle_aimed_attack(step: int) -> void:
	if game_state != GameState.ATTACK_TARGETING or not is_instance_valid(selected_unit):
		return
	var unit: Unit = selected_unit
	var options := unit.aim_options(aim_intent == AimIntent.WATCH, squad_manager.candidate_board(unit.squad),
			squad_manager.candidate_bodies(unit.squad))
	if options.is_empty():
		return
	var at := _aim_index(unit, options)
	var to := posmod(at + step, options.size()) if at >= 0 else (0 if step > 0 else options.size() - 1)
	var next: Unit.AimOption = options[to]
	unit.active_attack = next.attack
	var source: EquippableData = null if next.source == unit.get_equipped_weapon() else next.source
	enter_attack_mode(unit, aim_intent, source)
	hover_presenter.refresh()


# Where the open aim sits in `options`, or -1 when it is not one of them. The FIRED attack rather than
# the pick, because an aim opened on the default has no pick to compare.
func _aim_index(unit: Unit, options: Array[Unit.AimOption]) -> int:
	var source: EquippableData = aim_source if aim_source != null else unit.get_equipped_weapon()
	var attack := unit.get_fired_attack()
	for i in options.size():
		if options[i].source == source and options[i].attack == attack:
			return i
	return -1


# `firing` is what the aimed attack fires as from the aim's origin (#695), chosen once by the caller.
func _show_aim_strip(unit: Unit, firing: AttackData) -> void:
	var options := unit.aim_options(aim_intent == AimIntent.WATCH, squad_manager.candidate_board(unit.squad),
			squad_manager.candidate_bodies(unit.squad))
	var attack := unit.get_fired_attack()
	var source: EquippableData = aim_source if aim_source != null else unit.get_equipped_weapon()
	var form_name := firing.display_name if firing != null and firing != attack else ""
	aim_strip.show_aim(attack.display_name if attack != null else "",
			source.shown_name() if source != null else "", aim_source != null,
			_aim_index(unit, options), options.size(), form_name)

func _click_choosing_move(cell: Vector2i) -> void:
	var unit := selected_unit
	var moverange := compute_move_range(unit)
	# ...and a LEADER may not take a destination its squad cannot follow to (#1069). Read off the
	# cache enter_move_mode built, exactly as _click_choosing_group_move reads it, so the refusal
	# and the grey tile can never disagree about which cells they mean.
	#
	# A tile the unit could WALK to but the squad refuses ANSWERS BACK since #1070 (dev: "if they try
	# clicking, the tether gives a shake"): the tethers the move would break shake, and the pick stays
	# open so the player can choose again. The board's one refusal that does -- every other one here
	# is still silent, and a click outside the whole range still leaves the mode.
	if unit.is_leader() and unit.has_squad() and not leader_followable.has(cell):
		if leader_stranding.has(cell):
			overlay_manager.shake_tethers()
			return
		exit_current_mode()
		return
	if not unit.is_leader() and moverange.squad_unreachable.has(cell):
		overlay_manager.shake_tethers()
		return
	# Physical reach is the click's business; whether the SQUAD permits landing there is queue_action's.
	var queued := false
	if moverange.reachable.keys().has(cell) or moverange.squad_unreachable.keys().has(cell):
		var path := route_to(unit, moverange, cell)
		var move := MoveAction.new()
		move.init(unit, path, GridUtils.get_terrain_icon_at_cell(grid, path.back()))
		queued = squad_manager.queue_action(unit.squad, move)
		if queued:
			overlay_manager.show_planned_path(unit, move)
			overlay_manager.show_projected_unit(unit, move.destination)
	exit_current_mode()
	if queued:
		_open_ring_after_move(unit)

# A queued move opens that unit's ring, by the door a click on the unit takes (#421, dev 2026-12-27:
# most turns want a main action next). The camera glides to where the unit will stand and the ring sits
# beside it, so it comes up in one place wherever the tile was (dev, 2026-12-28). Called after
# exit_current_mode, which drops the
# selection this sets again. Not when the ring could offer no main action, as when a unit re-plans its
# move behind an attack it already queued; not in dev mode, which is where the board then rests. Group
# Move never comes here: several units have moved, and none of them is the one to ask about.
func _open_ring_after_move(unit: Unit) -> void:
	if not PlayerSettings.is_on(PlayerSettings.Setting.OPEN_MENU_AFTER_MOVE):
		return
	if game_state != GameState.IDLE or not main_action_menu.can_take_main_action(unit):
		return
	_glide_and_open_ring(unit)

func _click_choosing_group_move(cell: Vector2i) -> void:
	var leader := selected_unit
	# The two questions the overlay painted, in the same order: can the leader get there, and can the
	# squad follow. A grey tile shakes the tethers it would break and keeps the pick open, exactly like
	# a single move's (#1070).
	if compute_move_range(leader).reachable.keys().has(cell) and leader_followable.has(cell):
		squad_manager.queue_group_move(leader.squad, cell, _board())
	elif leader_stranding.has(cell):
		overlay_manager.shake_tethers()
		return
	exit_current_mode()

func _click_dev_mode(cell: Vector2i) -> void:
	if dev_controller.is_armed():
		dev_controller.resolve_pending(cell)
		return
	# The pointer resolver, matching _hover_dev_mode -- the editor opens on the sprite you clicked.
	var clicked := unit_at_pointer(cell)
	if clicked != null and dev_overlay != null:
		dev_overlay.unit_editor.edit_unit(clicked)

func _click_attack_targeting(cell: Vector2i) -> void:
	var attacker := selected_unit
	if attacker != null:
		var origin := attacker.get_projected_destination()
		var aiming := attacker.get_fired_attack()   # exactly what declare() will stamp (#102)
		# Directional weapons aim by direction; point weapons need the cell in range AND within
		# the attack's vertical tolerance (#258) -- the board carries the elevations. One predicate
		# since #756, because a directional aim is no longer unconditional: a facing whose spread
		# the terrain truncates to nothing is a dud order, and the hover draws the same answer.
		# Judged in the form it would FIRE from here (#695), the hover's own question.
		var firing: AttackData = Materia.fires(aiming, attacker.state, origin,
				squad_manager.candidate_board(attacker.squad))
		if Reach.can_aim_at(origin, cell, firing, _board()):
			_commit_aim(attacker, origin, cell)
	exit_current_mode() #TODO will need different logic later.  Show enemy stats before trying attack, not exit back to idle after attack, etc

# The click on a legal aim. #47: cells are the target. A legal aim is queueable whether or not a unit
# is there — victims (and terrain effects, #50) are derived at resolve time (#15). Store the AIM only
# (actor + aimed cell); null target = derived later. The one place the two aim verbs part company
# (#413): same legality, same stamp, different order. A watch aims and holds fire.
#
# An aim cycled onto another carried weapon (#929) EQUIPS it first, through the dock's own door: the
# queue gate, the resolver, execution and a replay all read the weapon in hand. The swap is then the
# player's act like a dock equip and recorded as one -- AFTER the queue accepts, so a refused order
# takes its swap with it, unrecorded. A committed swap stays if the order is later undone.
func _commit_aim(attacker: Unit, origin: Vector2i, cell: Vector2i) -> void:
	var source := aim_source
	var held := attacker.get_equipped_weapon()
	var source_index := attacker.inventory.find(source) if source != null else -1
	if source != null and GearVerbs.perform(attacker, GearVerbs.Verb.EQUIP, source_index) != "":
		return
	var queued: bool
	if aim_intent == AimIntent.WATCH:
		queued = queue_overwatch(attacker, cell)
	else:
		queued = squad_manager.queue_action(attacker.squad, AttackAction.declare(attacker, origin, cell))
	if source == null:
		return
	if not queued:
		attacker.equipped_weapon = held   # a restore of what was in hand, not an equip: nothing to record
		return
	loadout_acted.emit(attacker, GearVerbs.name_of(GearVerbs.Verb.EQUIP), source_index)
	if unit_info_panel.is_showing_unit(attacker):
		unit_info_panel.refresh_loadout()

func _click_picking_target(cell: Vector2i) -> void:
	if not target_pick_cells.has(cell):
		exit_current_mode()   # a click OFF the highlighted set cancels -- every pick mode's rule
		return
	# The callback may open ANOTHER pick (rescue picks a body, then the tile to haul it to -- #116).
	# Tearing down unconditionally here would kill that one the instant it opened, with both halves
	# correct in isolation: #103's shape. The generation counter is what sees it.
	var generation := _pick_generation
	_target_pick_callback.call(cell)
	if _pick_generation == generation:
		exit_current_mode()

# ==============================================================================
#  Turn flow
# ==============================================================================

func _on_turn_started(faction: Team.Faction):
	# The whole hand-off rule, shared with the Play API (#1365): ticks, contact, mission check, skip,
	# reset. The redraws below read wards, watches and membership, which nothing after the ticks and
	# the contact sweep touches, so drawing them after the verdict draws the same board.
	var start := TurnBoundary.start_turn(faction, _all_units(), squad_manager, func() -> bool:
		mission_controller.check()
		return mission_controller.is_over())
	refresh_guard_markers()   # the ticks lapsed this faction's Guards -- pull their markers with them
	refresh_watch_markers()   # ...and its untriggered watches (#413)
	refresh_squad_rings()     # a contact ejection changed membership without any signal a redraw hears
	refresh_finished_marks()   # here too, for a start that skips the faction or ends the mission (#1776)
	# The other side moved (#710) -- and AFTER the ticks and the ejection (#1360), which melt ice,
	# lapse effects and split squads, every one of them something the field reads.
	drop_threat_field()
	if start == TurnBoundary.Start.SKIP:
		turn_manager.end_turn(_board().present_factions())
	if start != TurnBoundary.Start.PLAY:
		return
	refresh_end_turn_button()
	turn_banner.show_label("%s Turn" % Team.faction_name(faction))
	start_faction_turn(faction)

# An AI faction claims the board BEFORE the hand-off beat, because its first squad plans INSIDE it
# (#1220 ruling 7): the costliest decision of the turn hides behind the banner, and orders queued on
# an unlocked board would be the player's to click. The lock is not negotiable.
func start_faction_turn(faction: Team.Faction):
	# A board swapped in during either await below (#661) owns its own lock and state now.
	var board: int = scenario_manager.board_generation
	if ai_controller.is_ai_faction(faction):
		game_state = GameState.AI_TURN
		camera_controller.set_playback_locked(true)
		await ai_controller.take_faction_turn(faction, Pacing.TURN_HANDOFF)
		if board == scenario_manager.board_generation:
			camera_controller.set_playback_locked(false)
		return

	game_state = GameState.BETWEEN_TURNS
	await Pacing.beat(self, Pacing.TURN_HANDOFF)
	if board != scenario_manager.board_generation:
		return
	game_state = _base_state()

	#TODO This should probably be it's own game state - IN_MENU or something.
	#Can call an end menu function from the popup hide that calls update visuals instead.
	#Right now, mouse icon changes while menu is up and you hover around, so a new state could be used to stop erratic behavoir like that

func end_turn():
	scenario_manager.note_play()   # the burn, the round and the hand-off all change the board (#1182)
	var board: int = scenario_manager.board_generation
	await order_executor.apply_end_of_turn_tiles(turn_manager.active_faction())
	if board != scenario_manager.board_generation:
		return   # the board this turn ended on is gone (#661)
	mission_controller.check()   # a burning tile can take the last unit (#96)
	if mission_controller.is_over():
		return
	clear_selection()
	unit_info_panel.clear()
	turn_manager.end_turn(_board().present_factions())

# The bottom-right End Turn button's one caller (#189) -- same guard `_on_queue_execute_requested`
# uses. Still load-bearing after #541 took the button off the AI turn: it stays up over a finished
# mission and behind a menu, and a press arriving there is what this refuses.
#
# It also ASKS when there is anything left to do (dev call, #467). The question is
# `faction_all_squads_acted` -- the same predicate that decides whether the button is flashing --
# so a flashing button never interrupts and a still one always does. Re-checked after the await
# because a card is a frame boundary and the turn may have ended underneath it.
func _on_end_turn_button_pressed() -> void:
	if _board_locked_for_player():
		return
	if not squad_manager.faction_all_squads_acted(turn_manager.active_faction()):
		var sure: bool = await ConfirmCard.ask(self,
			"Some of your squads still have actions left. End the turn anyway?",
			"End Turn", "Keep Playing")
		if not sure or _board_locked_for_player():
			return
	# An open aim or pick ends with the turn, as a right-click ends it (#1572): end_turn only rests the
	# state, so the aim strip, its paint and the pick outlived it. Here, not in end_turn, which the AI's
	# turn and a replay end through too.
	if game_state != _base_state():
		_leave_mode()
	end_turn()

# The round's end is TurnBoundary.end_round, in the order it states (the weather's strike, the gas,
# the tiles; #1335, #1660). GasMirror polls the gas store, so only the tiles are redrawn here.
func _on_round_completed() -> void:
	TurnBoundary.end_round(_board(), gas_field, terrain_states)
	overlay_manager.redraw_terrain_live(terrain_states)
	mission_controller.advance_round()   # the mission clock's ONE tick (#101); the turn-start check() sees it

# The board is fully hands-off for the player while an AI faction resolves its turn, while the
# end-of-mission card is up, and while Mission Select is up.
#
# playback_locked is the AUTHORITY on the first of those, never game_state (#484). The two are written in
# one block by start_faction_turn, but game_state is TRANSIENT -- set_dev_mode and clear_board both
# rest it on _base_state() from anywhere, AI turn or not -- so reading the state alone let a dev-mode
# toggle mid-enemy-phase report the board unlocked while the camera was still AI-owned. That pair is
# the one combination battle3d's two camera gates may never see at once: _update_pointer writes the
# hidden 2D camera when this is false and _mirror_camera reads it when playback_locked is true, so they
# chased each other to the pan limit on every mouse move. Asking the flag makes the pair
# unrepresentable rather than merely unreached, whatever writes game_state next.
func _board_locked_for_player() -> bool:
	return playback_owns_board() or menu_is_up()

# The two halves, named because since #520 they have DIFFERENT readers. Playback owning the board
# is compatible with the player still zooming (dev, 2026-08-26: "let the player zoom in and out
# freely during AI turns and battle"); a menu being up is not, since the surface on screen wants
# the wheel for itself. battle3d gates the rig's zoom on menu_is_up() alone for exactly that.
#
# Split rather than duplicated: _board_locked_for_player is COMPOSED of these, so there is no
# second answer to the whole question -- only names for its parts.
func playback_owns_board() -> bool:
	return camera_controller.playback_locked or game_state == GameState.AI_TURN

# A full-screen surface is up, so the board behind it is not the player's to click.
#
# THE PRE-MISSION SCREEN JOINS THIS RATHER THAN EATING CLICKS ITSELF (#740): this predicate is what
# both click doors ask, plus the camera rig's manual-input gate (a WASD poll no Control can catch),
# so joining it locks all three at once and unlocks all three the moment the player toggles to the
# board preview. #740 also said a click a Control catches still reaches the 3D view; a real click on
# the 3D scene says it does not (test_hud_clicks_stay_off_the_board), and every HUD surface relies on
# that (test_hud_catches_its_clicks).
#
# It reads VISIBILITY, not existence: hiding the screen IS the board preview.
func menu_is_up() -> bool:
	if game_state == GameState.MISSION_OVER or game_state == GameState.MENU:
		return true
	return mission_controller.deployment_menu_is_up()

func can_control(unit: Unit) -> bool:
	if unit == null:
		return false
	if game_state == GameState.DEV_MODE:
		return true
	return RulesService.command_block_reason(unit, turn_manager.active_faction()) == ""

# Bring the view back to `unit` (#471). The action ring does NOT lock the board, so the player can
# pan anywhere while it is open — and a COMMITTED order is about the unit, not about wherever the
# camera drifted to. Of the ring's two ways out only a terminal pick calls this: backing out
# deliberately leaves the view where the player put it. The doors that open a ring by a glide call it
# too: a queue row, the squad cycle, and a move just queued (#421).
#
# The PROJECTED destination, not movement.cell. That is already what every gate and every pick
# layer means by "where this unit acts from" (#124/#126), so a queued move is followed rather than
# second-guessed here.
#
# The 3D host GLIDES there (battle3d._center_rig_on, since #520). The flat camera still SNAPS (dev
# call 2026-08-22): center_on_position's lock_manual_input would refuse the player's own camera on
# the way in — the wrong answer for someone who just gave an order.
func focus_view_on(unit: Unit) -> void:
	if unit == null or not is_instance_valid(unit):
		return
	focus_view_on_cell(unit.get_projected_destination())

# The door above with the cell already in hand (#955 part 3). Neither half asks whether the board is
# locked -- a caller that can fire while it is must ask first (look_at_next_zone does).
func focus_view_on_cell(cell: Vector2i) -> void:
	# A 3D host owns the visible camera and answers the signal below for it; THIS camera is hidden
	# there, and battle3d._update_pointer snaps it per motion to park the info card, so writing it
	# here would only mis-anchor that card. Same flag and the same reason CameraController's WASD
	# poll stands down on (#176 4d).
	if not board_input_delegated:
		camera_controller.snap_to_position(GridUtils.cell_world(grid, cell))
	view_focus_requested.emit(cell)

# An objectives-panel zone row was clicked (#955 part 3): the camera goes to the next drawn zone of
# that kind, in drawn order and wrapping, aimed at the cell its emblem stands on. Refused while the
# board is locked, since that panel stays up through enemy turns, the pass and the mission's end.
var _zone_look_turn: Dictionary[int, int] = {}

func look_at_next_zone(kind: int) -> void:
	if _board_locked_for_player():
		return
	var zones: Array[Dictionary] = []
	for zone in overlay_manager.drawn_zones:
		if int(zone["kind"]) == kind:
			zones.append(zone)
	if zones.is_empty():
		return
	var turn: int = _zone_look_turn.get(kind, 0) % zones.size()
	_zone_look_turn[kind] = turn + 1
	var cells: Array[Vector2i] = []
	cells.assign(zones[turn]["cells"])
	focus_view_on_cell(ZoneMarks.emblem_cell(cells))

# ==============================================================================
#  Modes — entering and leaving
# ==============================================================================

# The Move GESTURE, as against enter_move_mode's bare mode entry below (which several presentation
# suites use purely to paint the overlay -- folding this in would start deleting their orders).
# Re-planning SPENDS the order it replaces (#417), so backing out of the pick leaves no move;
# revert_if_only_hold goes with the cancel or a hold-only queue strands the squad active.
# The CALLER owns the selection -- _click_choosing_move reads selected_unit, and both doors have it
# already: the menu opened on a click, the right-click cycle selects before it calls here.
func begin_move_planning(unit: Unit) -> void:
	if unit.has_action_type_queued(BaseAction.ActionType.MOVE):
		squad_manager.cancel_move_for_unit(unit)
		squad_manager.revert_if_only_hold(unit.squad)
	enter_move_mode(unit)

# The Group Move GESTURE, the squad-shaped twin of begin_move_planning (#461): re-planning a
# formation SPENDS the one it replaces, so backing out of the pick leaves the squad with no moves
# rather than the formation it was about to change. The guard is here rather than inside
# cancel_squad_moves because the rollback's caller wants it unconditional -- see there.
func begin_group_move_planning(unit: Unit) -> void:
	for member in unit.squad.get_members():
		if member.has_action_type_queued(BaseAction.ActionType.MOVE):
			squad_manager.cancel_squad_moves(unit.squad)
			break
	enter_group_move_mode(unit)

func enter_move_mode(unit: Unit):
	_move_mode_range_key = []   # entry always searches fresh, whatever an earlier entry kept
	var moverange := move_mode_range_for(unit)
	game_state = GameState.CHOOSING_MOVE
	if unit.has_squad():
		draw_squad_cohesion(unit.squad, unit.squad.leader.get_projected_destination())
	var standable := get_move_range(moverange, unit)
	# A LEADER MAY NOT STRAND A SQUADMATE (#1069, dev: "we need to block the user from even being
	# able to make moves with a squad leader that leaves a member of their squad without any legal
	# moves"). Measured: it could, and by construction rather than by oversight --
	# compute_move_range builds a cohesion field only for a NON-leader, so a leader's
	# squad_unreachable is always empty, and SquadPlanValidator._check_leader_range iterates the
	# plan's MOVE ACTIONS, so a member who queues nothing is invisible to it. The leader walked off,
	# the plan validated clean, and enforce_contact ejected everybody after the fact.
	#
	# Group move already asked exactly this question at its own mode entry, of the same solver, and
	# followable_destinations already counts "stay put" as a placement -- which is the semantics an
	# individual move needs. So this is the same sweep at the same moment, and the cache is shared.
	var green := standable
	if unit.is_leader() and unit.has_squad():
		var split := leader_range_split(unit, standable)
		_cache_leader_split(split)
		green = split["green"]
		overlay_manager.show_overlay(OverlayManager.OverlayType.INVALIDMOVE, split["blocked"],
				OverlayManager.ATLAS_COORDS)
	overlay_manager.show_overlay(OverlayManager.OverlayType.MOVE, green, OverlayManager.ATLAS_COORDS)
	# From where the body IS, until the pointer names a candidate -- HoverPresenter moves it to each
	# hovered destination. The mode was entered by cancelling any queued move, so the body's cell and
	# its projected one are the same here.
	show_player_reach(unit, unit.movement.cell)
	if not unit.is_leader():
		var unreachable = moverange.squad_unreachable.keys()
		overlay_manager.show_overlay(OverlayManager.OverlayType.INVALIDMOVE, unreachable, OverlayManager.ATLAS_COORDS)

func enter_group_move_mode(unit: Unit):
	game_state = GameState.CHOOSING_GROUP_MOVE
	if unit.has_squad():
		draw_squad_cohesion(unit.squad, unit.squad.leader.get_projected_destination())
	# The SQUAD's range, not the leader's: what the slowest member cannot follow into cohesion gets
	# the same grey as a squadmate's own out-of-range tiles. Swept once here — per-SQUAD work, the
	# same cost for one destination as for forty — and the hover and click read the result.
	group_move_range = compute_move_range(unit)
	var split := leader_range_split(unit, get_move_range(group_move_range, unit))
	_cache_leader_split(split)
	overlay_manager.show_overlay(OverlayManager.OverlayType.MOVE, split["green"], OverlayManager.ATLAS_COORDS)
	show_player_reach(unit, unit.movement.cell)   # the leader's own cell; the pointer moves it
	overlay_manager.show_overlay(OverlayManager.OverlayType.INVALIDMOVE, split["blocked"],
			OverlayManager.ATLAS_COORDS)

# What the aim being taken will PRODUCE (#413). Overwatch is declared through the normal targeting
# flow — same reach, same facing, same overlay, same legality — and diverges at exactly one line:
# which order the click queues. A second GameState would have been a second copy of the whole
# aiming handler for one branch, so the mode carries the verb instead.
enum AimIntent { FIRE, WATCH }
var aim_intent: AimIntent = AimIntent.FIRE
# The carried weapon the aim fires from when it is NOT the one in hand (#929, the F cycle); null for
# the held one, which is every aim the ring opens. enter_attack_mode is its one writer. Every read that
# asks the firing weapon asks with it held (Unit.with_weapon_in_hand), and the click equips it for real.
var aim_source: EquippableData = null
# What the hovered aim would DO, as a whole plan (#929): the health bars read it in place of the queued
# plan while an aim stands. The hover writes it; the aim's exit drops it.
var aim_forecast: ResolvedPlan = null
var aim_strip: AimStrip

# Aiming a WATCH rather than a shot (#413). A named door so no caller has to reach through the
# untyped `game` ref for the enum -- and so "declare an overwatch" reads as one act at the menu.
func enter_overwatch_mode(unit: Unit):
	enter_attack_mode(unit, AimIntent.WATCH)

func enter_attack_mode(unit: Unit, intent: AimIntent = AimIntent.FIRE, source: EquippableData = null):
	game_state = GameState.ATTACK_TARGETING
	aim_intent = intent
	aim_source = source
	var aiming := unit.get_fired_attack()
	# The reach layer is the whole range and NEVER changes. What an aim will actually affect is
	# pulsed by HoverPresenter instead -- one tile per cell means any marker drawn here erases the
	# range underneath it, which is exactly what wiped whole ForwardWide lanes. Its COLOR does
	# change (#123 follow-up) -- green for a heal, red otherwise -- which is a paint choice, not a
	# cell-membership one, so it doesn't touch that invariant. Neither does the vertically-BLOCKED
	# state (#258): membership stays the full union, blocked cells just wear a distinct tile.
	# Since #591 the fill also forks on the VERB -- a watch paints its own colour, so declaring and
	# firing stop looking identical -- which is the intent's first reader before the click.
	overlay_manager.set_aim_colors(aiming, intent == AimIntent.WATCH)
	var reach_origin := unit.get_projected_destination()
	# A directional reach is its spread, so it is drawn for the form the cast would FIRE here (#695),
	# the hover's own chooser on the hover's own ground.
	var firing: AttackData = Materia.fires(aiming, unit.state, reach_origin, squad_manager.candidate_board(unit.squad))
	_show_aim_strip(unit, firing)   # and the strip names that form, off the same choice
	overlay_manager.show_attack_reach(
		Reach.get_all_attack_cells_from(reach_origin, firing),
		Reach.blocked_cells_from(reach_origin, firing, _board()))
	_show_source_edges(unit, aiming)

# The aimed carving's materia sources (#699; dev, 2026-11-08: only while choosing an attack that needs
# them, and never outside where the unit can walk). A weapon attack or a damageless formless carving
# draws none, and the F cycle repaints through enter_attack_mode. Cleared with the reach
# (clear_selection_overlays).
func _show_source_edges(unit: Unit, aiming: AttackData) -> void:
	var carving := aiming as TransmutationData
	var elements: Array[Elemental.Element] = []
	if carving != null:
		elements = carving.empowering_elements()
	if elements.is_empty():
		overlay_manager.clear_source_edges()
		overlay_manager.clear_source_reach()
		return
	var board := _board()
	overlay_manager.show_source_edges(
			Materia.sources_within_walk(unit.movement.cell, move_mode_range_for(unit), elements, board), board)
	# ...and the reach those sources must lie in (#1319), round the cell the cast is made from.
	var reach: Array[Vector2i] = []
	for cell: Vector2i in Materia.reach_cells(unit.get_projected_destination()):
		if board.has_ground(cell):
			reach.append(cell)
	overlay_manager.show_source_reach(reach, OverlayManager.reach_element(elements))

# Generic "pick one highlighted unit" mode (rescue, future targeted actions):
# overlay the candidates' cells, hand the clicked unit to on_pick. Attack targeting stays
# its own mode — directional aiming doesn't fit this shape.
# mark_candidates false means the CALLER is already marking them some other way (#442: join-squad's
# pulsing rings). target_pick_cells is filled either way -- _click_picking_target validates against
# it, so suppressing the draw must never suppress the click.
func enter_target_pick_mode(candidates: Array[Unit], on_pick: Callable, mark_candidates := true) -> void:
	# A SPECIALIZATION of the cell pick, not a mode of its own (#116): the click validation was always
	# cell-shaped underneath, and what makes this the unit flavour is the two lines below -- mapping
	# the clicked cell back to a unit, and refusing when there is none there. Keeping that rule HERE
	# is what lets the cell pick accept an EMPTY cell, which a rescue's bank is by definition.
	#
	# unit_at_pointer, not get_unit_at_cell (#126): this is a POINTER question, and the board draws one
	# sprite per unit at its PROJECTED cell. The last click handler that still resolved against the live
	# board -- which made a rescue aimed at a shoved body's landing cell hit nothing at all.
	var to_unit := func(cell: Vector2i) -> void:
		var picked := unit_at_pointer(cell)
		if picked != null:
			on_pick.call(picked)
	enter_cell_pick_mode(_unit_cells(candidates), to_unit, mark_candidates)

# Generic "pick one highlighted CELL" mode (#116's rescue haul is its first caller): overlay the
# cells, hand the clicked one to on_pick. `flash` pulses them, which is what the dev asked a tile
# pick to look like -- defaulted OFF so every unit pick above is bit-for-bit unchanged, and stated at
# the one call site that wants it rather than inferred from which flavour is running.
func enter_cell_pick_mode(cells: Array[Vector2i], on_pick: Callable, mark := true,
		flash := false) -> void:
	game_state = GameState.PICKING_TARGET
	_pick_generation += 1
	target_pick_cells = cells
	_target_pick_callback = on_pick
	if mark:
		overlay_manager.show_overlay(OverlayManager.OverlayType.ATTACK, target_pick_cells, OverlayManager.TARGET_ATLAS_COORDS)
		overlay_manager.set_pick_flash(flash)

func set_dev_mode(active: bool):
	# Intent first: exit_current_mode's clear_selection rests the board on _base_state.
	dev_mode_enabled = active
	exit_current_mode()
	dev_mode_changed.emit(active)

func exit_current_mode():
	# The PICK only while the state still says an aim is open, the one time a pick exists: the AI
	# drops its own once it has queued (#1598).
	if game_state == GameState.ATTACK_TARGETING:
		_clear_aiming_pick()
	# The rest of the aim on EVERY exit (#1572): the pause rows and Return to Title move the state off
	# ATTACK_TARGETING before tearing the board down, and the strip then outlived the board.
	aim_intent = AimIntent.FIRE   # the verb dies with the aim, same as the pick
	aim_source = null   # ...and so do the weapon it was looked at with and what it would do (#929)
	aim_forecast = null
	aim_strip.hide_aim()
	# ...and so does its paint (#591). The HOVER layer is shared with PICKING_TARGET, so a watch
	# aim left standing here would tint the next rescue's tile pick in the watch's colours.
	overlay_manager.set_aim_colors(null, false)
	overlay_manager.clear_target_pulse()
	overlay_manager.clear_aim_flash()
	overlay_manager.clear_ring_pulse()
	overlay_manager.set_pick_flash(false)   # #116's tile-pick flash; idempotent when none is running
	overlay_manager.clear_sight_trace()
	overlay_manager.clear_hover_move_path()
	# The reach lines go with the gesture that drew them (#1069). The hover sweep clears them on
	# every cell change, but leaving a mode is not a cell change -- a click commits at the cell the
	# pointer is already on, so nothing would come along afterwards to take them down.
	overlay_manager.clear_reach_lines()
	# Squad Up's count (#1070). A count the closing join has already SETTLED is left to fade on its own.
	overlay_manager.clear_squad_count()
	last_clicked_cell = GridUtils.NO_CELL
	selected_unit = null
	leader_followable = {}
	leader_stranding = {}
	group_move_range = {}
	move_mode_range = {}
	_move_mode_range_key = []
	clear_selection()
	if squad_manager.active_squad != null:
		squad_manager.validate_squad_plan(squad_manager.active_squad)
		overlay_manager.redraw_planned_paths()
		overlay_manager.redraw_projected_units()
		refresh_action_queue(squad_manager.active_squad)
	else:
		preview_ground()   # no queue to redraw the ground, so a closed aim's ghosts go here (#1601)

# Aiming is over — committed or cancelled — so the pick dies with the mode it belonged to. Since
# #102 no queued order reads it (each carries its own stamped fired_attack). One reader outside
# aiming remains: a RUNE counters with its live pick (RuneData.counter_attack), so clearing this
# changes what a rune answers with -- expected, per the dev (2026-10-21). Otherwise it stops a
# spent pick from surviving into next turn's menu gates and overlays.
func _clear_aiming_pick() -> void:
	if selected_unit != null:
		selected_unit.active_attack = null

# Where the board rests when nothing is happening: dev mode if the dev asked for it, else IDLE.
# What the board RESTS at once a mode ends -- read by clear_selection, and therefore by every
# exit_current_mode. It reads INTENT flags rather than game_state, which it is the writer of: a
# squad pick during the phase leaves game_state at PICKING_TARGET, so anything derived from that
# would rest the board on IDLE and drop the player out of the phase mid-placement (#739).
#
# DEV_MODE still wins outright: F1 during deployment is the dev reaching for the brush, and
# DevController.brush_armed/spawn_armed read that member by name.
func _base_state() -> GameState:
	if dev_mode_enabled:
		return GameState.DEV_MODE
	return GameState.PRE_MISSION if mission_controller.is_deploying() else GameState.IDLE

func clear_selection():
	game_state = _base_state()

	target_pick_cells = []
	_target_pick_callback = Callable()   # drop captured refs

	overlay_manager.clear_selection_overlays()   # the squad's lines too (#1070)
	if squad_manager.active_squad == null:
		clear_selection_icons()

# ==============================================================================
#  Queueing orders
# ==============================================================================

# The no-argument main-action verbs differ only by which BaseAction subclass gets instantiated,
# so they share one queue path (dev call 2026-07-28). Rescue/capture stay
# separate on purpose — they take real arguments (a unit, a cell), and forcing them
# through this signature would just move the branching into a parameter bag.
func queue_simple_action(unit: Unit, type: BaseAction.ActionType):
	var action := _make_simple_action(type)
	if action == null:
		push_error("queue_simple_action: no class registered for %s" % BaseAction.ActionType.keys()[type])
		return
	action.init(unit)
	squad_manager.queue_action(unit.squad, action)
	clear_selection()

# A match rather than a class dictionary: class references aren't const-foldable, and this keeps
# every branch statically typed. An unregistered type returns null and is a loud failure above.
func _make_simple_action(type: BaseAction.ActionType) -> BaseAction:
	match type:
		BaseAction.ActionType.RELOAD:
			return ReloadAction.new()
		BaseAction.ActionType.REV:
			return RevAction.new()
		BaseAction.ActionType.BURROW:
			return BurrowAction.new()
	return null

# The cell comes from the PROJECTED destination, so a capture queued behind a move claims the
# tile the move ends on (#96 slice 3).
func queue_capture(unit: Unit):
	var capture := CaptureAction.new()
	capture.init(unit, unit.get_projected_destination(), mission_controller.mission)
	squad_manager.queue_action(unit.squad, capture)
	clear_selection()

# `landing` is where the body ends up — the cell the player picked for a haul (#116), or the body's
# own cell when it can stand where it lies. Passed rather than derived here: the choice belongs to
# whoever made it, and the order carries it as a frozen stamp (CaptureAction's precedent).
func queue_rescue(rescuer: Unit, target: Unit, landing: Vector2i) -> void:
	var rescue := RescueAction.new()
	rescue.init(rescuer, target, landing)
	squad_manager.queue_action(rescuer.squad, rescue)

func queue_guard(guarding_unit: Unit, ward: Unit) -> void:
	var guard := GuardAction.new()
	guard.init(guarding_unit, ward)
	squad_manager.queue_action(guarding_unit.squad, guard)

# The watch's declaration (#413). Stamps the aim and the chosen attack exactly as AttackAction.declare
# does — a watch that re-picked its attack later would be a Law #2 break, not a convenience.
func queue_overwatch(watching_unit: Unit, cell: Vector2i) -> bool:
	var watch := OverwatchAction.new()
	watch.init(watching_unit, cell, watching_unit.get_fired_attack())
	return squad_manager.queue_action(watching_unit.squad, watch)

# ==============================================================================
#  The action-queue panel
# ==============================================================================

func _on_queue_execute_requested():
	if _board_locked_for_player():
		return
	var squad := squad_manager.active_squad
	if squad == null:
		return
	# An open aim or pick was gated on a squad that had not acted, and the pass changes that answer
	# under it: left open, one more click queued a second action for the spent squad (#1556). Only
	# when one IS open: leaving from rest redraws the ghosts, and a refused press mid-flash would
	# swap the ghost it is shaking (#1150).
	if game_state != _base_state():
		_leave_mode()
	order_executor.execute_orders(squad.get_leader())

func _on_queue_cancel_requested(display_action: BaseAction):
	if _board_locked_for_player():
		return
	if display_action == null or display_action.actor == null:
		return
	var unit: Unit = display_action.actor
	var squad: Squad = unit.squad
	if squad == null:
		return

	if display_action.action_type == BaseAction.ActionType.MOVE:
		# Cancelling a move also cancels the unit's main action: the main is planned from the
		# POST-move position (move-before-main rule), so without the move it's stale — wrong
		# origin/range, and nothing re-validates it. The combo cancels as a unit.
		squad_manager.cancel_move_for_unit(unit)
		_cancel_stored_main_action(unit, squad)
	elif display_action.is_main_action():
		# Every stored main action cancels the same way — displayed attacks are DERIVED volley
		# members (rebuilt each resolve), so removing the stored aim re-derives the volley and
		# its counters away. Derived-only rows (counters) aren't mains; their X stays inert.
		_cancel_stored_main_action(unit, squad)

	# Any cancel that strips the squad down to only hold-position moves (or nothing real) ends its
	# activation, exactly like the other cancel paths. Without this the X button left hold-only
	# squads "active", keeping the queue open and blocking selection of another squad.
	squad_manager.revert_if_only_hold(squad)

# A click on a queue row (#1122, dev: "jump to that unit in game, with the action menu brought up,
# to requeue that action"). It SPENDS the order through the X's own path, the #417 rule -- the ring
# hides every main action while one is queued, so a ring opened over the order could offer nothing
# to requeue it with. Then the view goes to the unit and its way back in opens: move planning for a
# move (dev: straight there, as right-click's re-plan does), the ring for anything else, beside
# where the camera is taking the unit. A row that is not an order has
# nothing to spend, so the click only looks -- except a HOLD (#1158): no order, but the unit's move
# slot, empty, so it re-plans like any move row, main action included.
func _on_queue_row_clicked(action: BaseAction) -> void:
	if _board_locked_for_player():
		return
	if action == null or not is_instance_valid(action.actor):
		return
	var unit: Unit = action.actor
	_leave_mode()
	var leads_back := action.is_reorderable() or action.action_type == BaseAction.ActionType.MOVE
	if not leads_back or not can_control(unit):
		focus_view_on(unit)
		return
	# BEFORE the ring: build_tree snapshots the options at open.
	_on_queue_cancel_requested(action)
	if action.action_type == BaseAction.ActionType.MOVE and unit.state.walk_block_reason() == "":
		focus_view_on(unit)
		select_unit(unit, unit.movement.cell)
		begin_move_planning(unit)
		return
	_glide_and_open_ring(unit)

func _cancel_stored_main_action(unit: Unit, squad: Squad) -> void:
	for action in squad.action_queue.duplicate():
		if action.actor == unit and action.is_main_action():
			squad_manager.remove_action(squad, action)
			return

func _on_queue_reorder(action_type: BaseAction.ActionType, ordered_actors: Array) -> void:
	if _board_locked_for_player():
		return
	var squad: Squad = squad_manager.active_squad
	if squad == null or not is_instance_valid(squad):
		return
	squad.reorder_by_actor(action_type, ordered_actors)
	refresh_action_queue(squad)   # re-resolve + redraw: the queue now reflects the new order

func refresh_action_queue(squad: Squad):
	if squad == null:
		squad_action_queue_control.show_display_entries([])
		overlay_manager.clear_terrain_preview()
		overlay_manager.clear_knockback_preview()
		overlay_manager.clear_guard_preview()
		overlay_manager.clear_watch_preview()
		overlay_manager.clear_queued_strikes()
		squad_action_queue_control.set_execute_state(SquadActionQueueControl.ExecuteState.DISABLED)
		var none: Array[BaseAction] = []
		squad_action_queue_control.set_refusals(none)
		return
	# A running pass owns its plan (#361). Every order is still in the queue until _end_squad_turn,
	# so a re-derive mid-pass re-simulates attacks that have ALREADY landed — _hypo_for seeds from
	# live HP, so their damage is counted twice. Refused here rather than at the death handler that
	# happens to be the loudest caller: the rows, the shove/deposit overlays, validate's is_valid
	# writes and GuardAction.resolved_spent all hang off this one call. The null-squad branch above
	# is a different question ("there is no squad to show") and still clears — a mission ending
	# mid-pass must empty the panel.
	if order_executor.executing_plan != null:
		return
	# ONE resolve feeds both the queue rows and the board preview — they used to resolve
	# independently, doubling every refresh (docs/performance.md).
	var plan := squad_manager.resolve_plan(squad, _board())
	# Re-validate AFTER the resolve and WITH the plan: the resolve that expanded each aim is what
	# knows whether it still hits anyone, in the order the aims land.
	squad_manager.validate_squad_plan(squad, plan)
	squad_action_queue_control.show_display_entries(ActionQueueDisplayEntry.build_for(squad, plan))
	_preview_plan_effects(plan)
	# The fourth moment a Guard's markers can move, and the one #450 added: a plan change. The ward
	# SHIELD is an OverlayIcon that re-reads its projected cell every frame, while the blocker's
	# ARROW is a static sprite -- so queueing a move for either end walks the shield off and leaves
	# the arrow pointing where the unit used to be. AFTER the resolve above, because a projection
	# reads published knockback and that is what publishes it.
	refresh_guard_markers()
	# ...and the fifth moment a WATCH mark can move (#810): a queued blow that will break a standing
	# watch must stop drawing its footprint now, not when it lands. Takes the plan the resolve above
	# produced -- the cache read would be the same object, but passing it says which pass answered.
	refresh_watch_markers(plan)
	# Whether Execute is on offer at all, and then whether it would be refused (#1121). A refused plan
	# still takes the press -- execute_orders refuses it out loud -- while one not on offer never can:
	# a hold-only squad whose press arrived would run its hold-only plan.
	var offered: bool = (squad_manager.active_squad == squad
		and not squad_manager.only_hold_actions(squad)
		and not _board_locked_for_player())
	squad_action_queue_control.set_refusals(squad_manager.refused_orders(squad))
	if not offered:
		squad_action_queue_control.set_execute_state(SquadActionQueueControl.ExecuteState.DISABLED)
	elif squad_manager.squad_has_invalid_actions(squad):
		squad_action_queue_control.set_execute_state(SquadActionQueueControl.ExecuteState.REFUSED)
	elif _squad_all_committed(squad):
		squad_action_queue_control.set_execute_state(SquadActionQueueControl.ExecuteState.ALL_COMMITTED)
	else:
		squad_action_queue_control.set_execute_state(SquadActionQueueControl.ExecuteState.READY)

# The mission-status HUD (#134). Called from MissionController's write points (check, capture,
# advance_round, apply_scenario, reset, and the test-only set_objectives/set_lose_conditions) plus
# the dev Scenario tab's live objective toggle — the refresh_action_queue pattern, not a signal. A
# board that declares nothing (sandbox, cleared) hides the panel.
#
# The gate asks about lose conditions too (#101): a mission may author a clock and NO objectives, and
# hiding its countdown is exactly the unplayable case the clock's own fork ruled against.
func refresh_mission_status() -> void:
	var instruction := scenario_director.active_instruction()   # tutorial row (#182) rides the same panel
	# Asks about everything the panel can draw (#101's trap), the air's reading included (#1324).
	if mission_controller.objectives.is_empty() and mission_controller.lose_conditions.is_empty() \
			and instruction == "" and Atmosphere.is_normal(scenario_manager.air_reading()):
		mission_status_panel.clear()
		return
	mission_status_panel.show_status(mission_controller.mission, _board(), instruction)

# The bottom-right End Turn affordance (#189): whether it is OFFERED, and whether it flashes with the
# SAME Pulse cue as Execute Orders once every squad on the active faction has acted or waited.
# Called from has_acted's write points (SquadManager.set_has_acted's callers), the turn handoff and
# every active_squad change -- the refresh_mission_status pattern above (#134), a write-point call.
# The finished ticks read the same facts, so they are redrawn from here (#1776).
func refresh_end_turn_button() -> void:
	refresh_finished_marks()
	var faction: Team.Faction = turn_manager.active_faction()
	var ai_turn: bool = ai_controller.is_ai_faction(faction)
	# #541: not on an AI faction's turn -- read off the ACTIVE FACTION, which names whose turn it is from
	# the handoff on (an AI faction also claims the board before its beat since #1220) -- and not while a squad's
	# plan is open, where it sits under Execute and reads as the same red button. A cinematic (#722)
	# and the pre-mission phase hide it too, through set_battle_hud_hidden below.
	end_turn_button.set_offered(not ai_turn and squad_manager.active_squad == null)
	# The FLASH. Same predicate the early-press confirm reads, which is what makes "it is flashing"
	# and "it will not ask" the same fact.
	var urgent: bool = (not _board_locked_for_player()
		and not ai_turn
		and squad_manager.faction_all_squads_acted(faction))
	end_turn_button.set_urgent(urgent)

# Who wears the finished tick (#1776): every standing unit of the active faction whose squad has spent
# its turn. Nobody on an AI faction's turn, and nobody while a pass plays, when the crown is down too.
# Read off the SQUADS, not the units: a board being torn down keeps its units after its squads go.
func finished_units() -> Array[Unit]:
	var finished: Array[Unit] = []
	var faction: Team.Faction = turn_manager.active_faction()
	if ai_controller.is_ai_faction(faction) or order_executor.executing_plan != null:
		return finished
	for squad: Squad in squad_manager.squads:
		if not squad.has_acted or squad.leader.get_faction() != faction:
			continue
		for member: Unit in squad.get_members():
			if member.is_active():
				finished.append(member)
	return finished

func refresh_finished_marks() -> void:
	overlay_manager.redraw_finished_marks(finished_units())

# The threat preview queues and rolls back (#710), so its writes round-trip and repaint nothing.
func _on_active_squad_changed(_squad: Squad) -> void:
	if squad_manager.previewing:
		return
	refresh_end_turn_button()

# THE CINEMATIC OWNS THE FRAME (#722). Called from CameraController's playback_cinematic setter --
# the one edge, since that field is cleared on both lock edges and published once per pass.
#
# A DECLARED SET, never `ui_layer.visible = false`: MissionStatusPanel stays up (objectives, the
# build stamp and #182's tutorial instruction row -- a lesson's current instruction has to survive
# the moment the lesson is being demonstrated), and #545's skip affordance is outside this set by
# construction rather than by having to discover it.
#
# Each surface conjoins the flag into its OWN gate rather than being written here (visual-clarity's
# "one gate, no second visibility expression"), which is what keeps a mid-pass re-show impossible:
# the info card is re-shown by every click and redraws itself as its unit walks, and a player's own
# Execute never leaves game_state IDLE.
func set_hud_hidden_for_playback(hidden: bool) -> void:
	set_battle_hud_hidden(hidden)
	hover_info_panel.set_hidden_for_playback(hidden)
	unit_info_panel.set_hidden_for_playback(hidden)

# The TURN-shaped half of it, on its own (#739) -- what is meaningless when nobody is taking a turn.
# The pre-mission phase hides exactly these two and leaves the readouts up, which is not a smaller
# version of the cinematic's answer but a different question: a cinematic is nobody LOOKING, the
# phase is nobody ACTING. The readouts staying up is also what #740 needs, since its board preview
# inspects enemies through the panel this would otherwise have hidden -- and a hidden panel swallows
# set_unit silently.
#
# End Turn is the load-bearing one. Its press gates on _board_locked_for_player(), which is FALSE in
# the phase, so an un-hidden button would run end_turn() on a turn that never started: the enemy
# would play, with the director unarmed and the phase flag still set.
func set_battle_hud_hidden(hidden: bool) -> void:
	squad_action_queue_control.set_hidden_for_playback(hidden)
	end_turn_button.set_hidden_for_playback(hidden)

# Law #2 board preview: consequences of the active plan the queue panel also shows, derived from
# the same resolver pass and ghosted as "pending" — terrain ignites (#50) + knockback shoves (#84).
func _preview_plan_effects(plan: ResolvedPlan) -> void:
	# The pass's deposits (#50) and gas (#508), deduped per cell and state -- the plan's own answer,
	# which the Play API's preview prints too (#46).
	overlay_manager.show_terrain_preview(plan.pending_deposits())
	# The attacks themselves (#1247): one mark per queue row of hits, built off the plan the rows are.
	overlay_manager.show_queued_strikes(StrikeMarks2D.from_plan(plan, _board()))
	# Attacks AND counters (#259 closed the gap: counter shoves were never previewed). The path
	# is the trail's one source -- a landing tumble can bend it, so endpoints cannot describe it.
	var all_hits: Array = []
	all_hits.append_array(plan.attacks)
	all_hits.append_array(plan.counters)
	# A shove the target's weight held outright draws no trail, so it is marked where it held (#1186).
	var shoves: Array = []
	var holds: Array[Vector2i] = []
	for atk: AttackAction in all_hits:
		if atk.resolved != null and atk.resolved.held_in_place():
			holds.append(atk.resolved.knockback_from)
		if atk.resolved != null and atk.resolved.knockback_applied and atk.target != null and is_instance_valid(atk.target):
			shoves.append({"target": atk.target, "path": atk.resolved.knockback_path,
				"to": atk.resolved.knockback_to, "removed": atk.resolved.removed,
				"landing_index": atk.resolved.knockback_landing_index})
	overlay_manager.show_knockback_preview(shoves, holds)
	# Guards this plan has QUEUED but not yet armed (#450 part 2). ResolvedPlan.guards holds the
	# armed wards and the pending ones together, and GuardWard.sequence already tells them apart --
	# make() leaves it 0, arm() stamps 1 upward and copy() preserves it -- so "is this only a plan?"
	# needs no new field. The armed ones are refresh_guard_markers' business and are drawn solid.
	var pending: Array = []
	for ward: GuardWard in plan.guards:
		if ward.sequence == 0 and ward.is_intact():
			pending.append({"blocker": ward.blocker, "ward": ward.ward})
	overlay_manager.show_guard_preview(pending)
	# Watches this plan has QUEUED but not yet armed (#591), by the same predicate for the same
	# reason: plan.watches holds the armed and the pending together, and Watch.make() leaves
	# `sequence` 0 where arm() stamps 1 upward, so "is this only a plan?" needs no new field.
	# A cell an ARMED watch already marks is skipped -- one mark per cell, and the solid one wins,
	# since a standing threat outranks a promised one.
	#
	# is_armed() rather than is_intact(): a watch this pass has already SPENT promises nothing, and
	# its own queue row says "(fired this pass)" -- a ghost footprint beside that row is the board
	# disagreeing with the panel (Law #2). The shove combo is what spends one in its own pass.
	var promised: Array[Vector2i] = []
	for watch: Watch in plan.watches:
		if watch.sequence != 0 or not watch.is_armed():
			continue
		for cell in watch.footprint:
			if not overlay_manager.watch_cells.has(cell) and not promised.has(cell):
				promised.append(cell)
	overlay_manager.show_watch_preview(promised)

func _squad_all_committed(squad: Squad) -> bool:
	# True when every member has locked in at least one REAL order — a main action, or a
	# non-hold move. A bare hold-position move does not count.
	for member in squad.get_members():
		if not (member.has_main_action_queued() or member.has_valid_move_queued()):
			return false
	return true

# ==============================================================================
#  Squads
# ==============================================================================

# Squad Up: from a solo unit it FORMS a squad, and since #1043 from a leader it GROWS one -- the same
# act, because can_squad_up never asked whether the squad being joined was solo. The PICK STAYS OPEN
# while anybody is left who could join (#1070, dev), so a four-unit squad is one gesture; it re-asks
# after every join, since a join spends capacity. Re-entering here from inside the pick's own callback
# is what keeps it open: a fresh pick bumps _pick_generation, which _click_picking_target reads as
# "the callback chained another" and does not tear down.
#
# Drawn as the squad's own lines: its range, its members' tethers, and a GHOST tether from every unit
# that could join, pointing at the leader like every tether does. The leader wears a COUNT beside the
# crown (dev: "there's no real way to know how many we can pick"), and the join that closes the pick
# settles it -- a brief last number, then a fade -- where a cancel just takes it away (exit_current_mode).
func create_squad(unit: Unit):
	var candidates := squad_up_candidates(unit)
	var none: Array[Unit] = []
	draw_squad_cohesion(unit.squad, unit.get_projected_destination(), {}, none, candidates)
	overlay_manager.show_squad_count(unit)
	enter_target_pick_mode(candidates, func(picked: Unit):
		squad_manager.join_squad(picked, unit.squad)
		scenario_manager.note_play()   # squads are saved (#1182)
		if not squad_up_candidates(unit).is_empty():
			create_squad(unit)
		else:
			overlay_manager.settle_squad_count())


func squad_up_candidates(unit: Unit) -> Array[Unit]:
	var candidates: Array[Unit] = []
	for other in _all_units():
		if squad_manager.can_squad_up(other, unit.squad):
			candidates.append(other)
	return candidates

func join_squad_mode(unit: Unit):
	var joinable := joinable_squads(unit)
	draw_joinable_squads(unit, joinable)
	var candidates: Array[Unit] = []
	for squad: Squad in joinable:
		candidates.append_array(squad.get_members())
	# The rings ARE the candidate marking now (#442), so the generic ground marker would be a second
	# spelling of the same fact -- #346's own complaint about the TARGET icon Squad Up already lost.
	# The cells still go in: what is suppressed is the DRAW, never the clickability.
	var join := func(picked: Unit) -> void:
		squad_manager.join_squad(unit, picked.squad)
		scenario_manager.note_play()   # squads are saved (#1182)
	enter_target_pick_mode(candidates, join, false)
	overlay_manager.set_ring_pulse(candidates)

# WHICH squads this unit could join -- THE one answer, read by the marking and by the candidate list
# alike. They used to enumerate it separately and disagree: the drawing marked LEADERS, while every
# member of a joinable squad was clickable.
func joinable_squads(joining_unit: Unit) -> Array[Squad]:
	var joinable: Array[Squad] = []
	for squad: Squad in squad_manager.squads:
		if is_instance_valid(squad) and squad_manager.can_join_squad(joining_unit, squad):
			joinable.append(squad)
	return joinable

func _on_squad_became_active(squad: Squad, action: BaseAction):
	if squad_manager.previewing:
		return
	if squad.leader.has_squad():
		var icons_to_draw = {}
		icons_to_draw = get_squad_icons(squad)
		for unit in icons_to_draw.keys():
			for icontype in icons_to_draw[unit]:
				overlay_manager.create_unit_icon(unit, icontype)
	refresh_action_queue(squad)
	# AFTER the resolve, here and in the two repaints below: a red tether reads the plan it made (#1430).
	if squad.leader.has_squad():
		draw_squad_cohesion(squad, squad.leader.get_projected_destination())

func _on_squad_has_no_actions(squad: Squad):
	if squad_manager.previewing:
		return
	overlay_manager.clear_squad_lines()
	refresh_action_queue(squad)
	overlay_manager.redraw_squad_unit_icons(squad)

func _on_unit_action_queued(squad: Squad, action: BaseAction):
	if squad_manager.previewing:
		return   # the threat preview queues and rolls back; it draws nothing and repaints nothing (#710)
	drop_threat_field()
	var unit = action.actor

	# Per-UNIT and cheap: every member needs this, batch or not.
	if action.action_type == BaseAction.ActionType.MOVE and action.is_valid and not action.is_hold_position:
		unit.visuals.set_projected(true)

	# Squad-level and expensive: during a batch this runs once at the end instead of per order.
	if squad_manager.batching:
		return
	_repaint_squad_plan(squad)

# Re-derive and repaint everything that depends on a squad's whole plan. Idempotent, which is what
# lets the batch collapse N of these into one (docs/performance.md).
func _repaint_squad_plan(squad: Squad) -> void:
	# Squad-wide, so equivalent to the old per-actor unit.has_squad().
	var has_squadmates: bool = squad.has_squadmates()
	squad_manager.validate_squad_plan(squad)
	refresh_action_queue(squad)
	if squad_manager.active_squad == squad and has_squadmates:
		draw_squad_cohesion(squad, squad.leader.get_projected_destination())

	if has_squadmates:
		overlay_manager.redraw_squad_unit_icons(squad)

func _on_unit_action_cancelled(squad: Squad, unit: Unit, actiontype: BaseAction.ActionType):
	if squad_manager.previewing:
		return
	drop_threat_field()
	# Only a MOVE cancel may clear the unit's move visuals. Cancelling a main action
	# (attack/rescue) must leave a still-queued move — arrow and projected ghost — untouched.
	if actiontype == BaseAction.ActionType.MOVE:
		overlay_manager.clear_move_markup(unit)
		unit.visuals.set_projected(false)

	if squad_manager.active_squad == squad:
		overlay_manager.create_unit_icon(unit, OverlayIcon.IconType.SQUADMEMBER)
		if unit.is_leader():
			overlay_manager.create_unit_icon(unit, OverlayIcon.IconType.CROWN)

	squad_manager.validate_squad_plan(squad)
	overlay_manager.redraw_planned_paths()
	overlay_manager.redraw_projected_units()
	refresh_action_queue(squad)
	# has_squadmates too (#1070): every solo unit is its own leader, so this used to draw a cohesion
	# range round a lone unit whenever it cancelled an order. ANY member of the commanded squad since
	# #1430 (dev, 2026-10-23), as _repaint_squad_plan draws on any queued order: a tether the plan's
	# smoke turned red must go back the moment the order that laid it is cancelled.
	if (unit.is_leader() or squad_manager.active_squad == squad) and squad.has_squadmates():
		draw_squad_cohesion(squad, squad.leader.get_projected_destination())
	overlay_manager.redraw_squad_unit_icons(squad)

# ==============================================================================
#  Populating the board
# ==============================================================================

# The hardcoded five-unit board, now reached from Mission Select's Sandbox row instead of _ready
# (#96 slice 2). Still the ONLY TestBoard call site, so retiring it stays a one-line deletion.
# Clearing last_loaded_path matters: without it the end-of-mission Retry button would reload
# whatever scenario was loaded before the sandbox.
func spawn_sandbox() -> void:
	scenario_manager.clear_board()
	scenario_manager.last_loaded_path = ""
	TestBoard.spawn(self)
	scenario_manager.board_loaded.emit()  # the one board build outside apply_scenario (#222)

# Returns null when the cell can't take a unit. NB: UnitFactory.create_unit already instantiated
# the node, so every refusal path has to free it — an un-parented Unit is an orphan nothing else
# will ever collect.
# `terrain_later` (#1597): the gate skips its terrain clause, because the caller asks that clause
# itself, of the FINISHED body. The loader does (ScenarioUnitEntry.stand_block_reason): a saved job --
# a Water Walker's -- lands with apply_unit_state, after this, and a body lying in deep water (#116) is
# exempted there. Every other caller places a unit on its feet and keeps the default.
# May a unit be PLACED here? spawn_unit's own gate, split out (#737) because the pre-mission draw
# has to know before it has a unit to build -- and a hand-rolled copy of it there would be a second
# answer to a question this one has already had three of (#109).
#
# Three clauses, in the order spawn_unit has always asked them (RulesService.spawn_block_reason,
# which BoardLint._check_placement asks too): off the map, nothing may stand there, someone already
# does. The middle one is BoardContext.is_walkable, the ONE walkability answer (#109) -- the inline
# `walkable` custom-data read it replaced could not see tile state, so dev-mode refused a FROZEN water
# tile that movement, pathing and knockback all treat as solid ground. Occupancy stays SEPARATE from
# that: is_walkable answers "may a unit stand here", never "is someone already standing here".
#
# `is_body` is the #116 exception: a drowning unit legitimately lies where nothing may stand.
func can_spawn_at(pos: Vector2i, is_body := false) -> bool:
	return RulesService.can_spawn_at(_board(), pos, is_body)   # one rule for both hosts (#46)

# Build a Unit and give it the two wires every unit needs, WITHOUT parenting it (#738). Shared by
# the two entry doors below, so there is one place a unit is made and one place it is wired -- the
# went_downed connection was missing from the game for months precisely because there was a single
# caller and nobody was counting.
#
# It deliberately does not parent, because spawn_unit gates AFTER building and frees on a refusal: a
# shared half that parked the node would make every refusal an unpark too.
func _build_unit(data: UnitData, grid_layer: TileMapLayer, cell: Vector2i) -> Unit:
	var unit: Unit = UnitFactory.create_unit(data, grid_layer, cell)
	unit.unit_died.connect(_on_unit_died)
	# The DOWN twin of the line above. It goes straight to OrderExecutor rather than through a
	# game.gd handler because OrderExecutor owns the DEFERRAL (_downed_pending, drained by
	# _process_downed_pending at pass end) -- restructuring squads mid-await was the original bug
	# that deferral exists for. Missing until 2026-07-29, which left _process_downed_pending (and
	# the since-deleted Crisis offer poll, #158) unreachable: downed units were never ejected, so
	# their tiles stayed walkable to squadmates and a downed leader kept the squad.
	unit.went_downed.connect(order_executor.on_unit_downed)
	# A down is a lifecycle change no plan edit announces: the dev Down button and a turn-start tick
	# land outside any pass, so without this the cached field keeps the body as an attacker.
	unit.went_downed.connect(drop_threat_field.unbind(1))
	# Going under (#1657) leaves the fight the same way: ejected at pass end, and no longer a threat.
	unit.went_under.connect(order_executor.on_unit_downed)
	unit.went_under.connect(drop_threat_field.unbind(1))
	return unit

func spawn_unit(data: UnitData, pos: Vector2i, terrain_later := false) -> Unit:
	var unit: Unit = _build_unit(data, grid, pos)

	if not can_spawn_at(pos, terrain_later):   # is_body's skip of the terrain clause: asked later
		unit.queue_free()
		return null

	units_root.add_child(unit)
	# The height store, after add_child because `movement` is @onready (#472). The slide reads it to
	# find its own falls, the same way the drop pointer's preview already does -- a shove that has
	# no heights simply never breaks, which is what a flat board means anyway.
	unit.movement.set_heights(board_heights)
	squad_manager.create_squad(unit)
	drop_threat_field()   # a newcomer may threaten something (#710)
	return unit


# A unit the mission OFFERS but has not placed (#738): no grid, no cell, no squad. See reserve_root
# for what it may be asked and what it must stay out of.
func spawn_reserve_unit(data: UnitData) -> Unit:
	var unit: Unit = _build_unit(data, null, Vector2i.ZERO)
	reserve_root.add_child(unit)
	return unit


# IS THIS UNIT ON THE BOARD? The one answer, because units_root membership is what "deployed" MEANS
# and the pre-mission screen asks it from three places -- the deploy toggle's label, the card's
# outline, and the screen's own toggle handler. Spelled inline at each, the three would be free to
# disagree about a unit the player is looking at. Deliberately NOT the inverse of "in reserve":
# deploy_unit below asks that, and a unit belongs to exactly one of the two roots.
func is_deployed(unit: Unit) -> bool:
	return unit != null and unit.get_parent() == units_root


# Put a reserve unit ON the board -- spawn_unit's board-entry half, over a unit that already exists,
# through the same gate and the same registration, so a deployed unit is indistinguishable from a
# spawned one afterwards. False = the cell refused it and the unit is untouched, still in reserve.
func deploy_unit(unit: Unit, cell: Vector2i) -> bool:
	if unit == null or unit.get_parent() != reserve_root:
		push_error("deploy_unit: not a reserve unit")
		return false
	if not can_spawn_at(cell):
		return false
	reserve_root.remove_child(unit)
	units_root.add_child(unit)
	unit.movement.set_grid(grid)
	unit.movement.set_cell(cell)   # after set_grid: set_cell push_errors without one
	unit.movement.set_heights(board_heights)
	squad_manager.create_squad(unit)
	drop_threat_field()   # spawn_unit's newcomer, or a blocker on an enemy's route (#1360)
	_note_deployment_edit()
	return true


# ...and take one back off it. The squad goes FIRST and through release() rather than leave_squad,
# which re-solos the leaver: that door is for a unit that is still ON the board (downed ejection,
# loss of contact), and using it here would leave a live Squad holding a unit in the reserve -- the
# exact dangling reference this ticket exists to avoid.
#
# The grid goes with it, so anything that asks an undeployed unit a CELL question gets a loud
# push_error from set_cell rather than a stale answer.
func undeploy_unit(unit: Unit) -> void:
	if not is_deployed(unit):
		push_error("undeploy_unit: not a deployed unit")
		return
	# The dock first (#1573): its squad readers assume a squad, and the next refresh would throw.
	if unit_info_panel.is_showing_unit(unit):
		unit_info_panel.clear()
	squad_manager.release(unit)
	units_root.remove_child(unit)
	reserve_root.add_child(unit)
	unit.movement.set_grid(null)
	drop_threat_field()   # off the board is out of the field, either side (#1360)
	_note_deployment_edit()


# The player's own placing counts as play for the dev header's "(modified)" (#1182). The roster's
# automatic draw goes through these same two doors BEFORE the phase opens, and that draw is what the
# file produces on every load, so it must not count.
func _note_deployment_edit() -> void:
	if mission_controller.is_deploying():
		scenario_manager.note_play()

func _on_unit_died(unit: Unit):
	# FIRST, while the unit is still readable: die() has already queue_freed it, and the mission may
	# have been protecting this one (#572). A latch, because nothing downstream can ask a corpse.
	mission_controller.note_unit_died(unit)
	# The selection is stored (#107) and die() frees the node -- release it or every reader dangles.
	if unit == selected_unit:
		selected_unit = null
	# ...and so must the dock (#1573): left on a corpse it still draws while is_showing() says no, so a
	# right-click aimed at it falls through to the queue and pops an order. Its card closes with it.
	if unit_info_panel.is_showing_unit(unit):
		unit_info_panel.clear()
	drop_threat_field()   # ahead of the pin release, so its repaint reads a field without the corpse
	drop_enemy_pin(unit)   # a pin outlives the pointer, so it has to be released here (#710)
	squad_manager.handle_unit_death(unit)   # its overlays go first, inside (#46)
	refresh_action_queue(squad_manager.active_squad)

# ==============================================================================
#  Board visuals
# ==============================================================================

# WHERE A SQUAD MAY STAND round its leader: the UNION of the members' path-bubbles (#151), because
# cohesion is per-member (a Waterwalker's crosses water) and a drawing of one member's would lie about
# another's. For a uniform squad the union collapses to one field. `fields` is SquadCohesion.fields
# round `leader_cell` when the caller already walked them (Group Move's hover); empty walks them here.
func cohesion_bubble(squad: Squad, leader_cell: Vector2i, fields: Dictionary = {}) -> Array[Vector2i]:
	if fields.is_empty():
		fields = SquadCohesion.fields(squad, leader_cell, _board())
	var union := {}
	for member in squad.get_members():
		for c in fields[member]:
			union[c] = true
	var cells: Array[Vector2i] = []
	cells.assign(union.keys())
	return cells

# A SQUAD'S LINES (#1070, which retired the orange range fill -- the move layer ERASED it wherever the
# two met, so the range only ever showed where you could not walk): the dashed stroke round where the
# squad may stand, and a tether from every member to its leader, strung between the bodies AS THE
# BOARD IS SHOWING THEM.
#
# `leader_cell` is where the leader's body is drawn -- its projected cell, or its ghost on the
# destination being hovered -- and the range centres there. `placed` moves any MEMBER onto a stand-in
# (a hover ghost, a formation ghost); everybody else stands on get_projected_destination(), which is
# the anchor OverlayIcon's ring rides. `strained` names the members whose tether the hovered move would
# break; `candidates` adds a GHOST tether from each unit that could join. A member the round's smoke
# will split off goes red too (#1430, _member_links). `fields` is cohesion_bubble's, passed through.
#
# An ENEMY squad's lines wear the enemy colour (#1109) -- whose side, read off its leader here, so
# no caller has to say.
#
# Solo squads are the CALLERS' question: Squad Up draws round a lone unit on purpose.
func draw_squad_cohesion(squad: Squad, leader_cell: Vector2i, placed: Dictionary = {},
		strained: Array[Unit] = [], candidates: Array[Unit] = [], fields: Dictionary = {}) -> void:
	var ahead := next_round_board()
	var drawn: Array[Squad] = [squad]
	var links := _member_links(squad, leader_cell, placed, strained, ahead, _next_round_gas(ahead, drawn))
	for candidate in candidates:
		links.append({"from": candidate.get_projected_destination(), "to": leader_cell,
				"state": SquadLines2D.Strain.GHOST})
	overlay_manager.show_squad_lines([cohesion_bubble(squad, leader_cell, fields)], links, _board(),
			SquadLines2D.is_hostile(squad.get_leader().get_faction()))

# Several squads' standing lines in ONE draw (#1256): an aim can catch more than one squad, and since
# OTHER fights every side (#1710) they can be of both sides, so each squad wears its own.
func draw_squads_lines(squads: Array[Squad]) -> void:
	var bubbles: Array = []
	var sides: Array[bool] = []
	var links: Array[Dictionary] = []
	var ahead := next_round_board()
	var next := _next_round_gas(ahead, squads)
	var none: Array[Unit] = []
	for squad in squads:
		var leader_cell := squad.get_leader().get_projected_destination()
		var hostile := SquadLines2D.is_hostile(squad.get_leader().get_faction())
		bubbles.append(cohesion_bubble(squad, leader_cell))
		sides.append(hostile)
		for link in _member_links(squad, leader_cell, {}, none, ahead, next):
			link["hostile"] = hostile
			links.append(link)
	overlay_manager.show_squad_lines(bubbles, links, _board(), sides[0], sides)

# One tether per member to `leader_cell`, from its stand-in in `placed` if it has one. RED for a member
# in `strained`, and for one the round's gas will split off at the next turn start (#1430,
# SplitForecast.round_leavers) where the bodies are drawn: `ahead` is next_round_board(), `next` its gas
# next round, and the bodies are the ones previewed_plan() leaves (#1504).
func _member_links(squad: Squad, leader_cell: Vector2i, placed: Dictionary, strained: Array[Unit],
		ahead: BoardContext, next: Dictionary[Vector2i, int]) -> Array[Dictionary]:
	var at: Dictionary[Unit, Vector2i] = {}
	for member in squad.get_members():
		if member != squad.leader:
			at[member] = placed.get(member, member.get_projected_destination())
	var red: Array[Unit] = strained.duplicate()
	red.append_array(SplitForecast.round_leavers(squad, leader_cell, at, ahead, next, previewed_plan()))
	var links: Array[Dictionary] = []
	for member: Unit in at:
		var state := SquadLines2D.Strain.STRAIN if red.has(member) else SquadLines2D.Strain.SOLID
		links.append({"from": at[member], "to": leader_cell, "state": state})
	return links

# Next round's gas over `ahead` -- GasField.next_round, the outline's own answer -- for the tethers of
# these squads; empty when none of them has a tether to draw, which spares the solo draws the round.
func _next_round_gas(ahead: BoardContext, squads: Array[Squad]) -> Dictionary[Vector2i, int]:
	var none: Dictionary[Vector2i, int] = {}
	if gas_field == null:
		return none
	for squad in squads:
		if squad.has_squadmates():
			return gas_field.next_round(ahead)
	return none

# The joinable squads' own rings ARE the marking (#442) -- drawn through draw_squad_unit_icons, so
# with ALWAYS_SHOW_SQUAD_RINGS on this is idempotent over the standing set and only the PULSE
# changes, while with it off this is what puts them on screen. One path, both of the dev's cases.
#
# The cohesion range stays: WHERE THE JOINER WOULD STAND is a different fact from WHOSE SQUAD THIS
# IS. Since #1070 it is the squad lines' dashed stroke rather than an orange fill, and the joiner
# gets a GHOST tether to each leader it could join -- Squad Up's treatment from the other side. A
# joiner is only offered its own side's squads, so the joiner's side is theirs (#1109) -- an enemy in
# hotseat sees enemy squads, in the enemy colour.
func draw_joinable_squads(joining_unit: Unit, joinable: Array[Squad]):
	overlay_manager.clear_selection_overlays()
	var bubbles: Array = []
	var links: Array[Dictionary] = []
	for squad: Squad in joinable:
		var leader: Unit = squad.get_leader()
		# Subject = the JOINER: these are cells it would stand on, so its own traversal decides.
		bubbles.append(SquadCohesion.cells(squad, leader.get_projected_destination(), joining_unit, _board()))
		links.append({"from": joining_unit.get_projected_destination(),
				"to": leader.get_projected_destination(), "state": SquadLines2D.Strain.GHOST})
		overlay_manager.draw_squad_unit_icons(squad)
	overlay_manager.show_squad_lines(bubbles, links, _board(),
			SquadLines2D.is_hostile(joining_unit.get_faction()))

# A leader's move range split by whether the SQUAD can follow there (#1069's rule; one helper since
# #1070 made hover its third caller, beside both move modes): {"green": the followable destinations,
# "blocked": the ones it could walk to and would strand somebody at, "stranding": destination -> the
# members who could not follow}. Pure -- the modes cache it through _cache_leader_split, and hover,
# which has no mode to cache for, only draws it.
func leader_range_split(unit: Unit, standable: Array[Vector2i]) -> Dictionary:
	var stranding := GroupMoveSolver.stranding(unit.squad, _board(), standable)
	var green: Array[Vector2i] = []
	var blocked: Array[Vector2i] = []
	for cell: Vector2i in standable:
		if (stranding.get(cell, []) as Array).is_empty():
			green.append(cell)
		else:
			blocked.append(cell)
	return {"green": green, "blocked": blocked, "stranding": stranding}

func _cache_leader_split(split: Dictionary) -> void:
	leader_stranding = split["stranding"]
	leader_followable = {}
	for cell: Vector2i in split["green"]:
		leader_followable[cell] = true

func get_squad_icons(squad: Squad) -> Dictionary: #Includes hovered unit
	var icons = {} # { Unit : Icon }
	for member in squad.get_members():
		if member != squad.leader:
			icons[member] = [OverlayIcon.IconType.SQUADMEMBER]
		if member == squad.leader:
			icons[member] = [OverlayIcon.IconType.SQUADMEMBER, OverlayIcon.IconType.CROWN]
	return icons

func clear_icons(icons: Array[OverlayIcon.IconType]):
	overlay_manager.clear_unit_icon_types(icons)

# The full selection-marker set, as its own method rather than a literal callers pass in:
# HoverPresenter/OrderExecutor reach this through an UNTYPED `game` ref, and a bare array
# literal sent that way never gets coerced to clear_icons' typed parameter (it fails at
# runtime, not at parse time). Keeping the literal on this side of the boundary avoids it.
#
# It drops the SELECTION's markers and no others, which is why the standing rings go straight back
# up: they are not the selection's. That is the whole of the 2026-08-21 bug the dev found by
# playing -- _hover_idle calls this on EVERY hover change while nothing is selected, bare ground
# included, so the first mouse movement after a board came up wiped the standing set and only a
# hover brought it back.
func clear_selection_icons() -> void:
	clear_icons([OverlayIcon.IconType.CROWN, OverlayIcon.IconType.SQUADMEMBER])
	draw_standing_rings()

# --- Standing squad rings (ALWAYS_SHOW_SQUAD_RINGS) ----------------------------------------
# WHICH squads wear a standing ring: THE one answer. Empty while the setting is off, which is what
# keeps every path above behaving exactly as it did.
#
# Gated on the squad having squadmates -- Unit.has_squad's question, the one _repaint_squad_plan
# also asks -- and NOT on ring_hue: a hue is dealt once at the first squadmate and never reset, so
# a squad that shrank back to one would keep wearing its colour.
func standing_ring_squads() -> Array[Squad]:
	var standing: Array[Squad] = []
	if not PlayerSettings.is_on(PlayerSettings.Setting.ALWAYS_SHOW_SQUAD_RINGS):
		return standing
	for squad: Squad in squad_manager.squads:
		if is_instance_valid(squad) and squad.has_squadmates():
			standing.append(squad)
	return standing

# Put the standing set onto a channel that has just been cleared -- THE one implementation, called
# by clear_selection_icons above and, through OverlayManager.standing_rings_drawer, by the
# per-squad redraw the hover and plan paths use. A marker channel that is cleared whole has to be
# redrawn whole, and this is the one thing that knows what "whole" means when nothing is selected.
func draw_standing_rings() -> void:
	for squad: Squad in standing_ring_squads():
		overlay_manager.draw_squad_unit_icons(squad)

# Membership changed, so the standing set may have gained or lost a squad. Rebuilds rather than
# adds, which is what makes a marker DISAPPEAR again -- create_unit_icon only ever adds, so a squad
# dropping back to one member would otherwise leave its rings behind.
#
# The setting guard is NOT redundant with standing_ring_squads' empty list: while the setting is
# off this must not touch the channel at all, where clearing it would wipe the selection's markers
# and put nothing back.
func refresh_squad_rings() -> void:
	if not PlayerSettings.is_on(PlayerSettings.Setting.ALWAYS_SHOW_SQUAD_RINGS):
		return
	clear_selection_icons()

# Armed-Guard markers (#414). Deliberately NOT part of clear_selection_icons' channel: a Guard is
# board information that has to survive selection changes and the whole enemy phase -- and since
# #435 that channel redraws the standing squad rings on every clear, which is a different question
# (a player SETTING about membership) from this one (live ward state).
# Called from the four moments a ward can appear, be spent, lapse, or MOVE -- a settled pass, a turn
# start, a board load, and a plan change (#450: the link arrows are static sprites, so a queued move
# for either end of a pair has to redraw them; see the call in refresh_action_queue).
func refresh_guard_markers() -> void:
	overlay_manager.redraw_guard_wards(_all_units())

# The standing watches' footprints (#413). Its own door beside the ward one rather than folded into
# it: the two channels answer different questions and are cleared independently, and a single
# "refresh standing reactions" would be one name for two redraws that happen to fire together today.
func refresh_watch_markers(plan: ResolvedPlan = null) -> void:
	overlay_manager.redraw_watch_marks(_all_units(), plan)

# ==============================================================================
#  Enemy threat (#710)
# ==============================================================================

# Every cell an enemy could attack next turn. Built once, read by every hover, dropped whenever
# the plan or the board moves -- never rebuilt on a pointer sweep.
#
# ON THE PROJECTED BOARD since slice 4, the same snapshot AIController.preview_turn plans against.
# The two tiers used to read different boards -- the intent lines the board the player's pending
# plan will leave, these tones the board as it stands -- so a line could name a victim the tones
# said was out of reach, with the line telling the truth. The cache is what bounds the cost: this
# runs once per plan change, never per frame.
#
# The build itself is ThreatField.for_viewer, shared with the Play API's `ranges` (#46); this keeps
# the cache and decides the PENDING SOAK (#1197): who your own queued plan will leave wet, so a wade
# through the ford reads as wet before it has happened. Not mid-pass, for refresh_action_queue's
# reason -- a resolve then counts the hits that already landed twice.
func threat_field() -> ThreatField:
	if _threat_field == null:
		var with_pending: bool = order_executor == null or order_executor.executing_plan == null
		_threat_field = ThreatField.for_viewer(squad_manager, Team.Faction.PLAYER, with_pending)
		_threat_board_key = _threat_board_versions()   # AFTER the build, so nothing it touched reads as an edit
	return _threat_field


# WHAT BOARD THE FIELD WAS BUILT ON (#1360): the versions of every store it reads through. Terrain
# needs no drop at its writers -- a brush stroke in any mode, an undo, a resize, a melt at turn start
# -- because every one of them bumps one of these, and a field whose stamp has fallen behind is
# dropped at the next frame. Gas is left out because the field never reads it.
func _threat_board_versions() -> Array:
	return [grid.dirty.version, board_heights.dirty.version, terrain_states.dirty.version, _zone_edits]


# A frame boundary rather than at the write, because a brush drag or a resize writes cell by cell and
# clear_board writes halfway through a teardown. The drop it makes is the ordinary synchronous one.
func _process(_delta: float) -> void:
	if _threat_field != null and _threat_board_key != _threat_board_versions():
		drop_threat_field()


# SYNCHRONOUS, and that was measured rather than assumed. Slice 4 briefly deferred this to idle on
# the theory that a queued shove is not published yet when it runs -- it is: queue_action's own
# candidate gate resolves the plan WITH the candidate before Squad._queue_action emits, so the
# mutant proving a synchronous repaint correct passed every behavioural case.
#
# Deferring also breaks a seam that has to stay synchronous: the sweep would re-derive the subject
# from hover_presenter.hovered_enemy(), which reads last_hovered_cell -- written by the hover
# _process and NOT by update_hover_visuals. Any path that draws markup directly then loses it a
# frame later to a repaint that disagrees about what the pointer is on.
#
# Unconditional, because a pin outlives the ORDER: it is drawn with the ranges key off, and
# repainting only when that key was on left a pin showing a field built before the order that just
# moved everybody. Note the key's own OFF does now clear pins (2026-09-18) -- that is what a pin no
# longer outlives, and it is a different event from this one.
func drop_threat_field() -> void:
	_threat_field = null
	_redraw_enemy_ranges(hover_presenter.hovered_enemy())


# WHO REACHES YOU IF YOU STOP HERE (#1069) -- one mark per enemy whose field covers `cell`, drawn
# while a move is being chosen and at no other time.
#
# The field is the SAME cached ThreatField the range tones read, so this costs a dictionary lookup
# per hovered cell rather than a walk: whoever can reach a cell was computed once when the plan last
# moved. That is the whole reason this can ride a per-cell hover at all.
func show_reach_lines_at(cell: Vector2i) -> void:
	overlay_manager.show_reach_lines(threat_field().attackers_of(cell), cell, _board())


func toggle_enemy_ranges() -> void:
	ranges_shown = not ranges_shown
	# The key's OFF means a CLEAN BOARD, pins included (dev, 2026-09-18, reversing his own earlier
	# "a pin overrides the toggle"). It is the only way back from a pinned set short of shift+
	# clicking each one again -- the pointer cannot do it, and an order deliberately must not.
	if not ranges_shown:
		pinned_enemies.clear()
	_redraw_enemy_ranges(hover_presenter.hovered_enemy())


# Shift+click on an enemy keeps its ranges up after the pointer leaves. Keyed by instance id
# because a pin outlives the body: Unit.die() queue_frees, so a held reference would be a freed
# one by the next redraw.
func toggle_enemy_pin(enemy: Unit) -> void:
	if enemy == null or not is_instance_valid(enemy):
		return
	var id := enemy.get_instance_id()
	if pinned_enemies.has(id):
		pinned_enemies.erase(id)
	else:
		pinned_enemies[id] = true
	_redraw_enemy_ranges(hover_presenter.hovered_enemy())


func drop_enemy_pin(enemy: Unit) -> void:
	if enemy != null and pinned_enemies.erase(enemy.get_instance_id()):
		_redraw_enemy_ranges(hover_presenter.hovered_enemy())


# THE one answer to what enemy markup is up: the STANDING set (every enemy while the ranges key is
# on, else whoever is pinned) plus the TRANSIENT one under the pointer. Every path that can change
# either calls this -- the pointer moving, the key, a pin, and the field being dropped -- because
# show_threat replaces its layer wholesale, so anything that paints a subset on its own erases the
# rest. An EMPTY subject list with the key on means "every enemy", which is ThreatField's own
# convention for a union.
func _redraw_enemy_ranges(hovered: Unit = null) -> void:
	# The pin FLASH first (#1066), deliberately ahead of the walk guard below. It writes
	# sprite.modulate, which no board snapshot can disturb -- and the guard's own event, a plan
	# executing, is exactly when the ranges key can clear every pin at once.
	_sync_pin_flashes()
	# NOT WHILE ANYBODY IS WALKING (slice 4). threat_field() stands every unit on its projected cell
	# through MovementComponent.set_cell, which writes `position` -- and a walk is a tween ON that
	# property, so a snapshot taken mid-pass snaps the sprite to a cell centre until the tween writes
	# again, which UnitMirror's per-frame read can catch. HoverPresenter._process carries no board
	# lock, so hovering an enemy while your own squad walks is the live path here; the executor's own
	# drop site is already past its last await. refresh_action_queue guards itself the same way.
	if order_executor != null and order_executor.executing_plan != null:
		return
	var subjects: Array[Unit] = []
	if not ranges_shown:
		for unit: Unit in _all_units():
			if pinned_enemies.has(unit.get_instance_id()) and _is_previewable_enemy(unit):
				subjects.append(unit)
		if hovered != null and _is_previewable_enemy(hovered) and not subjects.has(hovered):
			subjects.append(hovered)
		if subjects.is_empty():
			overlay_manager.clear_threat()
			overlay_manager.clear_focus_outline()
			overlay_manager.clear_leash()
			return
	var field := threat_field()
	# ONE UNBROKEN FIELD (#1066), at full strength for everybody: move and reach unioned into a
	# single layer, and no crowd tier under it. The dev's two rulings meet here -- an enemy stops
	# answering "stand" as against "hit" (that pair is the vocabulary your OWN unit speaks now), and
	# nothing may dim ("the outline on the main one should be the only differentiator"). So the
	# subtraction slice 4 needed is gone with the tier it protected, and the only set that still
	# depends on who is hovered is the stroke.
	var move_cells := field.move_cells_of(subjects)
	var threat: Array[Vector2i] = move_cells + _without(field.reach_cells_of(subjects), move_cells)
	overlay_manager.show_threat(threat)
	# The stroke goes round the WHOLE footprint, move and reach together: it answers "this is the
	# field you are pointing at", which is a different question from which cells carry a tone. Only
	# ever drawn for a hovered enemy -- with V on and the pointer elsewhere there is nobody to name.
	var outline: Array[Vector2i] = []
	if hovered != null and _is_previewable_enemy(hovered) and (ranges_shown or subjects.has(hovered)):
		var focus: Array[Unit] = [hovered]
		var focus_move := field.move_cells_of(focus)
		outline = focus_move + _without(field.reach_cells_of(focus), focus_move)
	overlay_manager.show_focus_outline(outline, _board())
	overlay_manager.reveal_leash(_leash_cells_of(subjects))


# WHICH enemies wear the pin flash (#1066). Swept over every unit rather than diffed against the
# last pass: set_pinned is idempotent, and a pin can end three different ways -- shift+click, the
# ranges key's OFF, or the body dying -- so one sweep is cheaper than three correct diffs.
func _sync_pin_flashes() -> void:
	for unit: Unit in _all_units():
		if is_instance_valid(unit) and unit.visuals != null:
			unit.visuals.set_pinned(pinned_enemies.has(unit.get_instance_id()))


# ...and the dev-knob door beside it (#1069). NOT the sweep above, which is idempotent by design and
# would therefore leave a standing flash exactly as it was: a running Tween holds the endpoints it
# was started with, so the only way a turned colour or hold reaches one is to rebuild it.
#
# One pass is enough to keep them in step (#1074): a rebuilt flash joins whichever flash is still
# running, and every running flash -- old or already rebuilt -- sits at the same point of the same
# elapsed time, so fposmod against the NEW cycle length lands them all on one phase either way.
func restyle_pin_flashes() -> void:
	for unit: Unit in _all_units():
		if is_instance_valid(unit) and unit.visuals != null:
			unit.visuals.restyle_pin_flash()


# ...and the hover flash's (#1251), on a real sprite or the ghost standing in for one.
func restyle_hover_flash() -> void:
	for unit: Unit in _all_units():
		if is_instance_valid(unit) and unit.visuals != null:
			unit.visuals.restyle_hover_flash()
	overlay_manager.restyle_ghost_flashes()


func _without(cells: Array[Vector2i], taken: Array[Vector2i]) -> Array[Vector2i]:
	var seen := {}
	for cell: Vector2i in taken:
		seen[cell] = true
	var out: Array[Vector2i] = []
	for cell: Vector2i in cells:
		if not seen.has(cell):
			out.append(cell)
	return out


func _is_previewable_enemy(unit: Unit) -> bool:
	return is_instance_valid(unit) and unit.is_active() \
			and Team.is_enemy(Team.Faction.PLAYER, unit.get_faction())


# Whether the ranges key has anybody to show (#1319).
func has_previewable_enemy() -> bool:
	for unit: Unit in _all_units():
		if _is_previewable_enemy(unit):
			return true
	return false


# Every sentry leash among the subjects -- or among every enemy squad when the list is empty, the
# same union convention the two fills use.
func _leash_cells_of(subjects: Array[Unit]) -> Array[Vector2i]:
	var board := _board()
	var out: Array[Vector2i] = []
	var squads: Array[Squad] = []
	if subjects.is_empty():
		for squad: Squad in squad_manager.squads:
			var leader: Unit = squad.get_leader()
			if leader != null and Team.is_enemy(Team.Faction.PLAYER, leader.get_faction()):
				squads.append(squad)
	else:
		for unit: Unit in subjects:
			if unit.squad != null and not squads.has(unit.squad):
				squads.append(unit.squad)
	for squad: Squad in squads:
		for cell: Vector2i in ThreatField.leash_of(squad, board):
			if not out.has(cell):
				out.append(cell)
	return out


# THE DEBOUNCED EXACT TIER THAT LIVED HERE IS GONE (#1069). #710 slice 2 ran a real AI turn per
# engaged squad on a timer and drew what it found; the reach lines replaced that readout, and a
# lookup into an already-cached field needs no debounce. What SURVIVES is the prediction itself --
# `AIController.preview_faction_turn` and `ThreatIntent` are untouched and still have their own
# cases -- because the dev asked for the logic to stay: "we might end up using it somewhere else."


# ==============================================================================
#  Board queries
# ==============================================================================

func _board() -> BoardContext:
	var board := BoardContext.new(grid, _all_units(), squad_manager, terrain_states, zone_manager, board_heights, gas_field,
			mission_controller.mission if mission_controller != null else null)
	board.weather = scenario_manager.current_weather   # #1260
	board.wind = scenario_manager.current_wind   # #1660
	board.wind_direction = scenario_manager.current_wind_direction
	board.atmosphere = scenario_manager.air_reading()   # #1324: the authored air, moved by the weather
	board.veins = vein_field   # #696
	return board

# The plan being previewed (#313), for every readout of what the queue will do: the health bars' ghosts
# (UnitMirror), next round's gas outline and the red tether (both through next_round_board). Moved here
# from battle3d for #1430, so the 2D tether and the 3D outline ask one question. Null whenever nothing
# is being commanded: resolved_plan_for guards on squad identity, so an AI squad's own resolve never
# shows as somebody else's intentions.
#
# While a pass is RUNNING the answer is the plan being executed (#354). #361 closed the divergence at
# its source -- refresh_action_queue refuses to re-derive mid-pass, so the last resolve IS the executing
# plan -- but the preference stays: it costs nothing and does not lean on that gate holding. An aim
# shows what it WOULD do before the click (#929), read only while the aim is open so a forecast nothing
# has cleared yet can never outlive it.
#
# The END OF TURN outranks all of it (#1428): orders still queued when the turn ends are shed at the
# hand-off and never run, so while that pass plays there is no plan to preview at all.
func previewed_plan() -> ResolvedPlan:
	if order_executor != null and not order_executor.effect_pass_hits.is_empty():
		return null
	if order_executor != null and order_executor.executing_plan != null:
		return order_executor.executing_plan
	if aim_forecast != null and game_state == GameState.ATTACK_TARGETING:
		return aim_forecast
	return squad_manager.resolved_plan_for(squad_manager.active_squad)

# The ground ghosts (#50) of the plan above (#894): an open aim's while it forecasts, the queued plan's
# again once it does not. The aim's hover draws through here, so the ghost and the health bars read one
# plan. Leaving the aim redraws the queue's through exit_current_mode's refresh_action_queue, or, with no
# active squad to refresh, through here (#1601).
func preview_ground() -> void:
	var plan := previewed_plan()
	if plan == null:
		overlay_manager.clear_terrain_preview()
	else:
		overlay_manager.show_terrain_preview(plan.pending_deposits())

# The board next round is ruled on (#1332): the live one over the previewed plan's planned tiles (#1498),
# so a queued push outlines from where it will leave the gas and a tile a queued hit lights spreads its
# fire (#1430). Alt's outline (GasMirror) and the red tether (_member_links) both read it. While a pass
# plays too: its planned tiles are where each cell ENDS, so a cell playback has already landed reads the
# same, and one it has not yet reads as it will.
func next_round_board() -> BoardContext:
	var board := _board()
	var plan := previewed_plan()
	if plan == null:
		return board
	return board.planned(plan.tiles)

func _all_units() -> Array[Unit]:
	var result: Array[Unit] = []
	for child in units_root.get_children():
		result.append(child as Unit)
	return result

# Linear scan, deliberately — boards are single-digit unit counts, so an index would buy nothing
# and cost an invariant. Reviewed 2026-07-26; docs/performance.md → Known-and-accepted costs.
func get_unit_at_cell(cell: Vector2i) -> Unit:
	for unit in units_root.get_children():
		if unit.movement.cell == cell:
			return unit
	return null

# Which unit's SPRITE is on this cell? The one answer for every pointer question -- what a click
# selects, what the info card shows, what hovered_unit_changed names.
#
# Nothing is derived here. The board draws exactly one sprite per unit, at that unit's PROJECTED
# cell: both ghost-drawers pair "hide the real sprite" with "draw a ghost" (redraw_projected_units
# for a valid queued move, show_knockback_preview for a shove), so the inverse of the projection
# (#105) already IS the pointer answer. The plan's answer and the pointer's answer being identical
# is Law #2 working, not a coincidence -- if they diverged, the board would be previewing something
# the plan does not do.
func unit_at_pointer(cell: Vector2i) -> Unit:
	return squad_manager.get_projected_unit_from_cell(cell)

func compute_move_range(unit: Unit) -> Dictionary:
	return RulesService.compute_move_range(unit, _board())

# compute_move_range's answer while CHOOSING_MOVE (and while aiming, for the source outline, #699), off
# move_mode_range unless the unit or its leash centre changed. Nothing else the search reads moves while the mode is up (docs/performance.md, Invariants).
# Keyed by instance id, so it never serves one unit's range to another and holds no freed reference.
func move_mode_range_for(unit: Unit) -> Dictionary:
	var key := [unit.get_instance_id(), RulesService.leash_centre(unit)]
	if key != _move_mode_range_key:
		move_mode_range = compute_move_range(unit)
		_move_mode_range_key = key
	return move_mode_range

# The path a move to `cell` walks (#920): the arrow and the click both ask this, so they cannot differ.
func route_to(unit: Unit, moverange: Dictionary, cell: Vector2i) -> Array[Vector2i]:
	return RulesService.route_to(unit, moverange, cell, _board())

# The reachable cells worth DRAWING: everything the unit can reach except where it already is.
func get_move_range(result: Dictionary, unit: Unit) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for cell in result.reachable.keys():
		if cell == unit.movement.cell:
			continue
		cells.append(cell)
	return cells

# YOUR unit's attack reach (#1066, dev: "Blue for movement, attack range as red, like everyone
# else") FROM ONE CELL (#1069).
#
# THAT REPEALS #1066's OWN RULE, which was that the red grew from every cell drawn blue plus the
# body's own -- the union over everywhere the unit could walk. The dev, after looking at 3D FE
# again: "it doesn't show the attack range as the total possible attack range... Selecting a unit
# brings up the unit's attack radius from the unit's tile." A union answers "could this unit ever
# hit that square", which is true of most of the board and tells you nothing; one origin answers
# "what do I threaten if I stand HERE", which is the question being asked while you choose.
#
# The caller names the cell and nothing is appended, so the one place that decides which cell it is
# stays the one that knows what the player is doing: the body's own while the ring is up, the cell
# under the pointer while a move is being chosen.
#
# It rides ThreatField.reach_from rather than a second walk -- see there for why the origins are
# passed in rather than looked up, which is the difference between a permission and a prediction.
# Its ground and bodies are the ring row's (#1498 stage 3b, #1529): what the queued orders leave, not
# the live board.
func show_player_reach(unit: Unit, origin: Vector2i) -> void:
	if unit == null or not is_instance_valid(unit):
		overlay_manager.clear_reach()
		return
	overlay_manager.show_reach(ThreatField.reach_from(unit, squad_manager.candidate_board(unit.squad),
			[origin] as Array[Vector2i], squad_manager.candidate_bodies(unit.squad)))

# Where a set of units' SPRITES are -- projected, not live (#126), so the target-pick overlay marks the
# tile the player can actually see and click. Both no-plan callers (squad-up, join-squad) are gated on an
# empty queue, so projected == live for them; rescue is the one that needed it.
func _unit_cells(units: Array[Unit]) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for unit in units:
		cells.append(unit.get_projected_destination())
	return cells
