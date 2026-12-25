extends Window
class_name DevOverlay

# The dev-tools window — a real OS window when unembedded (CLAUDE.md "Sharp edges": dev tools =
# separate OS window; the game is wrapped in a SubViewport). Since #382 it is a SCOPE TREE over a
# page stack: the left-hand ToolTree selects a leaf, grouped by who the work belongs to — this
# MISSION (Scenario), the whole GAME (Project), or this sitting (Session) — and the old DevTabs
# TabContainer survives underneath with its tab bar hidden, purely as the page stack. That split
# is the load-bearing trick: every behaviour keyed on the current tab (the zone-overlay rule, the
# brush disarm, the on-show refreshes) still hangs off tab_changed, and the tree merely drives
# current_tab. LEAVES below is the one declaration of the tree; a law test pins it complete.
#
# Above the tree, always visible: ScenarioHeader — the scenario's file ops and the (modified)
# marker, reachable from every leaf for the same reason the Moods tab pinned its buttons above its
# sub-tabs (dev ask, 2026-08-14). Wires each tool that needs external state to the live game;
# Item Editor, Attack Editor and Character are self-sufficient (their own _ready() does all setup).
#
# Top right, also always visible: the search box (#1184), which lands on any leaf, sub-tab, section
# or value through reveal(). ONLY THE MOUSE CHANGES THE PAGE (#1184): the tree and every sub-tab bar
# take no keyboard focus, or the arrow keys and the Tree's type-to-search move the page under a dev
# key (C, the brush's turn key, landed on Characters). tests/dev/test_dev_page_keys.gd is the law.

@onready var scenario_manager: ScenarioManager = get_node("../GameContainer/GameView/Game/ScenarioManager")
@onready var game = get_node("../GameContainer/GameView/Game")
@onready var tile_brush: TileBrushTool = get_node("%Tile Brush")
@onready var unit_editor: UnitEditorTool = get_node("%Unit Editor")
@onready var spawn: SpawnTool = get_node("%Spawn")
@onready var character_editor: CharacterEditorTool = get_node("%Character")
@onready var unit_authoring: MarginContainer = get_node("%Unit Authoring")
@onready var scenario_tool: ScenarioTool = get_node("%Scenario")
@onready var scenario_header: ScenarioHeader = get_node("%ScenarioHeader")
@onready var squads_ai: SquadsAiTool = get_node("%SquadsAI")
@onready var dialog_tool: DialogTool = get_node("%Dialog")
@onready var moods_tool: MoodsTool = get_node("%Moods")
@onready var object_tool: ObjectTool = get_node("%Objects")
@onready var game_tool: GameTool = get_node("%Game")
@onready var tool_tree: Tree = get_node("%ToolTree")
@onready var dev_info: DevInfoTool = get_node("%Info")
@onready var replay_tool: ReplayTool = get_node("%Replay")
@onready var roster_tool: RosterTool = get_node("%Rosters")
@onready var campaign_tool: CampaignTool = get_node("%Campaigns")
@onready var weights_tool: WeightsTool = get_node("%Weights")
@onready var camera_tool: CameraTool = get_node("%Camera")
@onready var weather_tool: WeatherTool = get_node("%Weather")
@onready var alchemy_tool: AlchemyTool = get_node("%Alchemy")
@onready var air_gas_tool: AirGasTool = get_node("%AirGas")
@onready var dev_mode_toggle: CheckButton = %DevModeToggle
@onready var dev_mode_banner: PanelContainer = %DevModeBanner
@onready var search_box: DevSearchBox = %DevSearch

