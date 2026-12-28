extends Node
class_name OverlayManager

# All 2D board visuals: the tile-layer fills (move/attack/hover/squad/zones), path
# arrows, selection icons, projected-unit ghosts, knockback + terrain previews (a fully held
# shove's mark among them, #1186), and
# the target-pulse channel, and the aim's travel-order flash (AimFlash2D). Every draw is RETAINED — the layers hold their cells and
# the dicts below hold their sprites — which is what lets the 3D OverlayMirror poll
# full parity off this manager with zero trigger hooks (#222).

@onready var move_overlay = $MoveOverlay
@onready var attack_overlay = $AttackOverlay
@onready var hover_overlay = $HoverOverlay
@onready var icon_overlay = $IconOverlay
@onready var arrow_icon_overlay: Node2D = $ArrowIconOverlay
@onready var projected_unit_overlay: Node2D = $ProjectedUnitOverlay
@onready var invalidmove_overlay = $InvalidMoveOverlay
@onready var board_tilemap = $"../Grid"
@onready var zone_overlay = $ZoneOverlay

const PATH_ERROR := preload("res://Art/Icons/ArrowIcons/ERROR.png")
# A shove the target's weight holds outright (#1186): the hold icon, greyscale so the shove tint reads true.
const PATH_HELD := preload("res://Art/Icons/ArrowIcons/nomove_trail.png")
const PATH_HORIZONTAL := preload("res://Art/Icons/ArrowIcons/horizontal.png")
const PATH_VERTICAL := preload("res://Art/Icons/ArrowIcons/vertical.png")

const PATH_UP_RIGHT := preload("res://Art/Icons/ArrowIcons/topright.png")
const PATH_UP_LEFT := preload("res://Art/Icons/ArrowIcons/topleft.png")
const PATH_DOWN_RIGHT := preload("res://Art/Icons/ArrowIcons/bottomright.png")
const PATH_DOWN_LEFT := preload("res://Art/Icons/ArrowIcons/bottomleft.png")

const PATH_START_RIGHT := preload("res://Art/Icons/ArrowIcons/startright.png")
const PATH_START_LEFT := preload("res://Art/Icons/ArrowIcons/startleft.png")
const PATH_START_UP := preload("res://Art/Icons/ArrowIcons/starttop.png")
const PATH_START_DOWN := preload("res://Art/Icons/ArrowIcons/startbottom.png")

const PATH_ARROW_RIGHT := preload("res://Art/Icons/ArrowIcons/endfromleft.png")
const PATH_ARROW_LEFT := preload("res://Art/Icons/ArrowIcons/endfromright.png")
const PATH_ARROW_UP := preload("res://Art/Icons/ArrowIcons/endfrombottom.png")
const PATH_ARROW_DOWN := preload("res://Art/Icons/ArrowIcons/endfromtop.png")

const TERRAIN_STATE_ICONS: Dictionary = {
	Terrain.TileState.BURNING: preload("res://Art/Icons/TerrainIcons/Fire.png"),
	Terrain.TileState.FROZEN: preload("res://Art/Icons/TerrainIcons/Ice.png"),
	Terrain.TileState.COVER: preload("res://Art/Icons/TerrainIcons/Cover.png"),
	# SCORCHED is FLAT art on purpose (#890) -- it is not in OverlayMirror.STANDING_STATES, so the
	# diorama mirrors this icon onto the cell for free. Placeholder.
	Terrain.TileState.SCORCHED: preload("res://Art/Icons/TerrainIcons/Scorched.png"),
	# The ground reactions' states (#1635), flat like SCORCHED. Placeholder art.
	Terrain.TileState.QUICKLIME: preload("res://Art/Icons/TerrainIcons/Quicklime.png"),
	Terrain.TileState.BRICK: preload("res://Art/Icons/TerrainIcons/Brick.png"),
	Terrain.TileState.THUNDERSTONE: preload("res://Art/Icons/TerrainIcons/Thunderstone.png"),
	Terrain.TileState.GYPSUM: preload("res://Art/Icons/TerrainIcons/Gypsum.png"),
	Terrain.TileState.QUICKSILVER: preload("res://Art/Icons/TerrainIcons/Quicksilver.png"),
	# No BLAZE row since #890 retired it: permanence moved to the ground, so there is only one fire.
}
# A cell whose gas the pass disperses (#1335). PLACEHOLDER: the Air element's icon, the element doing it.
const GAS_CLEARED_ICON: Texture2D = preload("res://Art/Icons/ElementIcons/Air.png")
# A cell's time-mark badge (#1311), half a cell, in its top-right quarter so the state icon stays
# readable. PLACEHOLDER art: the move and no-move icons, halved.
const TIME_MARK_ICONS: Dictionary[Pace.Kind, Texture2D] = {
	Pace.Kind.HELD: preload("res://Art/Icons/TerrainIcons/Held.png"),
	Pace.Kind.QUICK: preload("res://Art/Icons/TerrainIcons/Quickened.png"),
}
const TIME_MARK_OFFSET := Vector2(4, -4)

const TERRAIN_Z_INDEX := 1                                # above the board, below unit sprites — tweak by eye
const TERRAIN_PREVIEW_MODULATE := Color(1, 1, 1, 0.5)     # ghost the pending-ignite marker (Part B)

const ICON_SCENE = preload("res://Scenes/OverlayIcon.tscn")
const SOURCE_ID = 0
# The overlay tileset's atlas coordinates, and the single home for them: game.gd used to keep a
# duplicate `OVERLAY_DEFAULT_ATLAS = Vector2i(0,0)` plus five more that were never referenced.
const ATLAS_COORDS = Vector2i(0,0)          # plain fill — what every overlay layer draws with
# (1,0) is the marker tile on the AttackOverlay's sheet — #316: this read (3,0) since before the
# reorg, a coord the one-tile sheet never had, so the highlight drew in NEITHER view.
const TARGET_ATLAS_COORDS = Vector2i(1, 0)  # the "pick this unit" marker (PICKING_TARGET)
# (2,0): the hatched fill for a reach cell a point aim can never legally target — in range but past
# the attack's vertical tolerance (#258). Same layer, same modulate (so the heal-green fork follows
# for free); distinctness is the tile art, the TARGET_ATLAS_COORDS precedent for per-cell states.
const BLOCKED_ATLAS_COORDS = Vector2i(2, 0)

const PROJECTED_MODULATE := Color(0.7, 0.9, 1, 0.75)        # the planning-ghost tint
# Where a ghost's hover flash (#1251) rests between its peaks: the real sprite's own tint, opaque, so
# the hovered unit reads as a body rather than a plan.
const GHOST_FLASH_REST := Color(1, 1, 1, 1)
const GHOST_HOVER_META := &"hover_flash"
# A ghost's running refusal flash and the position it shakes about (#1150), held on the ghost itself.
const GHOST_FLASH_META := &"invalid_flash"
const GHOST_REST_META := &"invalid_flash_rest"
# static var since #422, joining the reach pair below: the footprint is one of the three channels a
# player's palette repaints, so its authored value has to be tunable like the two it sits with.
static var HOVER_MODULATE := Color(1, 1, 0)             # the aim-footprint fill

# The reach layer's fill (#123 follow-up): red reads as hostile, so a healing pick paints green
# instead. Decided from the attack's own `heals` flag -- the one question, one answer this already
# is (resolution-pipeline.md) -- not a new axis. Only the constant reach fill is heal-aware; the
# MAP-footprint hover-pulse channel below is untouched since no heal in the game targets MAP yet.
# static var, not const, so the Moods tab can tune them live (#212 slice 2). attack_reach_color is
# itself static and reads them, so this is the only form that works. Unlike the 3D-only layer
# colours, tuning these moves BOTH stacks -- the 3D mirrors this modulate rather than holding an
# answer of its own, so there is no 3D-only value here to tune (dev call: acceptable).
static var ATTACK_MODULATE := Color(1.0, 0.0, 0.0, 0.4902)
static var HEAL_ATTACK_MODULATE := Color(0, 1, 0, .5)
# Aiming a WATCH rather than a shot (#591). The two layers of the aim are repainted, because
# declaring and firing were the same picture and the only tell was remembering which row you clicked.
#
# The WATCH TINT WINS OVER THE HEAL FORK, deliberately: while aiming a watch you already know whether
# the attack heals -- you picked it off the ring -- and what you cannot tell is that you are DECLARING
# rather than firing. No authored heal can overwatch today (#590 made the flag exclusive, and neither
# `can_overwatch` attack heals); if one ever does and the read matters, the fork is one line in
# attack_reach_color.
#
# Two values rather than one derived from the other: the reach is a translucent full-cell wash and
# the footprint sits on top of it opaque, so they need their own hues to keep the contrast that makes
# an aim legible -- the same reason GUARD_RING_COLOR and GUARD_LINK_MODULATE are two values for one
# mechanic. Both ship at the watched footprint's own hue so the aim, the queued ghost and the armed
# mark read as one vocabulary out of the box.
static var WATCH_REACH_MODULATE := Color(1.0, 0.35, 0.25, 0.5)
static var WATCH_HOVER_MODULATE := Color(1.0, 0.75, 0.4, 1.0)

# --- The player's aim palette (#422) ------------------------------------------------------------
#
# WHICH palette is the player's (PlayerSettings.AIM_PALETTE); WHAT is in one is authored here. Two
# different axes, which is why this is NOT the one-value-one-store case #647 built: the dev tunes a
# palette's colours, the player picks between palettes. Both are in presentation-effects.md.
#
# DEFAULT IS NOT A ROW IN THIS TABLE, and that is the load-bearing part. It falls through to the
# three statics above -- what the Game tab's knobs write and what Save-to-source authors. A copied
# row would be a second answer to "what colour is an attack reach" and would go stale the instant a
# knob moved (#308's copied-key shape, again). So this table holds the ALTERNATIVES, entire.
#
# CONSEQUENCE, so the panel can say it out loud: a colour knob moves the DEFAULT palette alone. With
# another palette live the knobs are inert, which is the dev's own call (2026-09-01) -- the
# alternatives are authored here, in source, and nowhere else.
#
# The non-default values are seeded from the Okabe-Ito colour-blind-safe set rather than picked by
# eye, so they start defensible rather than guessed. They are still the dev's to tune.
#
# NOT WIDENED TO THE WATCH PAIR, deliberately (dev scope call): aiming a watch keeps
# WATCH_REACH_MODULATE under every palette. Worth a look in play -- the watch's red-orange and the
# colour-blind palette's vermillion are neighbours, where against the DEFAULT red they were tuned
# apart. Widening the vocabulary is #675's job, not this one's.
enum AimChannel { ATTACK, HEAL, FOOTPRINT }

const AIM_PALETTES := {
	PlayerSettings.AimPalette.COLOUR_BLIND: {
		AimChannel.ATTACK: Color(0.835, 0.369, 0.0, 0.5),      # vermillion
		AimChannel.HEAL: Color(0.337, 0.706, 0.914, 0.5),      # sky blue
		AimChannel.FOOTPRINT: Color(0.941, 0.894, 0.259, 1.0), # yellow
	},
	PlayerSettings.AimPalette.HIGH_CONTRAST: {
		AimChannel.ATTACK: Color(1.0, 0.0, 1.0, 0.5),
		AimChannel.HEAL: Color(0.0, 1.0, 1.0, 0.5),
		AimChannel.FOOTPRINT: Color(1.0, 1.0, 1.0, 1.0),
	},
}

# How much darker a vertically-BLOCKED reach cell (#258) draws than the reach fill. The 2D says
# "blocked" with the hatched tile under the same modulate; the 3D has no per-cell art, so its
# ATTACK_BLOCKED layer derives its colour as the live reach modulate scaled by this. One factor,
# never a second colour -- deriving keeps the heal-green fork and any tuned reach colour for free.
static var BLOCKED_REACH_DIM := 0.45

# The tile pick FLASHES its candidates (#116, dev 2026-08-26: "I would like all of the valid tiles to
# flash"). Alpha rather than hue, so a pick that borrows the reach layer keeps whatever colour that
# layer is wearing and only breathes; and a PERIOD rather than a rate, matching Pulse's own unit.
static var PICK_FLASH_ALPHA := 0.9
static var PICK_FLASH_PERIOD := 0.45
# The two authoring-zone tints. Named because the 3D mirrors them (#231) and the parallel
# stacks' rule is that a mirrored color is COPIED from here, never restated — a literal on
# each side is two answers to "what colour is a patrol zone".
const ZONE_PATROL_MODULATE := Color(1, 0.5, 0, 0.35)
# Gold, for the #571 cargo. Deliberately NOT a fourth blue-green: capture is cyan, extraction green
# and deployment violet all read as "go here", and a defended point means the opposite. It sits near
# PATROL's orange, which is survivable because PATROL is authoring-only -- set_zone_visibility keeps
# it off the board outside the Tile Brush tab, so the two never draw together in play.
const ZONE_DEFEND_MODULATE := Color(1, 0.82, 0.25, 0.45)
# A static var since #710: the leash reveal made it a play colour, so GameKnobs may write it.
static var ZONE_HIGHLIGHT_MODULATE := Color(1, 1, 1, 0.45)
# YOUR unit's attack reach (#1066): every cell it could hit from ONE origin (#1069), the one
# game.show_player_reach names. Red, and it draws UNDER your blue, so what shows is the halo past
# where you may stand.
static var REACH_MODULATE := Color(1.0, 0.15, 0.1, 1.0)
# ...and the ENEMY's whole field, move and reach together, under both of yours. One unbroken reddish
# purple on the dev's Fire Emblem ruling (#1066) -- it replaced a red/blue pair that asked the player
# to read an enemy in the same two-question vocabulary as their own unit. The hue is his pick from
# four drawn candidates ("barely purple... could perhaps be a little darker"), darkened.
#
# Where it crosses your blue, the composite IS the third colour: nothing authors an intersect tint,
# and nothing should -- a cell that is both is exactly blue-over-purple and reads as such because
# BoardOverlays sorts MOVE above THREAT.
static var THREAT_MODULATE := Color(0.72, 0.15, 0.28, 1.0)
# ...and a stroke round the outside of the hovered enemy's whole footprint. Since #1066 it is the
# ONLY thing separating that enemy from the rest, so it has to read against the field it encircles
# (dev: "They shouldn't dim at all, the outline on the main one should be the only differentiator").
static var FOCUS_OUTLINE_COLOR := Color(1, 1, 1, 0.85)

# Which two CORNERS an outward-facing cell edge runs between, as offsets inside the cell. The corner
# HEIGHTS come from Terrain.VERTEX_CORNERS read backwards (a vertex names the corner of the cell at
# its own negated offset), so this table carries geometry and no second copy of that mapping.
#
# WOUND ONE WAY (#1070): every edge runs with its own cell on the RIGHT of travel (screen y down), so
# an outline built from these goes round its region clockwise. A solid stroke never cared; the squad
# range's MARCHING dashes do, since they move along each edge's own direction and would otherwise run
# both ways at once. LEFT and DOWN were the two that ran backwards.
const EDGE_CORNERS: Dictionary[Vector2i, Array] = {
	Vector2i.RIGHT: [Vector2i(1, 0), Vector2i(1, 1)],
	Vector2i.LEFT: [Vector2i(0, 1), Vector2i(0, 0)],
	Vector2i.DOWN: [Vector2i(1, 1), Vector2i(0, 1)],
	Vector2i.UP: [Vector2i(0, 0), Vector2i(1, 0)],
}


enum OverlayType {
	MOVE,
	ATTACK,
	HOVER,
	ARROW,
	INVALIDMOVE
}

# The ONE answer to what each marker type looks like, applied once by create_unit_icon's setup --
# so _style_icon below never touches a texture, and there is no second place a marker's art can come
# from. Membership is a per-squad ring underfoot, leadership the crown over the head (#325, settled
# 2026-08-19); the legacy green square lost, and SquadHighlightIcon.png is now unreferenced.
const ICON_TEXTURES = {
	OverlayIcon.IconType.CROWN: preload("res://Art/Icons/BoardIcons/CrownIcon.png"),
	OverlayIcon.IconType.SQUADMEMBER: preload("res://Art/Icons/BoardIcons/SquadRingIcon.png"),
	# ProjectUtumno_full row 38 col 35 (dev pick, 2026-08-21), downscaled 32 -> 16.
	#
	# 16px is not a style choice, it is the CELL SIZE: BoardOverlays sizes a 3D ground quad as
	# texture pixels / ART_PIXELS_PER_CELL (16), so 32px art is a FOUR-CELL decal sprawling over its
	# neighbours -- which is exactly how this shipped once and read as "the marker isn't showing up".
	# Pinned by test_every_board_icon_is_authored_at_one_cell.
	#
	# LANCZOS here where the queue-row icon uses NEAREST, and the difference is the ART, not a rule:
	# that one's features are 2px+ and survive pixel-dropping, this one's are 1px planks that only a
	# smooth filter keeps legible. Look at the result before picking either.
	OverlayIcon.IconType.GUARD_WARD: preload("res://Art/Icons/BoardIcons/GuardWardIcon.png"),
	# A stand-in (dev, 2026-12-28): "a little ugly, but they're perfect for a stand in" (#1776).
	OverlayIcon.IconType.FINISHED: preload("res://Art/Icons/BoardIcons/FinishedIcon.png")
}

