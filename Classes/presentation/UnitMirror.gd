extends Node3D
class_name UnitMirror

# The Battle3D unit mirror (#215 / #176 stage 4a): a per-frame reconcile of the
# hidden game's $Units children into UnitSprite3Ds. Poll, don't wire: no spawn
# signal exists, clear_board frees without unit_died, and the 2D walk tween is
# already the one animation authority — position is unit.position / 16 (the
# map_to_local metric), so the 3D sprite glides exactly as the 2D one does.
# Keyed by instance id, never by object ref (#149: a freed Unit in a typed slot
# dies on the type-check before any null guard runs). Since #222 it also hosts the
# planning-ghost pool (set_ghosts) and copies each 2D sprite's own modulate per frame,
# so pulse/highlight/tint parity comes by copy rather than by reimplementation.
#
# Since #229 it also hosts the per-unit health readout: one UnitHealthBar per mirrored unit, shown
# only for whichever unit the pointer currently resolves to. Both facts it needs already have
# exactly one answer elsewhere — hovered_unit_source asks the question HoverPresenter._process asks,
# and HP comes off the Unit — so this adds a SURFACE, not a seam.
#
# Since #313 a readout has a SECOND reason to be up: the queued plan is about to change this unit's
# HP. That number is the resolver's, threaded across the whole pass and read through
# PlanResolver.projected_hp — never recomputed here, and never the per-hit target_hp_after, which
# answers a different question for a unit struck twice. This node computes no damage; if it ever
# needs to, that is the bug.
#
# #354 split that second reason in two. WHO wears one is PlanResolver.plan_changes, asked of the
# plan's own hypothetical; WHAT it draws is the live HP (plus a shove's fall, held until it lands,
# #480) under a frozen prediction. Only the fill tracks the board, so a bar drains down to its notch
# as the hit lands instead of vanishing at the moment of impact — and the readout leaves when the
# PASS does, because the plan does.
#
# #1428 runs that prediction on to the END OF TURN: what fire's burn and steam's scald will take when
# the active side's turn ends, read off battle3d's TurnBoundary.forecast rows and drawn as the same
# span, so a unit standing in fire wears its loss all turn, queued or not.
#
# #350 adds the THIRD and last reason: a player who has asked for every bar, always. That one is a
# PREFERENCE rather than a derivation, so it comes off PlayerSettings rather than off anything on
# the board — one more disjunct in the same expression, no new per-unit state, nothing to compute.
# The expression is now THE gate for this volume, and #357's state-icon row rides it: the icons are
# CHILDREN of the bar, so a hidden bar hides them with nothing to keep in step. A second visibility
# rule in this file would be the bug.
#
# #322 puts the DOWNED glyph and its rescue clock in that same row. It is deliberately NOT a fourth
# reason to be up: the fact that a unit is down is already carried unconditionally by its downed
# ART (or, since #1506, by the ice it is frozen in), so this exists to stop the BAR contradicting it
# — `1/20` over a body and over a living unit at 1 HP are the same readout for two completely
# different board states.
#
# Since #1506 a downed body the ice holds (RulesService.held_by_ice, asked here once a frame) is drawn
# STANDING inside FrozenInIce's ring of crystals, wearing the chill and none of the wet.
#
# It reads the MODEL for that, not the 2D — the departure from OverlayMirror's "the 2D stays the one
# authority" that #229 already made, and for the same reason: the flat view draws no HP over units
# at all, so there is no retained 2D state to mirror.
#
# Since #321 it also mirrors UnitVisuals' effect OFFSET (the attack lunge, the invalid-order shake),
# which is expressed on the Unit's child sprite rather than on the Unit — the one fact of that class
# the position read above cannot see. The rule the ticket settled: anything a 2D effect writes on the
# Unit node mirrors for free, anything it writes as a child offset arrives through animation_offset().
#
# Since #358 it also decides how much of a unit's element states each sprite WEARS: a fade level per
# state, advanced here by the scaled delta toward what `element_states` holds, and pushed to
# UnitSprite3D.show_status every frame -- to the ghost instead of the hidden sprite whenever one
# stands in, which is _bar_anchor's own fork. It computes no rule: the states are the model's. The
# same levels feed StatusWorld (slice 2), whatever the state throws into the world around the sprite
# that stands for the unit. Since #965 a unit's CONDITION rides beside them on the same clock: a
# standing Wounded unit bleeds (Unit.wears_wounded, asked here for the sprite and the bar row alike),
# and one in Crisis wears the veins this node deals it (CrisisVeins, #1094).
#
# Since #1758 every sprite here wears the pale outline, ghosts and the move-hover stand-in included, and
# the dark band climbing it is asked once a frame on that same clock (StatusLook.outline_band).

const PIXELS_PER_CELL := float(GridUtils.TILE_SIZE)  # 16 — grid.map_to_local's metric

# Unit-sprite pixel density, in texels per world unit — the inspector face of
# UnitSprite3D.texels_per_unit, which every sprite reads at construction (ghosts included, which
# is why the number lives on the class and not on each sprite). It sits here because this is the
# node that builds them, and its _ready runs before any reconcile can.
#
# A knob since #250 put the real 16px tile art on the ground: at 32 the ground's pixels are twice
# the size of a unit's, at 16 a 32px unit stands two cells tall — exactly its proportion in the 2D
# game. #176 calls mixed densities "the single loudest amateur HD-2D tell"; which way to fix it is
# an eye call, so it is a dial rather than a guess.
@export var texels_per_unit := 32.0

# --- The hover health readout (#229) -------------------------------------------------
# Eye-knobs, all of them read in _sync_bar and never written back, which is what makes them legal
# Look-tab entries. They live on this node rather than on UnitHealthBar because a knob may only
# name a property of a node that exists in Battle3D.tscn, and the bars are built at runtime.
# CLEARANCE above the art's topmost opaque pixel — not a height above the feet. It was the latter
# for two rounds and read as floating both times, because a map sprite's visible head is wherever
# its transparent padding ends and no single number is right for every piece of art.
#
# The CROWN stands on top of the readout, and since #1070 that is ENFORCED rather than hand-kept: it
# hung a fixed height off the CELL, so a second HP row or a status row ran the readout up through it.
# It now stands on head_height below -- the art's top, or the readout's top while one is up -- so
# this knob moves the readout and the crown follows. (The crown is the head channel's only tenant
# since #325's verdict -- TARGET went to the ground with #346, squad membership followed it as a ring.)
@export var hud_lift := 0.24
# --- The health grid (#314) -------------------------------------------------------------
# One cube per point of HP. A cube is this many texels INCLUDING its black cage, and cubes are
# pitched (block - border) apart so neighbours share that cage -- at 5/1 that is a 3-texel coloured
# core in a 1-texel frame, which is the smallest that still reads as a bordered square.
#
# TEN to a row is the whole reason the readout is countable: one full row plus four reads as 14
# without counting. Rows grow upward and the BOTTOM row fills first, so losses show along the top
# where a knocked-off cube has clearance to leave.
@export var hp_block_texels := 4.0
@export var hp_block_border_texels := 1.0
@export var hp_blocks_per_row := 10
# How far back a LOST cube sits. The dent is a second cue beside the colour, which is what makes the
# readout survive distance and the green/red confusion this palette invites.
@export var hp_block_recess_texels := 0.0
# Depth ALONE did not read as a dent (dev, 2026-08-22) — head-on, a cube pushed back is still a
# same-sized square, because there is no socket wall to see. Shrinking it pulls it away from its
# neighbours' cages, and dimming it puts it in shadow; together they are the dent.
@export var hp_block_recess_shrink := 0.65
@export var hp_block_recess_shade := 0.55
# How far the TOP face of every cube is darkened. The one thing that tells the top apart from the
# front; taking the black cage off it instead left "a green mass with black painted on" (dev).
@export var hp_block_top_shade := 0.15
# Whether the grid turns to face the camera. ON by default (dev, 2026-12-28: "I like the way they
# are now", replacing his earlier "should not billboard"). Off, it sits on the board's own axes like
# the voxel props and goes edge-on at some yaws, which is what keeping it in place means.
@export var hp_grid_faces_camera := true
# Two FLAT colours, not a ramp (dev feel-check, 2026-08-15): the fill is what the unit HAS, and the
# missing colour what it has LOST — a cube in both cases, since the readout draws no backing for one
# to show through. Both fully opaque on purpose — this is a gameplay descriptor, meant to sit on top
# of the scene rather than blend into it.
@export var bar_fill_color := Color(0.0, 1.0, 0.2353, 1.0)
@export var bar_missing_color := Color(0.9, 0.05, 0.05, 1.0)
# The number's WORLD height in cells, NOT a font size: the glyph atlas is held at a fixed high
# resolution and this scales the quad instead, so small text stays crisp. Sizing by font_size would
# have meant a 4px font to reach the size asked for, which renders to mush.
@export var number_height_cells := 0.125
# Glyph-atlas units, so what reaches the screen is this times pixel_size. That indirection is why
# the first two values were far too thin to read: at 5 against FONT_RESOLUTION 32 and a 0.13-cell
# glyph, the outline came out 0.020 world units — under ONE art texel (0.031), i.e. thinner than a
# single pixel of the game's own art. Roughly 8 buys one texel, 16 buys two.
#
# The ratio to FONT_RESOLUTION is what decides thickness RELATIVE to the glyphs, and at this display
# size a readable outline is a large fraction of the letter height, so pushed far enough the digits
# will start to bleed into one another. If that runs out before it reads, the answer is not more
# outline — it is a dark backing plate behind the number, or inverting to black digits.
@export var number_outline_size := 10.0
@export var number_color := Color.WHITE
@export var number_gap := 0.01           # inset from the bar's left edge; the number sits ON the bar
# Whether the number reads "12/20" or "12". A knob because it is a taste call about how much text
# belongs over a head, and the bar already carries the fraction either way.
@export var number_shows_max := true