# The tree, declared whole: scope -> leaves, each leaf naming its page by unique name and carrying
# its tooltip. One table so the laws in tests/dev/test_dev_tree.gd can pin it — every leaf resolves
# to a real page, every page has exactly one leaf (an orphan page is a tool that silently vanished,
# which is how the Game tab shipped without a tooltip under the index-based scheme this replaced),
# and every leaf explains itself. Label is what current_tab_title() reports ("Scope / Leaf"), i.e.
# what a bug report's "Dev tools:" line says (#328). The order here is not the order drawn: the tree
# reads leaves_in_order(), so a new leaf may be declared anywhere in its scope.
const LEAVES: Array[Dictionary] = [
	{"scope": "Scenario", "label": "Properties", "page": "%Scenario",
		"tip": "What this mission DECLARES — objectives, the look preset it wears, where its camera opens. The header above saves all of it."},
	{"scope": "Scenario", "label": "Tile Brush", "page": "%Tile Brush",
		"tip": "Paint the board — Terrain (with its level and ramp rise), Zones, Tile States (fire/ice/cover), Corners (raise or lower the point where tiles meet) or Gas; left-drag paints, right-drag erases."},
	{"scope": "Scenario", "label": "Spawn", "page": "%Spawn",
		"tip": "Spawn units — configure here, then hover the board + Space to place."},
	{"scope": "Scenario", "label": "Unit Editor", "page": "%Unit Editor",
		"tip": "Click a unit in dev mode to edit it here — the unit standing on THIS board, not its character file."},
	{"scope": "Scenario", "label": "Squads & AI", "page": "%SquadsAI",
		"tip": "Who is standing on this board and how it behaves — per-faction AI control, and each squad's archetype and zone."},
	{"scope": "Scenario", "label": "Dialog & Tutorial", "page": "%Dialog",
		"tip": "The mission's script — dialog beats (who says what, and when), the timelines those beats play (written here, with a speaker minted from the cast), and the sequential tutorial steps the HUD instructs through. Check board lints all three."},
	{"scope": "Project", "label": "Characters", "page": "%Character",
		"tip": "Author cast characters — the Resources/Units/ files authored saves reference. Update rewrites the character everywhere; Save As or Capture creates."},
	{"scope": "Project", "label": "Items", "page": "%Item Editor",
		"tip": "Author items — weapons and runes. Load a preset or start new, edit, name, save."},
	{"scope": "Project", "label": "Weights", "page": "%Weights",
		"tip": "Every body's BLD and every item's weight on one page, with what each character weighs and the band that puts them in. Save writes the files you changed."},
	{"scope": "Project", "label": "Rosters", "page": "%Rosters",
		"tip": "What a mission OFFERS — the units it fields, the gear its stash starts with, and the mods its fitting card lists. A scenario names one on the Properties page."},
	{"scope": "Project", "label": "Campaigns", "page": "%Campaigns",
		"tip": "Chain missions into a campaign: played in order, the roster carries from one to the next. Mission Select lists each saved campaign under CAMPAIGNS."},
	{"scope": "Project", "label": "Attacks", "page": "%Attack Editor",
		"tip": "Author attacks — Transmutation, Weapon Attack, or Weapon Families (edit a family's main in place and pick its extra attacks); toggle at top."},
	{"scope": "Project", "label": "Alchemy", "page": "%Alchemy",
		"tip": "What Deep Alchemy is authored from. Sources: what each ground, tile state, gas and unit state is MADE of, edited live. Substances: each one's formula and whether it lends its parts. Reactions: every unit and ground reaction, whole, with its equation checked as you type."},
	{"scope": "Project", "label": "Tiles", "page": "%Objects",
		"tip": "Everything one TILE answers for, narrowest scope first: its own light and size, the burn rules every tile of its ground obeys, and the game-wide defaults it falls back to."},
	{"scope": "Project", "label": "Moods", "page": "%Moods",
		"tip": "Scene mood, tuned live — lighting, post, fog, camera framing. Saves as a named mood a mission wears, or rewrites the default every other board gets."},
	{"scope": "Project", "label": "Game", "page": "%Game",
		"tip": "The game's own constants — board markup and its colours, the unit readout, camera handling, world construction, elemental effects. Save to source writes each value into the declaration that authors it."},
	{"scope": "Project", "label": "Weather", "page": "%Weather",
		"tip": "How each weather looks and what it does, tuned live on the board: the rain, its splashes and puddles, and the storm. Which weather a board wears is picked on Scenario > Properties."},
	{"scope": "Project", "label": "Air & gas", "page": "%AirGas",
		"tip": "The air's and the gases' balance numbers, tuned live: each substance's Normal and step, and each gas's linger, threshold, scald and air, with smoke's Smoked change. A board's own air reading is on Scenario > Properties."},
	{"scope": "Session", "label": "Experiments", "page": "%Experiments",
		"tip": "Dev feature flags for this machine — persisted to user://, read by nothing a player ships with."},
	{"scope": "Session", "label": "Replay", "page": "%Replay",
		"tip": "Put a recorded playtest run back on the board and step it -- and say whether the rules still produce what the run recorded."},
	{"scope": "Session", "label": "Camera", "page": "%Camera",
		"tip": "What the camera is doing, live: which shot owns it and why, its channels, its recent moves -- and the key poses you recorded with P and N, to jump back to or delete."},
	{"scope": "Session", "label": "Info", "page": "%Info",
		"tip": "Where this build writes and what it is — report folder, log, checkout, version — plus every dev key and what it does."},
]