# The armed-Guard pair's ground mark (#414). Neutral by default now the art is real -- these stay as
# the tuning knobs for how loud the mark is, not as a way of faking a distinct sprite.
static var GUARD_RING_COLOR := Color(1.0, 1.0, 0.9961, 1.0)
# NO Game-tab row, deliberately, where GUARD_RING_COLOR has one (#450): OverlayMirror._marker copies
# a marker's texture and tint and NOT its scale, and 3D sizes a ground quad from its texture's own
# pixels, so this moves the flat board and leaves the one the game boots into alone. A knob that
# lies is worse than a missing one -- give the mirror a scale before giving this a slider.
static var GUARD_RING_SCALE := 1.0
# The blocker->ward arrow (#450). WHITE on purpose: the shared arrow art is desaturated, so the
# tint IS the colour (the three planned-move knobs' own reasoning) and starting neutral leaves the
# Game tab's picker its full range rather than multiplying against a baked-in hue.
static var GUARD_LINK_MODULATE := Color(1.0, 1.0, 0.9961, 0.6078)
# How far back from the ward's cell CENTRE the link's arrowhead sits, in cells (#450 round 2, dev
# found it in play: "the shield just isn't as readable as I'd like it to be under the arrowhead").
#
# Measured rather than guessed. The arrowhead tile's ink runs x=0..11 of 16 with the chevron tip at
# 11, and GuardWardIcon's runs x=1..13 -- so drawn on the ward's own cell the arrow covers ELEVEN of
# the shield's thirteen columns. At half a cell that is three, and they are the shield's thinnest.
# 0.5 is the geometric rule (the head stops at the edge the pair shares) rather than an art-derived
# number; ~0.7 clears the shield entirely, which is what the range above 0.5 is for.
#
# TUNE IT WITH THE ALPHA ABOVE, not alone (found the first time the dev tuned this for real): both
# buy the shield the same separation, so a translucent arrow needs less distance and an opaque one
# needs more. Whichever you reach for, check the other still makes sense.
static var GUARD_LINK_HEAD_INSET := 0.4

# The watched footprint's threat mark (#413). A per-CELL marker, deliberately not a filled-square
# range layer (dev: "they shouldn't just be filled in squares") — a watch is a threat, not a reach
# readout, and it has to read as one from across the board while every other range overlay is off.
#
# The dev's pick (#591, 2026-08-27): a RETICLE — a broken circle with four inward ticks and a centre
# dot, the most literal "something is aimed at you". It replaces #413's placeholder, which was
# literally the DEFAULT CURSOR's own file, so a footprint tiled into plus-shapes at the shared
# corners and swallowed the cursor standing on a watched cell. Neither art pack in the repo has a
# crosshair, so this was drawn: white ink plus a 1px black halo (SquadRingIcon's trick — black
# survives the hue modulate, so one texture serves whatever WATCH_MARK_COLOR is tuned to).
#
# Authored at ONE cell (16px) like every other board icon — a 32px cut is a four-cell decal, which is
# how #414's ward mark first shipped and read as "the marker isn't showing up".
#
# KNOWN and accepted: the ticks are straight bars running perpendicular to the cell edge, so on a
# contiguous footprint each lines up with its neighbour's and the pair reads as ONE bar bridging the
# two cells. That is the rule the candidates were judged by and this one was taken in spite of, not
# in ignorance of it — shortening the ticks by a pixel is the fix if it ever reads badly in play.
const WATCH_MARK_TEXTURE := preload("res://Art/Icons/BoardIcons/WatchMarkIcon.png")
static var WATCH_MARK_COLOR := Color(1.0, 0.35, 0.25, 0.9)
static var WATCH_MARK_SCALE := 1.0

# --- Squad markers (#325, settled 2026-08-19) ----------------------------------------------
# The dev played both styles and took a MIX: membership is a per-squad coloured RING underfoot,
# leadership is the ORIGINAL crown over the head. The legacy green squares lost and are deleted --
# no toggle, no second style. SQUAD_RING_ALPHA stays a live Look-tab value; it tunes a shipped
# feature rather than picking between two.
static var SQUAD_RING_ALPHA := 0.9
# How much brighter a ring goes at the top of its "you may click this" pulse (#442). A GAIN on the
# ring's own hue rather than a second colour, so a pulsing ring stays recognisably its squad's --
# the pulse says LOOK HERE, the hue still says WHICH SQUAD.
static var SQUAD_RING_PULSE_GAIN := 1.8

# --- Arrow tints (2026-08-21) --------------------------------------------------------------
# The trail ART is GREYSCALE, so every colour below is exactly what the board shows. It was cyan
# until now, and modulate MULTIPLIES: dialling yellow zeroed the blue channel and drew green, and
# a "white" planned move had always rendered cyan. Desaturating the 14 segments is what makes these
# four values mean what they say. (ERROR.png keeps its red -- GridUtils.ERROR_ICON draws it
# untinted as the unknown-terrain marker.)
#
# A shove and a planned move are opposite kinds of fact -- one is what a unit CHOSE, the other is
# what is about to be done to it -- and they drew identically until now.
static var KNOCKBACK_MODULATE := Color(1.0, 1.0, 0.0, 0.9)
# Pre-tuned to the art's own brightest pixel (136,248,248), so a planned move looks exactly as it
# did before the desaturation rather than turning white by accident (dev, 2026-08-21).
static var MOVE_ARROW_MODULATE := Color(0.4118, 1.0, 1.0, 1.0)
# These two keep the numbers they always had, so both now read BRIGHTER than before -- the cyan art
# used to multiply them down. Knobs, not guesses: tune against the shove colour on the Game tab.
static var INVALID_ARROW_MODULATE := Color(1, 0.25, 0.25, 0.85)
static var TRAILING_ARROW_MODULATE := Color(0.4, 1, 0.45, 0.9)
# Per-squad hues, dealt lazily by SquadManager when a squad first gains a squadmate: cool for
# friendly squads, warm for enemy ones, so "which squad" and "whose side" read from one glance.
# Plain consts, one per line -- edit freely; WHITE is reserved as the not-yet-dealt sentinel.
const SQUAD_HUES_FRIENDLY: Array[Color] = [
	Color(0.3, 0.6, 1.0),    # blue
	Color(0.2, 0.9, 0.8),    # teal
	Color(0.65, 0.5, 1.0),   # violet
	Color(0.35, 0.9, 0.5),   # green
	Color(0.6, 0.85, 1.0),   # sky
	Color(0.3, 0.4, 0.95),   # indigo
]
const SQUAD_HUES_ENEMY: Array[Color] = [
	Color(1.0, 0.35, 0.3),   # red
	Color(1.0, 0.65, 0.2),   # orange
	Color(1.0, 0.4, 0.75),   # magenta
	Color(1.0, 0.85, 0.3),   # amber
	Color(0.8, 0.2, 0.45),   # wine
	Color(1.0, 0.95, 0.5),   # yellow
]
const RING_Z_INDEX := 2       # underfoot: above terrain state (1), below arrows (3) and units (4)
const ZONE_MARK_Z_INDEX := 1  # a zone's rim, where its wash lay: under the move grid (2) and the emblem
const HEAD_ICON_Z_INDEX := 8  # the legacy squares' z; code re-asserts it so the toggle round-trips
const FINISHED_ICON_RISE := 8.0  # flat view: px over the cell's centre, clear of the crown's ink (#1776)

var overlay_map = {}
var icons_by_unit := {} # { Unit : { IconType : OverlayIcon } }

# Every watch the board marks (#413; the watches themselves since #1105) — THE store, written only by
# redraw_watch_marks. A tile's Inspect names who is watching from here, so it can never name a
# watch whose mark is gone.
var watches: Array[Watch] = []
# Its cells, once each — written in the same loop as `watches`, so neither can lag the other. Both
# views read it: the 2D sprites beside it, and OverlayMirror's Layer.WATCH_ICONS markers. A cell
# rather than a unit anchors this markup, which is why it is not an OverlayIcon: an OverlayIcon
# FOLLOWS its unit, and a watch's footprint is frozen geometry that deliberately does not.
var watch_cells: Array[Vector2i] = []
var _watch_sprites: Array[Sprite2D] = []
# The same mark GHOSTED, for a watch that is only QUEUED (#591) -- the Guard preview's shape one
# channel over. Separate from the armed store because the LIFETIMES differ: these are plan-time and
# die with the next re-plan, while an armed watch outlives the whole enemy phase.
var watch_preview_sprites: Array[Sprite2D] = []

# Puts the STANDING markers back after this manager clears the channel whole, injected by game (the
# squad_manager.board_source idiom). A Callable that DRAWS rather than one that returns a squad
# list, so "what does the standing set look like" has exactly one implementation instead of one
# here and one in game. Does nothing while ALWAYS_SHOW_SQUAD_RINGS is off.
var standing_rings_drawer: Callable = func() -> void: pass
var planned_move_by_unit := {} #{Unit : MoveAction}
var terrain_live_sprites: Array[Sprite2D] = []       # live terrain icons (persist across selection)
var terrain_preview_sprites: Array[Sprite2D] = []    # ephemeral plan-time ghosts (Part B)
# The blocker->ward arrows of every armed Guard (#450). Owned and cleared by redraw_guard_wards
# alongside the ward shields, because the two are one marker with two halves -- see it there.
var guard_link_sprites: Array[Sprite2D] = []
# The same pair GHOSTED, for a Guard that is only QUEUED (#450 part 2). Two stores rather than one
# because the halves reach 3D through different mirror branches, exactly as the armed pair does --
# and separate from the armed stores because the LIFETIMES differ: these are plan-time and die with
# the next re-plan, while an armed ward outlives the whole enemy phase.
var guard_preview_icons: Array[Sprite2D] = []
var guard_preview_links: Array[Sprite2D] = []
var hover_move_preview: MoveAction = null
var hover_move_previews: Array[MoveAction] = []
# The stand-in at the cell the pointer is on while a move is being chosen (#1069, dev: "we
# currently don't show the unit's plan ghost until a new tile is selected, but I think we should
# show it on move hover"). A DECLARED second store rather than an entry in projected_unit_sprites
# below, on knockback_ghost_by_unit's precedent, because that dictionary means "a move is QUEUED" to
# has_projected_unit and to the queue-row hover -- and this is a move nobody has made.
#
# It also does NOT hide the real sprite, which every other ghost in this file does. Both of those
# pair "hide the real one" with "draw a stand-in" because unit_at_pointer leans on that identity:
# a preview of a move you have not made must not move where the unit IS. The unit stays put and
# this is additional, which is also what FE shows.
var hover_ghost_sprites: Array[Sprite2D] = []
var projected_unit_sprites := {} # { Unit : Sprite2D }
var knockback_preview_sprites: Array[Node2D] = []
# The knockback ghosts, keyed so "which sprite stands for this unit?" has an answer for them too.
# A DECLARED second store rather than an entry in projected_unit_sprites: the two have different
# lifetimes (a move ghost dies with clear_projected_unit, a shove's with clear_knockback_preview),
# so they stay apart and _ghost_for is the one place that answers across both.
var knockback_ghost_by_unit := {} # { Unit : Sprite2D }
# ZoneManager.Kind -> the TileMapLayer that washes it: the AUTHORING kinds only (PATROL). A kind a
# player sees draws as ZoneMarks sprites instead (#955), so it needs no layer here.
var zone_layer_map := {}
var zone_highlight_overlay: TileMapLayer = null   # the Tile Brush's picked zone; built in _ready
# The zones redraw_zones last drew for a player (#955): {"name", "kind", "cells"} each, the hidden
# list applied and the authoring kinds left out -- the one answer the zone marks, the emblems and the
# walls all read. The version is the mirror's change signal (#308).
var drawn_zones: Array[Dictionary] = []
var drawn_zones_version := 0
# Which zone kind is LIT (#955 part 3): the objectives panel row under the pointer names one, and
# every drawn zone of it brightens in both views. MissionRules.NO_ZONE lights nothing.
var lit_zone_kind := MissionRules.NO_ZONE
var _zone_sprites: Array[Sprite2D] = []   # the flat view's rims and emblems, rebuilt with the zones
var reach_overlay: TileMapLayer = null   # YOUR unit's attack reach (#1066); built in _ready
var threat_overlay: TileMapLayer = null   # ...and the enemy's one undifferentiated field, under it
var payload_overlay: TileMapLayer = null   # the aim's PAYLOAD tiles, inset (#1058 D2b); built in _ready
# The stroke round that one enemy's footprint (slice 4), in ThreatLines2D's trace space. Versioned
# on reach_line_version's shape, because OverlayMirror polls rather than listening.
var focus_outline: Array[PackedVector3Array] = []
var focus_outline_version := 0
# The aimed carving's materia SOURCES (#699): a stroke round each element's group of source cells, one
# {"element": Elemental.Element, "cells": Array[Vector2i], "segments": Array[PackedVector3Array]} per
# element, the segments in trace space.
# SourceEdges2D draws it flat, OverlayMirror lifts it; the version is the mirror's change signal.
var source_edges: Array[Dictionary] = []
var source_edges_version := 0
var _source_edges_2d: SourceEdges2D
# The aimed carving's reach (#1319): the cells a cast from its origin can draw on, and the element the
# brackets wear. Empty when nothing is shown.
var source_reach: Array[Vector2i] = []
var source_reach_element: Elemental.Element = Elemental.Element.NONE
var source_reach_version := 0
var _source_reach_2d: SourceReach2D
# A SQUAD's lines (#1070): the stroke round its cohesion range, and a tether from each member to its
# leader -- see SquadLines2D. Data the way the reach lines are: SquadLines2D draws it flat,
# OverlayMirror lifts it, and the version is the mirror's change signal (#308). The tether CHORDS are
# the source and `squad_tethers` is derived from them, so a knob that reshapes a tether re-derives
# without anyone holding a BoardContext across frames for a slider (ThreatLines2D.mark's reason).
var squad_outline: Array[PackedVector3Array] = []
var squad_outline_hostile: Array[bool] = []   # one per outline segment: whose squad's range it is (#1710)
# {"chord": PackedVector3Array, "state": SquadLines2D.Strain, "from": member cell, "to": leader cell,
# "hostile": whose squad}
var squad_tether_chords: Array[Dictionary] = []
var squad_tethers: Array[Dictionary] = []   # {"strokes": Array[PackedVector3Array], "state": ..., "hostile"}
# ...the ones the views DRAW (#367): the same, minus any tether a draw-in moment is standing in for,
# since a draw-in over an already-whole tether is invisible. squad_tethers stays the truth.
var drawn_squad_tethers: Array[Dictionary] = []
# Whose squad the standing lines are (#1109) -- true for an enemy's, which wear the enemy colour. The
# DRAW's side; a draw of several squads (#1710) carries each one's own on its segments and tethers.
var squad_lines_hostile := false
# The membership MOMENTS in the air (#367): {"from", "to", "chord", "moment": SquadLines2D.Moment,
# "start_msec", "standing", "hostile"}. `standing` is whether a standing tether exists for the same
# pair, which is what lets a draw-in hand over to it rather than fade; `hostile` is whose squad it
# was (#1109). A break at the ledge (#1104) also carries "follow"/"follow_end" (the body its end rides)
# and, while it holds, "held_by" (the attack whose stamp snaps it) with "snap" at INF. Played on one
# clock, pruned by _process.
var squad_tether_moments: Array[Dictionary] = []
var squad_lines_version := 0
# When the strained tethers were last plucked (#1070), in Time.get_ticks_msec; -1 is never. A stamp
# rather than a running animation, so both views read one clock and neither owns a tween.
var tether_shake_msec := -1
var _squad_lines_2d: SquadLines2D
# The Squad Up count (#1070): "1/3" beside the leader's crown while Squad Up picks, so a player can
# see how much room is left as they go. THE store -- this label draws it flat and OverlayMirror hands
# it to UnitMirror -- and it keeps a leader's instance ID rather than the Unit, because a board
# cleared mid-fade frees the leader under it (#149: a freed Unit in a typed slot dies on the read).
# What it SAYS is never stored: squad_count_text asks the squad, which is the one answer.
#
# HOLD and FADE are read when a settle STARTS, so a slider moves the next one. GAP is in cells, and
# the diorama reads it every frame; this flat label reads it when it is next drawn.
static var SQUAD_COUNT_HOLD := 0.8
static var SQUAD_COUNT_FADE := 0.5
static var SQUAD_COUNT_GAP := 0.05
var squad_count_alpha := 0.0
var _squad_count_leader_id := 0
var _squad_count_settle: Tween
var _squad_count_label: Label
var leash_revealed := false   # a play-time reveal is holding the highlight layer up (#710)
# The two inputs to whether authoring zones draw -- see set_zone_visibility. The INTENT is what
# a 3D mirror asks; `.visible` is the product and answers only "does the 2D draw this".
var zones_authoring_visible := false
var board_rendering := true
# Knockback preview (#84): a ghosted arrow (target cell -> landing cell) plus a planning-ghost of
# the shoved unit where it lands. Same "resolve the plan, show it pending" rail as the terrain
# preview; its own sprite list so a plan change clears and redraws it cleanly.
var knockback_hidden_units: Array[Unit] = []   # shoved units whose real sprite we hid behind a ghost
var _pulsing_units: Array[Unit] = []