# --- The predicted readout (#313) ------------------------------------------------------
# The span between what a unit HAS and what the plan leaves it with. Two colours because the span
# means opposite things in the two directions and the geometry cannot say which.
@export var bar_doomed_color := Color(1.0, 0.75, 0.1, 1.0)
@export var bar_heal_color := Color(0.4, 0.9, 1.0, 1.0)
# A socket the plan takes AWAY (#1480 stage 5): max HP the pass's copy no longer has, drawn as the
# cage with its core cut out. The outline's colour, defaulting to every other cage's black.
@export var bar_lost_color := Color(0.0, 0.0, 0.0, 1.0)
# #313's NOTCH is gone with #314's grid: with one cube per point, colouring the exact cubes the
# plan takes says it more precisely than a marker beside them, and both would be one fact twice.
# What the doomed cubes pulse TO when the plan predicts a named rung — a down, a kill, or Crisis.
# Only the peak is a knob: the resting colour is bar_doomed_color, so the alarm cannot drift away
# from the thing it is alarming about.
@export var alarm_peak_color := Color(1.0, 1.0, 1.0, 1.0)

# --- The cubes a unit LOSES (#314) ------------------------------------------------------
# Losing HP knocks the cubes that were standing out of the grid: they pop up and away, tumble,
# bounce once off the board and fade. Every value here is feel, so every one is a Game-tab row.
@export var block_burst_speed := 2.3
@export var block_burst_spread := 0.6      # how wide the fan is; 0 sends every cube straight up
@export var block_spin_speed := 8.5
@export var block_gravity := 7.0
@export var block_bounce := 0.45           # how much of the fall a cube keeps on the way back up
@export var block_lifetime := 2.35
# How long each cube waits before its own launch, so a multi-cube burst MARCHES through the grid
# rather than leaving all at once (dev, 2026-08-22). A waiting cube sits in its socket rather than
# hiding, so the grid breaks apart in sequence with no gap running ahead of it.
@export var block_burst_stagger := 0.04
# A DEATH detonates the whole remaining grid, harder than an ordinary hit -- the loudest thing the
# readout ever does, for the loudest thing that happens on the board.
@export var block_death_power := 1.8
# How long a healed cube takes to rise back out of its dent, and HOW FAR it travels while doing it.
# The distance is its OWN value rather than the recess depth: round 1 borrowed the dent, which made
# the pop a couple of screen pixels and exactly nothing once the dent was dialled to 0.
@export var block_pop_time := 0.54
@export var hp_pop_lift_texels := 5.0
# How long each restored cube waits before its own rise, so a heal FILLS IN rather than popping as one
# block (dev, 2026-08-22). The run rises ASCENDING -- the burst leaves descending, so a cube comes back
# the way it left, backwards. Its own value rather than block_burst_stagger's: that one races a cube's
# whole flight, this one races block_pop_time, so the same number does not mean the same thing.
@export var hp_pop_stagger := 0.08

# --- Crowding, shared by every non-hover reason (#313, widened by #350) ----------------
# (Whether an unhovered bar carries its number MOVED to PlayerSettings.UNHOVERED_BAR_NUMBERS in
# #394. It is an information-density PREFERENCE and the dev and the player were setting it on the
# same axis, so per the #422 ruling it has one store and the Game tab writes that. Read once per
# reconcile below, beside the health-bar mode, and passed down.)

# --- The element-state row (#357) ------------------------------------------------------
# One icon per state the unit holds, just above the bar. In TEXELS, at the same pixel density as
# the bar and every sprite. Not a multiple of the bar's height: nothing ties a status icon to how
# thick the gauge happens to be.
#
# 8 is half a cell, and deliberate rather than arbitrary: both source icons are powers of two (the
# wet drop 32px, the frozen-tile placeholder 16px), so both land on exact 4:1 and 2:1 reductions.
@export var state_icon_texels := 9.0
@export var state_icon_gap_texels := 1.0        # clearance above the bar's outline
@export var state_icon_spacing_texels := 2.0    # between neighbouring icons

# --- The rescue clock beside the downed glyph (#322) ------------------------------------
# Turns left before a downed body is lost, written after the last icon in that row. WHERE it sits is
# the only knob: its size, colour and outline are all the HP digits', because the dev's legibility
# floor makes size the same kind of fact those two already were — "any number needs to be at least
# as big as the numbers in the healthbar to be readable. Smaller than that is just impossible."
# (2026-08-21). A dial whose lower half is unreadable is worse than no dial, so there isn't one; if
# this number ever wants to be BIGGER than the HP digits, that is a knob to add deliberately.
@export var downed_count_gap_texels := 1.0      # between the last icon and the digits

# Which unit the pointer resolves to, injected by battle3d — the same idiom as pointer_source and
# board_source. A Callable rather than a game back-ref keeps this node testable and keeps the
# question single-sourced: it returns whatever HoverPresenter's own derivation returns.
var hovered_unit_source: Callable

# The plan whose consequences are being previewed, injected by battle3d beside the hover source
# (#313). Returns SquadManager's last resolve for the active squad — the same object the queue rows
# and the board's knockback/terrain preview are drawn from, so all three can only agree. Unset on a
# bare Main.tscn launch or a headless fixture, which reads as "no plan": the prediction is simply
# absent rather than wrong.
var plan_source: Callable

# Who the end-of-turn effect pass is about, injected the same way beside it (#534). A ResolvedPlan
# cannot answer this -- the burn phase has no plan -- so it is its own source rather than a faked
# one. Unset reads as "no pass running", the same graceful absence plan_source has.
var effect_subjects_source: Callable

# What the end of the active side's turn will do, injected beside them (#1428): END OF TURN rows,
# battle3d's own TurnBoundary.forecast (or the running pass's list), never derived here. The bar's
# prediction runs on to where they leave a unit, in the same colour as a queued hit (dev, 2026-10-23:
# "Damage reads as damage, no matter the source"). Unset reads as no rows.
var end_of_turn_source: Callable

# The level's own viewing angle (CameraRig3D.home_yaw_degrees), injected beside them (#562): a readout
# held in place squares to it rather than to world yaw 0. Unset reads as 0, the world axes.
var home_yaw_source: Callable

# Whether a board cell's ground is WATER, injected by battle3d beside the sources above (#358's damp
# blot: a Wet unit standing in water leaves no patch on it). Unset reads as dry ground everywhere.
# The AUTHORED kind, frozen or not: deliberately not BoardContext.is_open_water, which wade_at asks through wets_in.
var water_at: Callable

# The weather's snow on the units (#1269), injected by battle3d off WeatherMirror like water_at: the
# colour a cap is drawn in, its alpha 1 while the weather caps units and 0 otherwise; and whether
# every standing unit's breath fogs. Unset is no snow. A look, not a state: nothing here reads a rule.
var snow_source: Callable     # () -> Color
var breath_source: Callable   # () -> bool

# The game's board, for the WATER BASIN's wading (#654): who is standing IN the water rather than on
# it is RulesService.wets_in's question, and that reads a BoardContext. Asked once per frame. Unset
# means nobody wades.
var board_source: Callable
var _frame_board: BoardContext
# How far below its stand height each unit is drawn right now, eased toward basin_drop + wade so a
# unit STEPS into the water rather than popping down. Keyed by instance id, dropped with the sprite.
var _basin_sink: Dictionary[int, float] = {}

# THE ENEMY-INTENT SPAN THAT LIVED HERE IS GONE (#1069). #710 slice 3 drew a second predicted span
# on a victim's bar for what the enemy was about to do, composed with the player's own plan; the
# readout it belonged to retired when the lines stopped answering about intent, so the channel went
# with it rather than being left as a source nobody feeds. The prediction channel is the player's
# plan alone again, which is what #313 built it for. `AIController.preview_turn` is still live and
# still tested -- what was deleted is the DRAWING, not the forecast.

# IS A FIGHT BEING PLAYED OUT RIGHT NOW, mirrored per frame from CameraController.playback_cinematic
# by the same poll that feeds the rig. A plain bool rather than a `*_source` Callable because the
# answer is one board-wide fact playback already publishes -- there is nothing to ask, only something
# to copy, which is the rig's idiom for the same channel.
#
# FALSE is the resting value and it must MEAN it: the field it mirrors is cleared on both edges of
# the camera claim, and battle3d copies it above its own early return, precisely so the end of a pass
# reaches this node. Mirroring `beat_profile` instead would not -- that one is held between passes on
# purpose, so it says CINEMATIC for ever after the first clash.
var cinematic_playback := false

# Units the battle zoom has HIDDEN because they stand between the lens and the action (#1132),
# keyed by instance id. Written by battle3d every frame (cinematic_playback's shape), and read as one
# more conjunct on the sprite's gate and one veto on the bar's -- never as a second writer of either.
var camera_hidden: Dictionary[int, bool] = {}