# The banner's two faces. Dev chrome, not the HD-2D look stack -- no mission wears these and
# LookKnobs has no business holding them, so they are consts here rather than Look-tab knobs.
const DEV_MODE_ON_BG := Color(0.55, 0.16, 0.62)
const DEV_MODE_OFF_BG := Color(0.14, 0.14, 0.16)
# How long a row a search landed on glows gold. Dev chrome, a const for the banner's reason.
const FLASH_SECONDS := 0.8

var _banner_on: StyleBoxFlat
var _banner_off: StyleBoxFlat

# The running Battle3D, pushed in by attach_3d_host below; null under a flat Main.tscn launch.
# Any tab needing the 3D world reads it from here.
var host_3d: Node3D = null

# The dev keys work from THIS window too (#340 follow-up, found in play). This is a real second OS
# window, and a key event reaches only the focused one — so every dev binding was dead exactly when
# the dev was standing in the tool that arms it. Forwarded to DevController's one public entry, never
# reimplemented: two windows are two input SOURCES for one set of bindings.
#
# A text field must win first, or typing a scenario name would toggle the overlay and reset the
# board. Godot runs _input BEFORE the GUI, so a focused LineEdit shields nothing here: the guard is
# the whole defence, and it lives in the entry so the game window's forward asks it too (#1446). This
# window hands over its own viewport for that, and for spending a SPACE that spawned.
func _input(event: InputEvent) -> void:
	game.dev_controller.handle_dev_key(event, get_viewport())


func _ready() -> void:
	if not DevTools.enabled():
		queue_free()   # a demo build constructs no dev tools (#132)
		return
	_build_banner_styles()
	# The toggle FOLLOWS the intent rather than being pushed at. set_dev_mode called this directly
	# until the 3D badge needed the same fact; one emit, every listener.
	game.dev_mode_changed.connect(sync_dev_mode_button)
	sync_dev_mode_button(game.dev_mode_enabled)
	scenario_header.init(scenario_manager, game)
	scenario_tool.init(scenario_manager, game, scenario_header)
	campaign_tool.init(scenario_manager, game)
	squads_ai.init(game, scenario_header)
	dialog_tool.init(game, scenario_header)
	spawn.init(game, scenario_header)
	unit_editor.init(game, scenario_header)
	tile_brush.init(game)
	dev_info.init(game)
	replay_tool.init(game)
	camera_tool.init(game)
	weather_tool.init(game)
	air_gas_tool.init(game)
	alchemy_tool.init(game)
	# A file op changes the board under every scenario-scoped page; the header says so once and
	# the window routes it, so the header never reaches into a panel.
	scenario_header.file_changed.connect(_on_scenario_file_changed)
	# The reverse route (#259 rework round 2): before the header captures, panels holding staged
	# edits apply them, so Update/Save As always write exactly what is on screen.
	scenario_header.capturing.connect(unit_editor.flush_staged)
	close_requested.connect(_on_close_requested)
	%DevTabs.tab_changed.connect(_on_tab_changed)
	%AuthoringTabs.tab_changed.connect(_on_authoring_tab_changed)
	_build_tree()
	search_box.index_source = func() -> Array[Dictionary]: return DevSearch.index(self)
	search_box.chosen.connect(_on_search_chosen)
	show_leaf(spawn)   # boot where the old tab 0 opened