# Which units currently wear a PULSING ring (#442). Separate from _pulsing_units above: that one is
# the aim's "about to be hit" channel on the unit SPRITE, this one is the ground ring saying "you
# may click this". Different channel, different meaning, deliberately not merged.
var _pulsing_rings: Array[Unit] = []
var _pick_flash: Tween = null
var _pick_flash_base: Color = ATTACK_MODULATE   # replaced by the live value when a flash starts
# What the aim was last painted for, so refresh_aim_colors can re-derive it. `_aiming_watch` is THE
# store for "is this aim a watch" on this side (#591) -- written only by set_aim_colors, read by both
# layers' colour, so the two cannot disagree.
var _reach_attack: AttackData = null
var _aiming_watch := false

# The hovered aim's sight trace (#258): computed ONCE by HoverPresenter via Reach.sight_trace and
# stored here as DATA -- SightTrace2D draws it flat, OverlayMirror lifts the same points into the
# diorama. `sight_trace_version` is the monotonic, non-consuming change signal the mirror gates on
# (the #308 rule: never a copied key).
var sight_trace: Reach.SightTrace = null
var sight_trace_version := 0
var _sight_trace_2d: SightTrace2D
var _aim_flash: AimFlash2D
var _threat_lines_2d: ThreatLines2D
# The payload layer's generated inset square and the texel size it was cut at (#1058 D2b).
var _payload_source: TileSetAtlasSource
var _payload_size := 16
# The move tileset's generated art and the texel size it was cut at (#1074) -- see _install_move_grid.
var _move_grid_texture: ImageTexture
var _move_grid_size := 16
# WHICH ENEMIES CAN REACH THE CELL BEING HOVERED (#710 slice 1, deleted by slice 3, brought back and
# re-pointed by #1069), stored as DATA the way the sight trace is: ThreatLines2D draws it flat,
# OverlayMirror lifts it, and the version is the mirror's change signal. ONE ENTRY PER MARK -- each
# holding that mark's strokes, the bowed arc then the cone at your end (#1059).
#
# `reach_line_shafts` is the SOURCE and `reach_line_marks` is derived from it by the one function
# below; the chords are kept because the mark's shape is tuned values, and a knob that moves one has
# to re-derive geometry rather than merely re-push a colour. Same reason `_reach_attack` is kept.
var reach_line_shafts: Array[PackedVector3Array] = []
var reach_line_marks: Array[Array] = []
var reach_line_version := 0
# WHAT A QUEUED ATTACK LEAVES ON THE BOARD (#1247): one entry per queue row of hits, built by
# StrikeMarks2D.from_plan off the plan the queue panel is showing. StrikeMarks2D draws it flat,
# OverlayMirror lifts it, and the version is the mirror's change signal. The hovered unit's marks -- at
# either end -- draw over everything else; it is held by INSTANCE ID, the squad count's reason (#149: a
# hovered unit can be freed under the store, and a freed Unit in a typed slot dies on the read).
var queued_strikes: Array[Dictionary] = []
var _strike_focus_id := 0
var queued_strike_version := 0
var _strike_marks_2d: StrikeMarks2D
# ...and the tiles of every queued attack covering more than one, in the aim's footprint colour at a
# queued mark's half strength. Built in _ready; null on a headless Play board.
var queued_footprint_overlay: TileMapLayer = null



# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	overlay_map = {
		OverlayType.MOVE: move_overlay,
		OverlayType.ATTACK: attack_overlay,
		OverlayType.HOVER: hover_overlay,
		OverlayType.ARROW: arrow_icon_overlay,
		OverlayType.INVALIDMOVE: invalidmove_overlay
	}
	
	# BLUE since #1066 -- see BoardOverlays.LAYERS[MOVE], whose literal this restates for the reason
	# the zone layers below restate theirs. Yellow was the player's move tone for the whole project
	# before the Fire Emblem readout landed; the blue is the tone the ENEMY wore until this slice.
	move_overlay.modulate = Color(0.25, 0.45, 1, 0.55)
	# Through the accessors, never the statics: these two layers wear a PALETTE now, and a raw read
	# here would paint the authored colour once at setup and stay wrong until the next aim (#422).
	attack_overlay.modulate = attack_reach_color(null)
	hover_overlay.modulate = aim_fill_color()
	# GREY since #1070, where it was a mauve wash in the enemy purple's own family: tiles you could
	# walk to but the SQUAD will not let you. It shares MOVE's tileset in Game.tscn, so it wears the
	# same generated lattice -- the move range switched off, which is what "walkable, not now" is.
	invalidmove_overlay.modulate = Color(0.78, 0.8, 0.84, 0.5)
	zone_overlay.modulate = ZONE_PATROL_MODULATE
	zone_overlay.visible = false   # authoring-only visual; DevOverlay shows it with the Tile Brush tab
	# PATROL is an authoring aid (DevOverlay shows it with the Tile Brush tab), so it is still a wash.
	# The kinds a player sees are not washed at all since #955: _rebuild_zone_marks draws their rim and
	# emblem, in the kind's live colour (ZoneMarks.colour_of), and hidden_zone_names() says which are drawn.
	zone_layer_map = {
		ZoneManager.Kind.PATROL: zone_overlay,
	}
	# The Tile Brush's picked-zone highlight: a white lift drawn over the kind layers so the picked
	# zone reads against its neighbours. Code-built as a duplicate of zone_overlay (same tileset and
	# transform, no .tscn edit) and appended LAST, so tree order draws it above every zone layer.
	# Authoring-only like PATROL -- set_zone_visibility owns both. Headless Play boards
	# (play/board_builder) supply the overlays as bare Node2Ds: no layer to duplicate, no brush to
	# serve -- the highlight stays null there and redraw_zone_highlight tolerates it.
	if zone_overlay is TileMapLayer:
		zone_highlight_overlay = zone_overlay.duplicate() as TileMapLayer
		zone_highlight_overlay.name = "ZoneHighlightOverlay"
		zone_highlight_overlay.modulate = ZONE_HIGHLIGHT_MODULATE
		zone_highlight_overlay.visible = false
		add_child(zone_highlight_overlay)
	# The bead-path renderer (#258). Code-built (no .tscn edit), above the tile overlays and below
	# unit sprites, the standing rule for board markup.
	_sight_trace_2d = SightTrace2D.new()
	_sight_trace_2d.name = "SightTrace2D"
	_sight_trace_2d.z_index = TERRAIN_Z_INDEX
	add_child(_sight_trace_2d)
	# The aim's travel-order flash (#1057 part 2), over the footprint it whitens: the hover layer's own
	# z, and later in tree order.
	_aim_flash = AimFlash2D.new()
	_aim_flash.name = "AimFlash2D"
	if hover_overlay is CanvasItem:
		_aim_flash.z_index = (hover_overlay as CanvasItem).z_index
	add_child(_aim_flash)
	# The aim's PAYLOAD tiles (#1058 D2b), inset a size smaller. A CHILD of the footprint layer, so it wears
	# the footprint's modulate and z by construction: a watch aim or a player's palette reaches the insets
	# with no second write to forget. Its own tileset, built here rather than copied, because its one tile
	# is generated art. None on a headless Play board, whose overlays are bare Node2Ds.
	if hover_overlay is TileMapLayer:
		_install_payload_overlay()
	# The two range fills under the move layer (#1066), each a duplicate of it, tinted, and placed
	# UNDER it in tree order: your blue, then your red beneath it, then the enemy's purple beneath
	# both. THREAT is inserted first and REACH second, because move_child(x, move_overlay.get_index())
	# puts each new layer directly under the move layer and pushes the previous one further down.
	# Tree order here is the 2D's answer to what the sort numbers say in 3D; the two must agree.
	if move_overlay is TileMapLayer:
		_install_move_grid()
		# ...and each takes a plain FILL tileset back, because MOVE's own draws MoveGrid's lattice
		# since #1069/#1074 and these two are washes (the dev's ruling: only the player's movement
		# range loses its flood). They are duplicated off MOVE for the tree position and the cell
		# metric, so the art has to be put back explicitly. The ATTACK sheet's, whose (0,0) tile is
		# the plain fill ATLAS_COORDS names -- INVALIDMOVE's was borrowed until #1070 gave that layer
		# MOVE's lattice, which is a trap worth knowing about: borrow a tileset only from a layer
		# whose art is a wash by definition.
		threat_overlay = move_overlay.duplicate() as TileMapLayer
		threat_overlay.name = "ThreatOverlay"
		threat_overlay.tile_set = attack_overlay.tile_set
		threat_overlay.modulate = THREAT_MODULATE
		add_child(threat_overlay)
		move_child(threat_overlay, move_overlay.get_index())
		reach_overlay = move_overlay.duplicate() as TileMapLayer
		reach_overlay.name = "ReachOverlay"
		reach_overlay.tile_set = attack_overlay.tile_set
		reach_overlay.modulate = REACH_MODULATE
		add_child(reach_overlay)
		move_child(reach_overlay, move_overlay.get_index())
	_threat_lines_2d = ThreatLines2D.new()
	_threat_lines_2d.name = "ThreatLines2D"
	_threat_lines_2d.z_index = TERRAIN_Z_INDEX
	add_child(_threat_lines_2d)
	# The squad's tethers and range (#1070): the same band as the other board lines, under the units.
	_squad_lines_2d = SquadLines2D.new()
	_squad_lines_2d.name = "SquadLines2D"
	_squad_lines_2d.z_index = TERRAIN_Z_INDEX
	add_child(_squad_lines_2d)
	# The aimed carving's sources (#699) are drawn OVER the aim's red reach, so the flat stroke takes the
	# aim layers' z (AimFlash2D's way), later in tree order; 3D sets it on the floor above every fill.
	_source_edges_2d = SourceEdges2D.new()
	_source_edges_2d.name = "SourceEdges2D"
	if hover_overlay is CanvasItem:
		_source_edges_2d.z_index = (hover_overlay as CanvasItem).z_index
	add_child(_source_edges_2d)
	# ...and its reach brackets (#1319), in the same band.
	_source_reach_2d = SourceReach2D.new()
	_source_reach_2d.name = "SourceReach2D"
	if hover_overlay is CanvasItem:
		_source_reach_2d.z_index = (hover_overlay as CanvasItem).z_index
	add_child(_source_reach_2d)
	# Queued attacks (#1247): the marks in the same band as the other board lines, and their footprints
	# under the range fills -- a plain FILL sheet, THREAT's borrow, placed beneath it in tree order the
	# way its 3D sort sits beneath it.
	_strike_marks_2d = StrikeMarks2D.new()
	_strike_marks_2d.name = "StrikeMarks2D"
	_strike_marks_2d.z_index = TERRAIN_Z_INDEX
	add_child(_strike_marks_2d)
	if threat_overlay != null:
		queued_footprint_overlay = move_overlay.duplicate() as TileMapLayer
		queued_footprint_overlay.name = "QueuedFootprintOverlay"
		queued_footprint_overlay.tile_set = attack_overlay.tile_set
		queued_footprint_overlay.modulate = _ghosted(aim_fill_color())
		add_child(queued_footprint_overlay)
		move_child(queued_footprint_overlay, threat_overlay.get_index())
	# The moments' clock (#367) runs only while one is in the air.
	set_process(false)


# The flat view's half of MoveGrid (#1074): the move tileset's one tile, drawn from the same rule the
# diorama draws at 32 texels, at whatever size this tileset cuts a cell to. Game.tscn keeps a plain
# fill sheet there as a placeholder, because an atlas source needs a texture to hold its tile at all;
# this replaces it before anything is painted. Asked of the source rather than assumed at 16, so the
# grid can never come out a different size from the cell it sits in.
func _install_move_grid() -> void:
	var source := move_overlay.tile_set.get_source(0) as TileSetAtlasSource
	if source == null:
		return
	_move_grid_size = source.texture_region_size.x
	_move_grid_texture = ImageTexture.create_from_image(MoveGrid.image(_move_grid_size))
	source.texture = _move_grid_texture


# A turned MoveGrid knob, flat-view half: a fresh texture on the tileset, which every painted cell
# reads, so the standing range changes in place. BoardOverlays.restyle_grid is the diorama's twin and
# says why it is a new object rather than an in-place update().
func restyle_move_grid() -> void:
	if _move_grid_texture == null:
		return
	_install_move_grid()


func move_grid_texture() -> Texture2D:
	return _move_grid_texture


# The flat view's half of InsetSquare (#1058 D2b): one atlas tile, cut at the footprint's own tile
# size so an inset can never come out a different size from the cell it sits in.
func _install_payload_overlay() -> void:
	var tile_set := TileSet.new()
	tile_set.tile_size = (hover_overlay as TileMapLayer).tile_set.tile_size
	_payload_size = tile_set.tile_size.x
	_payload_source = TileSetAtlasSource.new()
	_payload_source.texture = ImageTexture.create_from_image(InsetSquare.image(_payload_size))
	_payload_source.texture_region_size = tile_set.tile_size
	_payload_source.create_tile(ATLAS_COORDS)
	tile_set.add_source(_payload_source, SOURCE_ID)
	payload_overlay = TileMapLayer.new()
	payload_overlay.name = "PayloadOverlay"
	payload_overlay.tile_set = tile_set
	hover_overlay.add_child(payload_overlay)


# A turned inset knob, flat-view half: a fresh texture, which every painted cell reads.
# BoardOverlays.restyle_inset is the diorama's twin.
func restyle_payload_inset() -> void:
	if _payload_source == null:
		return
	_payload_source.texture = ImageTexture.create_from_image(InsetSquare.image(_payload_size))


func payload_inset_texture() -> Texture2D:
	return _payload_source.texture if _payload_source != null else null


func show_sight_trace(trace: Reach.SightTrace) -> void:
	sight_trace = trace
	sight_trace_version += 1
	_sight_trace_2d.trace = trace
	_sight_trace_2d.queue_redraw()


func clear_sight_trace() -> void:
	if sight_trace == null:
		return   # idempotent -- exit paths spam this; the version only moves on real change
	sight_trace = null
	sight_trace_version += 1
	_sight_trace_2d.trace = null
	_sight_trace_2d.queue_redraw()


# The hovered aim's timing (Conduction.Sweep.steps): the flash plays it. The SAME steps keep the
# running loop, so a re-hover of one aim never restarts the travel.
#
# `insets` are the aim's PAYLOAD tiles (#1058 D2b) -- the ones only what it drops reaches. They are
# painted here rather than through show_overlay because they live and die with the flash: every door
# that takes the flash down takes them with it.
func set_aim_flash(steps: Dictionary[Vector2i, Array], insets: Array[Vector2i] = []) -> void:
	_aim_flash.show_steps(steps, insets)
	if payload_overlay != null:
		payload_overlay.clear()
		draw_cells(payload_overlay, insets, ATLAS_COORDS)


func clear_aim_flash() -> void:
	_aim_flash.clear()
	if payload_overlay != null:
		payload_overlay.clear()


# How white each footprint tile is this frame -- what OverlayMirror copies into the diorama.
func aim_flash_levels() -> Dictionary[Vector2i, float]:
	return _aim_flash.levels()


# The footprint's timing as it was last handed in; empty when nothing is flashing.
func aim_flash_steps() -> Dictionary[Vector2i, Array]:
	return _aim_flash.steps


# The verdict colours' re-apply (#506). Both views read them when the trace is DRAWN, and a trace
# is only drawn when the hovered aim changes -- so tuning a colour with an aim standing still would
# move the slider and nothing else until the pointer did. Re-showing the same trace is the whole
# fix: it repaints the 2D and bumps the version the mirror gates on, which is exactly what a fresh
# hover does. No standing trace means nothing to repaint, and the next one will read the new value.
func restyle_sight_trace() -> void:
	if sight_trace == null:
		return
	show_sight_trace(sight_trace)


# WHO REACHES YOU HERE (#1069). One mark per attacker, each running from where that enemy stands to
# the cell the player is hovering a move onto.
#
# Takes the ATTACKERS and the destination rather than prepared geometry, for the reason slice 2's
# door took intents: the line and what it means then come from one place and cannot be matched up
# wrongly. The caller's job is to ask the threat field who reaches the cell; shaping that into a
# mark is this store's.
func show_reach_lines(attackers: Array[Unit], cell: Vector2i, board: BoardContext) -> void:
	if attackers.is_empty() and reach_line_shafts.is_empty():
		return   # idempotent, like the trace -- the version only moves on real change
	var shafts: Array[PackedVector3Array] = []
	for attacker: Unit in attackers:
		if attacker == null or not is_instance_valid(attacker):
			continue
		shafts.append(ThreatLines2D.segment(attacker.movement.cell, cell, board))
	reach_line_shafts = shafts
	_rebuild_reach_line_marks()