# Where an IMPACT is reported, injected by battle3d beside the three sources above (#520 diff 2b).
# A verb rather than a `*_source` noun because it PUSHES: this node is the only thing that observes
# the instant a blow lands (the HP poll below, and unit_died for a killing one), and the camera is
# the only thing that wants to know. Unset -- a bare Main.tscn launch, a headless fixture -- simply
# means nobody is watching, the same graceful absence the sources have.
#
# It reports a KIND rather than a number (#520 diff 2c): what this node observes is that a blow
# landed and how final it was, and how much that is WORTH -- a jolt amplitude, a freeze, both -- is
# the consumer's question. Handing over Pacing's shake numbers had this node knowing the camera's
# tuning table, which is one layer too many.
enum Impact { HIT, DOWN }
var report_impact: Callable

# Where the bottom of the shot IS, in world y -- wired by battle3d exactly as report_impact is,
# because only the host knows the rig (#602 round 4). A void death's burst is raised to this line
# so the cubes rise into the frame the camera is actually holding: the round-2 arithmetic re-derived
# the camera's stop from the body's own fall, and those are two different bases the moment the
# fight's stage sits higher than the void's lip -- on the pillar board, five and a half units of
# difference, and no slider setting could close it.
var frame_floor: Callable

# ...and whether a void death's burst is still in the air, for the camera to hold its shot on
# (#602 round 4): true from the burst until every cube has landed, read back through
# death_show_live(). The camera used to start its climb the frame the body was freed, racing the
# very show the hold at the bottom exists for -- and winning at every recover rate.
var _death_show := false

var units_root: Node2D

# The elevation store (#273); pushed in by battle3d beside units_root. A unit stands on the
# SURFACE, and this is what tells it where that is — null on a board with no heights wired, which
# BoardSpace.surface_point reads as flat.
var heights: BoardHeights

var _mirrored: Dictionary[int, UnitSprite3D] = {}
var _bars: Dictionary[int, UnitHealthBar] = {}   # #229; keyed like _mirrored, never by object ref
# How bright every sprite here is kept (#1758), UnitBrightness's answer for the board as it is drawn now,
# written each frame by battle3d. A host that never writes them leaves units to the board's own light.
var light_fill := 0.0
var colour_back := 1.0
var _ghosts: Array[UnitSprite3D] = []
var _camera_right := Vector3.ZERO   # last camera basis facing was judged against
# What each unit's HP was last frame (#314), keyed like _mirrored. Updated for EVERY live unit,
# BEFORE the readout's own visibility gate -- a baseline only refreshed while a readout is up goes
# stale the moment one hides, and the next time it appears the whole hidden loss reads as damage
# taken this frame and bursts.
var _last_hp: Dictionary[int, int] = {}
# A shove's FALL keeps its cubes standing until the body touches down (#480) -- the READOUT only, HP
# fell at the hit. Armed per blow off the outcome's fall_damage, held at the HP drop, freed on landing.
var _fall_armed: Dictionary[int, int] = {}
var _fall_held: Dictionary[int, int] = {}
var _was_falling: Dictionary[int, bool] = {}   # landing_falling last frame: its drop is the touchdown
var _debris: HealthBlockDebris
# Element-state fade levels per unit (#358), keyed like _mirrored: x = wet, y = chill, z = icicles,
# w = the damp blot underfoot, which dries on its own clock and so outlives the rest. A unit wearing
# nothing has no entry, and an entry leaves with its unit.
var _status: Dictionary[int, Vector4] = {}
# What the unit's own CONDITION shows, beside the states lying on it (#965), keyed and faded like
# _status, whose four lanes are all taken: x = Wounded, y = the spatter underfoot, which water takes
# away, z = Crisis (#1094). w is free for the next condition.
var _condition: Dictionary[int, Vector4] = {}
# The veins of every unit whose Crisis shows, and the generator that places them: its own, so a look
# never moves the global one.
var _veins: Dictionary[int, CrisisVeins] = {}
var _vein_dice := RandomNumberGenerator.new()
var _steady := false   # the player's no-flashing setting, asked once a frame
# The one clock every status mark runs on. Advanced by the SCALED delta, so a hitstop freezes it.
var _status_clock := 0.0
# Which unit each pooled ghost stands in for, by slot; 0 = none (a move-hover stand-in, or a spare).
var _ghost_units: Array[int] = []
# The snow cap every unit wears (#1269): ONE board-wide level, faded on the scaled clock like a
# state, and the colour it fades in (kept while it fades out, so it does not flash white).
var _cap_level := 0.0
var _cap_color := Color.WHITE
var _breathing := false
# Where the band on every unit's outline is this frame (#1758).
var _outline_band := StatusLook.NO_BAND
# What a worn state throws into the world around the unit (#358 slice 2). A child for the debris'
# reason: it is board-wide, and it is fed from this node's own per-frame pass.
var _status_world: StatusWorld
# Every downed body the ice holds (#1506), drawn frozen into it. A child for StatusWorld's reason.
var _frozen_in_ice: FrozenInIce


func _ready() -> void:
	UnitSprite3D.texels_per_unit = texels_per_unit
	# The knocked-off cubes live HERE rather than under a readout, because they must outlive the one
	# they fell off: a readout hides the instant the pointer moves or the plan settles.
	_debris = HealthBlockDebris.new()
	add_child(_debris)
	_status_world = StatusWorld.new()
	add_child(_status_world)
	_frozen_in_ice = FrozenInIce.new()
	add_child(_frozen_in_ice)


func _process(delta: float) -> void:
	_status_clock += delta
	if units_root != null:
		reconcile(delta)
	_refresh_facing_on_camera_turn()
	# The show ends when the last cube lands. Cleared here rather than inside death_show_live so a
	# read is a read -- and BEFORE any later burst could re-arm it, an ordinary hit's cubes cannot
	# hold the camera in a pit: only _on_unit_died sets the flag.
	if _death_show and _debris.live_count() == 0:
		_death_show = false


# Whether a void death's cubes are still flying (#602 round 4). The camera holds its dropped shot
# exactly as long as this is true -- see battle3d._death_show_depth, the one reader.
func death_show_live() -> bool:
	return _death_show


# Facing is judged against the LIVE camera, but _sync only re-judges a sprite that MOVED
# — so rotating the camera used to leave every standing unit mirrored the wrong way until
# it next walked. Free orbit (#176 4d) made that continuous instead of occasional. One
# viewport read per frame; per-sprite work only on the frames the camera actually turned.
func _refresh_facing_on_camera_turn() -> void:
	if not is_inside_tree():
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var right := camera.global_transform.basis.x
	if right.is_equal_approx(_camera_right):
		return
	_camera_right = right
	for sprite: UnitSprite3D in _mirrored.values():
		if sprite.last_step != Vector3.ZERO:
			sprite.flip_h = sprite.facing_flip_for(sprite.last_step)