# The 3D host PUSHES itself in from battle3d._ready (it already resolves this window to hide it).
# Nothing under Game reaches up to Battle3D as a result, and a flat Main.tscn launch just never
# calls this. A demo build has already queue_free()'d this window, so don't build 60-odd rows for it.
#
# The WINDOW holds it, not the Moods tab (#234). It arrived for the Moods tab (#212) and was named for
# it, and by #253 the Scenario tab was already borrowing it back off that panel -- which quietly made
# a tuning panel the project's host registry. Second consumer, so it moves to the wiring hub that
# every other tab is already wired from; moods_tool keeps its own copy for the ~76 knob rows.
func attach_3d_host(host: Node3D) -> void:
	if not DevTools.enabled():
		return
	host_3d = host
	moods_tool.attach_host(host)
	object_tool.attach_host(host)
	game_tool.attach_host(host)
	camera_tool.attach_host(host)


# --- The tree ---------------------------------------------------------------------------------

# LEAVES as the tree draws them: scopes in the order declared, leaves alphabetical within each.
static func leaves_in_order() -> Array[Dictionary]:
	var scopes: Array[String] = []
	for leaf: Dictionary in LEAVES:
		if not scopes.has(leaf["scope"]):
			scopes.append(leaf["scope"])
	var ordered: Array[Dictionary] = LEAVES.duplicate()
	ordered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["scope"] != b["scope"]:
			return scopes.find(a["scope"]) < scopes.find(b["scope"])
		return DevWidgets.reads_before(a["label"], b["label"]))
	return ordered


# Built once from LEAVES. Scope rows are headers, not destinations — unselectable, always expanded.
# Each leaf's TreeItem carries its page control as metadata, so selection resolves by identity and
# never by index (the fragility the tooltip-by-index scheme died of).
func _build_tree() -> void:
	tool_tree.clear()
	var root := tool_tree.create_item()
	var scopes: Dictionary[String, TreeItem] = {}
	for leaf: Dictionary in leaves_in_order():
		var scope_name: String = leaf["scope"]
		if not scopes.has(scope_name):
			var scope_item := tool_tree.create_item(root)
			scope_item.set_text(0, scope_name.to_upper())
			scope_item.set_selectable(0, false)
			scopes[scope_name] = scope_item
		var item := tool_tree.create_item(scopes[scope_name])
		item.set_text(0, leaf["label"])
		item.set_tooltip_text(0, leaf["tip"])
		item.set_metadata(0, get_node(leaf["page"]))
	tool_tree.item_selected.connect(_on_tree_leaf_selected)


# The one door to "show this tool", whoever asks — a tree click, the boot selection, or the
# Unit Editor's click-a-unit jump. Sets the page stack AND the tree so the two cannot disagree;
# the guard stops the tree's own item_selected from re-entering while we sync it.
var _syncing_tree := false

func show_leaf(page: Control) -> void:
	_syncing_tree = true
	var item := _leaf_item_for(page)
	if item != null:
		item.select(0)
	_syncing_tree = false
	_show_page(page)


func _on_tree_leaf_selected() -> void:
	if _syncing_tree:
		return
	var item := tool_tree.get_selected()
	if item == null:
		return
	var page := item.get_metadata(0) as Control
	if page != null:
		_show_page(page)


# The page stack half: Spawn and Character still live under the Unit Authoring container in the
# scene (their connections stay untouched that way), so showing either sets both containers. The
# containers' tab_changed hooks below keep firing exactly as they did under the tab strip.
func _show_page(page: Control) -> void:
	var tabs: TabContainer = %DevTabs
	var authoring_tabs: TabContainer = %AuthoringTabs
	if page == spawn or page == character_editor:
		tabs.current_tab = tabs.get_tab_idx_from_control(unit_authoring)
		authoring_tabs.current_tab = authoring_tabs.get_tab_idx_from_control(page)
	else:
		tabs.current_tab = tabs.get_tab_idx_from_control(page)


# WHICH PAGE IS SHOWING — the one answer, and the reason input can be scoped to a page at all
# (dev, 2026-08-23: "I should only be able to spawn units while the unit spawning window is up, yet
# when I press space in the brush mode, it spawns a unit").
#
# It had no single spelling: _on_tab_changed hand-checked each page, _update_zone_visibility
# re-derived the Tile Brush one, _on_authoring_tab_changed re-derived Spawn's, and BOTH Space
# handlers (game.gd's and battle3d's) asked only whether DEV_MODE was on. The nested container is
# why it needs a function rather than a comparison: Spawn and Character Editor live inside Unit
# Authoring, so either is showing only when Unit Authoring is the current top-level tab AND it is
# the current authoring tab.
#
# The WINDOW being closed is not this question — a caller that cares asks `visible` too, the way
# _update_zone_visibility does; a page can be the current one behind a shut window.
func showing(page: Control) -> bool:
	if page == null:
		return false
	if page == spawn or page == character_editor:
		return %DevTabs.get_current_tab_control() == unit_authoring \
			and %AuthoringTabs.get_current_tab_control() == page
	return %DevTabs.get_current_tab_control() == page