func clear_reach_lines() -> void:
	var none: Array[Unit] = []
	show_reach_lines(none, Vector2i.ZERO, null)


# Re-derive the drawn marks from the shafts. The ONE derivation, so the knob path and the draw path
# cannot disagree about what a mark looks like.
func restyle_reach_lines() -> void:
	if reach_line_shafts.is_empty():
		return
	_rebuild_reach_line_marks()


func _rebuild_reach_line_marks() -> void:
	var built: Array[Array] = []
	for shaft in reach_line_shafts:
		built.append(ThreatLines2D.mark(shaft))
	reach_line_marks = built
	reach_line_version += 1
	_threat_lines_2d.marks = reach_line_marks
	_threat_lines_2d.queue_redraw()


# The queued plan's attacks (#1247), one entry per queue row -- StrikeMarks2D.from_plan's answer.
# Replaced wholesale on every plan refresh; idempotent while nothing is queued.
func show_queued_strikes(entries: Array[Dictionary]) -> void:
	if entries.is_empty() and queued_strikes.is_empty():
		return
	queued_strikes = entries
	_redraw_queued_strikes()


func clear_queued_strikes() -> void:
	var none: Array[Dictionary] = []
	show_queued_strikes(none)


# A mark goes when its own blow lands (volley_struck), not when the pass starts: the same "gone when it
# plays" a move's arrow keeps.
func retire_strike(attack: AttackAction) -> void:
	var kept: Array[Dictionary] = []
	for entry in queued_strikes:
		if not (entry["members"] as Array).has(attack):
			kept.append(entry)
	if kept.size() == queued_strikes.size():
		return
	queued_strikes = kept
	_redraw_queued_strikes()


# The hovered unit, whose marks come to the top (dev, 2026-10-07: both ends).
func set_strike_focus(unit: Unit) -> void:
	var id := 0 if unit == null else unit.get_instance_id()
	if id == _strike_focus_id:
		return
	_strike_focus_id = id
	if not queued_strikes.is_empty():
		_redraw_queued_strikes()


# The hovered unit, or null once it is gone.
func strike_focus() -> Unit:
	return instance_from_id(_strike_focus_id) as Unit if _strike_focus_id != 0 else null


func strike_focus_rank(entry: Dictionary) -> int:
	return StrikeMarks2D.focus_rank(entry, strike_focus())


# A turned badge or footprint knob, or a new palette: every badge is re-baked and both views redrawn.
func restyle_queued_strikes() -> void:
	StrikeMarks2D.clear_badges()
	for entry in queued_strikes:
		var lead: AttackAction = (entry["members"] as Array)[0]
		if lead.actor != null and is_instance_valid(lead.actor):
			entry["colour"] = StrikeMarks2D.colour_of(lead)
	if queued_footprint_overlay != null:
		queued_footprint_overlay.modulate = _ghosted(aim_fill_color())
	_redraw_queued_strikes()


func _redraw_queued_strikes() -> void:
	queued_strike_version += 1
	var ranks: Array[int] = []
	for entry in queued_strikes:
		ranks.append(strike_focus_rank(entry))
	_strike_marks_2d.entries = queued_strikes
	_strike_marks_2d.focus_ranks = ranks
	_strike_marks_2d.queue_redraw()
	if queued_footprint_overlay == null:
		return
	queued_footprint_overlay.clear()
	for entry in queued_strikes:
		var footprint: Array = entry["footprint"]
		if footprint.size() > 1:
			draw_cells(queued_footprint_overlay, footprint, ATLAS_COORDS)


# YOUR unit's attack reach (#1066): every cell it could hit from the one origin its caller names
# (#1069, game.show_player_reach). Its own door rather than a second argument to show_overlay, because it is
# replaced wholesale on every hover change and MOVE is not.
func show_reach(cells: Array[Vector2i]) -> void:
	if reach_overlay == null:
		return
	reach_overlay.clear()
	draw_cells(reach_overlay, cells, ATLAS_COORDS)


func clear_reach() -> void:
	var none: Array[Vector2i] = []
	show_reach(none)


func restyle_reach() -> void:
	if reach_overlay != null:
		reach_overlay.modulate = REACH_MODULATE


# The ENEMY's whole field (#1066): move and reach unioned, for every enemy whose ranges are up. ONE
# door because it is ONE statement -- the split the enemy used to draw is the player's vocabulary now.
func show_threat(cells: Array[Vector2i]) -> void:
	if threat_overlay == null:
		return
	threat_overlay.clear()
	draw_cells(threat_overlay, cells, ATLAS_COORDS)


func clear_threat() -> void:
	var none: Array[Vector2i] = []
	show_threat(none)


func restyle_threat() -> void:
	if threat_overlay != null:
		threat_overlay.modulate = THREAT_MODULATE


# The BOUNDARY of the hovered enemy's whole footprint -- move and reach together, since what the
# stroke answers is "this is the field you are pointing at" and not which tone a cell carries.
#
# One two-point segment per outward-facing cell edge, never chained into loops: a solid stroke is
# identical either way and a chainer is a sorting problem for nothing. Points are in ThreatLines2D's
# TRACE SPACE (cell coordinates, rule height), which is what lets the flat view flatten them and the
# mirror lift them through BoardSpace.trace_point exactly as it lifts an intent line -- so each
# endpoint takes the INSIDE cell's own corner height and the stroke follows a ramp instead of
# floating over it.
func show_focus_outline(cells: Array[Vector2i], board: BoardContext) -> void:
	var segments := outline_segments(cells, board)
	focus_outline = segments
	focus_outline_version += 1
	if _threat_lines_2d != null:
		_threat_lines_2d.outlines = segments
		_threat_lines_2d.queue_redraw()


# THE ONE outline builder (#1070 extracted it from show_focus_outline, when the squad range became its
# second tenant): one segment per outward-facing edge of `cells`, in trace space, each wound with the
# region on its right (see EDGE_CORNERS) so a dashed stroke marches round it one way.
static func outline_segments(cells: Array[Vector2i], board: BoardContext) -> Array[PackedVector3Array]:
	var inside := {}
	for cell in cells:
		inside[cell] = true
	var segments: Array[PackedVector3Array] = []
	for cell: Vector2i in inside:
		for dir: Vector2i in EDGE_CORNERS:
			if inside.has(cell + dir):
				continue
			var points := PackedVector3Array()
			for offset: Vector2i in EDGE_CORNERS[dir]:
				points.append(Vector3(float(cell.x + offset.x),
						_corner_height(cell, offset, board), float(cell.y + offset.y)))
			segments.append(points)
	return segments


func clear_focus_outline() -> void:
	var none: Array[Vector2i] = []
	show_focus_outline(none, null)


func restyle_focus_outline() -> void:
	if focus_outline.is_empty():
		return
	focus_outline_version += 1   # geometry unchanged; the mirror re-pushes for the new colour
	_threat_lines_2d.queue_redraw()


# The aimed carving's materia sources (#699): `sources` is Materia.sources_within_walk's answer, a source
# cell -> the asked elements it offers. One stroke per ELEMENT round its cells, so a vein is one box and
# the river beside a bank one long one. A cell offering two of them (an alkahest vein) is drawn once, in
# the first by AuraRing.WHEEL's order: two strokes on one edge would sit on one plane.
func show_source_edges(sources: Dictionary[Vector2i, Array], board: BoardContext) -> void:
	var by_element: Dictionary = {}
	for cell: Vector2i in sources:
		var element: Elemental.Element = _first_on_the_wheel(sources[cell])
		if not by_element.has(element):
			var cells: Array[Vector2i] = []
			by_element[element] = cells
		(by_element[element] as Array[Vector2i]).append(cell)
	var order: Array = by_element.keys()
	order.sort_custom(func(a: Elemental.Element, b: Elemental.Element) -> bool:
		return _wheel_rank(a) < _wheel_rank(b))
	var groups: Array[Dictionary] = []
	for element: Elemental.Element in order:
		groups.append({"element": element, "cells": by_element[element],
				"segments": outline_segments(by_element[element], board)})
	source_edges = groups
	source_edges_version += 1
	if _source_edges_2d != null:
		_source_edges_2d.groups = groups
		_source_edges_2d.queue_redraw()


func clear_source_edges() -> void:
	if source_edges.is_empty():
		return
	var none: Dictionary[Vector2i, Array] = {}
	show_source_edges(none, null)


# A colour or width knob moved: geometry unchanged, both views redraw a standing outline.
func restyle_source_edges() -> void:
	if source_edges.is_empty():
		return
	source_edges_version += 1
	if _source_edges_2d != null:
		_source_edges_2d.queue_redraw()


# The aimed carving's reach (#1319 slice 3; dev's D4): `cells` are Materia.reach_cells of the cast's
# origin that lie on the board, bracketed in `element`, the one the carving draws on. Both views draw
# this store; the flat view's node holds the flash's clock (source_reach_level).
func show_source_reach(cells: Array[Vector2i], element: Elemental.Element) -> void:
	if cells == source_reach and element == source_reach_element:
		return
	source_reach = cells.duplicate()
	source_reach_element = element
	source_reach_version += 1
	if _source_reach_2d != null:
		_source_reach_2d.show_cells(source_reach, element)


func clear_source_reach() -> void:
	var none: Array[Vector2i] = []
	show_source_reach(none, Elemental.Element.NONE)


# A knob moved: geometry or colour unchanged in the store, both views redraw a standing reach.
func restyle_source_reach() -> void:
	if source_reach.is_empty():
		return
	source_reach_version += 1
	if _source_reach_2d != null:
		_source_reach_2d.queue_redraw()


# How bright the brackets are this frame, 0 to 1: the flat view's clock, read by the 3D mirror.
func source_reach_level() -> float:
	return _source_reach_2d.level_now() if _source_reach_2d != null else 1.0


# The one colour a carving's reach wears: the first of what it draws on, by the wheel.
static func reach_element(elements: Array[Elemental.Element]) -> Elemental.Element:
	return _first_on_the_wheel(elements) if not elements.is_empty() else Elemental.Element.NONE


# An element off the wheel (none is offered today: every source is a sigil element) ranks after it.
static func _wheel_rank(element: Elemental.Element) -> int:
	var at := AuraRing.WHEEL.find(element)
	return at if at >= 0 else AuraRing.WHEEL.size() + int(element)


static func _first_on_the_wheel(offered: Array) -> Elemental.Element:
	var best: Elemental.Element = offered[0]
	for element: Elemental.Element in offered:
		if _wheel_rank(element) < _wheel_rank(best):
			best = element
	return best


static func _corner_height(cell: Vector2i, offset: Vector2i, board: BoardContext) -> float:
	if board == null:
		return 0.0
	return float(Terrain.corner_height(board.corners_at(cell),
			Terrain.VERTEX_CORNERS[-offset]))


# A SQUAD's lines (#1070): the stroke round each `bubbles` entry (a cell set -- Join Squad shows
# several squads' at once) and one tether per `links` entry, {"from": member cell, "to": leader cell,
# "state": SquadLines2D.Strain}. The caller says WHERE each body is drawn, because only it knows which
# of a unit's stand-ins is showing (its projected cell, a hover ghost, a formation ghost); this store
# turns that into geometry, and nothing else does.
#
# `hostile` is the SIDE of the draw (#1109): an enemy squad's lines wear the enemy colour. A draw of
# several sides' squads (an aim catching PLAYER and OTHER, #1710) says each one's: `sides` one per
# bubble, and "hostile" on a link, each falling back to `hostile`.
func show_squad_lines(bubbles: Array, links: Array[Dictionary], board: BoardContext,
		hostile := false, sides: Array[bool] = []) -> void:
	if bubbles.is_empty() and links.is_empty() and squad_outline.is_empty() \
			and squad_tether_chords.is_empty():
		return   # idempotent -- every exit path clears, and the version moves only on real change
	var outline: Array[PackedVector3Array] = []
	var outline_sides: Array[bool] = []
	for b in bubbles.size():
		var cells: Array[Vector2i] = []
		cells.assign(bubbles[b])
		var segments := outline_segments(cells, board)
		outline.append_array(segments)
		for segment in segments:
			outline_sides.append(sides[b] if b < sides.size() else hostile)
	var chords: Array[Dictionary] = []
	for link: Dictionary in links:
		chords.append({"chord": SquadLines2D.chord(link["from"], link["to"], board),
				"state": link.get("state", SquadLines2D.Strain.SOLID),
				"from": link["from"], "to": link["to"], "hostile": bool(link.get("hostile", hostile))})
	squad_outline = outline
	squad_outline_hostile = outline_sides
	squad_tether_chords = chords
	squad_lines_hostile = hostile
	_rebuild_squad_tethers()


func clear_squad_lines() -> void:
	var none: Array[Dictionary] = []
	show_squad_lines([], none, null)


# A tether knob moved: re-derive the strokes from the chords, and repaint both views.
func restyle_squad_lines() -> void:
	_rebuild_squad_tethers()


# THE ONE derivation from chord to strokes, so the draw path and the knob path cannot disagree. It also
# settles the two facts the standing set and the moments decide about each other (#367): which
# standing tethers a draw-in is standing in for, and which moments have a standing tether to hand to.
func _rebuild_squad_tethers() -> void:
	var built: Array[Dictionary] = []
	var drawn: Array[Dictionary] = []
	for entry: Dictionary in squad_tether_chords:
		var tether := {"strokes": SquadLines2D.tether(entry["chord"]), "state": entry["state"],
				"hostile": entry["hostile"]}
		built.append(tether)
		if not _drawing_in(entry["from"], entry["to"]):
			drawn.append(tether)
	for moment: Dictionary in squad_tether_moments:
		moment["standing"] = _has_standing_tether(moment["from"], moment["to"])
	squad_tethers = built
	drawn_squad_tethers = drawn
	squad_lines_version += 1
	if _squad_lines_2d != null:
		_squad_lines_2d.outline = squad_outline
		_squad_lines_2d.outline_hostile = squad_outline_hostile
		_squad_lines_2d.tethers = drawn_squad_tethers
		_squad_lines_2d.hostile = squad_lines_hostile
		_squad_lines_2d.moments = squad_tether_moments
		_squad_lines_2d.refresh()


# --- Membership moments (#367) ------------------------------------------------------------------
# SquadTetherPresenter decides WHICH moments play; this is where they live while they do, the same
# store/two-views shape as the tethers. Each link is {"from": member cell, "to": leader cell,
# "moment": SquadLines2D.Moment, "delay": seconds before it starts, "hostile": whose squad (#1109)}.

func play_tether_moments(links: Array[Dictionary], board: BoardContext) -> void:
	if links.is_empty():
		return
	var now := Time.get_ticks_msec()
	for link: Dictionary in links:
		var entry := {"from": link["from"], "to": link["to"],
				"chord": SquadLines2D.chord(link["from"], link["to"], board),
				"moment": link["moment"], "start_msec": now + int(float(link.get("delay", 0.0)) * 1000.0),
				"standing": false, "hostile": bool(link.get("hostile", false)),
				"leader_died": bool(link.get("leader_died", false)), "survivor": int(link.get("survivor", 0))}
		if link.has("follow"):
			entry["follow"] = int(link["follow"])
			entry["follow_end"] = int(link["follow_end"])
		if link.has("held_by"):
			entry["held_by"] = int(link["held_by"])
			entry["snap"] = INF
		squad_tether_moments.append(entry)
	_rebuild_squad_tethers()
	set_process(true)


func clear_tether_moments() -> void:
	if squad_tether_moments.is_empty():
		return
	squad_tether_moments = []
	_rebuild_squad_tethers()
	set_process(false)


# The moments' clock: a finished one leaves, and the tether it stood in for comes back. A death's
# PULSE flashes whoever it runs to as it arrives (#1104) -- on THIS clock rather than a tween's delay,
# which the modal lock and the kill's hitstop would pull out of step with the light.
func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	var live: Array[Dictionary] = []
	for moment: Dictionary in squad_tether_moments:
		var elapsed := float(now - int(moment["start_msec"])) / 1000.0
		if moment.has("held_by"):
			_await_the_snap(moment, now)
		if moment.has("follow"):
			_follow(moment, elapsed)
		var drawn := SquadLines2D.moment_at(moment["moment"], moment["chord"], elapsed, moment["standing"],
				true, false, SquadLines2D.snap_seconds(moment))
		if int(moment["moment"]) == SquadLines2D.Moment.PULSE and elapsed >= SquadLines2D.PULSE_SECONDS \
				and not moment.get("flashed", false):
			moment["flashed"] = true
			_flash_survivor(int(moment.get("survivor", 0)))
		if not drawn["done"]:
			live.append(moment)
	if live.size() != squad_tether_moments.size():
		squad_tether_moments = live
		_rebuild_squad_tethers()
	if squad_tether_moments.is_empty():
		set_process(false)