# `delta` is the status fade step (#358); a bare call advances no fade and only re-pushes what is held.
func reconcile(delta := 0.0) -> void:
	_frame_board = board_source.call() if board_source.is_valid() else null
	# Asked ONCE per frame, not once per unit: it is a board-wide question, and calling it per unit
	# would re-derive every other unit's projected cell for each unit on the board.
	var hovered := _hovered_unit()
	var plan := _plan()   # board-wide for the same reason, and a dictionary read per unit after
	# ...and who the end-of-turn effect pass is about, asked once for the same reason (#534). Empty
	# whenever no pass is running, which is nearly always.
	var marked: Dictionary[int, bool] = _effect_subjects()
	# ...and what the end of the turn does to each unit (#1428), grouped once for the same reason.
	var turn_ends: Dictionary[int, Array] = _end_of_turn_rows()
	# The player's standing preference (#350, three-valued since #418), asked once for the same
	# reason: it cannot change mid-frame, and a static read per unit would be N reads answering one
	# question. WHICH units it names is per-unit and belongs to _sync_bar.
	var bars := PlayerSettings.choice_of(PlayerSettings.Setting.HEALTH_BARS) as PlayerSettings.HealthBars
	# THE ZOOM OVERRIDES THE PREFERENCE (dev, 2026-08-28): a clash you are being shown close up reads
	# every combatant's health, whatever the player set for the ordinary board. Found in play -- the
	# TARGET already wore one through `foretold`, so a zoomed fight read one-sided rather than bare.
	#
	# An override of WHICH MODE IS IN FORCE, deliberately, and not a fifth reason to be up: the gate
	# below stays four disjuncts and #357's icon row keeps riding it unchanged. A new disjunct would
	# have claimed the zoom is its own reason a bar is shown, which is a different and weaker thing --
	# what the dev asked for is that the setting stops applying for the duration.
	if cinematic_playback:
		bars = PlayerSettings.HealthBars.EVERY
	# The digits preference (#394), asked once for the same reason as `bars` above and passed the
	# same way -- a static read per unit would be N reads answering one question.
	var unhovered_numbers := PlayerSettings.is_on(PlayerSettings.Setting.UNHOVERED_BAR_NUMBERS)
	_steady = PlayerSettings.is_on(PlayerSettings.Setting.PHOTOSENSITIVITY)   # once, likewise (#1094)
	_outline_band = StatusLook.outline_band(_status_clock, _steady)
	_push_debris_knobs()
	_settle_snow(delta)
	var live: Dictionary[int, bool] = {}
	for child in units_root.get_children():
		var unit := child as Unit
		if unit == null or unit.is_queued_for_deletion():
			continue
		var id := unit.get_instance_id()
		live[id] = true
		if not _mirrored.has(id):
			var sprite := UnitSprite3D.for_unit_data(unit.unit_data)
			add_child(sprite)
			_mirrored[id] = sprite
			# Every way onto a board comes through here (load, deploy, spawn, rewind), so reading the
			# art now is what keeps a Crisis from ever hitching on it (#1094).
			CrisisVeins.prepare(sprite.standing_art(), sprite.walking_art())
		if not _bars.has(id):
			var bar := UnitHealthBar.new()
			add_child(bar)
			_bars[id] = bar
			# THE ONE SIGNAL THIS NODE LISTENS TO (#314), and the exception is structural rather
			# than a preference: die() emits and queue_free()s in the same frame, and the loop
			# above skips a unit already queued for deletion, so the poll NEVER observes HP at 0.
			# Noticing the unit vanish instead would fire on clear_board, which frees without
			# dying. Nothing else here needs a wire; this cannot be answered without one.
			# Guarded because a unit can now LEAVE units_root and come back without dying (#739's
			# undeploy/redeploy): the bar is freed on the way out and rebuilt on the way in, and
			# the bound callable compares equal, so an unguarded re-connect errors on every
			# re-placement. Death is still the one signal this node listens to (#480's blow is
			# handed in by the host -- see hold_falls).
			if not unit.unit_died.is_connected(_on_unit_died.bind(id)):
				unit.unit_died.connect(_on_unit_died.bind(id))
		_sync(unit, _mirrored[id], delta)
		# Before the bar, so the readout draws the hold on the very frame it starts and ends.
		var held_before := _settle_fall_hold(unit, id)
		var held: int = _fall_held.get(id, 0)
		var rows: Array[TileHitAction] = []
		rows.assign(turn_ends.get(id, []))
		_sync_bar(unit, _mirrored[id], _bars[id], unit == hovered, plan, marked.has(id), rows, bars,
				unhovered_numbers, held)
		_settle_health_change(unit, id, _bars[id], held_before)
		_sync_status(unit, id, _mirrored[id], delta)
	for id: int in _mirrored.keys():
		if not live.has(id):
			_mirrored[id].queue_free()
			_mirrored.erase(id)
			_last_hp.erase(id)
			_fall_armed.erase(id)
			_fall_held.erase(id)
			_basin_sink.erase(id)
			_was_falling.erase(id)
			_status.erase(id)
			_condition.erase(id)
			_veins.erase(id)
			if _bars.has(id):
				_bars[id].queue_free()
				_bars.erase(id)
	_sync_ghost_status()
	_status_world.advance(delta, _status_clock, heights)
	_frozen_in_ice.advance(_fade_step(StatusLook.in_ice_grow_time, delta))


# --- Element states (#358) ------------------------------------------------------------

# Every live unit, every frame, before any visibility question: a level that only moved while its
# sprite was up would pop to full the moment a ghost stood in for it.
func _sync_status(unit: Unit, id: int, sprite: UnitSprite3D, delta: float) -> void:
	var level: Vector4 = _status.get(id, Vector4.ZERO)
	# A body frozen in the ice (#1506) wears the chill and none of the wet, and throws nothing into the
	# world: the ice seals it.
	var in_ice := sprite.is_in_ice()
	var wet := 1.0 if unit.element_states.has(Elemental.State.WET) and not in_ice else 0.0
	var chill := 1.0 if unit.element_states.has(Elemental.State.CHILLED) or in_ice else 0.0
	level.x = move_toward(level.x, wet, _fade_step(StatusLook.status_fade_time, delta))
	level.y = move_toward(level.y, chill, _fade_step(StatusLook.status_fade_time, delta))
	level.z = move_toward(level.z, chill, _fade_step(StatusLook.icicle_grow_time, delta))
	# The cell under whichever sprite stands for the unit -- the ghost's while one stands in.
	var cell: Vector2i = unit.get_projected_destination() if unit.visuals.projected else cell_under(unit)
	if wet > 0.0 or level.w > 0.0:
		var damp: float = wet if not _is_water(cell) else 0.0
		var spreads := damp > level.w
		level.w = move_toward(level.w, damp, _fade_step(
				StatusLook.wet_blot_spread_time if spreads else StatusLook.wet_blot_dry_time, delta))
	if level == Vector4.ZERO:
		_status.erase(id)
	else:
		_status[id] = level
	var condition: Vector4 = _condition.get(id, Vector4.ZERO)
	# Only a STANDING unit bleeds, so a body on the ground, drowning or in the ice never does.
	var wounded := 1.0 if unit.wears_wounded() else 0.0
	condition.x = move_toward(condition.x, wounded, _fade_step(StatusLook.status_fade_time, delta))
	condition.y = move_toward(condition.y, wounded if not _is_water(cell) else 0.0,
			_fade_step(StatusLook.status_fade_time, delta))
	condition.z = _settle_crisis(unit, id, condition.z, delta)
	if condition == Vector4.ZERO:
		_condition.erase(id)
	else:
		_condition[id] = condition
	# A blizzard fogs every standing unit's breath (#1269); a body on the ground does not breathe it.
	var breath := 1.0 if _breathing and not unit.awaits_rescue() else 0.0
	if in_ice:
		_frozen_in_ice.hold(id, sprite, status_seed(id))
	elif level != Vector4.ZERO or condition != Vector4.ZERO or breath > 0.0:
		var standing := _standing_sprite(unit, id, sprite)
		if standing != null:
			_status_world.wear(id, standing, cell, level, status_seed(id), breath, condition)
	sprite.show_status(level.x, level.y, level.z, _status_clock, status_seed(id), condition.x,
			condition.z, _veins.get(id))
	sprite.show_cap(_cap_level, _cap_color)
	sprite.show_outline(StatusLook.outline_strength, _outline_band)
	sprite.show_light(light_fill, colour_back)


# How much of its Crisis a unit shows (#1094). The veins are placed as it ENTERS one and kept until it
# ends, so nothing on the board moves them in between. A body waiting for rescue shows none, and wears
# the same ones again if it is brought back.
func _settle_crisis(unit: Unit, id: int, level: float, delta: float) -> float:
	var shown := unit.in_crisis and not unit.awaits_rescue()
	if shown:
		if not _veins.has(id):
			_veins[id] = CrisisVeins.new(_mirrored[id].standing_art(), _vein_dice.randi())
		var order := unit.affinity_order()
		_veins[id].element = order[0] if not order.is_empty() else Elemental.Element.NONE
	if _veins.has(id):
		_veins[id].steady = _steady
	level = move_toward(level, 1.0 if shown else 0.0, _fade_step(StatusLook.status_fade_time, delta))
	if level == 0.0 and not unit.in_crisis:
		_veins.erase(id)
	return level


# The board's snow, once per frame: the cap fades toward whether the weather caps units, and breath
# follows the weather at once (a puff is already its own fade).
func _settle_snow(delta: float) -> void:
	var snow: Color = snow_source.call() if snow_source.is_valid() else Color(1.0, 1.0, 1.0, 0.0)
	if snow.a > 0.0:
		_cap_color = Color(snow.r, snow.g, snow.b, 1.0)
	_cap_level = move_toward(_cap_level, 1.0 if snow.a > 0.0 else 0.0, _fade_step(StatusLook.status_fade_time, delta))
	_breathing = breath_source.is_valid() and bool(breath_source.call())


# How much snow every unit wears right now (#1269), 0..1.
func cap_level() -> float:
	return _cap_level


func _is_water(cell: Vector2i) -> bool:
	return water_at.is_valid() and bool(water_at.call(cell))


# The sprite that STANDS for a unit (#358's ghost ruling, the fork _bar_anchor makes): the real one,
# or the ghost that replaced it -- the LAST one tagged with the unit, since a shove's landing ghost
# follows its move ghost and is where the plan leaves it. Null while neither is up.
func _standing_sprite(unit: Unit, id: int, sprite: UnitSprite3D) -> UnitSprite3D:
	if camera_hidden.has(id):
		return null   # hidden by the battle zoom (#1132): nothing drips off a body nobody can see
	if not unit.visuals.projected:
		return sprite
	var standing: UnitSprite3D = null
	for i in mini(_ghosts.size(), _ghost_units.size()):
		if _ghost_units[i] == id and _ghosts[i].visible:
			standing = _ghosts[i]
	return standing


# Each ghost wears its unit's levels. Outside OverlayMirror's `_last_ghosts` gate on purpose: that
# gate stops a REBUILD, and the levels move every frame of a fade whether or not the ghosts do.
func _sync_ghost_status() -> void:
	for i in _ghosts.size():
		var ghost: UnitSprite3D = _ghosts[i]
		var id: int = _ghost_units[i] if i < _ghost_units.size() else 0
		var level: Vector4 = _status.get(id, Vector4.ZERO) if ghost.visible else Vector4.ZERO
		var condition: Vector4 = _condition.get(id, Vector4.ZERO) if ghost.visible else Vector4.ZERO
		ghost.show_status(level.x, level.y, level.z, _status_clock, status_seed(id), condition.x,
				condition.z, _veins.get(id))
		# A ghost stands in for its unit, so it wears the snow; a move-hover stand-in (id 0) stays plain.
		ghost.show_cap(_cap_level if ghost.visible and id != 0 else 0.0, _cap_color)
		ghost.show_outline(StatusLook.outline_strength, _outline_band)
		ghost.show_light(light_fill, colour_back)