# --- Search (#1184) ----------------------------------------------------------------------------

func _on_search_chosen(entry: Dictionary) -> void:
	reveal(entry["control"], entry["kind"] != DevSearch.Kind.TAB)


# The one door to "bring this control into view": open every sub-tab between it and its page, show
# the page through show_leaf, then scroll the row in and flash it. A tab only shows -- flashing a
# whole page would say nothing.
func reveal(control: Control, flash := true) -> void:
	if not is_instance_valid(control):
		return
	var page := page_of(control)
	if page == null:
		return
	var node: Node = control
	while node != page:
		var tabs := node.get_parent() as TabContainer
		if tabs != null:
			tabs.current_tab = tabs.get_tab_idx_from_control(node as Control)
		node = node.get_parent()
	show_leaf(page)
	if not flash:
		return
	await get_tree().process_frame   # a tab that just became visible lays out a frame later
	if not is_instance_valid(control):
		return
	var scroll := _scroll_above(control, page)
	if scroll != null:
		scroll.ensure_control_visible(control)
	_flash_row(control)


# The LEAVES page a control sits on (itself, if it is one), or null.
func page_of(control: Node) -> Control:
	var pages: Array[Node] = []
	for leaf: Dictionary in LEAVES:
		pages.append(get_node(leaf["page"]))
	var node := control
	while node != null:
		if pages.has(node):
			return node as Control
		node = node.get_parent()
	return null


func _scroll_above(control: Node, page: Node) -> ScrollContainer:
	var node := control.get_parent()
	while node != null and node != page:
		if node is ScrollContainer:
			return node
		node = node.get_parent()
	return null


var _flash: Tween
var _flashed: CanvasItem
var _flashed_modulate := Color.WHITE

func _flash_row(control: CanvasItem) -> void:
	if _flash != null and _flash.is_valid():
		_flash.kill()
		if is_instance_valid(_flashed):
			_flashed.modulate = _flashed_modulate
	_flashed = control
	_flashed_modulate = control.modulate
	control.modulate = DevWidgets.HEADING_COLOR
	_flash = create_tween()
	_flash.tween_property(control, "modulate", _flashed_modulate, FLASH_SECONDS)


func _leaf_item_for(page: Control) -> TreeItem:
	var root := tool_tree.get_root()
	if root == null:
		return null
	var scope_item := root.get_first_child()
	while scope_item != null:
		var item := scope_item.get_first_child()
		while item != null:
			if item.get_metadata(0) == page:
				return item
			item = item.get_next()
		scope_item = scope_item.get_next()
	return null


# What the dev was looking at, for a bug report (#328). The WINDOW answers it, because the tree is
# its own -- BugReporter reaching into %ToolTree would be a second reader of this window's layout.
# "Scope / Leaf", the tree's own words.
func current_tab_title() -> String:
	var item := tool_tree.get_selected()
	if item == null:
		return ""
	return "%s / %s" % [item.get_parent().get_text(0).capitalize(), item.get_text(0)]

func _on_close_requested():
	hide()
	game.set_dev_mode(false)
	_update_zone_visibility()

func _on_tab_changed(_tab: int):
	if showing(unit_authoring):
		_refresh_spawn_pickers()
	if showing(unit_editor):
		unit_editor.refresh_catalogs()
	if showing(scenario_tool):
		scenario_tool.refresh_on_show()
	if showing(squads_ai):
		squads_ai.refresh_on_show()
	if showing(dialog_tool):
		dialog_tool.refresh_on_show()
	if showing(dev_info):
		dev_info.refresh_on_show()
	if showing(replay_tool):
		replay_tool.refresh_on_show()
	if showing(weights_tool):
		weights_tool.refresh_on_show()
	if showing(weather_tool):
		weather_tool.refresh_on_show()
	if showing(air_gas_tool):
		air_gas_tool.refresh_on_show()
	if showing(alchemy_tool):
		alchemy_tool.refresh_on_show()
	if showing(object_tool):
		object_tool.refresh_on_show()
	if not showing(tile_brush):
		tile_brush.deactivate()
	_update_zone_visibility()