# A held break (#1104, the dev's wile e coyote hang) snaps when its attack stamps the hang's end: the
# stamp is the attack's, read here rather than copied at the blow, because the hang starts only when
# the body ARRIVES. An attack that is gone snaps it at once, so a break can never hold for ever.
func _await_the_snap(moment: Dictionary, now: int) -> void:
	var attack := instance_from_id(int(moment["held_by"])) as AttackAction
	var at := now if attack == null else attack.tether_snap_msec
	if at <= 0:
		return
	moment["snap"] = maxf(float(at - int(moment["start_msec"])) / 1000.0, 0.0)
	moment.erase("held_by")


# A break at the ledge RIDES THE BODY there (#1104, the dev off the mockup): until it snaps, the
# shoved body's end of the chord is wherever that body is now, and at the snap it lets go and stays
# put, so the pieces fall from where the body hung. Only x/z move, off the one derivation the sprite
# is placed from; the height stays the struck cell's, which is the lip's -- the height a body holds
# over a hole.
func _follow(moment: Dictionary, elapsed: float) -> void:
	var unit := instance_from_id(int(moment["follow"])) as Unit
	if elapsed >= SquadLines2D.snap_seconds(moment) or unit == null or unit.is_queued_for_deletion():
		moment.erase("follow")
		return
	var chord: PackedVector3Array = moment["chord"]
	var end := int(moment["follow_end"])
	var at := UnitMirror.board_xz(unit)
	chord[end] = Vector3(at.x, chord[end].y, at.y)
	moment["chord"] = chord


# The one a PULSE ran to, if it is still on the board. #217's setting stills the flash with the light.
func _flash_survivor(id: int) -> void:
	if id == 0 or not BoardOverlays.beams_animating():
		return
	var unit := instance_from_id(id) as Unit
	if unit != null and not unit.is_queued_for_deletion():
		unit.visuals.play_loss_flash()


# Is a draw-in, running or waiting its turn, standing in for this pair's tether?
func _drawing_in(from: Vector2i, to: Vector2i) -> bool:
	for moment: Dictionary in squad_tether_moments:
		if moment["moment"] == SquadLines2D.Moment.DRAW_IN and moment["from"] == from and moment["to"] == to:
			return true
	return false


func _has_standing_tether(from: Vector2i, to: Vector2i) -> bool:
	for entry: Dictionary in squad_tether_chords:
		if entry["from"] == from and entry["to"] == to:
			return true
	return false


# The refused click (#1070): pluck every STRAINED tether. A stamp both views read against one clock.
func shake_tethers() -> void:
	tether_shake_msec = Time.get_ticks_msec()
	if _squad_lines_2d != null:
		_squad_lines_2d.shake_started_msec = tether_shake_msec
		_squad_lines_2d.refresh()


# --- The Squad Up count (#1070) -------------------------------------------------------------------
# Three verbs, and game.gd is the only caller: create_squad SHOWS it on every entry (it is re-entered
# after each join, so the number follows the picks), the join that closes the pick SETTLES it, and
# leaving the mode any other way CLEARS it. A settle is the dev's "a brief 3/3, then fade" -- and a
# pick that ends early with room left settles the same way, since the last number is still news.
# A cancel changed nothing, so it just goes.

func squad_count_leader() -> Unit:
	if _squad_count_leader_id == 0:
		return null
	return instance_from_id(_squad_count_leader_id) as Unit


# The squad's size over its capacity, LEADER INCLUDED (dev, 2026-09-23: "how many people can be in the
# squad, total. So we'd always start with a 1/X, because of the leader"). The same two numbers the
# capacity rule itself compares -- members.size() against max_size().
func squad_count_text() -> String:
	var leader := squad_count_leader()
	if leader == null or leader.squad == null:
		return ""
	return "%d/%d" % [leader.squad.get_members().size(), leader.squad.max_size()]


func show_squad_count(leader: Unit) -> void:
	_stop_squad_count_settle()
	_squad_count_leader_id = leader.get_instance_id()
	squad_count_alpha = 1.0
	_draw_squad_count()


func settle_squad_count() -> void:
	if squad_count_leader() == null:
		return
	_stop_squad_count_settle()
	squad_count_alpha = 1.0
	_draw_squad_count()
	_squad_count_settle = create_tween()
	_squad_count_settle.tween_interval(maxf(SQUAD_COUNT_HOLD, 0.0))
	_squad_count_settle.tween_method(_set_squad_count_alpha, 1.0, 0.0, maxf(SQUAD_COUNT_FADE, 0.001))
	_squad_count_settle.tween_callback(_end_squad_count)


# A settle outlives the mode that started it: the join that closes the pick settles the count and
# then _click_picking_target leaves the mode, which lands here.
func clear_squad_count() -> void:
	if is_squad_count_settling():
		return
	_end_squad_count()


func is_squad_count_settling() -> bool:
	return _squad_count_settle != null and _squad_count_settle.is_valid()


func _stop_squad_count_settle() -> void:
	if is_squad_count_settling():
		_squad_count_settle.kill()
	_squad_count_settle = null


func _set_squad_count_alpha(alpha: float) -> void:
	squad_count_alpha = alpha
	_draw_squad_count()


func _end_squad_count() -> void:
	_squad_count_settle = null
	_squad_count_leader_id = 0
	squad_count_alpha = 0.0
	_draw_squad_count()


# The flat view's number: just right of the crown, which sits on the cell centre with no offset.
# Measured from the crown's CANVAS rather than its ink, which is what the diorama does too.
func _draw_squad_count() -> void:
	var leader := squad_count_leader()
	if leader == null or squad_count_alpha <= 0.0:
		if _squad_count_label != null:
			_squad_count_label.visible = false
		return
	if _squad_count_label == null:
		_squad_count_label = Label.new()
		_squad_count_label.name = "SquadCount"
		var style := LabelSettings.new()
		style.font_size = 8
		style.outline_size = 3
		style.outline_color = Color.BLACK
		_squad_count_label.label_settings = style
		_squad_count_label.z_index = HEAD_ICON_Z_INDEX
		_squad_count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_overlay.add_child(_squad_count_label)
	_squad_count_label.text = squad_count_text()
	_squad_count_label.size = _squad_count_label.get_minimum_size()
	_squad_count_label.modulate.a = squad_count_alpha
	var crown: Texture2D = ICON_TEXTURES[OverlayIcon.IconType.CROWN]
	var centre: Vector2 = board_tilemap.map_to_local(leader.get_projected_destination())
	var left: float = centre.x + crown.get_width() * 0.5 + SQUAD_COUNT_GAP * GridUtils.TILE_SIZE
	_squad_count_label.position = Vector2(left, centre.y - _squad_count_label.size.y * 0.5)
	_squad_count_label.visible = true

# What color the reach layer should paint with for this attack -- red for damage, green for a
# heal. A null attack (bare fists) reads as the default/damage color. A WATCH aim paints its own
# colour whatever the attack does; see WATCH_REACH_MODULATE for why the verb outranks the heal fork.
static func attack_reach_color(attack: AttackData, watch := false) -> Color:
	if watch:
		return WATCH_REACH_MODULATE
	if attack != null and attack.heals:
		return _palette_color(AimChannel.HEAL, HEAL_ATTACK_MODULATE)
	return _palette_color(AimChannel.ATTACK, ATTACK_MODULATE)

# The aim FOOTPRINT's fill -- the layer HoverPresenter draws what the current aim would affect on.
static func aim_fill_color(watch := false) -> Color:
	if watch:
		return WATCH_HOVER_MODULATE
	return _palette_color(AimChannel.FOOTPRINT, HOVER_MODULATE)

# One channel of the aim palette the PLAYER has picked (#422). DEFAULT returns `authored` -- the
# static the Game tab tunes -- rather than reading a table row, which is the whole reason the dev's
# knob and the shipped default cannot drift apart. See AIM_PALETTES.
#
# A palette with no row is a table that has fallen behind its enum (tests/ui/test_aim_palette pins
# it). Say so and paint the authored colour: an aim that is the wrong colour is legible, an aim that
# crashed the draw is not.
static func _palette_color(channel: AimChannel, authored: Color) -> Color:
	var picked := PlayerSettings.choice_of(PlayerSettings.Setting.AIM_PALETTE)
	if picked == PlayerSettings.AimPalette.DEFAULT:
		return authored
	if not AIM_PALETTES.has(picked):
		push_error("OverlayManager: aim palette %d has no colours -- falling back to the authored ones"
				% picked)
		return authored
	var row: Dictionary = AIM_PALETTES[picked]
	var painted: Color = row[channel]
	return painted

# Paint BOTH layers of an aim for this attack and this verb (#591). One door rather than two, since
# the reach and the footprint are two halves of one picture and a caller that set only one would
# leave the aim half-dressed.
func set_aim_colors(attack: AttackData, watch := false) -> void:
	_reach_attack = attack
	_aiming_watch = watch
	attack_overlay.modulate = attack_reach_color(attack, watch)
	_apply_aim_fill()

# The footprint layer's paint. Steady since #1057 part 2 retired the breathing layer: the flash only
# ever adds white over it, and reads this colour live rather than holding a copy.
func _apply_aim_fill() -> void:
	hover_overlay.modulate = aim_fill_color(_aiming_watch)


# Re-derive both fills from the aim they were last given. The Game tab calls this after tuning any of
# the four colours: the 3D mirrors these modulates every frame rather than the constants, so without
# this a tuned colour would not show until the player next entered targeting.
func refresh_aim_colors() -> void:
	set_aim_colors(_reach_attack, _aiming_watch)
	restyle_queued_strikes()   # a queued mark wears the same palette (#1247)

# The one door for the attack-reach draw (#258). Membership = the full union, drawn once on
# entering the mode (the inviolable rule); `blocked` cells re-tile to the hatched fill in the same
# pass, so a cell the aim gate would refuse says so up front. Never called during aiming.
func show_attack_reach(cells: Array[Vector2i], blocked: Array[Vector2i]) -> void:
	show_overlay(OverlayType.ATTACK, cells, ATLAS_COORDS)
	draw_cells(attack_overlay, blocked, BLOCKED_ATLAS_COORDS)

func show_overlay(type: int, cells: Array, atlas_coord: Vector2i):
	var layer = overlay_map[type]
	layer.clear()
	draw_cells(layer, cells, atlas_coord)

# PATROL only -- capture zones are objective info, not an authoring overlay. The picked-zone
# highlight is authoring scaffolding too, so it follows the same switch.
#
# TWO inputs, one answer (#231). `.visible` on these layers used to BE the authoring intent,
# and that stopped being true once the 3D mirrored them: Battle3D hides the whole 2D board in
# the 3D view, so the same flag also had to mean "the 2D is rendering at all". Two writers,
# two meanings, one field -- #232's shape exactly. So the intent gets its own name, `.visible`
# becomes the computed render fact, and the 3D mirror reads the INTENT.
func set_zone_visibility(shown: bool) -> void:
	zones_authoring_visible = shown
	_apply_zone_visibility()


# Battle3D's half: whether the 2D board draws at all. Default true, so the flat game and every
# headless fixture are untouched -- only a 3D host ever calls this.
func set_board_rendering(shown: bool) -> void:
	board_rendering = shown
	_apply_zone_visibility()


func _apply_zone_visibility() -> void:
	var shown: bool = zones_authoring_visible and board_rendering
	zone_overlay.visible = shown
	# The highlight is also the play-time leash reveal (#710), so either intent holds it up.
	if zone_highlight_overlay != null:
		zone_highlight_overlay.visible = (zones_authoring_visible or leash_revealed) and board_rendering

# The Tile Brush's picked zone, drawn as a lift over whatever kind layers hold the same cells.
# Empty = no pick (clears the layer).
func redraw_zone_highlight(cells: Array[Vector2i]) -> void:
	if zone_highlight_overlay == null:
		return
	zone_highlight_overlay.clear()
	draw_cells(zone_highlight_overlay, cells, ATLAS_COORDS)


# A play-time reveal of one squad's leash (#710), on the highlight layer the brush's pick uses.
# Stands down while the Tile Brush tab is up so the two writers never fight over the layer.
func reveal_leash(cells: Array[Vector2i]) -> void:
	if zones_authoring_visible:
		return
	leash_revealed = not cells.is_empty()
	redraw_zone_highlight(cells)
	_apply_zone_visibility()


func clear_leash() -> void:
	if not leash_revealed:
		return
	leash_revealed = false
	var none: Array[Vector2i] = []
	redraw_zone_highlight(none)
	_apply_zone_visibility()


func restyle_leash() -> void:
	if zone_highlight_overlay != null:
		zone_highlight_overlay.modulate = ZONE_HIGHLIGHT_MODULATE

# One method for every zone kind. A kind a player sees goes into drawn_zones, the store both views
# draw marks from; an authoring kind is washed on its registered layer. `hidden` drops zones that are
# done with (a captured point stops glowing) without needing a second redraw entry point.
func redraw_zones(zones: ZoneManager, hidden: Array[String] = []) -> void:
	for layer in zone_layer_map.values():
		layer.clear()
	var drawn: Array[Dictionary] = []
	for name in zones.zone_names():
		if hidden.has(name):
			continue
		var kind: ZoneManager.Kind = zones.kind_of(name)
		if not ZoneManager.AUTHORING_KINDS.has(kind):
			drawn.append({"name": name, "kind": kind, "cells": zones.cells_in(name)})
		var layer = zone_layer_map.get(kind)
		if layer == null:
			continue
		draw_cells(layer, zones.cells_in(name), ATLAS_COORDS)
	if drawn != drawn_zones:
		drawn_zones = drawn
		drawn_zones_version += 1
	_rebuild_zone_marks()


# A zone-mark knob moved (#955): the sprites hold the art they were built with, so build them again.
func restyle_zone_marks() -> void:
	_rebuild_zone_marks()


# Light every drawn zone of `kind`, or none (#955 part 3). A hover is a discrete event, so the
# version moves and both views rebuild only when the lit kind changes.
func set_lit_zone_kind(kind: int) -> void:
	if kind == lit_zone_kind:
		return
	lit_zone_kind = kind
	drawn_zones_version += 1
	_rebuild_zone_marks()


func is_lit(zone: Dictionary) -> bool:
	return lit_zone_kind != MissionRules.NO_ZONE and int(zone["kind"]) == lit_zone_kind


# The kinds drawn_zones holds -- what the objectives panel may light or visit.
func drawn_zone_kinds() -> Array[int]:
	var kinds: Array[int] = []
	for zone in drawn_zones:
		var kind := int(zone["kind"])
		if not kinds.has(kind):
			kinds.append(kind)
	return kinds


# The flat view's zone marks (#955): per drawn zone cell, the SAME rim texture the diorama draws,
# sized to this tileset's own tile, plus one emblem per zone on the cell ZoneMarks picks, all in the
# kind's colour. Sprites for the watch marks' reason: a tile layer holds one tile per cell, and the rim
# differs from cell to cell. The wall is the diorama's alone.
func _rebuild_zone_marks() -> void:
	for sprite in _zone_sprites:
		if is_instance_valid(sprite):
			sprite.queue_free()
	_zone_sprites.clear()
	if board_tilemap == null or icon_overlay == null:
		return
	var tile := Vector2.ONE * ZoneMarks.TEXELS
	var grid := board_tilemap as TileMapLayer
	if grid != null and grid.tile_set != null:
		tile = Vector2(grid.tile_set.tile_size)
	var art_scale := tile / float(ZoneMarks.TEXELS)
	for zone in drawn_zones:
		var kind: ZoneManager.Kind = zone["kind"]
		var cells: Array[Vector2i] = []
		cells.assign(zone["cells"])
		var colour := ZoneMarks.colour_of(kind)
		var masks := ZoneMarks.cell_masks(cells)
		var lit := is_lit(zone)
		for cell: Vector2i in masks:
			var rim := Sprite2D.new()
			rim.texture = ZoneMarks.texture(masks[cell], lit)
			rim.modulate = colour
			rim.scale = art_scale
			rim.z_index = ZONE_MARK_Z_INDEX
			rim.position = board_tilemap.map_to_local(cell)
			icon_overlay.add_child(rim)
			_zone_sprites.append(rim)
		var emblem := Sprite2D.new()
		emblem.texture = ZoneMarks.emblem_of(kind)
		emblem.modulate = colour
		emblem.z_index = RING_Z_INDEX
		emblem.position = board_tilemap.map_to_local(ZoneMarks.emblem_cell(cells))
		icon_overlay.add_child(emblem)
		_zone_sprites.append(emblem)


# The aim's live feedback on the UNITS it would hit: their sprites pulse, while the red reach layer
# never changes. The tiles say it separately, by flashing in travel order (set_aim_flash) -- every
# footprint since #1057 part 2, where only an attack that hit the ground used to pulse its tiles.
# Diffed against the previous set, not restarted: this runs on every hover change, and killing a
# tween per mouse-move strobes.
func set_target_pulse(units: Array[Unit]) -> void:
	for unit in _pulsing_units:
		if is_instance_valid(unit) and not units.has(unit):
			unit.visuals.stop_pulse()
	for unit in units:
		if is_instance_valid(unit) and not _pulsing_units.has(unit):
			unit.visuals.start_pulse()
	_pulsing_units = units.duplicate()