# Zero means INSTANT, never a division.
static func _fade_step(seconds: float, delta: float) -> float:
	return INF if seconds <= 0.0 else delta / seconds


# A per-unit phase, so two sprites of the same art do not twinkle in lockstep. Presentation only and
# never replayed: a third seed policy beside #656's per-cell and per-occurrence ones.
static func status_seed(id: int) -> float:
	return float(hash(id) % 997) / 997.0


# How much of each state a unit is wearing right now (#358): x = wet, y = chill, z = icicles, w = the
# damp blot.
func status_level(unit: Unit) -> Vector4:
	return _status.get(unit.get_instance_id(), Vector4.ZERO)


# How much of its own condition a unit is showing right now (#965): x = Wounded, y = the spatter,
# z = Crisis (#1094).
func condition_level(unit: Unit) -> Vector4:
	return _condition.get(unit.get_instance_id(), Vector4.ZERO)


# The veins a unit in Crisis wears (#1094), or null while none show.
func veins_of(unit: Unit) -> CrisisVeins:
	return _veins.get(unit.get_instance_id())


# Which unit a pooled ghost stands in for (#358), or 0 for none.
func ghost_unit_id(ghost: UnitSprite3D) -> int:
	var slot := _ghosts.find(ghost)
	return _ghost_units[slot] if slot >= 0 and slot < _ghost_units.size() else 0


func ghosts() -> Array[UnitSprite3D]:
	return _ghosts


func status_world() -> StatusWorld:
	return _status_world


func frozen_in_ice() -> FrozenInIce:
	return _frozen_in_ice


# The world half's emitters follow the board like every other effect's (battle3d._cover_effects).
func cover_status(board: AABB) -> void:
	_status_world.cover(board)


func mirrored_count() -> int:
	return _mirrored.size()


func sprite_for(unit: Unit) -> UnitSprite3D:
	return _mirrored.get(unit.get_instance_id())


# A unit as the shot clearance sees it (#1132), or null before it has a sprite. Off the DRAWN sprite,
# lunge and tear-out included, because the question is what stands in the frame; the width is that
# sprite's own ink and the height its own art top, so a tall unit blocks more than a short one.
#
# ...and its health readout while one is up (round 4): the battle zoom puts one on every unit, and
# from its pitch the readout, not the head, is what hides the fighter behind. Placed where the bar
# IS and sized by the bar itself, never re-derived from hud_lift. A square column, because the bar
# turns to face the camera and the clearance asks from every candidate angle.
func body_of(unit: Unit) -> ShotClearance.Body:
	var sprite := sprite_for(unit)
	if sprite == null:
		return null
	var body := ShotClearance.Body.new()
	body.unit_id = unit.get_instance_id()
	body.feet = sprite.global_position
	body.cell = cell_under(unit)
	var ink: Rect2i = MapSpriteInk.ink_of(sprite.texture) if sprite.texture != null \
			else MapSpriteInk.INK_RECT
	body.half_width = float(ink.size.x) * 0.5 / UnitSprite3D.texels_per_unit
	body.height = sprite.art_top_height()
	body.heights.append(UnitSprite3D.body_middle())
	body.heights.append(body.height * ShotClearance.HEAD_SAMPLE)
	var bar := bar_for(unit)
	if bar != null and bar.visible:
		var half := bar.half_extents()
		var at := bar.global_position
		body.hud = AABB(at - Vector3(half.x, half.y, half.x),
				Vector3(half.x * 2.0, half.y + bar.top_extent(), half.x * 2.0))
	return body


# Every health readout up now. The gas's shimmer passes over them, so a number is never bent (#1460).
func shown_bars() -> Array[UnitHealthBar]:
	return _bars.values().filter(func(bar: UnitHealthBar) -> bool: return bar.visible)


func bar_for(unit: Unit) -> UnitHealthBar:
	return _bars.get(unit.get_instance_id())


# How high above the ground it stands on this unit's head reaches right now (#1070): the top of its
# art, or the top of its health readout while one is up. The crown stands on this (OverlayMirror), so
# a readout that wraps a row or grows a status row lifts the crown instead of running through it --
# the dev's ruling was that the crown sits just over the head and LIFTS while a readout shows.
#
# Read off what this node drew THIS frame, which is only true because it runs before OverlayMirror
# (Battle3D.tscn order). No sprite means nothing is drawn there, so nothing to clear.
func head_height(unit: Unit) -> float:
	var sprite := sprite_for(unit)
	if sprite == null:
		return 0.0
	var top := sprite.art_top_height()
	var bar := bar_for(unit)
	if bar != null and bar.visible:
		top += hud_lift + bar.top_extent()
	# A wading unit's head is lower than its cell's drawn surface plus its art (#654); the surface half
	# of the sink is already in the crown's anchor, so only the wade comes off here.
	var wading := maxf(0.0, float(_basin_sink.get(unit.get_instance_id(), 0.0))
			- BoardSpace.basin_drop(cell_under(unit)))
	return top - wading


# --- The Squad Up count (#1070) -------------------------------------------------------------------
# "1/3" beside the leader's crown while Squad Up is picking. What it SAYS and when it fades are
# OverlayManager's (both views read one store); where the crown is, OverlayMirror's. This node only
# draws the number, in the HP digits' own size, outline and colour -- #322's rule that no number on
# the board is smaller than those -- so it adds no knob of its own.
#
# Moved sideways in WORLD space along the view, never through Label3D.offset: offsetting a Label3D
# moves its glyphs and its outline by different amounts (UnitHealthBar.make_label's note, 2026-08-15).
var _squad_count: Label3D
var _squad_count_anchor := Vector3.ZERO


# `anchor` is the crown's centre, `side` how far right of it the number's left edge starts.
func set_squad_count(anchor: Vector3, side: float, text: String, alpha: float) -> void:
	if _squad_count == null:
		_squad_count = UnitHealthBar.make_label(BoardOverlays.UNIT_HUD_RENDER_PRIORITY + 6)
		_squad_count.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y   # the crown's own billboard
		add_child(_squad_count)
	_squad_count_anchor = anchor
	_squad_count.text = text
	_squad_count.pixel_size = maxf(number_height_cells, 0.001) / float(UnitHealthBar.FONT_RESOLUTION)
	_squad_count.outline_size = roundi(number_outline_size)
	_squad_count.modulate = Color(number_color, number_color.a * alpha)
	_squad_count.outline_modulate = Color(UnitHealthBar.OUTLINE_COLOR, alpha)
	var half_text: float = _squad_count.get_aabb().size.x * 0.5
	_squad_count.position = anchor + _view_right() * (side + half_text)
	_squad_count.visible = true


func clear_squad_count() -> void:
	if _squad_count != null:
		_squad_count.visible = false


# The view plane's horizontal axis, which is what BILLBOARD_FIXED_Y lines the crown up with.
func _view_right() -> Vector3:
	if is_inside_tree():
		var camera := get_viewport().get_camera_3d()
		if camera != null:
			var right := camera.global_transform.basis.x
			right.y = 0.0
			if right.length_squared() > 0.000001:
				return right.normalized()
	return Vector3.RIGHT


# The count's rendered facts, read off the label like UnitHealthBar's.
func squad_count_shown() -> bool:
	return _squad_count != null and _squad_count.visible


func squad_count_text() -> String:
	return _squad_count.text if _squad_count != null else ""


func squad_count_anchor() -> Vector3:
	return _squad_count_anchor


func squad_count_position() -> Vector3:
	return _squad_count.position if _squad_count != null else Vector3.ZERO


# The cubes currently in the air (#314). Board-wide rather than per unit, and deliberately so: a
# thrown cube has left the readout it came from and does not belong to a unit any more.
func debris() -> HealthBlockDebris:
	return _debris


# Planning ghosts (#222): the 2D projected/knockback stand-ins, mirrored as pooled
# UnitSprite3Ds. One entry per ghost: {"pos": Vector3, "texture": Texture2D,
# "modulate": Color} — texture and tint arrive by copy, the 2D stays the authority.
# Wholesale replace, same pool contract as BoardOverlays (extras hidden, not freed).
func set_ghosts(ghosts: Array[Dictionary]) -> void:
	while _ghosts.size() < ghosts.size():
		var ghost := UnitSprite3D.new()
		ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # a translucent stand-in casts no shadow
		# ...and it sorts by PRIORITY, not by depth (#317). OPAQUE_PREPASS writes depth only where
		# alpha clears the prepass threshold, and a ghost's tint is 0.75 — so a ghost wrote none,
		# and what holds markup behind a REAL sprite is that depth, never UNIT_RENDER_PRIORITY.
		ghost.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
		add_child(ghost)
		_ghosts.append(ghost)
	# Which unit each slot stands in for (#358), rebuilt wholesale with the pool so a hidden spare
	# can never keep a stale one.
	_ghost_units.resize(_ghosts.size())
	for i in _ghosts.size():
		var ghost: UnitSprite3D = _ghosts[i]
		var stands_for: int = ghosts[i].get("unit_id", 0) if i < ghosts.size() else 0
		_ghost_units[i] = stands_for
		if i < ghosts.size():
			ghost.visible = true
			ghost.position = ghosts[i]["pos"]
			# Through the state door, never past it: a ghost has no unit, so a texture written
			# around `_apply_state_texture` is one that door will answer null for (#747).
			ghost.show_still(ghosts[i]["texture"])
			ghost.set_tint(ghosts[i]["modulate"])
		else:
			ghost.visible = false