# A load/save/save-as changed what every scenario-scoped page draws — and where the dropdown of a
# freshly saved name lives. The pages refresh whether or not they are showing; both are cheap.
func _on_scenario_file_changed() -> void:
	scenario_tool.refresh_on_show()
	squads_ai.refresh_on_show()
	dialog_tool.refresh_on_show()

# The Spawn form's dropdowns go stale whenever authoring happens elsewhere, so they refresh at
# BOTH doors into it: outer tab entry above, and the sub-tab switch here -- "save a character,
# flip to Spawn, place it" never fires an outer tab change (#179).
func _on_authoring_tab_changed(_tab: int) -> void:
	if showing(spawn):
		_refresh_spawn_pickers()

func _refresh_spawn_pickers() -> void:
	spawn.refresh_weapons()
	spawn.refresh_characters()

# Zones are authoring scaffolding -- visible only while actively painting (this window up
# AND the Tile Brush tab current), never during play.
func _update_zone_visibility() -> void:
	game.overlay_manager.set_zone_visibility(visible and showing(tile_brush))

func show_beside():
	var main_pos := DisplayServer.window_get_position(DisplayServer.MAIN_WINDOW_ID)
	var main_size := DisplayServer.window_get_size(DisplayServer.MAIN_WINDOW_ID)
	var usable := DisplayServer.screen_get_usable_rect(
		DisplayServer.window_get_current_screen(DisplayServer.MAIN_WINDOW_ID))
	position = clamp_to_screen(main_pos + Vector2i(main_size.x + 16, 0), size, usable)
	scenario_header.refresh_on_show()   # aim the dropdown at the loaded scenario on every window show
	# The X only hides the window and leaves the page current, so it comes back with no tab change to
	# rebuild it -- and a mission played meanwhile recorded a newer run (#1156).
	if showing(replay_tool):
		replay_tool.refresh_on_show()
	show()
	_update_zone_visibility()

# Keep the whole window on the monitor: overlapping the game beats hanging off-screen. Static and
# pure so a screen this machine does not have can still be asked about (#403).
#
# The maxi is load-bearing. A window WIDER than the usable rect makes the upper bound smaller than
# the lower, and clampi answers with whichever bound it tests last -- the upper one, i.e. a
# NEGATIVE x. That parks the window off the left edge of the screen taking the tool tree, which
# lives in its leftmost 210px, with it. Preferring the lower bound puts the overflow on the right,
# where nothing but the far end of a knob row is.
static func clamp_to_screen(wanted: Vector2i, window_size: Vector2i, usable: Rect2i) -> Vector2i:
	var far := usable.position + usable.size - window_size
	return Vector2i(
		clampi(wanted.x, usable.position.x, maxi(usable.position.x, far.x)),
		clampi(wanted.y, usable.position.y, maxi(usable.position.y, far.y)))

# The banner SAYS its state three ways -- switch position, word, and background colour -- because
# the switch alone was what the dev could not read at a glance. The word is the load-bearing one.
func sync_dev_mode_button(active: bool):
	dev_mode_toggle.set_pressed_no_signal(active)
	dev_mode_toggle.text = "DEV MODE: ON" if active else "DEV MODE: OFF        (F1)"
	dev_mode_banner.add_theme_stylebox_override("panel", _banner_on if active else _banner_off)

# Built rather than authored: a StyleBoxFlat in the scene would be one resource, and the banner
# needs two to swap between. NOT a ColorPicker in sight -- that family is banned from this window
# (CLAUDE.md "Sharp edges", #212).
func _build_banner_styles() -> void:
	_banner_on = _banner_style(DEV_MODE_ON_BG)
	_banner_off = _banner_style(DEV_MODE_OFF_BG)

func _banner_style(bg: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.set_content_margin_all(6.0)
	box.set_corner_radius_all(4)
	return box

func _on_dev_mode_toggled(pressed: bool):
	game.set_dev_mode(pressed)