# Flash the cells a CELL pick is offering (#116). It pulses the pick layer's own modulate rather than
# adding a channel of its own: the 3D mirror reads that modulate every frame, so one tween moves both
# stacks -- the same reason set_aim_colors needs no 3D twin.
#
# The base is CAPTURED at start rather than read off ATTACK_MODULATE, and that is load-bearing: this
# layer's colour is DERIVED from the aimed attack (set_aim_colors forks heal-green, and the watch verb), so
# restoring a constant would repaint the reach the next time targeting opened. Idempotent, because
# game.exit_current_mode clears every pulse unconditionally and a pick may end without one running.
func set_pick_flash(on: bool) -> void:
	if on == (_pick_flash != null):
		return
	if on:
		_pick_flash_base = attack_overlay.modulate
		var peak := Color(_pick_flash_base.r, _pick_flash_base.g, _pick_flash_base.b, PICK_FLASH_ALPHA)
		_pick_flash = Pulse.start(self, attack_overlay, &"modulate", _pick_flash_base, peak,
			PICK_FLASH_PERIOD)
	else:
		Pulse.stop(_pick_flash, attack_overlay, &"modulate", _pick_flash_base)
		_pick_flash = null

# The typed local is load-bearing: a bare [] literal passed to an Array[Unit] parameter fails at
# RUNTIME, not parse time (CLAUDE.md "Sharp edges").
func clear_target_pulse() -> void:
	var none: Array[Unit] = []
	set_target_pulse(none)

func show_hover_move_path(move: MoveAction):
	clear_hover_move_path()
	hover_move_preview = move
	draw_path_arrows(hover_move_preview)
	hover_move_preview.set_preview_z_index(MoveAction.HOVERED_ARROW_Z_INDEX)
	
func clear_hover_move_path():
	if hover_move_preview != null:
		hover_move_preview.clear_preview_sprites()
		hover_move_preview = null
	for m in hover_move_previews:
		m.clear_preview_sprites()
	hover_move_previews.clear()
	clear_hover_ghosts()


# A stand-in where the pointer is, for every unit a hovered move would place (#1069) -- one for a
# single move, one per member for a formation. Replaced wholesale on each call, like every other
# hover-scoped markup in this file, and taken down by clear_hover_move_path, which every branch
# that draws a candidate already calls first.
func show_hover_ghosts(moves: Array[MoveAction]) -> void:
	clear_hover_ghosts()
	for move: MoveAction in moves:
		if move == null or move.actor == null or not is_instance_valid(move.actor):
			continue
		var sprite := Sprite2D.new()
		sprite.texture = move.actor.get_move_texture()
		sprite.global_position = GridUtils.cell_world(board_tilemap, move.destination)
		sprite.z_index = Unit.BASE_SPRITE_INDEX
		sprite.modulate = PROJECTED_MODULATE
		sprite.offset = Vector2i(0, -8)
		projected_unit_overlay.add_child(sprite)
		hover_ghost_sprites.append(sprite)


func clear_hover_ghosts() -> void:
	for sprite: Sprite2D in hover_ghost_sprites:
		if is_instance_valid(sprite):
			sprite.queue_free()
	hover_ghost_sprites.clear()

# Plan-time preview of pending deposits (Law #2 — the board shows the ignite/entrenchment BEFORE
# you execute). Takes {"cell": Vector2i, "state": Terrain.TileState} entries (mirrors
# show_knockback_preview's shape) so each deposit draws its OWN icon — was BURNING-only until
# Burrow (#84) made a second previewable state real. Ephemeral: redrawn on plan change.
# A {"cell", "gas": Gas.Kind} entry is a gas the pass leaves (#508), drawn with the kind's own puff;
# a {"cell", "clears_gas"} entry is a cell an Air hit disperses (#1335). The {"cell", "pace", ...}
# entries of a time verb (#1311) draw one badge per cell, as the live board does.
#
# The ghost draws OVER the aim fill (#894): an open aim ghosts what it would leave, and a fire laid where
# it hits lands on the very tiles the fill covers. So it takes the hover layer's z, and wins the tie by
# tree order (IconOverlay follows HoverOverlay, and ArrowIconOverlay follows it, so arrows still win
# theirs). Live terrain state stays at TERRAIN_Z_INDEX.
func show_terrain_preview(deposits: Array) -> void:
	clear_terrain_preview()
	var ghost_z := TERRAIN_Z_INDEX
	if hover_overlay is CanvasItem:
		ghost_z = (hover_overlay as CanvasItem).z_index
	var marks := {}
	for deposit in deposits:
		if deposit.has("pace"):
			var at: Vector2i = deposit["cell"]
			var here: Dictionary = marks.get(at, {})
			here[deposit["substance"]] = Pace.mark(deposit["pace"], deposit["rounds"])
			marks[at] = here
			continue
		var icon: Texture2D = null
		if deposit.has("clears_gas"):
			icon = GAS_CLEARED_ICON
		elif deposit.has("gas"):
			var kind: Gas.Kind = deposit["gas"]
			icon = GasPuffArt.icon(kind)
		else:
			var state: Terrain.TileState = deposit["state"]
			icon = TERRAIN_STATE_ICONS.get(state, null)
		if icon == null:
			continue
		var cell: Vector2i = deposit["cell"]
		var sprite := Sprite2D.new()
		sprite.texture = icon
		sprite.global_position = GridUtils.cell_world(board_tilemap, cell)
		sprite.z_index = ghost_z
		sprite.modulate = TERRAIN_PREVIEW_MODULATE
		icon_overlay.add_child(sprite)
		terrain_preview_sprites.append(sprite)
	for cell: Vector2i in marks:
		var badge := _time_mark_badge(cell, Pace.strongest(marks[cell]), ghost_z)
		if badge != null:
			badge.modulate = TERRAIN_PREVIEW_MODULATE
			terrain_preview_sprites.append(badge)

# One cell's time-mark badge (#1311), or null for NORMAL (nothing to show).
func _time_mark_badge(cell: Vector2i, kind: Pace.Kind, z: int) -> Sprite2D:
	if not TIME_MARK_ICONS.has(kind):
		return null
	var sprite := Sprite2D.new()
	sprite.texture = TIME_MARK_ICONS[kind]
	sprite.global_position = GridUtils.cell_world(board_tilemap, cell) + TIME_MARK_OFFSET
	sprite.z_index = z
	icon_overlay.add_child(sprite)
	return sprite

func clear_terrain_preview() -> void:
	for sprite in terrain_preview_sprites:
		if is_instance_valid(sprite):
			sprite.queue_free()
	terrain_preview_sprites.clear()

# One entry per SHOVE ({"target", "path", "to", "removed"}), in resolve order. A unit can be shoved
# more than once in a plan (#105 — two maces, or a mace plus a counter), so this draws an arrow PER
# HIT but at most ONE ghost per target, at the cell the chain ends on. The trail draws the
# resolver's own `knockback_path` (#259) — a landing tumble can bend a shove once, so the old
# endpoints-plus-direction reconstruction can no longer describe it (and its `while cursor != to`
# was an infinite loop for any bent pair). A REMOVED target (shoved into a void) gets a trail and
# neither ghost nor hide: its sprite stays where it stands, matching the unpublished projection.
# `holds` are the cells where a target's weight held a whole shove (#1186): each gets the hold icon
# in the trail's tint and nothing else, since that unit stays put. Riding the trail's array and
# parent is what clears, retints and mirrors it.
func show_knockback_preview(shoves: Array, holds: Array[Vector2i] = []) -> void:
	clear_knockback_preview()

	var marked := {}
	for cell in holds:
		if marked.has(cell):
			continue
		marked[cell] = true
		knockback_preview_sprites.append(_create_arrow_sprite(cell, PATH_HELD, KNOCKBACK_MODULATE))

	var final_cell := {}   # Unit -> Vector2i; entries arrive in resolve order, so the last one wins
	var removed := {}      # Unit -> bool, same last-one-wins
	for shove in shoves:
		final_cell[shove["target"]] = shove["to"]
		removed[shove["target"]] = shove.get("removed", false)

	for shove in shoves:
		# The WHOLE trail, cell by cell, through the same texture pick a planned move uses (#126).
		var path: Array[Vector2i] = shove["path"]
		var landing: int = shove.get("landing_index", path.size() - 1)
		var trail := _draw_arrow_trail(path, KNOCKBACK_MODULATE)
		for i in trail.size():
			# The AIRBORNE geometry, riding each sprite for the 3D mirror (#259 rework) — the
			# flat canvas can't draw height, but the trail must not pretend the flight hugs the
			# ground: cells before the landing are flown at the launch cell's level, and the
			# landing cell is where the flight meets the world again.
			if i < landing:
				trail[i].set_meta("kb_air_from", path[0])
			elif i == landing:
				trail[i].set_meta("kb_drop_from", path[0])
			# The removal is the END OF THE TRAIL, never the end of the FLIGHT (#969). It was keyed
			# on `landing` while a hole could only ever be flown into, and a tumble can now run off
			# into one -- which puts the hole several cells past the landing and would otherwise
			# dress the ramp the flight came down on instead. The two indices are the same cell for
			# every shove that could remove before this ticket, so nothing already drawn moves.
			if i == trail.size() - 1 and shove.get("removed", false):
				trail[i].set_meta("kb_removed", true)
				# No flat arrowhead on a hole: the pointer alone says where it went. The
				# sprite keeps its meta so the 3D mirror still hangs the pointer off it.
				trail[i].texture = null
			# The 3D drop pointer's clothes and hanger (#431): every step past the first carries
			# the trail's own straight rail texture -- turned vertical, a rail has no cardinal
			# identity, so the EW cut serves every direction -- and the step INTO this cell, which
			# names the EDGE the mirror measures the two surfaces across. Every cell, not just the
			# landing: a tumble that bottoms out at a lip drops a second time, and only the edge
			# each cell was entered by can say so.
			if i > 0:
				trail[i].set_meta("kb_rail_texture",
						_get_path_segment_atlas(Vector2i.LEFT, Vector2i.RIGHT))
				trail[i].set_meta("kb_dir", path[i] - path[i - 1])
			knockback_preview_sprites.append(trail[i])

	# Hide each real sprite while its ghost stands in at the FINAL landing cell — the same pairing
	# redraw_projected_units uses for moves (set_projected hides, show_projected_unit draws).
	for target in final_cell:
		if removed.get(target, false):
			continue   # nothing stands in a hole — the trail and the KILL row say where it went
		var unit: Unit = target
		unit.visuals.set_projected(true)
		knockback_hidden_units.append(unit)
		var ghost := Sprite2D.new()
		ghost.texture = unit.get_move_texture()
		ghost.global_position = GridUtils.cell_world(board_tilemap, final_cell[target])
		ghost.z_index = Unit.BASE_SPRITE_INDEX
		ghost.modulate = PROJECTED_MODULATE
		ghost.offset = Vector2i(0, -8)
		projected_unit_overlay.add_child(ghost)
		knockback_preview_sprites.append(ghost)
		knockback_ghost_by_unit[unit] = ghost

func clear_knockback_preview() -> void:
	for unit in knockback_hidden_units:
		if is_instance_valid(unit):
			# Hand back what the move ghost owes, not "shown": one flag hides for both ghosts (#1574).
			unit.visuals.set_projected(_move_ghost_hides(unit))
	knockback_hidden_units.clear()
	for sprite in knockback_preview_sprites:
		if is_instance_valid(sprite):
			sprite.queue_free()
	knockback_preview_sprites.clear()
	knockback_ghost_by_unit.clear()

# Re-tint a preview that is already up, so the Game-tab knob is not a slider that moves nothing
# until the next shove (#324's lesson). TRAIL sprites only -- the same parent test OverlayMirror
# forks on -- because the ghosts in that array wear PROJECTED_MODULATE and are not part of the
# trail. A sprite whose texture was nulled (a void removal) is re-tinted too: the 3D drop pointer
# copies its modulate, so it still carries the colour even with nothing to draw flat.
func restyle_knockback_trail() -> void:
	for node in knockback_preview_sprites:
		if not is_instance_valid(node):
			continue
		if node.get_parent() == arrow_icon_overlay:
			node.modulate = KNOCKBACK_MODULATE

func show_planned_path(unit: Unit, move: MoveAction):
	if planned_move_by_unit.has(unit):
		var old_move: MoveAction = planned_move_by_unit[unit]
		old_move.clear_preview_sprites()
		
	planned_move_by_unit[unit] = move
	redraw_planned_paths()

func clear_planned_path(unit: Unit):
	if planned_move_by_unit.has(unit):
		var move: MoveAction = planned_move_by_unit[unit]
		move.clear_preview_sprites()
	
	planned_move_by_unit.erase(unit)
	redraw_planned_paths()

# A move's markup -- its path ARROW and its destination GHOST -- ends at one moment, and this is it
# (#558). Two doors reach that moment: the move was CANCELLED (game._on_unit_action_cancelled) or it
# was CARRIED OUT (OrderExecutor, as each unit arrives). One lifetime with two routes in, rather than
# two markers whose clears drift apart -- which is what left a ghost sitting on top of its own unit
# for the rest of the squad's pass while the arrow went at the first step.
#
# planned_move_by_unit is the DURABLE half: both redraw_* rebuild from it, so freeing the sprites
# alone is undone by the next redraw.
func clear_move_markup(unit: Unit) -> void:
	clear_planned_path(unit)
	clear_projected_unit(unit)

func clear_all_planned_paths():
	clear_hover_move_path()
	
	for move: MoveAction in planned_move_by_unit.values():
		move.clear_preview_sprites()
	planned_move_by_unit.clear()

func redraw_planned_paths():
	for action: MoveAction in planned_move_by_unit.values():
		action.clear_preview_sprites()
		
	for action in planned_move_by_unit.values():
		draw_path_arrows(action)

func create_unit_icon(unit: Unit, type: OverlayIcon.IconType) -> OverlayIcon:
	if unit == null:
		return null
		
	if not icons_by_unit.has(unit):
		icons_by_unit[unit] = {}
		
	if icons_by_unit[unit].has(type):
		return icons_by_unit[unit][type]
		
	var icon := ICON_SCENE.instantiate()
	icon_overlay.add_child(icon)
	icon.setup(ICON_TEXTURES[type], unit, board_tilemap, type)
	icon.position = board_tilemap.map_to_local(icon.current_cell())
	_style_icon(icon, unit)

	icons_by_unit[unit][type] = icon
	return icon

# Presentation only: the TINT and Z a marker wears. Never the texture -- ICON_TEXTURES above is that
# one answer and setup applies it, so this cannot become a second place a marker's art comes from.
# What genuinely varies per UNIT is the squad hue, and only membership rings carry one; the crown
# keeps its authored gold over the head so it never fights the palette.
func _style_icon(icon: OverlayIcon, unit: Unit) -> void:
	# A live pulse OWNS modulate (#442), the same yield UnitVisuals.set_highlighted makes for the
	# target pulse. Z is not animated, so it is still safe to set.
	if icon.icon_type == OverlayIcon.IconType.SQUADMEMBER:
		icon.sprite.z_index = RING_Z_INDEX
		if not icon.is_pulsing():
			icon.sprite.modulate = _ring_base(unit)
	elif icon.icon_type == OverlayIcon.IconType.GUARD_WARD:
		icon.sprite.z_index = RING_Z_INDEX + 1   # underfoot with the squad ring, and above it
		icon.sprite.scale = Vector2.ONE * GUARD_RING_SCALE
		# Yields to a live pulse for #442's reason, even though nothing pulses this channel yet:
		# the rule is "a pulse owns modulate", and a branch that ignores it is the one that breaks
		# the day someone pulses a ward mark.
		if not icon.is_pulsing():
			icon.sprite.modulate = GUARD_RING_COLOR
	else:
		icon.sprite.z_index = HEAD_ICON_Z_INDEX
		if icon.icon_type == OverlayIcon.IconType.FINISHED:
			icon.sprite.position.y = -FINISHED_ICON_RISE
		if not icon.is_pulsing():
			icon.sprite.modulate = Color.WHITE

# What a ring RESTS at -- one expression, so the pulse's base, its restore-on-stop and the ordinary
# style all read the same answer.
func _ring_base(unit: Unit) -> Color:
	var hue: Color = unit.squad.ring_hue if unit.squad != null else Color.WHITE
	return Color(hue.r, hue.g, hue.b, SQUAD_RING_ALPHA)

# The rings that say "you may click this" (#442's join-squad flow). A SET rather than a per-unit
# call, and diffed rather than restarted, for the reason set_target_pulse is: restarting a live
# pulse every time the caller re-runs strobes it, and drops it out of phase with its neighbours.
func set_ring_pulse(units: Array[Unit]) -> void:
	for unit in _pulsing_rings:
		if is_instance_valid(unit) and not units.has(unit):
			_stop_ring_pulse(unit)
	for unit in units:
		if not is_instance_valid(unit):
			continue
		var icon := _ring_icon(unit)
		if icon != null:
			var base := _ring_base(unit)
			icon.start_pulse(Color(minf(base.r * SQUAD_RING_PULSE_GAIN, 1.0),
					minf(base.g * SQUAD_RING_PULSE_GAIN, 1.0),
					minf(base.b * SQUAD_RING_PULSE_GAIN, 1.0), 1.0))
	_pulsing_rings = units.duplicate()