func ghost_count() -> int:
	var visible_count := 0
	for ghost in _ghosts:
		if ghost.visible:
			visible_count += 1
	return visible_count


# --- where a unit stands, and how far it has fallen (#602) --------------------------------------
#
# EXTRACTED from _sync unchanged, because the CAMERA asks the same question and a second spelling of
# it is exactly the disagreement #472 was filed for. Static and pure, so a case can pin the rule
# with no scene at all; the two readers are the sprite placement below and battle3d._mirror_camera.

# The cell a unit's PIXELS sit over, not unit.movement.cell: mid-walk the pixel position is between
# cells, and reading the destination would pop the sprite to the new level before it arrives.
# Derived from the same pixels that place X and Z, so it steps up as the sprite crosses the edge.
static func cell_under(unit: Unit) -> Vector2i:
	var at := board_xz(unit)
	return Vector2i(floori(at.x), floori(at.y))


# Where a unit's PIXELS are, in cells (x, z) -- the one conversion that places the sprite's X and Z,
# and that a tether riding a shoved body to the ledge reads too (#1104), so the two cannot part.
static func board_xz(unit: Unit) -> Vector2:
	return unit.position / PIXELS_PER_CELL


# Where the unit is STANDING in world Y -- the surface under those pixels, unless one of the three
# vertical animations owns the height outright.
#
# The airborne shove (#259 rework; the fall became a BEAT of the slide in #472). While sliding,
# height is SLAVED to the horizontal motion, never rate-limited -- the slide runs many cells a
# second, so an eased height cannot track a ramp and reads as floating (measured, dev report).
# Airborne holds the launch height; ground contact follows the surface plane directly under the
# sprite (surface_height_at -- ramp-aware and continuous, so a tumble STICKS to the slope).
#
# There is no ramp/flat LANDING fork here any more, and its absence is the #472 fix. This used
# to begin ground contact on any ramp landing, on the theory that a ramp's high edge meets the
# flight level -- true only at a drop of ONE down a matching slope, which is the sole case the
# resolver calls a slide-on. Every other ramp landing therefore snapped by the difference, in
# one frame, halfway through the final flight segment. MovementComponent now ends the flight at
# the edge and FALLS there, so by the time `airborne` goes false the sprite is already on the
# surface and there is nothing left to reconcile.
#
# Both falls are checked BEFORE the slide: each owns the height outright while it runs, and the
# slide branch below would otherwise haul the sprite back to the lip it is dropping past.
static func stand_height(unit: Unit, heights: BoardHeights) -> float:
	var over := cell_under(unit)
	var stand_y := BoardSpace.surface_point(over, heights).y
	if unit.movement.plummeting:
		stand_y -= unit.movement.plummet_depth * BoardSpace.CELL_SIZE
	elif unit.movement.landing_falling:
		stand_y = unit.movement.landing_fall_top \
				- unit.movement.landing_fall_depth * BoardSpace.CELL_SIZE
	elif unit.movement.sliding:
		var m := unit.movement
		if m.airborne:
			stand_y = BoardSpace.surface_point(m.slide_origin, heights).y
		else:
			var at := board_xz(unit)
			stand_y = BoardSpace.surface_height_at(over, at.x, at.y, heights)
	return stand_y


# ...and the SAME fact read from the other end (#602): how far below the surface it would otherwise
# stand on the unit has got. Positive while it falls, zero standing, and NEGATIVE while a shove
# holds it in the air over a hole -- the third animation above, and that sign is why the camera
# floors this rather than the floor living here. A subtraction rather than a fourth branch, so the
# two answers cannot drift: there is one arithmetic and this is its complement.
static func fall_depth(unit: Unit, heights: BoardHeights) -> float:
	return BoardSpace.surface_point(cell_under(unit), heights).y - stand_height(unit, heights)


# How much further a unit standing IN water sinks (#654), so the opaque surface hides its legs.
# RulesService.wets_in is the one answer to "in the water, not on it": shallow and deep alike, a
# body in deep water too, and never a Waterwalker or anyone standing on FROZEN water. Zero with no
# board_source, because no board is built then.
func wade_at(unit: Unit, cell: Vector2i) -> float:
	if _frame_board == null or unit == null:
		return 0.0
	return BoardSpace.WATER_WADE_DEPTH if RulesService.wets_in(cell, unit.state, _frame_board) else 0.0


# The sink a unit is drawn with, eased over WATER_STEP_TIME on the SCALED delta so a hitstop freezes
# it with everything else. A unit seen for the first time takes its target outright: it was placed,
# it did not step.
func _eased_sink(unit: Unit, cell: Vector2i, delta: float) -> float:
	var id := unit.get_instance_id()
	var target := BoardSpace.basin_drop(cell) + wade_at(unit, cell)
	if not _basin_sink.has(id) or BoardSpace.WATER_STEP_TIME <= 0.0:
		_basin_sink[id] = target
		return target
	var now: float = _basin_sink[id]
	var span := maxf(BoardSpace.basin_depth() + BoardSpace.WATER_WADE_DEPTH, absf(now - target))
	now = move_toward(now, target, delta * span / BoardSpace.WATER_STEP_TIME)
	_basin_sink[id] = now
	return now


func _sync(unit: Unit, sprite: UnitSprite3D, delta := 0.0) -> void:
	# The BOARD point, which is what every derivation below reads — never the written position,
	# which since #321 also carries the effect offset.
	var previous := sprite.position - sprite.art_offset
	var over := cell_under(unit)
	var stand_y := stand_height(unit, heights)
	var at := board_xz(unit)
	var stand := Vector3(at.x, stand_y, at.y)
	# Half a ROW down, not half a cell (#427 slice 2): the standing point sits exactly on a row
	# boundary, and the cell wanted is the one BELOW it — dropping a whole row would name the one
	# under that.
	#
	# Taken BEFORE the tear-out offset (#521): a sprite's CELL is a board fact, and the diorama is
	# the same board somewhere else. Reading it off the displaced point would name a cell in the sky.
	sprite.cell = BoardSpace.cell_of(stand - Vector3(0.0, BoardSpace.ROW_HEIGHT * 0.5, 0.0))
	# ...and the sprite goes wherever the ground it is standing on went. The horizontal half comes
	# from PIXELS above rather than from BoardSpace, which is why the offset is added to the whole
	# placement here instead of hiding inside surface_point.
	stand += BoardSpace.staged_offset(over)
	# ...and down into the water, into the basin (#654). Here and never inside
	# stand_height, which also feeds fall_depth and the camera: a recess is not a fall (dev ruling).
	stand.y -= _eased_sink(unit, over, delta)
	# The attack lunge and the invalid-order shake (#321) tween $MapSprite's LOCAL position, which
	# unit.position never sees — the one fact UnitVisuals expresses that the reads above cannot
	# reach. Mapped through the same metric and the same axes as the stand point: a 2D y is board
	# DEPTH, never height. Added last, so a lunge is not a step and does not change the cell.
	var art := unit.visuals.animation_offset() / PIXELS_PER_CELL
	sprite.art_offset = Vector3(art.x, 0.0, art.y)
	sprite.position = stand + sprite.art_offset

	var downed := unit.awaits_rescue()   # a drowning body lies as a downed one does, for now (#1657)
	if downed != sprite.is_downed():
		sprite.set_downed(downed)
	if not downed:
		sprite.set_walking_visual(unit.movement.moving)
	# The ice closing over a body (#1506): asked of the cell its pixels sit over, as the wade is.
	sprite.set_in_ice(downed and _frame_board != null
			and RulesService.held_by_ice(over, unit.state, _frame_board))

	# Hidden ONLY when a planning ghost stands in (#232). Asking visuals.projected rather
	# than copying $MapSprite.visible: that flag has a second writer, _show_downed_sprite,
	# which hides it to swap in the separate downed art — so the copy hid every downed unit
	# one line after set_downed above had correctly mirrored it. Never is_visible_in_tree
	# either: 3D hosting hides the whole board subtree, which must not read as every unit
	# hidden.
	# ...or while the battle zoom has it out of the way (#1132).
	sprite.visible = not unit.visuals.projected and not camera_hidden.has(unit.get_instance_id())
	# The PRODUCT, because 2D modulate multiplies down the tree and the faction tint lives
	# on the Unit node while the effects (pulse, highlight, flash) live on its sprite. The
	# child alone is what left enemies un-reddened in 3D.
	sprite.set_tint(unit.modulate * unit.visuals.sprite.modulate)

	var step := stand - previous
	# A SHOVED unit keeps the facing it had when it was hit (dev, #259 rework) -- being moved is
	# not moving, so the slide neither flips the sprite nor pollutes its facing memory.
	if not unit.movement.sliding and Vector2(step.x, step.z).length_squared() > 0.000001:
		sprite.last_step = step
		sprite.flip_h = sprite.facing_flip_for(step)


# --- The hover health readout (#229) -------------------------------------------------

# Whichever unit the pointer is over, straight off HoverPresenter's own derivation. Unset on a
# host that never injects it (a bare Main.tscn launch, or a headless fixture), which reads as
# "nothing hovered" — so the readout is simply absent rather than wrong.
func _hovered_unit() -> Unit:
	if not hovered_unit_source.is_valid():
		return null
	return hovered_unit_source.call() as Unit