# The typed local is load-bearing: a bare [] literal passed to an Array[Unit] parameter fails at
# RUNTIME, not parse time (CLAUDE.md "Sharp edges") -- clear_target_pulse's own note.
func clear_ring_pulse() -> void:
	var none: Array[Unit] = []
	set_ring_pulse(none)

func _stop_ring_pulse(unit: Unit) -> void:
	var icon := _ring_icon(unit)
	if icon != null:
		icon.stop_pulse(_ring_base(unit))

func _ring_icon(unit: Unit) -> OverlayIcon:
	if not icons_by_unit.has(unit):
		return null
	var icon := icons_by_unit[unit].get(OverlayIcon.IconType.SQUADMEMBER) as OverlayIcon
	return icon if is_instance_valid(icon) else null

# The Moods tab's ring-opacity slider restyles markers already on screen; walking the store here
# keeps the panel ignorant of icon lifecycle.
func restyle_squad_markers() -> void:
	for unit in icons_by_unit.keys().duplicate():
		if not is_instance_valid(unit):
			_purge_unit_entry(unit)
			continue
		for icon: OverlayIcon in icons_by_unit[unit].values():
			if is_instance_valid(icon):
				_style_icon(icon, unit)

func clear_unit_icon(unit: Unit, type: OverlayIcon.IconType):
	if not icons_by_unit.has(unit):
		return
		
	if not icons_by_unit[unit].has(type):
		return
		
	var icon: OverlayIcon = icons_by_unit[unit][type]
	if is_instance_valid(icon):
		icon.hide()
		icon.queue_free()
	
	icons_by_unit[unit].erase(type)
	if icons_by_unit[unit].is_empty():
		icons_by_unit.erase(unit)

func clear_unit_icons(unit: Unit):
	if not icons_by_unit.has(unit):
		return
		
	for type in icons_by_unit[unit].keys().duplicate():
		clear_unit_icon(unit, type)
	
func clear_unit_icon_types(types: Array[OverlayIcon.IconType]):
	for unit in icons_by_unit.keys().duplicate():
		if not is_instance_valid(unit):
			_purge_unit_entry(unit)
			continue
		for type in types:
			clear_unit_icon(unit, type)

# Every armed, unspent Guard on the board: a shield under the WARD, and an arrow from the blocker
# pointing at it (#450). #414 shipped the same shield at both ends, which said the pair was linked
# but never which way round -- and the direction was readable only off the queue row, i.e. exactly
# not during the enemy phase, when a standing reaction is the thing you need to read.
#
# One redraw owns both halves because they are one marker: same source (live ward state), same
# lifetime, so there is no moment either can be right while the other is stale. Its own redraw
# rather than a clause in redraw_squad_unit_icons: a Guard is not selection markup and must stay on
# screen through the enemy phase -- that is the whole point of a standing reaction being telegraphed.
# Called from the moments the state can move: a pass settling, a faction's turn starting, a board
# load, and a plan change (the arrows are static sprites where the shield is an OverlayIcon that
# re-reads its own cell every frame, so a queued move would walk one and leave the other behind).
# Both views get it free -- OverlayMirror gives it a ground layer of its own.
#
# Deliberately NOT routed through #435's standing_rings_drawer, though the two are adjacent: that
# Callable exists because redraw_squad_unit_icons clears the CROWN/SQUADMEMBER channel WHOLE and has
# to put back squads other than the one being drawn. This channel is nobody else's to clear, and its
# contents are derived from live ward state rather than from a player setting. Two questions, and
# the day a third marker wants to stand is the day to generalise -- not before (Law #4 cuts both ways).
func redraw_guard_wards(units: Array[Unit]) -> void:
	clear_unit_icon_types([OverlayIcon.IconType.GUARD_WARD])
	_clear_guard_links()
	for unit in units:
		if not is_instance_valid(unit) or unit.guard == null:
			continue
		if unit.guard.spent or not unit.guard.is_intact():
			continue   # a used Guard protects nobody; drawing it would promise cover that is gone
		create_unit_icon(unit.guard.ward, OverlayIcon.IconType.GUARD_WARD)
		_draw_guard_link(unit, unit.guard.ward)

# The tick over every unit whose squad has finished (#1776). Handed the whole set, so a unit that
# stopped qualifying loses its tick here; game.refresh_finished_marks is the one caller.
func redraw_finished_marks(units: Array[Unit]) -> void:
	clear_unit_icon_types([OverlayIcon.IconType.FINISHED])
	for unit in units:
		create_unit_icon(unit, OverlayIcon.IconType.FINISHED)

# The blocker's half of the mark: the shared path-arrow trail, one step long, aimed at the ward.
# The SAME arrows a move draws (dev call) rather than a bespoke connector -- the tail under the
# blocker is what says "this one is doing the covering", so the blocker needs no icon of its own.
#
# PROJECTED cells, the same expression OverlayIcon.current_cell() reads, so the shield and the arrow
# structurally cannot point at different cells (#308 -- derived, never copied).
#
# Drawn only across ONE ORTHOGONAL STEP, which is the arrow atlas's limit rather than a rule about
# Guard: _path_arrow_texture has no tile for a diagonal or a gap and falls to PATH_ERROR. Manhattan
# range 1 (Abilities.GUARD_BASE_RANGE) always satisfies it, but guard_range is authored per-content
# and a shove can already drag a live pair apart -- and a pair with no drawable link still keeps its
# shield, so nothing goes silent. A longer link needs an interpolated path or a drawn line; that is
# the day to build one, not before.
func _draw_guard_link(blocker: Unit, ward: Unit) -> void:
	guard_link_sprites.append_array(_guard_link_trail(blocker, ward, GUARD_LINK_MODULATE))

# The trail itself, shared by the armed pair and the queued ghost so the two can never disagree
# about where a link runs or when there is one to run.
func _guard_link_trail(blocker: Unit, ward: Unit, tint: Color) -> Array[Sprite2D]:
	var none: Array[Sprite2D] = []
	var from := blocker.get_projected_destination()
	var to := ward.get_projected_destination()
	if GridUtils.manhattan_distance(from, to) != 1:
		return none
	var trail := _draw_arrow_trail([from, to], tint)
	# The head STOPS SHORT, so the ward's cell is the shield's (#450 round 2). The trail is exactly
	# two sprites here -- a start tile on the blocker and the head on the ward -- and only the head
	# moves; the tail stays put, so the link still visibly crosses between the pair.
	#
	# A sub-cell position is honest in BOTH views, which is the whole reason this is available:
	# OverlayMirror._anchor_px keeps the sprite's true pixels through BoardSpace.of_pixels and snaps
	# only the cell it looks the surface tilt up by. Contrast SCALE and OFFSET, which _marker does
	# not carry at all -- nudging either would move the flat board and leave 3D behind (#414's art
	# fix, and the reason GUARD_RING_SCALE has no knob).
	if trail.size() == 2:
		var back := Vector2(from - to) * GridUtils.TILE_SIZE * GUARD_LINK_HEAD_INSET
		trail[1].global_position += back
	return trail

func _clear_guard_links() -> void:
	for sprite in guard_link_sprites:
		if is_instance_valid(sprite):
			sprite.queue_free()
	guard_link_sprites.clear()

# Plan-time preview of Guards that are QUEUED but not yet armed (#450 part 2). Every other queued
# verb previews -- a move gets arrows and a ghost, an ignite gets a ghosted icon -- and a Guard was
# the odd one out, visible only as a queue row until you pressed Execute.
#
# The SAME two marks the armed pair wears, at the ghost alpha the board already uses for "planned,
# not yet real" (TERRAIN_PREVIEW_MODULATE's). Drawing them identically would be the board telling
# the player they are covered when they are not yet, which is the question #450 left open; borrowing
# the existing alpha rather than inventing a second one is the rest of the answer.
#
# Takes {"blocker": Unit, "ward": Unit} entries, show_terrain_preview's shape -- the caller decides
# which Guards are still pending, since only a resolved plan knows.
func show_guard_preview(pairs: Array) -> void:
	clear_guard_preview()
	for pair in pairs:
		var blocker: Unit = pair["blocker"]
		var ward: Unit = pair["ward"]
		if not is_instance_valid(blocker) or not is_instance_valid(ward):
			continue
		var shield := Sprite2D.new()
		shield.texture = ICON_TEXTURES[OverlayIcon.IconType.GUARD_WARD]
		shield.global_position = GridUtils.cell_world(board_tilemap, ward.get_projected_destination())
		shield.z_index = RING_Z_INDEX + 1        # the armed shield's plane, so the two read as one mark
		shield.scale = Vector2.ONE * GUARD_RING_SCALE
		shield.modulate = _ghosted(GUARD_RING_COLOR)
		icon_overlay.add_child(shield)
		guard_preview_icons.append(shield)
		guard_preview_links.append_array(_guard_link_trail(blocker, ward, _ghosted(GUARD_LINK_MODULATE)))

func clear_guard_preview() -> void:
	for sprite in guard_preview_icons + guard_preview_links:
		if is_instance_valid(sprite):
			sprite.queue_free()
	guard_preview_icons.clear()
	guard_preview_links.clear()

# ONE answer to how ghosted a plan-time mark is, derived from the ignite preview's alpha rather than
# restated -- a second ghosting constant is a second answer to "does the board mean this yet".
# Multiplied into the live tint, so a tuned Guard colour carries into its own ghost.
func _ghosted(tint: Color) -> Color:
	return Color(tint.r, tint.g, tint.b, tint.a * TERRAIN_PREVIEW_MODULATE.a)

# The Game tab's colour knob re-applying to links already on screen (restyle_knockback_trail's
# shape). Re-tints rather than redrawing: this manager has no unit list to rebuild the pairs from.
func restyle_guard_link() -> void:
	for sprite in guard_link_sprites:
		if is_instance_valid(sprite):
			sprite.modulate = GUARD_LINK_MODULATE

# The channel is cleared whole, so everything that should be on it after this call has to be drawn
# by it: the STANDING set first, then the squad the caller is actually about (which may already be
# in that set -- create_unit_icon is idempotent, so the overlap costs nothing).
# Every armed, unspent watch on the board (#413), marked on every cell it covers, BOTH DIRECTIONS —
# yours to the enemy and theirs to you. Axiom 4's telegraph: a watch is never a surprise, and the
# victim staying undirected is what keeps it a puzzle rather than a warning label.
#
# `watches` is THE store and this is its only writer; the 2D sprites below and OverlayMirror's
# 3D markers are two projections of its cells, never two derivations (the parallel-stacks rule).
# Called from the same three moments the ward markers are: a pass settling, a faction's turn
# starting, and a board load.
func redraw_watch_marks(units: Array[Unit], plan: ResolvedPlan = null) -> void:
	watches = []
	watch_cells = []
	for unit in units:
		if not is_instance_valid(unit) or unit.watch == null:
			continue
		if not unit.watch.is_armed():
			continue   # a spent or cancelled watch threatens nobody; drawing it would promise a shot that is gone
		# THE PLAN'S VERDICT WINS OVER THE LIVE WATCH (#810). A queued blow that will break this
		# watch has not landed yet, so the live flag still reads armed -- and drawing the footprint
		# anyway would promise a shot the player's own plan has already cancelled (Law #2). `plan`
		# is optional because two call sites legitimately have none: a board load and a turn start,
		# where no plan is live and the live flags ARE the whole answer.
		if plan != null and _plan_breaks_watch(unit, plan):
			continue
		# The ANCHOR rule, asked of the LIVE cell here because this draws settled state — the
		# resolver asks the same predicate of a threaded one mid-pass. One rule, two positional
		# sources, exactly as GuardWard.in_range is asked by three callers.
		if not unit.watch.is_anchored(unit.movement.cell):
			continue
		watches.append(unit.watch)
		for cell in unit.watch.footprint:
			if not watch_cells.has(cell):
				watch_cells.append(cell)
	_rebuild_watch_sprites()

# The marked watches covering this cell, in board order — what a tile's Inspect names.
func watches_covering(cell: Vector2i) -> Array[Watch]:
	var out: Array[Watch] = []
	for watch in watches:
		if watch.covers(cell):
			out.append(watch)
	return out

# Does this pass end that unit's watch? Reads the pass's own COPY, which is where the resolver
# records it -- never a second derivation of the rule (Law #4). A watch the pass FIRED counts too:
# spent is an ending like cancelled, and a fired watch threatens nobody either.
func _plan_breaks_watch(unit: Unit, plan: ResolvedPlan) -> bool:
	for watch in plan.watches:
		if watch.watcher == unit:
			return not watch.is_armed()
	return false

# The 2D projection. Sprites rather than a tile layer because a TileMapLayer holds ONE tile per cell
# and would evict whatever range fill is already there — the same rule that keeps target-pick marks
# off the reach layer.
func _rebuild_watch_sprites() -> void:
	for sprite in _watch_sprites:
		if is_instance_valid(sprite):
			sprite.queue_free()
	_watch_sprites.clear()
	if board_tilemap == null or icon_overlay == null:
		return
	for cell in watch_cells:
		var sprite := Sprite2D.new()
		sprite.texture = WATCH_MARK_TEXTURE
		sprite.modulate = WATCH_MARK_COLOR
		sprite.scale = Vector2.ONE * WATCH_MARK_SCALE
		# The ward mark's band: above terrain state and the squad rings, below units. Left at the
		# default 0 this drew UNDER a frost icon and under a membership ring, i.e. the one marker
		# you must not miss yielding to ambient markup -- #346's rule inverted.
		#
		# DECLARED 2D/3D ASYMMETRY (#292), from the #450 merge: 3D now sorts watch(10) above the ward
		# LINK(9) and shield(8), but 2D has no integer left between this band(3) and the units(4), so
		# all three sit here and tree order decides -- and ArrowIconOverlay is a later sibling than
		# IconOverlay, so the link wins in 2D and the watch wins in 3D on a cell carrying both. Two
		# 16px marks on one cell; a shared band is what #450's own comment already accepted for the
		# shield. Fixing it means re-banding 2D markup, not tuning a number here.
		sprite.z_index = RING_Z_INDEX + 1
		sprite.position = board_tilemap.map_to_local(cell)
		icon_overlay.add_child(sprite)
		_watch_sprites.append(sprite)

# Re-apply the tuned look to marks that are already standing (the GameKnobs sweep). Restyle rather
# than rebuild: the CELLS have not moved, only how loud they are, and the 3D mirror reads the
# statics directly so it needs nothing here.
func restyle_watch_marks() -> void:
	for sprite in _watch_sprites:
		if not is_instance_valid(sprite):
			continue
		sprite.modulate = WATCH_MARK_COLOR
		sprite.scale = Vector2.ONE * WATCH_MARK_SCALE
	# The QUEUED ghosts derive from the same pair, so they restyle here too or the knob moves the
	# armed marks and silently leaves the plan-time ones wearing the old colour (#264's born-dead
	# slider, in half).
	for sprite in watch_preview_sprites:
		if not is_instance_valid(sprite):
			continue
		sprite.modulate = _ghosted(WATCH_MARK_COLOR)
		sprite.scale = Vector2.ONE * WATCH_MARK_SCALE

# Plan-time preview of watches that are QUEUED but not yet armed (#591), the Guard preview's shape
# one channel over (#450 part 2). Every other queued verb previews -- a move gets arrows and a ghost,
# an ignite gets a ghosted icon, a Guard gets a ghosted pair -- and a declared watch was the odd one
# out, visible only as a queue row until you pressed Execute.
#
# The SAME mark the armed footprint wears, at the ghost alpha the board already means "planned, not
# yet real" by. Drawing them identically would be the board promising a threat that is not standing
# yet, which is the question #450 left open and answered the same way.
#
# The caller decides which watches are still pending, since only a resolved plan knows; cells already
# under an ARMED watch are skipped by the caller too, so an overlap draws one mark rather than two.
func show_watch_preview(cells: Array[Vector2i]) -> void:
	clear_watch_preview()
	if board_tilemap == null or icon_overlay == null:
		return
	for cell in cells:
		var sprite := Sprite2D.new()
		sprite.texture = WATCH_MARK_TEXTURE
		sprite.modulate = _ghosted(WATCH_MARK_COLOR)
		sprite.scale = Vector2.ONE * WATCH_MARK_SCALE
		sprite.z_index = RING_Z_INDEX + 1   # the armed mark's plane, so the two read as one mark
		sprite.position = board_tilemap.map_to_local(cell)
		icon_overlay.add_child(sprite)
		watch_preview_sprites.append(sprite)