func _plan() -> ResolvedPlan:
	if not plan_source.is_valid():
		return null
	return plan_source.call() as ResolvedPlan


# The instance ids the running effect pass is about, empty when none is (#534). Typed local rather
# than a cast, because a typed Dictionary is not a cast target.
func _effect_subjects() -> Dictionary[int, bool]:
	if not effect_subjects_source.is_valid():
		return {}
	var subjects: Dictionary[int, bool] = effect_subjects_source.call()
	return subjects


# Each unit's END OF TURN rows, keyed like _bars (#1428), in the order the source lists them -- which
# is the order end_of_turn threads them, so a unit's last row carries the rest. Grouping, not deriving.
func _end_of_turn_rows() -> Dictionary[int, Array]:
	var by_unit: Dictionary[int, Array] = {}
	if not end_of_turn_source.is_valid():
		return by_unit
	var hits: Array[TileHitAction] = end_of_turn_source.call()
	for hit in hits:
		if hit.actor == null or not is_instance_valid(hit.actor):
			continue
		var id := hit.actor.get_instance_id()
		if not by_unit.has(id):
			by_unit[id] = []
		by_unit[id].append(hit)
	return by_unit


# What the plan leaves this unit at, ALREADY CLAMPED for display — the raw threaded number goes
# negative on a fatal hit, and LethalityRules.displayed_hp is the one answer to what a preview shows
# for it, shared with the queue panel's own "before -> after" (#313). Drawn ONLY; the clamp flattens
# a felled unit's prediction onto the HP it already has, so it can never be asked who gets a bar
# (#354) — that question goes to the hypo, which still knows the difference.
func _predicted_hp(unit: Unit, plan: ResolvedPlan) -> int:
	return LethalityRules.displayed_hp(PlanResolver.projected_hp(unit, plan.hypo),
			PlanResolver.projected_lifecycle(unit, plan.hypo))


# The max HP the plan leaves this unit with (#1480 stage 5): its body as the pass's copy has it, so a
# strip the pass makes shows as the sockets it takes. -1 with no plan (an end-of-turn row alone).
func _planned_max_hp(unit: Unit, plan: ResolvedPlan) -> int:
	return PlanResolver.state_of(unit, plan.hypo).get_max_hp() if plan != null else -1


func _sync_bar(unit: Unit, sprite: UnitSprite3D, bar: UnitHealthBar, hovered: bool,
		plan: ResolvedPlan, marked: bool, turn_end: Array[TileHitAction],
		bars: PlayerSettings.HealthBars, unhovered_numbers: bool, held: int) -> void:
	# Two reasons to be up (#313), and the SECOND is the whole ticket: a readout stays over a unit
	# because a plan is about to happen to it. That reaches everyone the plan touches, enemies your
	# own attack will hit included, and nobody it doesn't.
	#
	# WHO is a question about the plan and is asked of the plan (#354). It used to be "predicted
	# differs from current", which made membership a function of LIVE HP — so every bar switched
	# itself off at the instant its own hit landed, mid-pass, one at a time.
	#
	# The END OF TURN is the same reason, one moment later (#1428): a row that will take this unit's
	# HP when its side's turn ends foretells it as surely as a queued hit does -- asked of the rows,
	# never of live HP, for #354's reason. A soak alone moves no number and raises nothing.
	var turn_hp := TileHitAction.shown_hp_after(turn_end)
	var foretold := (plan != null and PlanResolver.plan_changes(unit, plan.hypo)) or turn_hp >= 0
	# THE gate: FOUR reasons now, ONE expression (#350). #357's state-icon row rides it structurally —
	# the icons hang off the bar — so a second visibility rule anywhere in this file is the bug.
	#
	# `marked` is the second reason again, from the other direction (#534): the end-of-turn effect
	# pass is also a thing about to happen to a unit, but it has no plan to be read out of. Without
	# it the pass panned to a unit, damaged it, and showed nothing at all for anyone who had not
	# turned the health-bar preference up — _settle_health_change skips a hidden bar, so even the
	# cubes stayed put.
	#
	# The preference is THREE-valued since #418 and still ONE term: which units it names is the only
	# per-unit part, and DAMAGED is HP alone (dev call). A BODY joins it outright since #1002 — the
	# ruling's own reason was that a body clings at 1 HP and so qualifies already, and a healed one
	# can sit at full while still being the thing #322's glyph exists to show.
	var damaged_or_down := unit.awaits_rescue() or unit.get_current_hp() < unit.get_max_hp()
	var preferred := bars == PlayerSettings.HealthBars.EVERY \
			or (bars == PlayerSettings.HealthBars.DAMAGED and damaged_or_down)
	# FOUR reasons again (#1069). #710 slice 3 added a fifth -- the enemy intends to hit this unit --
	# and it went with the intent readout it belonged to; a reach line answers who could reach a
	# cell, which is not a claim about any particular unit's HP and so has nothing to put on a bar.
	# ...and one VETO (#1132): a unit the battle zoom hid takes its readout with it. Not a fifth reason
	# -- it can only take a bar down -- and on the gate rather than beside it, so the cube bursts and
	# the crown height that read bar.visible follow without being told.
	var shown := (hovered or foretold or marked or preferred) \
			and not camera_hidden.has(unit.get_instance_id())
	bar.set_shown(shown)
	if not shown:
		return
	bar.set_style(hp_block_texels, hp_block_border_texels, hp_blocks_per_row,
			hp_block_recess_texels, bar_fill_color,
			bar_missing_color, number_height_cells, number_outline_size, number_color,
			number_gap, number_shows_max)
	bar.set_prediction_style(bar_doomed_color, bar_heal_color, alarm_peak_color, bar_lost_color)
	bar.set_cube_style(hp_block_recess_shrink, hp_block_recess_shade, hp_block_top_shade)
	bar.set_pop(block_pop_time, hp_pop_lift_texels, hp_pop_stagger)
	# The held fall still stands (#480): those cubes have not been knocked out yet.
	bar.set_hp(unit.get_current_hp() + held, unit.get_max_hp())
	bar.set_number_shown(hovered or unhovered_numbers)
	# #357: what this unit IS, in the channel #346 freed. Below the early return above, so the row
	# rides THE gate rather than growing one — and the art comes from StateIcons, which stays the
	# one answer to which icon means which state for all three surfaces that draw them.
	#
	# #322 appends the DOWNED glyph to that same row, in the same order the hover card puts it —
	# element states first, lifecycle after — because the HP the bar draws cannot tell a body from a
	# unit clinging on at 1. The GLYPH and the COUNT are TWO claims since #1002 — a stabilised body
	# is DOWNED with no clock, and one gate for both hid it entirely. Lifecycle drives the glyph;
	# the count keeps the hover card's own `> 0`, since the clock emits 0 in the instant before the
	# body is lost.
	var downed := unit.awaits_rescue()   # the water's countdown too, whichever kills first (#1779)
	var downed_turns: int = unit.rescue_turns() if downed else -1
	var row: Array[Texture2D] = StateIcons.textures_for(_states_shown(unit))
	if downed:
		row.append(StateIcons.DOWNED)
	elif unit.wears_wounded():
		row.append(StateIcons.WOUNDED)   # on #322's licence: the sprite already bleeds (#965)
	if downed_turns <= 0:
		downed_turns = -1
	bar.set_state_icons(row, state_icon_texels, state_icon_gap_texels, state_icon_spacing_texels)
	bar.set_downed_turns(downed_turns, downed_count_gap_texels)
	# ONE forecast again (#1069): what YOUR plan does to this unit. #710 slice 3 composed a second
	# span here for what the enemy intended -- the channel's first and only case of two writers --
	# and it retired with the readout that fed it.
	#
	# ...run on to the END OF TURN (#1428), still one span: the rows are threaded from where the plan
	# leaves the unit, so their last number already carries the plan's hits, and a unit with rows is
	# drawn to that number instead. The alarm is either moment's rung.
	if foretold:
		var predicted := turn_hp if turn_hp >= 0 else _predicted_hp(unit, plan)
		var fells := (plan != null and PlanResolver.plan_fells(unit, plan.hypo)) \
				or TileHitAction.names_a_rung(turn_end)
		bar.set_prediction(predicted, fells, _planned_max_hp(unit, plan))
	else:
		bar.clear_prediction()
	bar.position = _bar_anchor(unit, sprite)
	# The readout turns as ONE object rather than five that each billboard themselves — see
	# UnitHealthBar.face(). One camera read for the whole frame; the rotation is per SHOWN bar, which
	# is the hovered one plus whoever the plan is about to change.
	if is_inside_tree():
		var camera := get_viewport().get_camera_3d()
		if camera != null:
			bar.face(camera.global_transform.basis, hp_grid_faces_camera,
					float(home_yaw_source.call()) if home_yaw_source.is_valid() else 0.0)


# The readout rides whatever is ON SCREEN. That is the same fork _sync makes when it hides a
# sprite behind a planning ghost, asked again rather than re-decided: hovering resolves at the
# PROJECTED cell (game.unit_at_pointer), so a unit with a queued move is picked while its own
# sprite is hidden — and a bar parented to that sprite would vanish exactly when a hovered unit
# most needs one. Reading the projected cell also covers the knockback ghost, whose 2D preview
# sprites carry no unit identity to hang anything off.
# What the row says the unit IS: the states it holds, then any it holds only while it stands where it
# does (smoke, #1335) -- stored nowhere, so asked of the frame's board at the unit's own cell.
func _states_shown(unit: Unit) -> Array[Elemental.State]:
	return GasRules.states_of(unit, _frame_board)


func _bar_anchor(unit: Unit, sprite: UnitSprite3D) -> Vector3:
	# Measured, not assumed: hud_lift is clearance above the ART's topmost opaque pixel, so units
	# whose sprites carry different amounts of transparent padding still wear the readout at the
	# same apparent height. Anchoring it a fixed distance off the FEET is what left it looking too
	# high twice over (dev, 2026-08-15), because the head is not one cell up — #279's lamp float
	# was this same padding.
	var lift := Vector3(0.0, sprite.art_top_height() + hud_lift, 0.0)
	if not unit.visuals.projected:
		return sprite.position + lift
	# The ghost's cell, so the readout rides the diorama with the ground it is over (#521). The
	# branch above needs no offset: sprite.position already carries it.
	var ghost_cell := unit.get_projected_destination()
	var sink := Vector3(0.0, BoardSpace.basin_drop(ghost_cell) + wade_at(unit, ghost_cell), 0.0)
	return BoardSpace.surface_point(ghost_cell, heights) + BoardSpace.staged_offset(ghost_cell) + lift - sink


# HP moving, and what the readout does about it (#314). The BASELINE is written before anything
# else, hidden readouts included — see _last_hp. Everything after it is presentation, so it is
# gated on the readout actually being up: cubes are pieces of a thing you can see, and a burst over
# a unit wearing no readout would be cubes materialising out of empty air. Damage taken with no
# readout up is #188's gap, and it wants a shake on the SPRITE, which is visible either way.
#
# What the readout SHOWS is HP plus the held fall (#480), so the cubes thrown are the difference in
# that between frames: the hit's share at the hit, the fall's at the landing. `held_before` is the
# hold that stood going into this frame, as _settle_fall_hold returns it.
func _settle_health_change(unit: Unit, id: int, bar: UnitHealthBar, held_before: int) -> void:
	var current := unit.get_current_hp()
	var previous: int = _last_hp.get(id, current)
	_last_hp[id] = current
	# THE IMPACT IS READ ABOVE THE VISIBILITY GATE, and that placement is the whole point (#520 diff
	# 2b). The cubes are a health READOUT and rightly go when the readout is hidden; a camera jolt is
	# not a readout, and HEALTH_BARS ships HOVERED -- so reporting it below would make the
	# DEFAULT settings the ones with no impact in them at all, which is exactly the hole #534 shipped
	# and the dev found in play. The jolt and the HIT's cubes share this one observation; a shove's
	# fall cubes wait for the touchdown (#480), which reports no jolt of its own.
	if current < previous and report_impact.is_valid():
		report_impact.call(Impact.HIT)
	var was_shown := previous + held_before
	var shown: int = current + _fall_held.get(id, 0)
	if was_shown == shown or not bar.visible:
		return
	if shown > was_shown:
		bar.play_heal_from(was_shown)   # the restored cubes rise out of the dents they were in
		return
	_burst_lost(bar, was_shown, shown, 1.0)


# A blow landed (#480), handed in by the host off OrderExecutor.volley_struck. Every unit it struck
# whose shove ends in a FALL arms that fall's damage -- the outcome's own number, never re-derived.
func hold_falls(attack: AttackAction) -> void:
	var members: Array[AttackAction] = attack.volley
	if members.is_empty():
		members = [attack]
	for member in members:
		var outcome := member.resolved
		if outcome == null or outcome.skipped or outcome.fall_damage <= 0:
			continue
		if member.target == null or not is_instance_valid(member.target):
			continue
		_fall_armed[member.target.get_instance_id()] = outcome.fall_damage


# The fall's share of a loss, held back from the burst until the body TOUCHES DOWN (#480). Run for
# every unit above the visibility gate, as the baseline is, so a hidden readout holds and lets go too.
# An arm is spent by the unit's next HP change; the hold ends at the landing edge, or once the shove
# is over with no fall ever flagged (headless, where the drop is instant). Returns the hold as it
# stood going into this frame.
func _settle_fall_hold(unit: Unit, id: int) -> int:
	var standing: int = _fall_held.get(id, 0)
	var current := unit.get_current_hp()
	var previous: int = _last_hp.get(id, current)
	var held := standing
	if current != previous and _fall_armed.has(id):
		var armed: int = _fall_armed[id]
		_fall_armed.erase(id)
		if current < previous:
			held += mini(armed, previous - current)
	var movement := unit.movement
	var falling := movement.landing_falling
	var touched_down: bool = _was_falling.get(id, false) and not falling
	_was_falling[id] = falling
	if touched_down or not (movement.sliding or falling):
		held = 0
	if held > 0:
		_fall_held[id] = held
	else:
		_fall_held.erase(id)
	return standing


# A death detonates the WHOLE grid — the red cubes go too (dev, 2026-08-22: "On a killing hit, even
# the red blocks should fly away"). Reached by signal because nothing else can reach it: see the
# connect site in reconcile. The standing/lost split comes off the RENDERED count, so each cube
# leaves wearing what it was showing rather than what an HP number says it should have been.
func _on_unit_died(unit: Unit, id: int) -> void:
	# Above the same gate, for the same reason, and this one is NOT redundant with the poll's report
	# (#520 diff 2b): die() emits and queue_frees in ONE frame and the loop above skips a unit already
	# queued for deletion, so the poll NEVER observes a unit at 0 HP. A killing blow therefore reaches
	# the death rung ONLY -- the two cannot double-fire, and without this line the loudest moment in a
	# pass would be the one with no jolt in it at all.
	if report_impact.is_valid():
		report_impact.call(Impact.DOWN)
	var bar: UnitHealthBar = _bars.get(id)
	if bar == null or not is_instance_valid(bar) or not bar.visible:
		return
	var standing := bar.filled_block_count()
	var lift := 0.0
	if unit.movement.plummet_depth > 0.0:
		# A void death is a SHOW: the camera holds its dropped shot until these cubes land (the
		# flag), and they leave from just under the frame it is actually holding (the anchor) --
		# never from an arithmetic re-derivation of where it stopped. Zero lift for every other
		# death, and headless, where plummet() returns before it records any depth at all.
		_death_show = true
		if frame_floor.is_valid():
			lift = burst_lift(float(frame_floor.call()), bar.block_world_position(0).y)
	var positions: Array[Vector3] = []
	var colors := PackedColorArray()
	for step in bar.block_count():
		var index := bar.block_count() - 1 - step   # see _burst_lost: the march starts at the top right
		positions.append(bar.block_world_position(index) + Vector3(0.0, lift, 0.0))
		colors.append(bar_fill_color if index < standing else bar_missing_color)
	_throw(bar, positions, colors, block_death_power)


# How far to RAISE a void death's burst so it erupts from under the camera's view (#602 round 4,
# dev: "all we see after (after a beat) is the health bar bricks exploding from under the camera's
# view"). The anchor is the SHOT's own frame floor, handed in by the host -- the round-2 spelling
# derived the camera's stop from the body's fall instead, which is a second BASE as well as a
# second spelling: the shot hangs off the stage's height and the body off the void's lip, and on a
# fight above a pit those disagree by the whole cliff.
#
# Legitimate rather than a cheat: these cubes already leave the readout's SOCKETS rather than a
# body, and they are a descriptor, not debris with mass. Never lowered -- a burst already inside
# the frame stays where the body is.
#
# Static and public because it is the arithmetic worth pinning and it needs no scene -- the burst
# itself is a particle throw a suite cannot watch, so what a case can hold is WHERE it starts.
static func burst_lift(anchor_y: float, lowest_block_y: float) -> float:
	return maxf(anchor_y - lowest_block_y, 0.0)


# The cubes between two HP readings, thrown from the sockets they were standing in. They leave in the
# FILL colour rather than whatever those sockets are showing now: the readout has already redrawn, so
# they read as missing — which is what they BECAME, not what left.
func _burst_lost(bar: UnitHealthBar, from: int, to: int, power: float) -> void:
	var positions: Array[Vector3] = []
	var colors := PackedColorArray()
	# DESCENDING, because the stagger launches in array order and the march starts at the TOP RIGHT
	# (dev, 2026-08-22: "the top right is the start of the healthbar... when we hit the second row,
	# right side again"). The grid fills bottom-up and left-to-right, so walking the sockets backwards
	# IS that order — top row right-to-left, then the row below. No second rule to keep in step.
	for index in range(from - 1, maxi(to, 0) - 1, -1):
		positions.append(bar.block_world_position(index))
		colors.append(bar_fill_color)
	_throw(bar, positions, colors, power)


func _throw(bar: UnitHealthBar, positions: Array[Vector3], colors: PackedColorArray,
		power: float) -> void:
	if positions.is_empty():
		return
	_debris.burst(positions, colors, bar.global_transform.basis, power, block_burst_stagger)


# Pushed once a frame rather than at build time: these are Game-tab knobs, and a value read only at
# construction is a slider that moves and does nothing (#264's born-dead slider).
func _push_debris_knobs() -> void:
	_debris.heights = heights
	_debris.burst_speed = block_burst_speed
	_debris.burst_spread = block_burst_spread
	_debris.spin_speed = block_spin_speed
	_debris.gravity = block_gravity
	_debris.bounce = block_bounce
	_debris.lifetime = block_lifetime