func clear_watch_preview() -> void:
	for sprite in watch_preview_sprites:
		if is_instance_valid(sprite):
			sprite.queue_free()
	watch_preview_sprites.clear()

func redraw_squad_unit_icons(squad: Squad):
	clear_unit_icon_types([OverlayIcon.IconType.CROWN, OverlayIcon.IconType.SQUADMEMBER])
	standing_rings_drawer.call()
	draw_squad_unit_icons(squad)

# What ONE squad's markers ARE: a ring on every member, the crown on its leader. Split out of the
# redraw above so the standing-ring sweep (game.refresh_squad_rings) can draw many squads without
# each one wiping the last -- the alternative was a second copy of this pair, which is how the two
# would have drifted.
#
# The membership gate lives HERE rather than at the call sites (#441): a ring means "this unit is in
# a squad with somebody", so a solo squad has nothing to say on this channel -- and two of the three
# callers had no gate, which put a ring tinted with the UNDEALT ring_hue sentinel (Color.WHITE) under
# solo units between AI turns. A sentinel that can reach the screen is being read as a colour.
# The crown rides the same gate on purpose: a solo unit leads nobody, which is the rule
# _on_squad_became_active already applied to its own crown.
func draw_squad_unit_icons(squad: Squad) -> void:
	if squad == null or not squad.has_squadmates():
		return
	for member in squad.get_members():
		create_unit_icon(member, OverlayIcon.IconType.SQUADMEMBER)
		if member == squad.get_leader():
			create_unit_icon(member, OverlayIcon.IconType.CROWN)
				
func clear_selection_overlays():
	move_overlay.clear()
	attack_overlay.clear()
	hover_overlay.clear()
	invalidmove_overlay.clear()
	# The squad's lines are selection markup like the fills they replaced (#1070).
	clear_squad_lines()
	# ...and the aimed carving's source outline (#699) goes with the reach it is drawn over.
	clear_source_edges()
	clear_source_reach()
	# The player's reach goes with the move layer it belongs to (#1066) -- they are two halves of
	# one answer about one unit, and a red halo outliving its blue names nobody. The THREAT layer
	# is deliberately NOT here: an enemy field is up because of a key or a pin, not a selection.
	if reach_overlay != null:
		reach_overlay.clear()

# The live terrain state on the board (#50). Drawn from TerrainStateManager after execution,
# NOT cleared by clear_selection_overlays (or any selection change) — a burning tile stays burning regardless of what
# you click. Its own sprite dict, so the icon/overlay clears never touch it.
func redraw_terrain_live(states: TerrainStateManager) -> void:
	_clear_terrain_live()
	for state in TERRAIN_STATE_ICONS:
		var icon: Texture2D = TERRAIN_STATE_ICONS[state]
		for cell in states.cells_with(state):
			var sprite := Sprite2D.new()
			sprite.texture = icon
			sprite.global_position = GridUtils.cell_world(board_tilemap, cell)
			sprite.z_index = TERRAIN_Z_INDEX
			icon_overlay.add_child(sprite)
			terrain_live_sprites.append(sprite)
	# The time marks (#1311), after the states so a badge draws over its cell's icon.
	var paces := states.to_paces_dict()
	for cell: Vector2i in paces:
		var badge := _time_mark_badge(cell, Pace.strongest(paces[cell]), TERRAIN_Z_INDEX)
		if badge != null:
			terrain_live_sprites.append(badge)

func _clear_terrain_live() -> void:
	for sprite in terrain_live_sprites:
		if is_instance_valid(sprite):
			sprite.queue_free()
	terrain_live_sprites.clear()

func draw_cells(layer: TileMapLayer, cells: Array, atlas_coord: Vector2i):
	for cell in cells:
		layer.set_cell(cell, SOURCE_ID, atlas_coord)

func draw_path_arrows(move: MoveAction):
	var tint := _arrow_modulate(move)

	# Hold-position is move-specific semantics, so it stays out of the shared trail: there is no
	# path to draw, only an error marker when the hold itself is refused.
	if move.is_hold_position:
		if not move.is_valid:
			move.add_preview_sprite(_create_arrow_sprite(move.destination, PATH_ERROR, tint))
		return

	for sprite in _draw_arrow_trail(move.get_move_path(), tint):
		move.add_preview_sprite(sprite)

# ONE arrow trail, drawn cell by cell -- the seam for ANY effect that walks a unit along a path
# (#126 follow-up; planned moves and knockback shoves are the two callers today). Returns the
# sprites rather than tracking them, because lifetime differs per caller -- a move's arrows die
# with its MoveAction, a shove's with clear_knockback_preview -- so ownership stays the caller's.
# An empty path draws nothing; a single-cell path draws PATH_ERROR (a trail that goes nowhere is
# a bug worth seeing, and the texture pick below needs a neighbour to aim at).
func _draw_arrow_trail(path: Array[Vector2i], tint: Color) -> Array[Sprite2D]:
	var sprites: Array[Sprite2D] = []
	if path.is_empty():
		return sprites
	if path.size() == 1:
		sprites.append(_create_arrow_sprite(path[0], PATH_ERROR, tint))
		return sprites
	for i in range(path.size()):
		sprites.append(_create_arrow_sprite(path[i], _path_arrow_texture(path, i), tint))
	return sprites

# Which arrow tile belongs at path[i]: start / segment / arrowhead. Split from the trail drawer
# above only because the two answer different questions (texture vs sprites); every caller should
# go through _draw_arrow_trail. Corners are legal -- _get_path_segment_atlas knows them -- so the
# trail is not limited to straight lines; non-CARDINAL steps fall to PATH_ERROR (an atlas limit).
func _path_arrow_texture(path: Array[Vector2i], i: int) -> Texture2D:
	var current := path[i]
	if i == 0:
		return _get_start_atlas(path[i + 1] - current)
	if i == path.size() - 1:
		return _get_arrowhead_atlas(current - path[i - 1])
	return _get_path_segment_atlas(path[i - 1] - current, path[i + 1] - current)

func _get_arrowhead_atlas(dir: Vector2i) -> Texture2D:
	match dir:
		Vector2i.UP:
			return PATH_ARROW_UP
		Vector2i.RIGHT:
			return PATH_ARROW_RIGHT
		Vector2i.DOWN:
			return PATH_ARROW_DOWN
		Vector2i.LEFT:
			return PATH_ARROW_LEFT
		_:
			return PATH_ERROR
			
func _get_start_atlas(dir: Vector2i) -> Texture2D:
	match dir:
		Vector2i.UP:
			return PATH_START_UP
		Vector2i.DOWN:
			return PATH_START_DOWN
		Vector2i.LEFT:
			return PATH_START_LEFT
		Vector2i.RIGHT:
			return PATH_START_RIGHT
		_:
			return PATH_ERROR
			
func _get_path_segment_atlas(from_dir: Vector2i, to_dir: Vector2i) -> Texture2D:
	#Horizontal
	if _dirs_match(from_dir, to_dir, Vector2i.LEFT, Vector2i.RIGHT):
		return PATH_HORIZONTAL
	
	#Vertical
	if _dirs_match(from_dir, to_dir, Vector2i.UP, Vector2i.DOWN):
		return PATH_VERTICAL
		
	#Corners
	if _dirs_match(from_dir, to_dir, Vector2i.UP, Vector2i.RIGHT):
		return PATH_UP_RIGHT
	if _dirs_match(from_dir, to_dir, Vector2i.RIGHT, Vector2i.DOWN):
		return PATH_DOWN_RIGHT
	if _dirs_match(from_dir, to_dir, Vector2i.DOWN, Vector2i.LEFT):
		return PATH_DOWN_LEFT
	if _dirs_match(from_dir, to_dir, Vector2i.LEFT, Vector2i.UP):
		return PATH_UP_LEFT

	return PATH_ERROR

#Just to keep my cases tighter
func _dirs_match(a: Vector2i, b: Vector2i, dir1: Vector2i, dir2: Vector2i) -> bool:
	return (a == dir1 and b == dir2) or (a == dir2 and b == dir1)
	
# Arrow tint, worst-first: refused, following-but-falling-behind (Case 1), keeping formation.
# Separate from _create_arrow_sprite because the knockback preview draws the same arrows for a
# shove, which has no MoveAction to ask.
func _arrow_modulate(move: MoveAction) -> Color:
	if not move.is_valid:
		return INVALID_ARROW_MODULATE
	if move.is_trailing:
		return TRAILING_ARROW_MODULATE
	return MOVE_ARROW_MODULATE

func _create_arrow_sprite(cell: Vector2i, texture: Texture2D, tint: Color) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.z_index = MoveAction.ARROW_BASE_Z_INDEX
	sprite.global_position = GridUtils.cell_world(board_tilemap, cell)
	sprite.modulate = tint
	arrow_icon_overlay.add_child(sprite)
	return sprite
	
func on_hovered_unit_changed(previous_unit: Unit, new_unit: Unit):
	if previous_unit != null and is_instance_valid(previous_unit):
		set_unit_path_hovered(previous_unit, false)
	
	if new_unit != null and is_instance_valid(new_unit):
		set_unit_path_hovered(new_unit, true)
	set_strike_focus(new_unit if new_unit != null and is_instance_valid(new_unit) else null)

func set_unit_path_hovered(unit: Unit, hovered: bool):
	if not planned_move_by_unit.has(unit):
		return
		
	var move: MoveAction = planned_move_by_unit[unit]
	move.set_preview_z_index(MoveAction.HOVERED_ARROW_Z_INDEX if hovered else MoveAction.ARROW_BASE_Z_INDEX)
	
func show_projected_unit(unit: Unit, cell: Vector2i):
	clear_projected_unit(unit)
	
	var sprite := Sprite2D.new()
	sprite.texture = unit.get_move_texture()
	sprite.global_position = GridUtils.cell_world(board_tilemap, cell)
	sprite.z_index = Unit.BASE_SPRITE_INDEX
	
	#Planning sprite modulation
	sprite.modulate = PROJECTED_MODULATE
	var offset = Vector2i(0, -8)
	sprite.offset = offset
	projected_unit_overlay.add_child(sprite)
	projected_unit_sprites[unit] = sprite

# Whichever ghost is standing in for this unit, from EITHER store -- a queued move's or a predicted
# shove's. Both hide the real sprite (UnitVisuals.set_projected), so a caller that only knew about
# the move ghost wrote its highlight to a node nobody can see: hovering the queue row for an attack
# that knocks its target back lit nothing at all, in the flat view and the diorama alike.
func _ghost_for(unit: Unit) -> Sprite2D:
	var sprite: Sprite2D = projected_unit_sprites.get(unit)
	if sprite == null:
		sprite = knockback_ghost_by_unit.get(unit)
	return sprite if is_instance_valid(sprite) else null

func has_projected_unit(unit: Unit) -> bool:
	return _ghost_for(unit) != null

# The queue-row highlight on a ghost: the real sprite's HIGHLIGHT_MODULATE, opaque, so the one knob
# moves both. Yields to a hover flash, the ladder UnitVisuals.sync_flashes states.
static func projected_highlight() -> Color:
	return Color(UnitVisuals.HIGHLIGHT_MODULATE, 1.0)

func set_projected_unit_highlighted(unit: Unit, value: bool) -> void:
	var sprite := _ghost_for(unit)
	if sprite == null or _ghost_hover_tween(sprite) != null:
		return
	sprite.modulate = projected_highlight() if value else PROJECTED_MODULATE

# The hover flash on the ghost standing in for a unit (#1251), UnitVisuals.set_hover_flash's twin and
# idempotent the same way: HoverPresenter asks every frame. Bound to the ghost, so a redraw that frees
# the ghost ends it, and the next frame's ask starts it on the new one. Yields to the refusal flash.
func set_projected_unit_flashing(unit: Unit, on: bool) -> void:
	var ghost := _ghost_for(unit)
	if ghost == null:
		return
	var running := _ghost_hover_tween(ghost)
	var alarm: Tween = ghost.get_meta(GHOST_FLASH_META) if ghost.has_meta(GHOST_FLASH_META) else null
	var want := on and not (alarm != null and alarm.is_running())
	if want == (running != null):
		return
	if want:
		ghost.modulate = GHOST_FLASH_REST   # opaque at once, not after the first ramp
		ghost.set_meta(GHOST_HOVER_META, Pulse.start(ghost, ghost, &"modulate", GHOST_FLASH_REST,
				Color(UnitVisuals.HOVER_FLASH_MODULATE, 1.0), UnitVisuals.HOVER_FLASH_RAMP,
				UnitVisuals.HOVER_FLASH_HOLD, UnitVisuals.HOVER_FLASH_REST))
	else:
		_drop_ghost_flash(ghost)

# Every standing ghost flash dropped, so a turned knob reaches it: the next frame's ask rebuilds them.
func restyle_ghost_flashes() -> void:
	for unit: Variant in projected_unit_sprites.keys() + knockback_ghost_by_unit.keys():
		if is_instance_valid(unit):
			var ghost := _ghost_for(unit as Unit)
			if ghost != null:
				_drop_ghost_flash(ghost)

func _ghost_hover_tween(ghost: Sprite2D) -> Tween:
	if not ghost.has_meta(GHOST_HOVER_META):
		return null
	var tween: Tween = ghost.get_meta(GHOST_HOVER_META)
	return tween if tween != null and tween.is_valid() else null

func _drop_ghost_flash(ghost: Sprite2D) -> void:
	var running := _ghost_hover_tween(ghost)
	if ghost.has_meta(GHOST_HOVER_META):
		ghost.remove_meta(GHOST_HOVER_META)
	if running != null:
		Pulse.stop(running, ghost, &"modulate", PROJECTED_MODULATE)

# The refusal flash on the ghost standing in for a unit, whose real sprite is hidden (#1150). The
# tween is bound to the ghost, so a redraw that frees the ghost ends the flash with it. It outranks
# the hover flash, which the next frame's ask brings back once this has played.
func play_projected_unit_invalid_flash(unit: Unit) -> void:
	var ghost := _ghost_for(unit)
	if ghost == null:
		return
	_drop_ghost_flash(ghost)
	if ghost.has_meta(GHOST_FLASH_META):
		var previous: Tween = ghost.get_meta(GHOST_FLASH_META)
		if previous != null and previous.is_valid():
			previous.kill()
		ghost.position = ghost.get_meta(GHOST_REST_META)
	else:
		ghost.set_meta(GHOST_REST_META, ghost.position)
	ghost.modulate = PROJECTED_MODULATE
	var tween := ghost.create_tween()
	tween.set_parallel(true)
	UnitVisuals.tween_invalid_flash(tween, ghost, PROJECTED_MODULATE, ghost.get_meta(GHOST_REST_META))
	ghost.set_meta(GHOST_FLASH_META, tween)

func clear_projected_unit(unit: Unit):
	if not projected_unit_sprites.has(unit):
		return
	
	var sprite: Sprite2D = projected_unit_sprites[unit]
	
	if is_instance_valid(sprite):
		sprite.hide()
		sprite.queue_free()
		
	projected_unit_sprites.erase(unit)
	
# A key can be a unit freed since its ghost was drawn, which clear_projected_unit's typed parameter
# cannot take, so a freed key is dropped here (_purge_unit_entry's shape).
func clear_all_projected_sprites():
	for unit in projected_unit_sprites.keys().duplicate():
		if not is_instance_valid(unit):
			var sprite: Variant = projected_unit_sprites[unit]
			if is_instance_valid(sprite):
				(sprite as Node).queue_free()
			projected_unit_sprites.erase(unit)
			continue
		clear_projected_unit(unit)
		
func redraw_projected_units():
	clear_all_projected_sprites()

	for unit in planned_move_by_unit.keys().duplicate():
		var move: MoveAction = planned_move_by_unit[unit]
		if not is_instance_valid(unit):
			move.clear_preview_sprites()
			planned_move_by_unit.erase(unit)
			continue

		var hides := _move_ghost_hides(unit)
		unit.visuals.set_projected(hides)
		if hides:
			show_projected_unit(unit, move.destination)

# Does a queued move's ghost stand in for this unit? The one spelling, which the shove preview asks too
# when it lets go (#1574).
func _move_ghost_hides(unit: Unit) -> bool:
	var move: MoveAction = planned_move_by_unit.get(unit)
	return move != null and move.is_valid

func handle_unit_death(unit: Unit):
	clear_unit_icons(unit)
	clear_planned_path(unit)
	clear_projected_unit(unit)
	if hover_move_preview != null and hover_move_preview.actor == unit:
		clear_hover_move_path()
		
#Untyped parameter on purpose: freed objects cannot pass a typed Unit parameter
func _purge_unit_entry(unit):
	if not icons_by_unit.has(unit):
		return
	for icon in icons_by_unit[unit].values():
		if is_instance_valid(icon):
			icon.queue_free()
	icons_by_unit.erase(unit)
	
func show_hover_move_paths(moves: Array[MoveAction]):
	clear_hover_move_path()
	hover_move_previews = moves
	for m in hover_move_previews:
		draw_path_arrows(m)
		m.set_preview_z_index(MoveAction.HOVERED_ARROW_Z_INDEX)
