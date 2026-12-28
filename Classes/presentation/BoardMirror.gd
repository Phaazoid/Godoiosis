extends Node3D
class_name BoardMirror

# The Battle3D board mirror (#215 / #176 stage 4a): paints the 3D GridMap from the
# LIVE 2D grid — the hidden game is the authority, this only reads.
#
# THE HILLS HAVE ARRIVED (#273). This mirrored flat, column height 1, on the stated promise that
# "the diorama's hills arrive when the rules do" — they did, in #257, and became authorable in
# #260. A cell now writes its whole COLUMN: the surface block repeated down to a shared floor
# (min(0, lowest painted level), so a dip has a bottom rather than a hole), and a ramp adds the
# generated wedge ONE level above its own, since a level-E block occupies [E..E+1] and a ramp
# whose elevation is its LOW side must slope from E+1 to E+2.
#
# The heights are PASSED IN, never looked up: the caller already holds the store, and this mirror
# reaching back into the game for it would be the second answer to "how tall is this cell".
#
# WHICH BLOCK a cell gets is two questions, and Kind was answering both until #250:
#   surface  — what the top face looks like. The 2D answers this with the tile's
#              ATLAS COORDS, so item_for_cell asks the same thing (Law #4: mirror
#              the question, not a field downstream of it). Four grass variants are
#              four looks, and a fence stops being drawn as a tree.
#   material — what the cell is made of, i.e. the side/wall texture. Still Kind,
#              which is the vocabulary that is actually good at it.
# KIND_TO_ITEM survives as the DECLARED FALLBACK for tiles the meshlib has no item
# for (multi-cell art, flipped alternatives, an atlas newer than the generator run),
# so a cell can never come out with no block at all.
#
# PROPS stand up (#255), and HOW they stand up is the tile's authored `prop_shape` (#264).
# The generator bakes a standing tile's top face as bare ground — so a tree is drawn ONCE,
# standing, not also lying flat under itself — and this mirror plants the object on it:
#   BILLBOARD  a camera-facing sprite. Thin, symmetric things: lamps, trees.
#   CUBE/FACETED/ROUND  real geometry from the meshlib, sides wearing the tile's own art and a
#              GENERATED top face. Volumetric things: crates, chests, rocks, barrels — the class the
#              dev judged "so odd" as billboards, because a 3/4 drawing has no top to show.
#   PLANE      real geometry too, but thin and DIRECTIONAL: a fence (#263). Which way it runs is the
#              tile's authored `wall_edges` mask, and the generator bakes that into the tile's OWN
#              mesh — so nothing here holds a yaw, and a fence is planted by the same
#              _make_prop_block that plants a crate.
#   TUFT       walkable ground with things growing ON it (#280) — one small camera-facing sprite
#              PER DRAWN CLUSTER, each planted where the art puts it in the cell. Its top face is
#              the one the generator SPECKLES rather than leaving as the bare kind base, since the
#              plants were cut out of that tile and must stand on the field they came from.
# Same per-cell reconcile for all of them, and the lantern borrows the torch's light.
#
# Fire-state cells get SEVERAL animated flames + a real OmniLight —
# the dev's "fire casts light" wish, and since #324 an effect rather than a torch sprite
# borrowed for terrain: a sheet of pixel frames off gen_lookdev_assets.gd, scattered over
# the cell so the CELL burns instead of a sprite standing in the middle of it, stepped and
# flickered by this node's own _process. Which cells burn is TerrainStateManager.burning_cells
# — the one enumeration form (Terrain.gd: "no reader may enumerate fire members itself").
# There is one fire since #890 retired BLAZE, so #174's one-texture ruling has nothing left to
# reconcile: a fire that never goes out is now BURNING on ground that is not fuel, and it looks
# like what it is. Making a long-lived fire read fiercer is a design call, not a free win.
#
# COVER cells (#326) stand up the same way, and that is why they live HERE rather than
# on Layer.TERRAIN with the frost icon: a terrain STATE whose art draws OBJECTS takes
# fire's route — this mirror owns its 3D form and OverlayMirror keeps only the plan-time
# preview icon. The bumps themselves are #280's TUFT decomposition (one billboard per
# drawn cluster, planted where the art puts it), pointed at the state's own icon.
#
# BOTH halves are LIVE as of #231, and both reconcile per cell rather than
# rebuilding. refresh_states() used to be re-read only at a turn boundary — a
# declared v1 approximation that made mid-pass ignitions late and made a flame
# that rendered wrong appear to "come back at the end of the turn". It is now
# polled (OverlayMirror, the poll-don't-wire doctrine), so a marker survives
# untouched across frames and allocation is proportional to fire CHANGES, which
# is normally none — strictly cheaper than the free-everything it replaces.
# sync() is the terrain twin: a per-cell diff against the live 2D grid, driven
# while the dev brush can paint, so painting shows up without an F2.

# Two declared skips, with opposite meanings: NONE (an authored tile with no kind)
# still renders ground via FALLBACK_ITEM rather than a hole; VOID (#259) renders NO
# column at all — the absence of the block is the hole (see reconcile_cell).
const KIND_TO_ITEM: Dictionary[Terrain.Kind, int] = {
	Terrain.Kind.GRASS: 0,
	Terrain.Kind.ROCK: 1,
	Terrain.Kind.DIRT: 3,
	Terrain.Kind.MUD: 4,
	Terrain.Kind.WATER: 5,
	Terrain.Kind.TREE: 6,
	# TALL_GRASS (#891) has no block of its own in the hand-picked 0-8 range and wants none: this
	# table is the FALLBACK, and the grass block is the honest stand-in for ground the meshlib has
	# no item for. A real tall-grass cell draws its own generated item off its atlas coords.
	Terrain.Kind.TALL_GRASS: 0,
}
const FALLBACK_ITEM := 3  # dirt

# The ramp wedges the generator emits (#273, per-CLIMB since #427 slice 2). NAMES, not ids, for the
# reason item_for_tile is name-keyed: gen_lookdev_assets.gd writes them under these exact strings, so
# the mapping cannot drift from the artifact it maps. The full-level entry keeps its original name
# because Scenes/LookDev/LookDev.tscn's diorama references it.
# The GENERIC fallback cap per climb and shape — the mesh a cell gets when its own tile has none
# (an empty cell, a rotated alternative, multi-cell art, or a prop painted onto sloped ground).
# The wedge pair keeps its historical names so the Stage-0 dirt meshes are untouched.
const RAMP_ITEM_NAMES: Dictionary[int, String] = {
	1: "dirt_ramp_rise1",
	Terrain.UNITS_PER_LEVEL: "dirt_ramp",
}

# The invisible upper rows of a wedge (#427 slice 2). A 45 degree wedge is ONE item spanning
# UNITS_PER_LEVEL rows, and BoardPicker reads a column's height from which rows are OCCUPIED — so
# without a filler above it a ramp is clickable to mid-slope only, which is a regression a gentler
# slope would have hidden. Draws nothing; it exists to make occupancy match geometry.
const RAMP_FILL_ITEM_NAME := "ramp_fill"

# THE BASIN TWIN (#654): the same water block, wearing a material that lets the water shader drop its
# top half by the basin depth. One per FLAT water item, named off it, so the mirror
# finds a twin by asking the meshlib rather than by knowing which items are water. It ends in
# "_block" on purpose: the meshlib laws sort items by NAME, and a twin is a ground block, never a cap.
const BASIN_TWIN_SUFFIX := "_basin_block"

# THE BURIED BLOCK (#1773): a plain box wearing one side material all over, drawn for every row of a
# column below its surface block. A tile's own block carries a rim of GROUND art round its top edge
# (BoardSpace.SIDE_RIM), which is right at the surface and a flashing line at every layer under it.
# One per side texture and named off it, because a buried top is never seen. Water has none: its rim
# already wears the body. Ends in "_block" for the reason a twin does.
const BURIED_BLOCK_SUFFIX := "_buried_block"

# Which way the authored wedge already climbs, in board space: its high edge is at -Z, and -Z is
# north. Every other rise is this rotated.
const RAMP_MESH_HIGH_SIDE := Vector3(0.0, 0.0, -1.0)
# The terrain fire sheet (#324): FLAME_FRAMES frames left to right, generated by
# tools/lookdev/gen_lookdev_assets.gd. NOT the torch's texture, which is a lamp on a wall and was
# only ever standing in here. The frame count is the sheet's own layout, so it is a const beside
# the path rather than a knob — retuning it would mean re-cutting the art.
const FLAME_TEXTURE_PATH := "res://Art/LookDev/fire_flame.png"
const FLAME_FRAMES := 8

# Flame knobs (aesthetics get a knob, not a guess). See _make_fire for how lift and gap
# interact — the flame is CLAMPED off the ground, the knob cannot sink it back in. Every knob
# BAKED INTO A FLAME rebuilds what is already standing (_rebuild_fires), because the fire poll only
# reconciles when the BURNING SET changes: without that a slider moves and nothing on the board
# does until the next ignition, which is the one failure that makes a tuning knob worthless.
@export var flame_lift := 0.35: set = _set_flame_lift
@export var flame_size := Vector2(0.5, 0.7): set = _set_flame_size

# How many flames a burning cell stands up, and how far off its centre they sit. One quad in the
# middle of a 1x1 square reads as a sprite standing ON a tile; several spread across it read as a
# tile that is ON FIRE (#324). Index 0 is the tall one, the rest ride a ring of this radius.
@export var flame_count := 3: set = _set_flame_count
@export var flame_spread := 0.26: set = _set_flame_spread

# Frames per second, and how hard the light breathes (0 = a steady lamp). Both live: the animation
# loop re-reads them every frame, so they need no rebuild.
@export var flame_fps := 10.0
@export var flame_flicker := 0.17

# How far each flame is pushed TOWARD THE CAMERA, in cells (#298). A unit sprite and a flame on one
# cell are both Y-billboards through the same point, i.e. the same plane, and Y is the one axis that
# cannot separate two vertical coplanar planes — so the separation has to be along the view. Applied
# per frame from the live camera rather than baked, which is what makes it hold under free orbit.
@export var flame_camera_offset := 0.10

# The game-side half of the animation decision: the authored game constant (a GameKnobs row), ON by
# default. The player's photosensitivity choice (#217) ANDs on top of it in _flame_animating(), the
# single composed reader — one reader, two declared answers. Off, or the setting on, leaves the fire
# on a steady frame at steady light — a still flame, never a missing one, which is what #217
# requires of every toggle-off state. Deliberately NOT a preset value: an accessibility choice is
# the player's, and a mission's look must not re-decide it.
@export var flame_animated := true
# Minimum clearance between the flame's bottom edge and the tile's top face. This is the
# z-fight gap, the flame's twin of BoardOverlays.fill_lift, and it is a CLAMP rather than
# an offset so no authored flame_lift can put the quad back into the ground plane.
@export var flame_ground_gap := 0.03: set = _set_flame_ground_gap
# FALSE restores the rendering the flame had before #236, which is the known-good look.
# #236 turned this on to stop a downed body swallowing the flame and bought constant
# z-fighting for a rare, self-correcting artefact — a bad trade, reverted by default
# (dev, 2026-08-14: "if anything, the z fighting is worse now"). NOT a choice between two
# artefacts, though it read as one for a day: OFF fights the unit sprite too (#298), since
# both are Y-billboards through one cell centre, i.e. one plane. The switch only picks
# which surface the flame argues with; see _make_fire.
@export var flame_writes_depth := false: set = _set_flame_writes_depth

# What the flame throws INTO the bloom pass — its own emission, never the pass itself (#420). Only
# this half can be per-source: there is one Environment per board, so `environment:glow_*` is scene
# mood (a Moods row) while every source decides for itself how hard it burns. Both were hardcoded
# here until now, which is why the only glow-shaped dial in the panel was the scene-wide one.
#
# Nothing blooms below the mood's Glow HDR threshold — turn these up under a high threshold and the
# flame gets brighter without ever glowing.
@export var flame_glow_color := Color(1, 0.55, 0.15): set = _set_flame_glow_color
@export var flame_glow_energy := 2.45: set = _set_flame_glow_energy

@export var flame_light_energy := 1.95
# Range and colour are baked into the OmniLight3D at build and _animate_flames refreshes ENERGY
# alone, so both need the sweep or they move nothing on a board already alight — #264's born-dead
# slider, which flame_light_range had shipped with. Energy deliberately keeps no setter: the
# animation loop re-reads it every frame, and a second path to one property is a second authority.
@export var flame_light_range := 4.0: set = _set_flame_light_range
@export var flame_light_color := Color(1, 0.62, 0.3): set = _set_flame_light_color

# Water knobs (#552). They reach Scenes/LookDev/water.gdshader as GLOBAL shader uniforms, declared
# in project.godot's [shader_globals], rather than as parameters on the meshlib's own material —
# writing to that material would mutate a GENERATED artifact at runtime. One push per knob, and
# _ready pushes the lot, because a global that nothing has written yet is whatever project.godot
# says and not what these declarations say.
#
# The shader wears BOTH surfaces of every water block. `deep` is not here: which water drowns you is
# the tile's own `walkable` flag, baked per material by the generator, not a dial.
#
# EVERY value comes in a PAIR, one per water type (dev, 2026-08-27: "we need these dials separate
# for the different water types. Otherwise, I can't tune them separately."). It replaced a fixed
# RATIO living in the shader as constants — shallow's wave scale was 1.7x deep's, its speed 1.35x,
# its body shade 0.6x. **A ratio between two authored things is itself an authored thing**, so
# burying it made a feel value with no surface; the constants are deleted, not kept as a fallback.
# The shallow defaults below are the old ratios already folded in, so the split landed as a VISUAL
# no-op and only the panel changed.
@export var water_deep_wave_speed := 3.64: set = _set_water_deep_wave_speed
@export var water_shallow_wave_speed := 3.26: set = _set_water_shallow_wave_speed
@export var water_deep_wave_scale := 4.8: set = _set_water_deep_wave_scale
@export var water_shallow_wave_scale := 5.8: set = _set_water_shallow_wave_scale
# How much the moving bands lighten the tile's own colour, and how hard the wave bends the surface
# normal — colour and SPECULAR travel are two knobs because a still-but-glinting surface and a
# banded-but-matte one are both wrong in different directions.
@export var water_deep_band_contrast := 0.9: set = _set_water_deep_band_contrast
@export var water_shallow_band_contrast := 0.8: set = _set_water_shallow_band_contrast
@export var water_deep_ripple := 1.62: set = _set_water_deep_ripple
@export var water_shallow_ripple := 1.86: set = _set_water_shallow_ripple
# The one property #552 filed against: _mat() gives every ground roughness 1.0, so water had no
# specular response at all. Low roughness is what lets the sun sit on it.
@export var water_deep_roughness := 0.57: set = _set_water_deep_roughness
@export var water_shallow_roughness := 0.37: set = _set_water_shallow_roughness
@export var water_deep_specular := 0.58: set = _set_water_deep_specular
@export var water_shallow_specular := 0.47: set = _set_water_shallow_specular
# How hard the surface draws its own cell boundary. Water driven off world position is one
# continuous lake, which erases the grid the hover bracket is otherwise alone in showing; 0 hands
# the job back to the bracket. Per type because the bed's mottle already breaks shallow water up
# while a deep expanse has nothing else going on (dev's call, and a better one than shared).
@export var water_deep_seam := 0.12: set = _set_water_deep_seam
@export var water_shallow_seam := 0.155: set = _set_water_shallow_seam
# How much darker a water block's WALLS and top rim read than its surface — the body rather than the
# face of it. It drove the 0.004-unit rim alone until the shader reached surface 1, which is a
# slider that moves nothing.
@export var water_deep_body_shade := 0.35: set = _set_water_deep_body_shade
@export var water_shallow_body_shade := 0.4: set = _set_water_shallow_body_shade

# The bed and its caustics have no deep twin BY NATURE rather than by omission — they are what you
# see THROUGH shallow water, and deep water is opaque. They still carry `shallow` in their names, so
# no water knob leaves you working out which water it acts on.
#
# This is what stops shallow water reading as ICE: you see the BOTTOM through it, and the bottom is
# warm. The bed is composited UNDER the surface bands rather than over them — bands are a surface
# phenomenon, and multiplying them by the bed is what made this read as grain instead of as depth.
# The base colours are the tiles' own authored modulate, not a knob: those reach the flat view too,
# and these cannot.
@export var water_shallow_bed := 1.0: set = _set_water_shallow_bed
@export var water_shallow_bed_color := Color(0.60, 0.52, 0.38): set = _set_water_shallow_bed_color
# Pebble size, in art pixels. 1 is per-pixel silt — which is below what the eye resolves at a
# playing camera distance, and is why the first version of this knob appeared to do nothing.
@export var water_shallow_bed_grain := 1.5: set = _set_water_shallow_bed_grain
# The light net on the bottom. It MOVES while the bed under it stays nailed to the board, and that
# contrast is the whole depth cue — a frozen pane moves all of itself or none of it, so this is the
# one thing ice structurally cannot fake. Its speed is derived from the wave speed, not a knob.
@export var water_shallow_caustics := 0.37: set = _set_water_shallow_caustics
@export var water_shallow_caustics_scale := 5.5: set = _set_water_shallow_caustics_scale

# The SHORELINE (#552 slice 2) — foam where water meets land, which is the other half of what the
# ticket says makes water read as water. Width is in HALF-CELLS, so 1.0 reaches from the shore to
# the cell's own centre and there is nowhere further for a one-texel-per-cell mask to reach.
#
# The colour's ALPHA is how hard the foam lands. One knob rather than two, because a foam hue and a
# foam strength are not separately meaningful — you pick a surf colour and how much of it there is.
#
# Both widths start at 0, which is OFF: the surf sits right on the submerged bank's upper edge, and
# the dev turned it off in the mockup he approved the bank from (#654, 2026-10-10). The colours are
# kept for whoever drags a width back up.
@export var water_deep_foam_width := 0.0: set = _set_water_deep_foam_width
@export var water_shallow_foam_width := 0.0: set = _set_water_shallow_foam_width
@export var water_deep_foam_color := Color(0.2196, 0.6, 0.96, 0.7): set = _set_water_deep_foam_color
@export var water_shallow_foam_color := Color(0.86, 0.93, 0.96, 0.5): set = _set_water_shallow_foam_color

# The BASE COLOUR of each water, and in 3D the shader now owns it outright (#578). It used to be
# the tile's own TileData.modulate, baked into the composed atlas by the generator -- which no
# shader can unbake per fragment, so the two tints met in one texel at the cell edge however
# smoothly every other knob glided across it. The defaults are what that bake produced, so this
# ships as a visual no-op and only the ramp below changes the picture.
#
# DECLARED 2D/3D DIVERGENCE (#292): the flat view still reads TileData.modulate, so tuning these
# moves the diorama alone and keeping the two in step means editing the tileset.
@export var water_deep_color := Color(0.1490, 0.3608, 0.5843): set = _set_water_deep_color
@export var water_shallow_color := Color(0.4667, 0.7804, 0.8431): set = _set_water_shallow_color

# How much light water loses as it leaves the land -- the one depth cue that is DARK rather than
# bright, which is the direction the dev's own #552 sweep moved every channel. Zero is off.
@export var water_deep_shore_darken := 0.76: set = _set_water_deep_shore_darken
@export var water_shallow_shore_darken := 0.26: set = _set_water_shallow_shore_darken

# THE SUBMERGED BANK (#654): how far down through the water a bank wall stays in view, in world units,
# and how hard the waves bend the view of it. Per type, like every water dial; a depth of 0 turns it
# off for that water. The walls ride the board mask's alpha. The defaults are the dev's own slider
# picks off the approved mockup (2026-10-10).
@export var water_deep_bank_depth := 0.6: set = _set_water_deep_bank_depth
@export var water_shallow_bank_depth := 0.6: set = _set_water_shallow_bank_depth
@export var water_deep_bank_wobble := 0.55: set = _set_water_deep_bank_wobble
@export var water_shallow_bank_wobble := 0.55: set = _set_water_shallow_bank_wobble

# SHARED, and they name neither water on purpose: both describe the transition BETWEEN the two
# rather than either one, so there is nothing for a per-type pair to mean. The water laws know this
# category by name (SHARED_GLOBALS) exactly as they know the board-data one.
#
# How wide the depth ramp reads, in cells. 0.5 reproduces the pre-#578 hard-ish step, since the
# encode puts a boundary cell at exactly half a cell from the seam.
@export var water_depth_range := 0.5: set = _set_water_depth_range
# How far from land the darkening above takes to reach full, in cells.
@export var water_shore_fade_range := 1.0: set = _set_water_shore_fade_range

# How solid the brush preview reads. A knob, not a guess — it is a pure feel call (#231). Written
# into the ghost's material when it is built, so the setter writes it there too (#1373).
@export var brush_ghost_alpha := 0.45: set = _set_brush_ghost_alpha

# The corner tool's marker (#427 slice 4), as a fraction of a cell. Big enough to grab by eye at a
# playing camera distance, small enough to still read as a POINT rather than as a tile.
@export var brush_vertex_ghost_size := 0.22

# WHICH props light the board was a name list here (LIT_PROPS = ["Lantern"]) until #272 slice 2.
# Its own comment already said the quiet part — "which props glow is CONTENT" — and content keyed by
# display name lived in a script, so it moved to the tile's own `prop_lit` column rather than gaining
# a second seam beside it. GridUtils.prop_lit_of is the reader now.
#
# The lantern's light (#255, dev ask: "give it light like the torches"). Separate knobs from the
# flame's on purpose — a steady lamp and a fire are different looks, and one shared number would
# force whoever tunes the second to un-tune the first.
#
# These four are now DEFAULTS rather than the answer: a tile may override any of them, and this is
# what it falls back to (dev's ruling, 2026-08-16). Resolving that layering is the *_for helpers
# below, and it happens ONLY here — nothing downstream knows a global exists.
#
# The setters re-light every standing lamp (#380) — the same reason block_height_scale has one:
# a light's values are baked into its OmniLight3D at build, so without the sweep a knob on these
# moves nothing until the tile under it is repainted (#264's born-dead slider, one shelf along).
@export var prop_light_color := Color(1, 0.8, 0.5): set = _set_prop_light_color
@export var prop_light_energy := 1.5: set = _set_prop_light_energy
@export var prop_light_range := 3.5: set = _set_prop_light_range
@export var prop_light_height := 0.7: set = _set_prop_light_height

# How tall a solid prop stands relative to its own art. A knob rather than a constant because the
# art is drawn in 3/4: a crate sprite includes some of its own lid, so the height measured off the
# sprite is always a little more than the object's front face really is. 1.0 is the measurement;
# the right number is whatever looks like a crate.
#
# SOLID props only, by construction — a BILLBOARD (lantern, tree) has no block to stretch, so the
# lantern is deliberately unmoved by this. The setter is what makes it a live knob rather than a
# value baked into whatever was built last, the same reason tuft_scale and cover_scale below have
# one; it shipped without in #264 and was therefore a slider that moved nothing until the tile
# under it was repainted (found in play, 2026-08-16).
@export var block_height_scale := 1.0: set = _set_block_height_scale

# How far a hole's walls fall before the shaft goes black, in world units, and what colour they
# start from at the lip (#876). Both are baked into the wall MESH, so both carry a setter that
# re-cuts every standing lip -- block_height_scale's lesson above, which shipped as a dead slider
# once already. The key each lip was built from rides on its own node, so the sweep needs no board.
@export var lip_shaft_depth := 3.0: set = _set_lip_shaft_depth
@export var lip_shaft_color := Color(0.29, 0.24, 0.29): set = _set_lip_shaft_color
var _lip_mat: StandardMaterial3D = null

# How tall a TUFT's plants stand relative to their own art (#280) — 1.0 would draw a flower at the
# size the tile draws it, which is a flower the height of a unit's shin; 0.25 is the dev's eye
# against the units. Only the SIZE: where each plant sits in the cell comes off the art, not here.
# Unlike the baked block props this is a live Sprite3D property, so it can be a real knob; the
# SETTER is what makes it one. Props are only rebuilt when their tile changes and sync() runs in
# DEV_MODE alone, so a value read at build time would need a repaint to show — which is the one
# failure that makes a tuning knob worthless.
@export var tuft_scale := 0.25: set = _set_tuft_scale

# How MANY of a tuft tile's blades are planted (#904), where tuft_scale is how tall each one stands.
# 1.0 plants every cluster the art draws; below that a deterministic subset is hidden, so a tile can
# be authored dense and thinned by eye without redrawing it.
#
# It hides rather than skips BUILDING, which is what makes it a live knob at all -- the sweep has no
# grid to rebuild a tuft from (see _override_on), and a value read only at build time would need a
# repaint to show. **So it is a LOOK dial and not a node-count one**: the hidden sprites still
# exist. If a setting below 1.0 becomes permanent, redraw the tile with fewer blades and put this
# back to 1.0 rather than shipping a board carrying hidden nodes; if the COUNT itself ever bites,
# the answer is #311's one-mesh-per-cell, not this.
@export var tuft_density := 1.0: set = _set_tuft_density

# The same, for the mud bumps a Burrow's COVER state stands up (#326). A SECOND knob rather than
# a shared one, on the lantern-vs-flame rule: cover and grass are different objects drawn at
# different sizes, so one number would force whoever tunes the second to un-tune the first.
@export var cover_scale := 0.97: set = _set_cover_scale

var board: GridMap
# The basin twin of each water item (#654), read off the library by name. A CACHE: rebuilt whenever
# the library it was read from is not the one in hand.
var _basin_twins: Dictionary[int, int] = {}
# What each item is drawn as below its column's surface (#1773), filled as it is asked. Same cache rule.
var _buried_blocks: Dictionary[int, int] = {}
var _twin_library: MeshLibrary
# The basin drop last pushed to the shader (#654). battle3d reads it to re-push only when the knob
# moved, and it is recorded IN the push so it cannot claim a value the shader was never sent.
var basin_drop_pushed := 0.0
# The board mask as last pushed. Kept because a headless ImageTexture reads back only the FIRST image
# it was ever given, so a test asking the texture would be green on a mask that stopped updating.
var water_mask_built: Image
# Where that mask lies, and how many have been pushed: what the ice's own mask is painted over, and what
# tells it the board under it was redrawn (#1630).
var _water_mask_rect := Rect2i()
var _water_masks_pushed := 0
# The ice on frozen cells, and its mask as last pushed (kept as water_mask_built is, for a test to read).
var ice: IceSurface
var ice_mask_built: Image
var _ice_mask := ImageTexture.new()
var _ice_seen: Array = []
# The tear-out's second lattice (#521): same mesh library, same cell_size, same cell coordinates,
# and a NODE transform carrying the staged offset. A staged cell's column is written here and
# cleared from `board`, leaving the socket the exit will thud back into. Null outside Battle3D --
# the look-dev scene has one board and never stages.
var staged_board: GridMap
# A column IN THE AIR, keyed by cell (#521 slice B). One GridMap per flying tile, because a cell is
# a COLUMN and a node transform is the only thing that carries a whole stack -- and because one map
# is one offset, so tiles arriving at different moments cannot share a lattice the way the landed
# ones do. The 3D host owns the nodes and their lifetime; this map only ROUTES to them.
var flight_maps: Dictionary[Vector2i, GridMap] = {}
# The lattice a column goes to while the battle zoom HIDES it (#1132): one GridMap drawn by nobody
# (visible = false), so hiding a column is the tear-out's own move -- route it to another map --
# rather than a per-cell toggle a GridMap does not have. Its position is never read: a hidden column
# is drawn nowhere. Null outside Battle3D, where nothing hides.
var hidden_board: GridMap
# What the camera has hidden, by cell. A COLUMN takes everything standing on its cell with it; a
# PROP alone leaves the ground. Written only by set_camera_hidden, and emptied by rebuild().
var _hidden_columns: Dictionary[Vector2i, bool] = {}
var _hidden_props: Dictionary[Vector2i, bool] = {}

# How many terrain diffs have run. Read by the test that pins COALESCING — a drag
# crossing N cells inside one frame must cost one pass, not N.
var sync_passes := 0

# Keyed by cell, not a flat list: a reconcile has to answer "the marker for X", and the
# positional array this replaced could only answer it by freeing everything (#149's shape).
# Every write that adds or removes a marker sets _lamps_stale: a fire carries a lamp (#1525).
var _fire_markers: Dictionary[Vector2i, Node3D] = {}

# Per-flame animation state, carried on the quad itself (#324): where it stands when nothing pushes
# it, and where in the loop it is. Meta rather than a parallel store, for TUFT_META's reason —
# _fire_markers already tracks lifetime, and a second dictionary would have to follow every free.
const FLAME_REST_META := "flame_rest"
const FLAME_PHASE_META := "flame_phase"

# The fire clock. ONE for the whole board, with each flame offset from it by its own phase — a
# per-flame clock would drift apart under a paused frame and cost a float per quad for nothing.
# It only advances while _flame_animating(), which is what makes the toggle-off state a STILL fire
# rather than a fire that jumps when it comes back.
var _flame_time := 0.0

# The COVER bumps, keyed the same way and reconciled by the same loop (#326). A second store
# rather than a state-keyed one: two states that both stand something up would otherwise share a
# cell key, and a covered tile CAN also be burning.
var _cover_markers: Dictionary[Vector2i, Node3D] = {}

# The standing props, keyed by cell — the same reconcile shape as the fire markers. Each node
# carries the TILE it was built from (PROP_TILE_META), because unlike fire a cell's prop can be
# REPLACED rather than merely added or removed: painting a rock over a tree leaves the cell in
# both the old and new wanted-set, and a keyed-by-cell-only reconcile would leave the tree
# standing forever.
#
# It carries the cell's CORNERS too (#342), and that is the same rule one input along: what gets
# built depends on the ground as well as the tile — every prop stands at surface_point, and a tuft
# plants each plant at its own point on the tilted face — so an early-out reading only the tile is
# a poll blind to half its own inputs. Move a vertex under a flowerbed and the plants stayed at the
# height they were sown at, buried by their own cell. Two stamps rather than one compound, because
# they are two facts (WHICH tile, what SHAPE) and only the comparison has to know about both.
const PROP_TILE_META := "prop_tile"
const PROP_CORNERS_META := "prop_corners"
# Every write that adds or removes a prop sets _lamps_stale, as _fire_markers' writes do (#1525).
var _props: Dictionary[Vector2i, Node3D] = {}

# Every lamp under a prop or fire marker, shown or not, in lights()' walk order. Re-walked only when
# _lamps_stale: the walk visits every prop, a millisecond on Prolog, and gas asks every frame (#1525).
var _lamp_candidates: Array[OmniLight3D] = []
var _lamps_stale := true

# One node per HOLE, holding that hole's lips (#876) -- up to four, one per edge that meets ground.
# A SEPARATE store from _props rather than a second kind inside it, for two measured reasons: sync()
# frees every prop whose cell is not in get_used_cells(), and an erased hole HAS no tile, so a lip
# living there would be freed on every full pass; and the three light sweeps walk _props expecting
# lit props to re-derive. Same lifetime shape, same drop hooks, different question.
#
# The diff key is everything the lip's shape is DERIVED from, which is all next door: which edges
# meet ground, both corner heights of each of those edges, and which item each borrows. #308's law
# -- a key that copies only part of what the render reads goes stale in silence.
const LIP_KEY_META := "lip_key"
# Which PART of a shaft a piece is. A meta rather than the node name, because add_child
# uniquifies a colliding name to "@ShaftWall@12345" and no prefix test survives that.
const LIP_PART_META := "lip_part"
var _lips: Dictionary[Vector2i, Node3D] = {}

# Marks a prop sprite as a TUFT, so the tuft_scale setter can find the standing ones. A mark on the
# node rather than a second dictionary keyed by cell: _props already tracks prop LIFETIME, and a
# parallel store would have to be kept in step with every free.
const TUFT_META := "tuft"

# The density at or above which this blade is planted (#904) -- a RANK rather than a raw hash, so
# `tuft_density` shows exactly ceil(d * n) of a tile's n blades instead of however many a hash
# happened to land under d. Ranked by a hash of the cluster's own rect rather than by build order,
# because build order walks the art top-down and thinning it would strip whole bands off the back
# of the cell rather than thinning the field evenly.
const TUFT_KEEP_META := "tuft_keep"

# What the prop's own tile authored for its SIZE, carried on the prop root (#272 slice 2). The two
# global setters have no grid to ask — the mirror is handed one per call and stores none — so the
# override rides the node the same way TUFT_META does, for the same reason: a sweep has to find a
# fact about a node it did not just build.
const OVERRIDE_META := "size_override"
# A lit prop's four authored light overrides (sentinels included), stashed at build for the same
# reason OVERRIDE_META is: the re-light sweep has no grid to re-read the tile from, so what it
# needs to re-derive through _resolved() has to ride on the node (#380).
const LIGHT_OVERRIDE_META := "light_overrides"

# Where each tile's art actually sits, so a billboard is planted by its DRAWN pixels rather than by
# its region. Both caches are pure derivations of the tileset — a decoded sheet per source, a
# trimmed region per tile — and neither survives a board swap needing invalidation, because the
# tileset is the same object throughout a run.
var _art_images: Dictionary[int, Image] = {}
var _drawn_regions: Dictionary[Vector3i, Rect2i] = {}

var _brush_ghost: MeshInstance3D = null

# The corner marker's mesh, generated rather than pulled from the meshlib: a point has no tile art to
# preview, and it is the only thing this file draws that the library has no item for. Held so a drag
# resizes one mesh instead of allocating one per frame.
var _vertex_ghost_mesh: BoxMesh = null

# Meshlib item name -> id, built once off the library itself. The library IS the mapping;
# indexing it here beats storing a second table that could disagree with the artifact.
var _item_by_name: Dictionary[String, int] = {}
var _item_index_built := false


# The ONE answer to "is the fire moving right now": the authored game constant ANDed with the
# player's photosensitivity choice. Two declared answers to two different questions ("does the game
# even author animated fire" vs "does THIS player want it steady"), composed here so no reader has
# to know both exist. Read at the clock, the frame and the flicker — never flame_animated alone.
func _flame_animating() -> bool:
	return flame_animated and not PlayerSettings.is_on(PlayerSettings.Setting.PHOTOSENSITIVITY)


# Fire is the one thing this mirror draws that MOVES on its own (#324). Everything else here is
# reconciled from the game and then left standing, so the loop early-outs to nothing on a board
# that is not alight — the cost is proportional to burning cells, which is normally none.
func _ready() -> void:
	_push_all_water()
	ice = IceSurface.new()
	add_child(ice)
	_push_ice_mask([], [])


func _process(delta: float) -> void:
	_sway(delta)
	if _fire_markers.is_empty():
		return
	if _flame_animating():
		_flame_time += delta
	advance_flames()


# Push every standing flame to where the clock and the camera say it belongs. Public because it is
# the whole animation WIRE and a headless test has no frames to lean on: a clock that ticks while
# nothing reads it looks identical through every count and identity assertion this file already has.
func advance_flames() -> void:
	# Horizontal only: the flames must slide toward the viewer, never climb toward a pitched
	# camera. Null in a headless run and before the rig exists, where no push is the right answer.
	var toward_camera := Vector3.ZERO
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera != null and flame_camera_offset != 0.0:
		var flat := camera.global_position - global_position
		flat.y = 0.0
		if flat.length_squared() > 0.0001:
			toward_camera = flat.normalized() * flame_camera_offset
	for marker: Node3D in _fire_markers.values():
		for child in marker.get_children():
			var flame := child as MeshInstance3D
			if flame != null and flame.has_meta(FLAME_PHASE_META):
				_animate_flame(flame, toward_camera)
				continue
			var light := child as OmniLight3D
			if light != null:
				light.light_energy = flame_light_energy * _flicker_of(marker)


# One quad: the frame window slides along the sheet, and the whole flame is pushed off the plane it
# shares with any unit standing in it (#298). Both are writes to the SAME properties every frame,
# so neither may be authored anywhere else.
func _animate_flame(flame: MeshInstance3D, toward_camera: Vector3) -> void:
	var phase: float = flame.get_meta(FLAME_PHASE_META)
	var rest: Vector3 = flame.get_meta(FLAME_REST_META)
	flame.position = rest + toward_camera
	var quad := flame.mesh as QuadMesh
	var material := quad.material as StandardMaterial3D
	var frame := 0
	if _flame_animating():
		frame = int(floorf(_flame_time * flame_fps + phase * float(FLAME_FRAMES))) % FLAME_FRAMES
	material.uv1_offset = Vector3(float(frame) / float(FLAME_FRAMES), 0.0, 0.0)


# How bright this cell's fire burns this instant. Two sines rather than one, so the light never
# settles into a countable pulse — the torch recipe from the LookDev scene, which is the flicker the
# dev already signed off on. Steady when the switch is off, at the authored energy exactly.
func _flicker_of(marker: Node3D) -> float:
	if not _flame_animating() or flame_flicker == 0.0:
		return 1.0
	var t := _flame_time + marker.position.x + marker.position.z
	return 1.0 + flame_flicker * sin(t * 13.0) * sin(t * 7.3)


func rebuild(grid: TileMapLayer, heights: BoardHeights, burning: Array[Vector2i],
		covered: Array[Vector2i]) -> void:
	board.clear()
	if staged_board != null:
		staged_board.clear()
	# A board swap ends every shot, so nothing it hid belongs to the board arriving -- left in place,
	# the new board's cells at those coordinates would be routed into the invisible lattice (#1132).
	if hidden_board != null:
		hidden_board.clear()
	_hidden_columns.clear()
	_hidden_props.clear()
	sync(grid, heights)
	refresh_states(heights, burning, covered)


# Where anything STANDING on this cell goes -- and it is the one seam every per-cell node in this
# file is placed by (props, flames, cover clusters, state markers), which is why the tear-out's
# offset needs exactly this one line rather than an edit per object kind (#521).
func surface_point(cell: Vector2i, heights: BoardHeights) -> Vector3:
	# the one answer lives with the convention; the offset is zero unless this cell is torn out
	return BoardSpace.surface_point(cell, heights) + BoardSpace.staged_offset(cell)


# Re-place everything STANDING on this cell against where the cell renders RIGHT NOW (#893), for a
# caller driving a tear-out FLIGHT. Every other placement here is reconciled on a discrete event;
# a tile in the air has no such event between its departure and its landing, so its flame hung at
# the height of the last one while the ground climbed out from under it.
#
# A placement write, NEVER a rebuild. #521 measured the per-frame rebuild and rejected it, which is
# why staging_version bumps on landings only -- this asks nothing of that version and drops nothing,
# so that rule is untouched. What makes one line enough is #992: every standing node's parts are
# LOCAL deltas under a root that carries the whole of surface_point, so the root IS the answer, and
# a tuft needs no case of its own here. Safe beside the flame animation for the same reason --
# advance_flames writes each flame CHILD's transform and never the marker root.
func reseat_cell(cell: Vector2i, heights: BoardHeights) -> void:
	var at := surface_point(cell, heights)
	if _props.has(cell):
		_props[cell].position = at
	if _fire_markers.has(cell):
		_fire_markers[cell].position = at
	if _cover_markers.has(cell):
		_cover_markers[cell].position = at
	# The lip takes the bare offset, not the surface: it is the one per-cell node in this file with
	# no cell centre to stand at, built in world vertices instead (see _reconcile_lip).
	if _lips.has(cell):
		_lips[cell].position = BoardSpace.staged_offset(cell)


# --- What the camera hides (#1132) -------------------------------------------------------------
#
# The battle zoom's ONE door onto this mirror. A column moves to hidden_board through _map_for, so
# the move is reconcile_cell's ordinary routing; what stands on the cell is hidden at its ROOT,
# which the tuft-density sweep (it writes the blades) cannot collide with. Every builder asks
# _prop_shown / _hidden_columns as well, so a rebuild -- a tear-out landing, a fire knob -- cannot
# bring back something the camera hid.
#
# Diffed, so the caller may hand the same sets every frame. Each changed cell goes through
# reconcile_cell rather than sync_cells: a hide changes no ground a lip reads and no water, so the
# whole-board water mask sync_cells rebuilds would be paid for nothing.
func set_camera_hidden(columns: Dictionary[Vector2i, bool], props: Dictionary[Vector2i, bool],
		grid: TileMapLayer, heights: BoardHeights, floor_row: int) -> void:
	if columns == _hidden_columns and props == _hidden_props:
		return
	var moved: Dictionary[Vector2i, bool] = {}
	for cell: Vector2i in _hidden_columns:
		if not columns.has(cell):
			moved[cell] = true
	for cell: Vector2i in columns:
		if not _hidden_columns.has(cell):
			moved[cell] = true
	var touched := moved.duplicate()
	for cell: Vector2i in _hidden_props:
		touched[cell] = true
	for cell: Vector2i in props:
		touched[cell] = true
	_hidden_columns = columns.duplicate()
	_hidden_props = props.duplicate()
	for cell: Vector2i in moved:
		reconcile_cell(grid, cell, heights, floor_row)
	for cell: Vector2i in touched:
		_dress_hidden(cell)


func _dress_hidden(cell: Vector2i) -> void:
	var ground := not _hidden_columns.has(cell)
	if _props.has(cell):
		_props[cell].visible = _prop_shown(cell)
	if _fire_markers.has(cell):
		_fire_markers[cell].visible = ground
	if _cover_markers.has(cell):
		_cover_markers[cell].visible = ground


func _prop_shown(cell: Vector2i) -> bool:
	return not _hidden_columns.has(cell) and not _hidden_props.has(cell)


func is_column_hidden(cell: Vector2i) -> bool:
	return _hidden_columns.has(cell)


func hidden_counts() -> Vector2i:
	return Vector2i(_hidden_columns.size(), _hidden_props.size())


# A cell's column as DRAWN, world-space bottom and top (#1132) -- the underside every column reaches
# down to, and the top of the highest occupied row, a slope's invisible fill rows included, exactly
# as BoardPicker reads a column. Read off whichever lattice holds the column, so a hidden one still
# answers; the stage's offset is added from BoardSpace rather than read off a map's node, because
# the hidden lattice's own position means nothing. NAN components when the cell has no column.
func drawn_column(cell: Vector2i, floor_row: int) -> Vector2:
	var top := BoardPicker.top_of(_map_for(cell), cell, floor_row)
	if top == BoardPicker.NO_COLUMN:
		return Vector2(NAN, NAN)
	var lift := BoardSpace.staged_offset(cell).y
	return Vector2(BoardSpace.board_underside(floor_row) + lift, top * BoardSpace.ROW_HEIGHT + lift)


# The world box a cell's standing prop is drawn in (#1132), or a zero box. Read off each child's OWN
# visible flag, never visible-in-tree: the tuft density hides blades that way, while the camera
# hides the ROOT -- and a prop the camera hid must still answer, or the next frame would call it
# clear and the hide would flicker. A billboard turns to face the lens, so its flat quad is squared
# across both board axes; and every box is padded a hair, since a fence is a plane with no depth.
func prop_box(cell: Vector2i) -> AABB:
	var root: Node3D = _props.get(cell)
	if root == null:
		return AABB()
	var box := AABB()
	var found := false
	for node in root.find_children("*", "GeometryInstance3D", true, false):
		var geometry := node as GeometryInstance3D
		if geometry == null or not geometry.visible:
			continue
		var local := geometry.get_aabb()
		if local.size == Vector3.ZERO:
			continue
		var world := geometry.global_transform * local
		var sprite := geometry as SpriteBase3D
		if sprite != null and sprite.billboard != BaseMaterial3D.BILLBOARD_DISABLED:
			var half := maxf(world.size.x, world.size.z) * 0.5
			var centre := world.get_center()
			world = AABB(Vector3(centre.x - half, world.position.y, centre.z - half),
					Vector3(half * 2.0, world.size.y, half * 2.0))
		box = world if not found else box.merge(world)
		found = true
	return box.grow(0.02) if found else AABB()


# The live terrain diff: write only what differs, erase what the 2D no longer paints.
# board.clear() is deliberately NOT here — a wholesale repaint per motion event is the
# thing this exists to avoid; rebuild() owns the clear for a genuine board swap.
#
# The heights are PASSED, not looked up (#273): this already takes the grid the same way, and the
# mirror has no business reaching into the game for the store the caller is already holding.
func sync(grid: TileMapLayer, heights: BoardHeights) -> void:
	sync_passes += 1
	var floor_row := floor_row_of(heights)
	var live: Dictionary[Vector2i, bool] = {}
	for cell in grid.get_used_cells():
		live[cell] = true
		reconcile_cell(grid, cell, heights, floor_row)
	# THE ERASED HOLES, which this walk is structurally blind to (#876): get_used_cells() lists cells
	# that HAVE a tile, and a cell whose ground was erased has none -- so a chasm dug with the brush
	# would never be reconciled here and never grow a lip. A painted VOID tile needs no help; it is
	# in the walk above. The rect is only walked on the FULL path, which is already O(board) (it
	# sweeps every GridMap cell below), and never per frame -- sync_cells has the announced set.
	var lipped: Dictionary[Vector2i, bool] = {}
	var rect := grid.get_used_rect()
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var hole := Vector2i(x, y)
			if live.has(hole):
				continue   # has a tile: already reconciled, lip and all
			reconcile_cell(grid, hole, heights, floor_row)
			lipped[hole] = true
	# A lip whose cell left the rect entirely (the board shrank under it) is named by nobody above,
	# which is _free_props_except's own reason one store along.
	_free_lips_except(live, lipped)
	# A prop on a cell that lost its ground entirely: reconcile_cell's own else-branch covers a cell
	# repainted from prop to flat, but this walk only visits cells that still HAVE ground.
	_free_props_except(live)
	# get_used_cells returns a copy, so erasing inside the walk is safe. BOTH maps: a torn-out cell
	# whose ground the 2D no longer paints is over on the staged lattice (#521).
	#
	# The SECOND clause is where "nothing is drawn below the board" lives (#968). floor_row is
	# board-WIDE (the lowest corner anywhere), so RAISING one cell re-floors every column at once --
	# and _write_column only ever writes floor_row..top, so the rows a column grew while the floor
	# sat lower are stranded. #885 then hangs each hole's shaft from board_underside(floor_row),
	# now ABOVE them, and the shaft runs through leftover terrain and tears against it.
	#
	# It belongs HERE rather than in a walk down from _write_column because a raised floor can leave
	# an orphan separated from it by a gap -- the rows the old, shorter column never filled -- so any
	# rule of the form "clear until the first gap" stops short. A row test cannot.
	var sweeping: Array[GridMap] = [board, staged_board, hidden_board]
	sweeping.append_array(_flight_maps_list())
	for map: GridMap in sweeping:
		if map == null:
			continue
		for cell: Vector3i in map.get_used_cells():
			if not live.has(BoardSpace.flat(cell)) or cell.y < floor_row:
				map.set_cell_item(cell, GridMap.INVALID_CELL_ITEM)
	_rebuild_water_mask(grid, heights)


# The INCREMENTAL door (#319), and the whole reason sync() above was split. Same reconcile, over the
# cells a writer announced through BoardGrid.dirty / BoardHeights.dirty instead of over the board.
#
# It has NO erase sweep and needs none: a cell that lost its ground is IN the announced set, and
# reconcile_cell clears its column. The sweep in sync() exists only to catch cells nobody named,
# which is exactly the case an announcement rules out.
#
# The floor is PASSED, not re-derived, because the caller has to compare it anyway: a lowered floor
# invalidates every column on the board, so that case is the caller's cue to call sync() instead.
func sync_cells(grid: TileMapLayer, cells: Array[Vector2i], heights: BoardHeights,
		floor_row: int) -> void:
	sync_passes += 1
	for cell in cells:
		reconcile_cell(grid, cell, heights, floor_row)
	# DILATE ONTO VOID NEIGHBOURS (#876). A lip is drawn from facts about the cells AROUND it -- which
	# edges meet ground, how high each of those edges sits, and whose art each one borrows -- so
	# repainting or erasing a cell changes the lip of the hole NEXT to it, and that hole is not in the
	# announced set. One hop is enough: nothing about a lip reads two cells away.
	#
	# Deliberately NOT a wholesale rebuild the way _rebuild_water_mask below is. That is a texture and
	# this is nodes: a full pass would free and recreate every lip on the board on every motion event
	# of a brush drag.
	var seen: Dictionary[Vector2i, bool] = {}
	for cell in cells:
		seen[cell] = true
	for cell in cells:
		for dir in GridUtils.CARDINAL_DIRECTIONS:
			var near: Vector2i = cell + dir
			if seen.has(near) or not GridUtils.is_void_at(grid, near):
				continue
			seen[near] = true
			reconcile_cell(grid, near, heights, floor_row)
	_rebuild_water_mask(grid, heights)


# ONE cell, in whatever direction it moved — the single implementation both sync() and sync_cells()
# run, so the full and incremental paths physically cannot draw a cell differently (Law #4).
#
# Props ride the SAME call rather than a second pass: whether a cell carries a standing object is a
# terrain fact, and splitting it would be two answers to "what is on this cell".
func reconcile_cell(grid: TileMapLayer, cell: Vector2i, heights: BoardHeights,
		floor_row: int) -> void:
	# A HOLE (#876) -- painted VOID, or ground erased from inside the board's rect. The column still
	# clears: what #259 called "the hole IS the absence" is HALF right, and the half it got wrong is
	# why an erased cell and a chasm were the same picture. The absence stays; a LIP is drawn round
	# it wherever it meets ground, with the shaft hanging off that lip's own edge.
	#
	# Asked before the ground test, because a painted hole HAS ground and an erased one has none and
	# both are the same answer here -- GridUtils.is_void_at is the one rule (#875).
	if GridUtils.is_void_at(grid, cell):
		_clear_column(cell, floor_row)
		_free_prop_at(cell)
		_reconcile_lip(grid, cell, heights, floor_row)
		return
	_free_lip_at(cell)   # repainted from a hole back to ground
	if not GridUtils.has_ground(grid, cell):
		_clear_column(cell, floor_row)
		_free_prop_at(cell)
		return
	_write_column(cell, grid, item_for_cell(grid, cell), heights, floor_row)
	if GridUtils.stands_up_at_cell(grid, cell):
		_reconcile_prop(grid, cell, heights)
	else:
		_free_prop_at(cell)   # repainted from a tree to bare grass


# Erase a whole column. Walks UP from the shared floor and stops at the first gap, which is exact
# rather than approximate: _write_column fills floor..level contiguously (plus the ramp wedge one
# above), so a column can never have a hole for this to stop early on. The same contiguity is what
# _write_column's own walk-up cleanup already assumes.
# BOTH maps, because a cell that loses its ground may have been torn out at the time (#521) -- and
# because "clear this column" must mean the same thing wherever the column happens to live.
func _clear_column(cell: Vector2i, floor_row: int) -> void:
	BoardSpace.mark_basin(cell, false)
	for map: GridMap in _lattices(cell):
		_clear_column_on(map, cell, floor_row)


# Every lattice a column of this cell could be drawn in, null ones dropped -- the ONE list (#1132),
# where four sites spelled it by hand before and a site that missed a map drew a column twice.
func _lattices(cell: Vector2i) -> Array[GridMap]:
	var maps: Array[GridMap] = []
	var flying: GridMap = flight_maps.get(cell)
	for map: GridMap in [board, staged_board, hidden_board, flying]:
		if map != null:
			maps.append(map)
	return maps


func _flight_maps_list() -> Array[GridMap]:
	var maps: Array[GridMap] = []
	for map: GridMap in flight_maps.values():
		if map != null:
			maps.append(map)
	return maps


func _clear_column_on(map: GridMap, cell: Vector2i, floor_row: int) -> void:
	if map == null:
		return
	# Rows BELOW floor_row are deliberately not this walk's job -- sync()'s end-sweep owns them
	# (#968). Downward, "until the first gap" is the wrong rule: a raised floor leaves an orphan
	# separated from it by the rows the old, shorter column never filled.
	var y := floor_row
	while map.get_cell_item(Vector3i(cell.x, y, cell.y)) != GridMap.INVALID_CELL_ITEM:
		map.set_cell_item(Vector3i(cell.x, y, cell.y), GridMap.INVALID_CELL_ITEM)
		y += 1


# Which GridMap a cell's column belongs in (#521). A GridMap cell CANNOT be offset individually --
# it is a lattice -- so the tear-out moves the tiles by writing them into a second map whose NODE
# transform is the displacement. Both share one lattice and one mesh library, which is what makes
# the diorama an exact reconstruction rather than an arithmetic one.
#
# Null staged_board (the look-dev scene, a bare fixture) simply never stages.
func _map_for(cell: Vector2i) -> GridMap:
	# In the air first: a flying cell is staged too, so asking about staging first would land its
	# column in the diorama the moment anything re-wrote it mid-flight.
	var flying: GridMap = flight_maps.get(cell)
	if flying != null:
		return flying
	# Hidden by the camera (#1132), and AFTER the flight: nothing hides while the board is in the
	# air, so the order only matters if that rule is ever broken -- and then a tile in flight should
	# still be seen to fly.
	if hidden_board != null and _hidden_columns.has(cell):
		return hidden_board
	if staged_board != null and BoardSpace.is_staged(cell):
		return staged_board
	return board


# Every lattice this cell is NOT in. Was `_other_map`, singular, when there were two -- a name that
# quietly stopped being true the moment a column could also be in the air, and the failure would
# have been a tile drawn in two places at once.
func _maps_besides(cell: Vector2i, keep: GridMap) -> Array[GridMap]:
	var others: Array[GridMap] = []
	for map: GridMap in _lattices(cell):
		if map != keep:
			others.append(map)
	return others


# The lowest ROW any column has to reach down to. A dip must have a bottom rather than a hole,
# and every column shares one floor so the board's underside stays flat.
#
# It IS the lowest height, with no conversion (#427 slice 2), and that is arithmetic rather than
# coincidence: a slab is UNITS_PER_LEVEL rows deep and tops out at top_row_of(h), so its bottom row
# is h + UNITS_PER_LEVEL - 1 - (UNITS_PER_LEVEL - 1).
#
# Public since #319: the authoring poll compares it frame to frame, because a LOWERED floor is the
# one edit that invalidates every column at once and so cannot be reconciled incrementally.
func floor_row_of(heights: BoardHeights) -> int:
	return heights.lowest_elevation()


# The library the twins below are read off, or null with no board. Both caches are dropped if it is
# swapped.
func _library_of_twins() -> MeshLibrary:
	var library: MeshLibrary = board.mesh_library if board != null else null
	if library == null or library == _twin_library:
		return library
	_twin_library = library
	_buried_blocks.clear()
	_basin_twins.clear()
	for id: int in library.get_item_list():
		var twin_name := library.get_item_name(id)
		if not twin_name.ends_with(BASIN_TWIN_SUFFIX):
			continue
		var base := library.find_item_by_name(twin_name.trim_suffix(BASIN_TWIN_SUFFIX))
		if base != -1:
			_basin_twins[base] = id
	return library


# An item's basin twin (#654), or the item itself when it has none -- asked of the LIBRARY by name,
# so the mirror never has to know which items are water.
func basin_twin_of(item: int) -> int:
	return item if _library_of_twins() == null else _basin_twins.get(item, item)


# What an item is drawn as BELOW its column's surface (#1773): the plain block wearing the same side.
# Asked of the item's own side MATERIAL, so which wall a tile has is still answered once, by the
# generator. The item itself when there is no such block -- water, whose sides are a shader.
func buried_block_of(item: int) -> int:
	var library := _library_of_twins()
	if library == null:
		return item
	if not _buried_blocks.has(item):
		var found := -1
		var mesh := library.get_item_mesh(item)
		if mesh != null and mesh.get_surface_count() > 1:
			var side := mesh.surface_get_material(1) as StandardMaterial3D
			if side != null and side.albedo_texture != null:
				found = library.find_item_by_name(buried_block_name(side.albedo_texture))
		_buried_blocks[item] = item if found == -1 else found
	return _buried_blocks[item]


# One cell's whole COLUMN (#273): the surface block, over its buried block (#1773) repeated down to the
# shared floor, which is the dev's call — BoardMirror already splits surface (top face, from atlas
# coords) from material (side texture, from Kind), so a stack already reads as a cliff of that material.
# Painting a DIFFERENT tile under a tile is a separate ticket he scoped out.
#
# A sloped cell adds its CAP directly ABOVE its own surface, and the cap is as many ROWS tall as the
# cell CLIMBS (#427 slice 2) -- so a gentle slope reads one row taller than its flat neighbour and a
# 45 degree one reads two.
#
# WHICH cap is the cell's corner MASK, not a RampRise (#427 slice 3): the four cardinal wedges are
# four of the twelve legal masks, and outer and inner corners are the other eight. One mesh family
# per SHAPE and the GridMap's own yaw for the four rotations of each, which is why eight new forms
# cost two new meshes.
# The grid is taken so the cap can wear the cell's own art (#340). Asked INSIDE the sloped branch
# rather than resolved beside `item` at the caller: it costs a name format per lookup, and a flat
# cell -- almost every cell -- has no cap to pick art for.
func _write_column(cell: Vector2i, grid: TileMapLayer, item: int, heights: BoardHeights,
		floor_row: int) -> void:
	# Routed, and the OTHER map's column cleared first (#521): a cell that just staged (or just came
	# home) still holds its old column over there, and nothing else would ever come back for it.
	var map := _map_for(cell)
	for other: GridMap in _maps_besides(cell, map):
		_clear_column_on(other, cell, floor_row)
	var corners := heights.corners_at(cell)
	var top_row := BoardSpace.top_row_of(Terrain.low_of_corners(corners))   # units -> drawn row
	# The block at top_row is LOAD-BEARING under a cap, not just filler: its top face sits exactly at
	# the cell's surface, and the cap deliberately draws nothing down there -- neither the walls of
	# its flat side (always) nor, since the corner-cap fix, a ground triangle lying on its own floor.
	# That is what stopped an outer corner's flat half being drawn twice into one plane. Stop writing
	# this block and that half becomes a hole; draw it AND the cap's floor triangle and they fight.
	var climb := Terrain.climb_of_corners(corners)
	# THE BASIN (#654): a FLAT column's top block is its basin twin, which the water shader lets drop
	# its top half. The blocks under it have no twin, so the column's walls stay whole.
	# A sloped column's top is its cap, so it has no block top to drop. Only water has a twin.
	# Published as it is drawn, so BoardSpace.basin_drop() and the drawn columns are one answer.
	var top_item := basin_twin_of(item) if climb == 0 else item
	BoardSpace.mark_basin(cell, top_item != item)
	# Only the block AT the surface wears the ground on its rim (#1773). Under a cap that is still the
	# block at top_row: its rim meets a level neighbour along the slope's low edge (#559).
	var buried := buried_block_of(item)
	for y in range(floor_row, top_row + 1):
		var at := Vector3i(cell.x, y, cell.y)
		var want := top_item if y == top_row else buried
		if map.get_cell_item(at) != want:
			map.set_cell_item(at, want)
	var top := top_row
	if climb > 0:
		var cap := Vector3i(cell.x, top_row + 1, cell.y)
		var mask := Terrain.corner_mask(corners)
		var orientation := _form_orientation(mask)
		var cap_item := form_item_for_cell(grid, cell, mask, climb)
		if map.get_cell_item(cap) != cap_item \
				or map.get_cell_item_orientation(cap) != orientation:
			map.set_cell_item(cap, cap_item, orientation)
		# The cap's own upper rows, declared but not drawn -- see RAMP_FILL_ITEM_NAME.
		var fill := ramp_fill_item()
		for y in range(top_row + 2, top_row + climb + 1):
			var above_cap := Vector3i(cell.x, y, cell.y)
			if map.get_cell_item(above_cap) != fill:
				map.set_cell_item(above_cap, fill)
		top = top_row + climb
	# LOWERING a cell strands everything the column used to hold above its new top. Walk up until
	# the column is genuinely clear rather than assuming one stale cell — a 5-level cut leaves 5.
	# The OTHER end -- rows left under a RAISED floor -- is sync()'s end-sweep, never a walk down
	# from here: see _clear_column_on (#968).
	var above := top + 1
	while map.get_cell_item(Vector3i(cell.x, above, cell.y)) != GridMap.INVALID_CELL_ITEM:
		map.set_cell_item(Vector3i(cell.x, above, cell.y), GridMap.INVALID_CELL_ITEM)
		above += 1


# The generic cap's meshlib id for a given CLIMB and SHAPE, asked of the LIBRARY rather than
# hardcoded — the same reason item_for_tile indexes by name: the library is the mapping, and a
# literal id here would silently point at whatever the generator emitted second.
func ramp_item(climb: int, form := Terrain.Form.WEDGE) -> int:
	_ensure_item_index()
	var stem: String = RAMP_ITEM_NAMES.get(climb, "")
	if stem == "" or form == Terrain.Form.WEDGE:
		return _item_by_name.get(stem, GridMap.INVALID_CELL_ITEM)
	return _item_by_name.get("%s_%s" % [stem, form_suffix(form)], GridMap.INVALID_CELL_ITEM)


func ramp_fill_item() -> int:
	_ensure_item_index()
	return _item_by_name.get(RAMP_FILL_ITEM_NAME, GridMap.INVALID_CELL_ITEM)


# The wedge wearing THIS cell's own art (#340) — item_for_cell's twin, and it degrades the same way.
# A ramp used to be one hardcoded dirt mesh whatever was painted under it, so a stone ramp read as
# dirt; the generator now emits a variant per FLAT tile and this picks it.
#
# The generic wedge stays as the fallback rather than as dead scaffolding: the three cases
# item_for_tile already documents (empty cell, rotated alternative, multi-cell art) reach here too,
# and so does a standing prop, which is refused a rise at the brush but can still be painted onto a
# cell that already slopes.
func ramp_item_for_cell(grid: TileMapLayer, cell: Vector2i, climb: int,
		form := Terrain.Form.WEDGE) -> int:
	var source_id := grid.get_cell_source_id(cell)
	if source_id != -1 and grid.get_cell_alternative_tile(cell) == 0:
		_ensure_item_index()
		var own: int = _item_by_name.get(
				ramp_item_name(source_id, grid.get_cell_atlas_coords(cell), climb, form),
				GridMap.INVALID_CELL_ITEM)
		if own != GridMap.INVALID_CELL_ITEM:
			return own
	return ramp_item(climb, form)


# The cap for a cell's own MASK — ramp_item_for_cell asked the way _write_column needs it (#427
# slice 3), so a caller holding a mask never has to know which family it belongs to.
func form_item_for_cell(grid: TileMapLayer, cell: Vector2i, mask: int, climb: int) -> int:
	return ramp_item_for_cell(grid, cell, climb, Terrain.form_of_mask(mask))


# The yaw that turns an AUTHORED cap into the one this cell wants. Each shape is cut in exactly one
# orientation (Terrain.CANONICAL_MASKS) and the GridMap rotates it, which is what makes eight new
# corner forms cost two meshes.
#
# DERIVED from the ground's own uphill rather than a hand-written table of orthogonal indices, the
# way the wedge's own yaw always was: gradient_of_corners answers for every shape including the
# diagonal ones, so the mesh and the rules cannot drift about which way a cell climbs. A table would
# have needed twelve entries and no way to notice when one was wrong.
func _form_orientation(mask: int) -> int:
	var form := Terrain.form_of_mask(mask)
	var authored := Terrain.gradient_of_corners(
			Terrain.corners_of_form(0, Terrain.CANONICAL_MASKS[form]))
	var wanted := Terrain.gradient_of_corners(Terrain.corners_of_form(0, mask))
	if authored.is_zero_approx() or wanted.is_zero_approx():
		return 0
	var angle := Vector3(authored.x, 0.0, authored.y).signed_angle_to(
			Vector3(wanted.x, 0.0, wanted.y), Vector3.UP)
	return board.get_orthogonal_index_from_basis(Basis(Vector3.UP, angle))


# Every terrain state that STANDS something on its cell, reconciled in one pass. Both lists are
# required rather than defaulted: a caller that forgot one would silently erase every marker of
# that state, which is the failure #318 cost a release.
func refresh_states(heights: BoardHeights, burning: Array[Vector2i],
		covered: Array[Vector2i]) -> void:
	_reconcile_state(_fire_markers, burning, heights, _make_fire)
	_reconcile_state(_cover_markers, covered, heights, _make_cover)


# Add what is newly there, free what went, LEAVE STANDING what remains. The last clause is the
# one with teeth: a marker that is rebuilt every frame looks identical through the counts below,
# so the pin is node identity. One loop for every standing state — the invariant is the thing
# worth having in a single place.
#
# Standing is not the same as UNMOVED, though (#308): the ground under a survivor can be raised
# while its cell keeps burning, so its footing is re-read every pass. Same expression the builder
# is handed, and it costs the marker nothing it was relying on — identity is untouched.
func _reconcile_state(markers: Dictionary[Vector2i, Node3D], cells: Array[Vector2i],
		heights: BoardHeights, make: Callable) -> void:
	var wanted: Dictionary[Vector2i, bool] = {}
	for cell in cells:
		wanted[cell] = true
		if markers.has(cell):
			markers[cell].position = surface_point(cell, heights)
		else:
			# The CELL as well as the point: fire seeds its scatter and its animation phase off the
			# cell, so that one tile always burns the same way and two never burn in lockstep. Cover
			# ignores it — a shared loop is worth one unused parameter.
			var built: Node3D = make.call(cell, surface_point(cell, heights))
			if built != null:
				built.visible = not _hidden_columns.has(cell)   # born under a hidden column (#1132)
				markers[cell] = built
				_lamps_stale = true
	for cell: Vector2i in markers.keys():
		if not wanted.has(cell):
			markers[cell].queue_free()
			markers.erase(cell)
			_lamps_stale = true


# Which meshlib item draws this cell — the SURFACE question, asked the way the 2D asks it.
# Falls back to the cell's Kind when the tile has no item of its own, so the answer is always
# a real block.
func item_for_cell(grid: TileMapLayer, cell: Vector2i) -> int:
	var item := item_for_tile(grid.get_cell_source_id(cell), grid.get_cell_atlas_coords(cell),
			grid.get_cell_alternative_tile(cell))
	if item != GridMap.INVALID_CELL_ITEM:
		return item
	return KIND_TO_ITEM.get(GridUtils.get_terrain_kind_at_cell(grid, cell), FALLBACK_ITEM)


# The tile's OWN item, or INVALID_CELL_ITEM when the meshlib has none. Three ways to get
# there, all deliberate: an empty cell (source -1), a flipped/rotated ALTERNATIVE, and a tile
# the generator skipped (multi-cell art, which cannot go onto a 1x1 top face un-squashed).
# INVALID_CELL_ITEM is the sentinel because it is already GridMap's own "no item" — this
# function never writes it to the board; item_for_cell converts it into the Kind block.
func item_for_tile(source_id: int, coords: Vector2i, alternative: int) -> int:
	if source_id == -1 or alternative != 0:
		return GridMap.INVALID_CELL_ITEM
	_ensure_item_index()
	return _item_by_name.get(tile_item_name(source_id, coords), GridMap.INVALID_CELL_ITEM)


# The ONE spelling of a tile's meshlib item name. tools/lookdev/gen_lookdev_assets.gd writes
# the items with this exact call, so the mapping cannot drift from the artifact it maps —
# there is no second table to keep in sync.
static func tile_item_name(source_id: int, coords: Vector2i) -> String:
	return "tile_%d_%d_%d" % [source_id, coords.x, coords.y]


# The ONE spelling of a basin twin's name, read by the generator that writes it and by the mirror
# that looks it up -- the tile_item_name contract, one family along.
static func basin_twin_name(item_name: String) -> String:
	return item_name + BASIN_TWIN_SUFFIX


# The ONE spelling of a buried block's name (#1773), off the side texture it wears: the generator
# writes it, buried_block_of looks it up.
static func buried_block_name(side: Texture2D) -> String:
	return side.resource_path.get_file().get_basename() + BURIED_BLOCK_SUFFIX


# The same contract for a solid prop's geometry item (#264). A separate namespace rather than a
# suffix on the ground item, because the two answer different questions about one tile: what the
# cell's SURFACE looks like, and what STANDS on it.
static func prop_item_name(source_id: int, coords: Vector2i) -> String:
	return "prop_%d_%d_%d" % [source_id, coords.x, coords.y]


# And the same contract for ONE PIECE of a VOID tile's rim (#876 slice 2). A fourth namespace: what
# a hole's MOUTH is dressed with is a different question from what its cell's surface looks like,
# and the tile has no surface -- its column is cleared.
#
# The part is a piece of the frame, not a mask: "n"/"s"/"w"/"e" are the mid-edge strips and
# "nw"/"ne"/"sw"/"se" the corners. The frame is composed at RUNTIME from up to eight of them,
# because each edge seats at its own NEIGHBOUR'S height and one baked frame could carry only one.
static func rim_item_name(source_id: int, coords: Vector2i, part: String) -> String:
	return "rim_%d_%d_%d_%s" % [source_id, coords.x, coords.y, part]


# And the same contract for the tile's own ramp wedge (#340). A third namespace, not a flag on the
# ground item: a cell can be flat or sloped and the two need different geometry off one tile.
# Only FLAT tiles get one — a rock cannot slope — which is what makes the fallback below load-bearing.
#
# The CLIMB is part of the name since #427 slice 2, because a tile's gentle wedge and its steep one
# are different geometry off the same art — one question ("which mesh draws this tile's slope?")
# whose answer now takes two inputs, rather than two nearly-identical name functions.
#
# The SHAPE joined it in #427 slice 3, for exactly the same reason one input along: a cell can be a
# cardinal wedge, an outer corner or an inner one, and those are different geometry off one tile.
# The wedge keeps its historical spelling so ~300 existing items keep their names, and the two new
# families get their own — a suffix rather than a fourth naming function.
static func ramp_item_name(source_id: int, coords: Vector2i, climb: int,
		form := Terrain.Form.WEDGE) -> String:
	var stem := "ramp_%d_%d_%d_rise%d" % [source_id, coords.x, coords.y, climb]
	return stem if form == Terrain.Form.WEDGE else "%s_%s" % [stem, form_suffix(form)]


# The one spelling of a shape inside an item name. A table rather than the enum's own key, because
# the names are baked into a committed 2000-item artifact and renaming the enum must not silently
# orphan every mesh in it.
static func form_suffix(form: Terrain.Form) -> String:
	match form:
		Terrain.Form.OUTER:
			return "outer"
		Terrain.Form.INNER:
			return "inner"
	return "wedge"


func _ensure_item_index() -> void:
	if _item_index_built or board == null or board.mesh_library == null:
		return
	_item_index_built = true
	for id: int in board.mesh_library.get_item_list():
		_item_by_name[board.mesh_library.get_item_name(id)] = id


# The brush preview: the REAL block that would be painted, half-transparent (dev ruling —
# WYSIWYG beat the bracket I recommended). It runs item_for_cell against the 2D GHOST LAYER,
# which is the same function sync() runs against the real grid — so the preview physically
# cannot disagree with the paint that follows it; only the material differs.
#
# The flat preview spans a LEVEL, reaching DOWN from the surface the click authors (#427 slice 2
# follow-up). One block mesh is one ROW since that slice made a row a height UNIT, so drawing a
# single one covered the top half of the level-deep slab a paint actually makes — the top face right,
# the bottom half a level up. Not a setting: how deep a PREVIEW draws is the slab the paint makes,
# and a WYSIWYG preview with a knob is a preview that can be wrong on purpose. The knob the dev asked
# for answers for the hover SELECTOR instead (BoardOverlays.selector_depth), which is the object he
# actually reported and which is up in normal play.
#
# SCALED rather than stacked, deliberately. Stacking the column's real rows is the WYSIWYG-honest
# move everywhere else in this file, but the ghost wears a flat translucent material_override: two
# boxes meeting would show their shared faces as a bright band across the middle of the block.
# One box is what a preview should look like, and the override erases the texture so the stretch has
# nothing to distort. It does assume a ground block is exactly one row tall -- the generator's own
# default, pinned by test rather than left to trust.
func show_brush_ghost(ghost: BrushGhost) -> void:
	if ghost == null:
		hide_brush_ghost()
		return
	if ghost.kind == BrushGhost.Kind.VERTEX:
		_show_vertex_ghost(ghost)
		return
	if ghost.source == null:
		hide_brush_ghost()
		return
	_ensure_brush_ghost()
	# A ramp previews as the WEDGE one row above its own surface, the rule _write_column paints by.
	# A flat paint previews the block that would become the column's new top.
	var ramping := ghost.rise != Terrain.RampRise.NONE
	var item := ramp_item_for_cell(ghost.source, ghost.cell, ghost.climb) if ramping \
			else item_for_cell(ghost.source, ghost.cell)
	var row := BoardSpace.top_row_of(ghost.height) + (1 if ramping else 0)
	var mesh: Mesh = board.mesh_library.get_item_mesh(item)
	if _brush_ghost.mesh != mesh:
		_brush_ghost.mesh = mesh
	# The item's own transform carries any authored offset/rotation; the cell supplies where. A
	# wedge needs the same yaw the real one gets, or the ghost previews a slope climbing elsewhere.
	var item_xform: Transform3D = board.mesh_library.get_item_mesh_transform(item)
	var basis := item_xform.basis
	if ramping:
		# Through the MASK, like the real column (#427 slice 3). The brush still authors only cardinal
		# ramps, so this always lands on the wedge family -- but asking the one yaw function is what
		# keeps the preview turning with the caps when slice 4 lets a corner be painted.
		basis = board.get_basis_with_orthogonal_index(
				_form_orientation(Terrain.RISE_MASKS[ghost.rise])) * basis
	var at := BoardSpace.of_cell(ghost.cell, row)
	var origin := BoardSpace.cell_center(at) + item_xform.origin
	# A wedge keeps its own extent -- it already draws exactly the volume it authors, so stretching it
	# would preview a slope that is not the one being painted. The flat block grows DOWNWARD from its
	# top face, which is the surface the click authors and the one thing that must not move.
	if not ramping:
		basis.y *= float(Terrain.UNITS_PER_LEVEL)
		origin.y -= float(Terrain.UNITS_PER_LEVEL - 1) * BoardSpace.ROW_HEIGHT * 0.5
	_brush_ghost.transform = Transform3D(basis, origin)
	_brush_ghost.visible = true


# The corner tool's preview (#427 slice 4): a small cube ON the point the drag has hold of, at the
# height the click would set it to. A POINT and not a block, because that is what the gesture moves —
# previewing a whole cell would name the wrong thing entirely, and there are four cells involved.
#
# It shares the ghost NODE with the tile preview rather than standing a second one up beside it: only
# one paint mode is live at a time, so two nodes would be two things to remember to hide, which is
# how a stale preview outlives its mode.
func _show_vertex_ghost(ghost: BrushGhost) -> void:
	_ensure_brush_ghost()
	if _vertex_ghost_mesh == null:
		_vertex_ghost_mesh = BoxMesh.new()
	var edge := brush_vertex_ghost_size * BoardSpace.CELL_SIZE
	_vertex_ghost_mesh.size = Vector3(edge, edge, edge)
	if _brush_ghost.mesh != _vertex_ghost_mesh:
		_brush_ghost.mesh = _vertex_ghost_mesh
	_brush_ghost.transform = Transform3D(Basis.IDENTITY,
			BoardSpace.vertex_point(ghost.vertex, float(ghost.height)))
	_brush_ghost.visible = true


func hide_brush_ghost() -> void:
	if _brush_ghost == null or not _brush_ghost.visible:
		return
	_brush_ghost.visible = false


func _ensure_brush_ghost() -> void:
	if _brush_ghost != null:
		return
	_brush_ghost = MeshInstance3D.new()
	_brush_ghost.name = "BrushGhost"
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_brush_ghost.material_override = mat
	_tint_brush_ghost()
	_brush_ghost.visible = false
	_brush_ghost.layers = BoardOverlays.WORLD_RENDER_LAYER
	board.add_child(_brush_ghost)


func _tint_brush_ghost() -> void:
	if _brush_ghost != null:
		(_brush_ghost.material_override as StandardMaterial3D).albedo_color = Color(1.0, 1.0, 1.0, brush_ghost_alpha)


func _set_brush_ghost_alpha(value: float) -> void:
	brush_ghost_alpha = value
	_tint_brush_ghost()


func fire_marker_count() -> int:
	return _fire_markers.size()


# The flame node standing on a cell, or null. The identity read the persistence pin needs.
func fire_marker_at(cell: Vector2i) -> Node3D:
	return _fire_markers.get(cell)


func cover_marker_count() -> int:
	return _cover_markers.size()


# The bumps standing on a covered cell, or null — the fire reads' twin.
func cover_marker_at(cell: Vector2i) -> Node3D:
	return _cover_markers.get(cell)


# Where the flame's CENTRE sits above the tile's top face, clamped so its bottom edge always
# clears the ground by flame_ground_gap. A QuadMesh is centred on its origin, so the authored
# 0.35 lift against a 0.7-tall quad put the bottom edge at exactly y = 0 — coplanar with the
# tile it stands on. That was invisible while the flame did not write depth and became the
# worst z-fighting on the board the moment it did (reported in play, 2026-08-14). Clamped
# rather than merely re-defaulted: the knob must not be able to author the bug back.
# Only clamped while the flame WRITES depth, because that is the only time coplanarity
# costs anything — the bottom edge sat in the ground plane harmlessly for months before
# #236 put the quad in the depth buffer. With depth off the authored lift stands, so the
# default configuration reproduces the pre-#236 look exactly rather than approximately.
func flame_base_lift() -> float:
	return flame_base_lift_for(flame_size.y)


# The same answer for ONE quad of a cell's fire, which since #324 is not always the authored size:
# the smaller flames of the scatter stand proportionally lower, or a 0.6-scale flame would float
# where the full-size one stands. The GAP does not scale with them — it is a z-fight clearance, not
# a proportion, so every quad clears the ground by the same authored amount.
func flame_base_lift_for(height: float) -> float:
	var lift := flame_lift
	if flame_size.y > 0.0:
		lift = flame_lift * (height / flame_size.y)
	if not flame_writes_depth:
		return lift
	return maxf(lift, height * 0.5 + flame_ground_gap)


func _make_fire(cell: Vector2i, at: Vector3) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	root.position = at
	for i in maxi(1, flame_count):
		root.add_child(_make_flame(cell, i))
	_add_light(root, flame_light_color, flame_light_energy, flame_light_range, 0.6)
	return root


# One flame of a cell's fire. The scatter is DERIVED from the cell (a hash, not an rng draw), so a
# tile looks the same every time it is lit and two burning tiles never move together — the same
# determinism the rest of the project holds itself to, applied to a look.
#
# Index 0 stands tall at the middle of the ring; the others are smaller and ride it. Nothing sits
# exactly on the cell centre, which is where the unit sprite's plane passes (#298) — the per-frame
# camera push does the real separating, this only stops them starting out welded.
func _make_flame(cell: Vector2i, index: int) -> MeshInstance3D:
	var count := maxi(1, flame_count)
	var seed_angle := _cell_phase(cell) * TAU
	var angle := seed_angle + TAU * float(index) / float(count)
	var radius := flame_spread * (0.35 if index == 0 else 1.0)
	var scale_of := 1.0 if index == 0 else 0.62 + 0.18 * fposmod(_cell_phase(cell) * 7.0
			+ float(index) * 0.37, 1.0)

	var flame := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = flame_size * scale_of
	var material := StandardMaterial3D.new()
	# DEPTH_PRE_PASS, not plain ALPHA: unit sprites are ALPHA_CUT_OPAQUE_PREPASS, so they
	# write depth and a pure-alpha flame is drawn afterwards and depth-TESTED against them.
	# #236 turned that on because a downed body swallowed the flame whole; that symptom no
	# longer reproduces and #243 is closed.
	#
	# What the switch does NOT do is trade one artefact for another, which is what this
	# comment claimed until #298. The marker root and the sprite origin share a cell centre
	# and both are BILLBOARD_FIXED_Y, so the two quads are not near-coplanar — they are the
	# SAME plane, and the flame fights the sprite either way. Swallowed vs. speckled is which
	# way the per-fragment precision fell. Only separating the planes reaches a clean frame,
	# and flame_lift cannot: Y is the one axis that does not separate them. The ground half
	# is fixed by the geometry below, and the sprite half by the per-frame camera push.
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS if flame_writes_depth \
			else BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(0, 0, 0, 1)
	material.albedo_texture = load(FLAME_TEXTURE_PATH) as Texture2D
	material.emission_enabled = true
	material.emission = flame_glow_color
	material.emission_energy_multiplier = flame_glow_energy
	material.emission_texture = material.albedo_texture
	material.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	# One frame of the sheet fills the quad; _animate_flames slides the window along it. The
	# emission texture IS the albedo texture, so both follow the one uv1 transform.
	material.uv1_scale = Vector3(1.0 / float(FLAME_FRAMES), 1.0, 1.0)
	# Above every overlay layer, structurally rather than by luck. Unset, this was 0 while
	# Layer.TERRAIN sorts at 2, so a frost icon painted onto a burning tile drew over the flame
	# and the fire read as ERASED (#245, found in play). Transparent materials draw in priority
	# order and this one does not write depth, so the sort IS the whole answer here.
	material.render_priority = BoardOverlays.EFFECT_RENDER_PRIORITY
	quad.material = material
	flame.mesh = quad
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flame.layers = BoardOverlays.WORLD_RENDER_LAYER   # never painted by a ground decal (#358)
	# Where this flame stands when nothing is pushing it. Kept as meta rather than read back off
	# the node, because _animate_flames OVERWRITES position every frame with the camera push —
	# a resting place derived from the pushed one would walk away from the cell.
	flame.set_meta(FLAME_REST_META, Vector3(
			sin(angle) * radius, flame_base_lift_for(quad.size.y), cos(angle) * radius))
	flame.set_meta(FLAME_PHASE_META, fposmod(_cell_phase(cell) + float(index) * 0.41, 1.0))
	flame.position = flame.get_meta(FLAME_REST_META)
	return flame


# A stable number in [0, 1) for a cell — the seed both the scatter and the phase come off. Hashed
# rather than drawn, so it survives a marker being rebuilt and needs no per-cell store.
func _cell_phase(cell: Vector2i) -> float:
	return float(hash(cell) % 1000) / 1000.0


# Re-stand every fire that is already burning. What makes the four geometry knobs LIVE: the fire
# poll only calls refresh_states when the burning SET changes, so on a static board a slider would
# otherwise move nothing until the next ignition. Same shape as _set_tuft_scale's sweep, one level
# up — a flame's size is baked into its mesh, so re-standing is the only way to apply it.
func _rebuild_fires() -> void:
	for cell: Vector2i in _fire_markers.keys():
		var standing: Node3D = _fire_markers[cell]
		var at := standing.position
		standing.queue_free()
		var rebuilt := _make_fire(cell, at)
		rebuilt.visible = not _hidden_columns.has(cell)   # a knob drag must not show a hidden fire
		_fire_markers[cell] = rebuilt
		_lamps_stale = true


# --- Water (#552) ------------------------------------------------------------------------------

# The ONE spelling of "push a water knob at the shader", so a new row is a name and a value rather
# than a fourth way to reach RenderingServer. Names match the shader's `global uniform` lines and
# project.godot's [shader_globals] section exactly — a typo here is silent in GLSL, which is what
# test_the_water_shader_declares_every_knob_board_mirror_pushes exists to catch.
func _push_water(uniform: StringName, value: Variant) -> void:
	RenderingServer.global_shader_parameter_set(uniform, value)


# The basin's drop (#654): the depth knob, clamped by BoardSpace.basin_depth(). battle3d re-pushes it
# when the knob moves, since a knob writes a static and nothing announces it.
func push_basin_drop(drop: float) -> void:
	basin_drop_pushed = drop
	_push_water(&"water_basin_drop", drop)


# Everything at once, on entering the tree. Without it the board wears project.godot's saved
# defaults until someone happens to move a slider, which is the same born-dead-knob failure #264
# shipped and #380 named.
func _push_all_water() -> void:
	push_basin_drop(BoardSpace.basin_depth())
	_push_water(&"water_deep_wave_speed", water_deep_wave_speed)
	_push_water(&"water_shallow_wave_speed", water_shallow_wave_speed)
	_push_water(&"water_deep_wave_scale", water_deep_wave_scale)
	_push_water(&"water_shallow_wave_scale", water_shallow_wave_scale)
	_push_water(&"water_deep_band_contrast", water_deep_band_contrast)
	_push_water(&"water_shallow_band_contrast", water_shallow_band_contrast)
	_push_water(&"water_deep_ripple", water_deep_ripple)
	_push_water(&"water_shallow_ripple", water_shallow_ripple)
	_push_water(&"water_deep_roughness", water_deep_roughness)
	_push_water(&"water_shallow_roughness", water_shallow_roughness)
	_push_water(&"water_deep_specular", water_deep_specular)
	_push_water(&"water_shallow_specular", water_shallow_specular)
	_push_water(&"water_deep_seam", water_deep_seam)
	_push_water(&"water_shallow_seam", water_shallow_seam)
	_push_water(&"water_deep_body_shade", water_deep_body_shade)
	_push_water(&"water_shallow_body_shade", water_shallow_body_shade)
	_push_water(&"water_shallow_bed", water_shallow_bed)
	_push_water(&"water_shallow_bed_color", water_shallow_bed_color)
	_push_water(&"water_shallow_bed_grain", water_shallow_bed_grain)
	_push_water(&"water_shallow_caustics", water_shallow_caustics)
	_push_water(&"water_shallow_caustics_scale", water_shallow_caustics_scale)
	_push_water(&"water_deep_foam_width", water_deep_foam_width)
	_push_water(&"water_shallow_foam_width", water_shallow_foam_width)
	_push_water(&"water_deep_foam_color", water_deep_foam_color)
	_push_water(&"water_shallow_foam_color", water_shallow_foam_color)
	_push_water(&"water_deep_color", water_deep_color)
	_push_water(&"water_shallow_color", water_shallow_color)
	_push_water(&"water_deep_shore_darken", water_deep_shore_darken)
	_push_water(&"water_shallow_shore_darken", water_shallow_shore_darken)
	_push_water(&"water_deep_bank_depth", water_deep_bank_depth)
	_push_water(&"water_shallow_bank_depth", water_shallow_bank_depth)
	_push_water(&"water_deep_bank_wobble", water_deep_bank_wobble)
	_push_water(&"water_shallow_bank_wobble", water_shallow_bank_wobble)
	_push_water(&"water_depth_range", water_depth_range)
	_push_water(&"water_shore_fade_range", water_shore_fade_range)


# The board's own water, as something the SHADER can read (#552 slice 2). One texel per cell, white
# where that cell is water -- and the answer to the objection #552 filed against keeping water a
# MeshLibrary item at all: "a foam edge has to know its neighbours, and a meshlib item knows nothing
# about the cell next to it."
#
# The texture's texel centres land on CELL centres, so the shader's filter_linear gives it a
# distance-to-shore ramp for nothing: 1.0 inside the water, exactly 0.5 on the shared edge with
# land. No distance field to bake and no neighbour walk here.
#
# BOARD DATA, so it is derived rather than an @export -- but it rides _push_water like every water
# global, because "how does a water value reach the shader" should have one answer.
#
# Its ALPHA carries the submerged bank's walls since #654 (_bank_bits_at).
#
# Held as a MEMBER on purpose: the global uniform stores the texture's RID, and a local would free
# the ImageTexture the moment this returns.
var _water_mask := ImageTexture.new()

# ...and the SHOCK crawl's own picture (#887), held for the same reason: the global uniform stores
# an RID and a local would free the texture the moment this returns.
var _shock_mask := ImageTexture.new()


# How far from the shore the distance ramp runs before it saturates, in CELLS, and the reason the
# mask stopped being a bitmap (#552 slice 2b). A BINARY mask thresholded through filter_linear gives
# a band whose width follows the interpolation GRADIENT -- steep across a straight edge, shallow
# near a corner -- so an L-shaped patch grew a fat mushy corner while its straight runs stayed
# crisp. A real distance field has a constant gradient, so the band has a constant width everywhere,
# which is the whole fix.
#
# It is PUSHED rather than spelled again in the shader. The decode needs this number, and a const in
# each language is one edit away from two different answers with nothing to catch it.
const SHORE_RANGE := 2.0

# How far G and B reach before they saturate, in CELLS. Deliberately NOT SHORE_RANGE (#578): R is
# encoded over two cells so the foam band keeps sub-art-pixel precision, and widening it far enough
# to carry a depth cue would quantise the surf into visible steps. These two channels want reach
# instead -- a quarter-cell per 8-bit step at this range, which nothing here reads finely.
#
# It is the ENCODE scale only. How wide the depth ramp actually READS is water_depth_range, a knob
# the shader applies after decoding, so the dev can sweep the width without rebuilding the mask.
const MASK_RANGE := 8.0

# Chamfer weights: orthogonal, then diagonal. The standard two-sweep approximation to Euclidean --
# a couple of percent out on long diagonals, which is invisible in a field that saturates at
# SHORE_RANGE and is read through an 8-bit channel.
const CHAMFER_ORTHOGONAL := 1.0
const CHAMFER_DIAGONAL := 1.41421356


# Called from BOTH sync doors rather than from reconcile_cell: the mask is a whole-board artifact
# and reconcile_cell is per-cell, so there is nothing to write there. One implementation, two call
# sites -- which is not a second answer to anything.
func _rebuild_water_mask(grid: TileMapLayer, heights: BoardHeights) -> void:
	var rect := grid.get_used_rect()
	if rect.size.x <= 0 or rect.size.y <= 0:
		# An empty board still owes the shader a DEFINED mask. An unset sampler reads as white,
		# which would mean "every cell is water" -- and therefore no shore anywhere.
		_push_mask(Image.create(1, 1, false, Image.FORMAT_RGBA8), Rect2i(0, 0, 1, 1))
		return
	var w := rect.size.x
	var h := rect.size.y
	# Flat board-order arrays rather than Dictionaries: the sweeps below touch every neighbour of
	# every cell four times over, and this is the one place in the mask that could get expensive.
	var wet := PackedByteArray()
	wet.resize(w * h)
	var dry := PackedByteArray()
	dry.resize(w * h)
	var deep := PackedByteArray()
	deep.resize(w * h)
	for i in w * h:
		# Anything that is not water is shore, INCLUDING a cell inside the rect nobody painted --
		# a hole is a bank as far as a shoreline is concerned.
		dry[i] = 1
	for cell in grid.get_used_cells():
		if GridUtils.get_terrain_kind_at_cell(grid, cell) != Terrain.Kind.WATER:
			continue
		var i := (cell.y - rect.position.y) * w + (cell.x - rect.position.x)
		wet[i] = 1
		dry[i] = 0
		# The SAME flag the rules read and the generator used to bake per material -- GridUtils
		# .walkable_of, one spelling (#552 slice 1). Deep is the water that drowns you.
		deep[i] = 0 if GridUtils.walkable_of(grid.get_cell_tile_data(cell)) else 1

	var to_dry := _chamfer(dry, w, h)
	var to_wet := _chamfer(wet, w, h)

	# G is a signed distance from the shallow/deep boundary since #578 -- the same transform R uses
	# for the shore, one boundary along. It was 0 or 1 with a one-cell bilinear glide, which is why
	# the depth ramp could only ever be a cell wide however it was tuned.
	var shallow_seed := PackedByteArray()
	shallow_seed.resize(w * h)
	for i in w * h:
		shallow_seed[i] = 1 if (wet[i] == 1 and deep[i] == 0) else 0
	var to_shallow := _chamfer(shallow_seed, w, h)
	var to_deep := _chamfer(deep, w, h)
	var depth := PackedFloat32Array()
	depth.resize(w * h)
	for i in w * h:
		if wet[i] == 0:
			continue
		# The same half-cell offset R takes, for the same reason: a deep cell touching shallow sits
		# at +0.5 and its neighbour at -0.5, so the shader's midpoint lands on the shared edge. A
		# water_depth_range of 0.5 therefore reproduces the pre-#578 hard step exactly.
		var toward := (to_shallow[i] - 0.5) if deep[i] == 1 else -(to_deep[i] - 0.5)
		depth[i] = clampf(0.5 + toward / (2.0 * MASK_RANGE), 0.0, 1.0)

	var image := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var i := y * w + x
			# Centre-to-centre distance minus the half cell that separates a centre from its own
			# edge, so a water cell touching land sits at exactly +0.5 and its neighbour at -0.5 --
			# which is what puts the shader's 0.5 threshold back on the shared cell edge, exactly
			# where the binary mask had it. Straight shores are unchanged; corners are not.
			var signed := (to_dry[i] - 0.5) if wet[i] == 1 else -(to_wet[i] - 0.5)
			var r := clampf(0.5 + signed / (2.0 * SHORE_RANGE), 0.0, 1.0)
			# B: how far out to sea, unsigned and over the wide range. It is what lets water lose
			# light as it leaves the land -- a DARK depth cue rather than another bright one. Land
			# falls out at 0 for free, its own distance to dry being zero.
			var b := clampf((to_dry[i] - 0.5) / MASK_RANGE, 0.0, 1.0)
			# A: the submerged bank's bits (#654), water cells only.
			var bank := 0
			if wet[i] == 1:
				bank = _bank_bits_at(grid, heights, rect.position + Vector2i(x, y))
			image.set_pixel(x, y, Color(r, _deepness_at(wet, depth, w, h, x, y), b, float(bank) / 255.0))
	# A 2D cell's y IS the world z (BoardSpace.flat), and a cell is one world unit across, so the
	# used rect doubles as the world rect with no conversion.
	_push_mask(image, rect)


# G, and the DILATE that makes it usable. A water cell carries its own encoded depth; a LAND cell
# takes the DEEPEST value beside it, and without that the blend breaks at every cliff: bilinear from
# a deep cell's centre reaches into its land neighbours, so a land 0 would drag deep water toward
# shallow along the whole rim and fade the bed in where no bottom should show. Eight neighbours
# because the sample can reach a cell's own corner, and the DEEPER wins a tie -- arbitrary where a
# land cell touches both, and stated rather than discovered.
#
# It carries the neighbour's own RAMP value since #578 rather than a flat 1.0: a cliff beside water
# three cells out from the shallows must read as three cells out, not as maximum depth.
func _deepness_at(wet: PackedByteArray, depth: PackedFloat32Array, w: int, h: int,
		x: int, y: int) -> float:
	var i := y * w + x
	if wet[i] == 1:
		return depth[i]
	var best := 0.0
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			var nx: int = x + dx
			var ny: int = y + dy
			if nx < 0 or ny < 0 or nx >= w or ny >= h:
				continue
			var n := ny * w + nx
			if wet[n] == 1 and depth[n] > best:
				best = depth[n]
	return best


# Distance from every cell to the nearest SET cell, in cells. Two sweeps, forward then backward,
# which is the whole algorithm: after the first every cell knows the best route from above-left, and
# after the second from below-right, and between them that is every route there is.
func _chamfer(seed: PackedByteArray, w: int, h: int) -> PackedFloat32Array:
	var far := float(w + h) * 2.0
	var d := PackedFloat32Array()
	d.resize(w * h)
	for i in w * h:
		d[i] = 0.0 if seed[i] == 1 else far
	for y in h:
		for x in w:
			var i := y * w + x
			if x > 0:
				d[i] = minf(d[i], d[i - 1] + CHAMFER_ORTHOGONAL)
			if y > 0:
				d[i] = minf(d[i], d[i - w] + CHAMFER_ORTHOGONAL)
				if x > 0:
					d[i] = minf(d[i], d[i - w - 1] + CHAMFER_DIAGONAL)
				if x < w - 1:
					d[i] = minf(d[i], d[i - w + 1] + CHAMFER_DIAGONAL)
	for y in range(h - 1, -1, -1):
		for x in range(w - 1, -1, -1):
			var i := y * w + x
			if x < w - 1:
				d[i] = minf(d[i], d[i + 1] + CHAMFER_ORTHOGONAL)
			if y < h - 1:
				d[i] = minf(d[i], d[i + w] + CHAMFER_ORTHOGONAL)
				if x < w - 1:
					d[i] = minf(d[i], d[i + w + 1] + CHAMFER_DIAGONAL)
				if x > 0:
					d[i] = minf(d[i], d[i + w - 1] + CHAMFER_DIAGONAL)
	return d


# The submerged bank's bits in the mask's ALPHA (#654), which the water shader reads back with
# texelFetch: one bit per edge of a water cell that has a bank behind it. A wall is GROUND -- not
# water, not a hole, not off the board -- standing at least as high as the water at their shared
# edge, because only then does the neighbour's side face reach down into the water. Bits 4-7 are free.
const BANK_SIDES: Dictionary[int, Vector2i] = {
	1: Vector2i(0, -1), # north
	2: Vector2i(1, 0), # east
	4: Vector2i(0, 1), # south
	8: Vector2i(-1, 0), # west
}


func _bank_bits_at(grid: TileMapLayer, heights: BoardHeights, cell: Vector2i) -> int:
	var bits := 0
	for side: int in BANK_SIDES:
		var dir: Vector2i = BANK_SIDES[side]
		var near := cell + dir
		if not GridUtils.has_ground(grid, near) or GridUtils.is_void_at(grid, near) \
				or GridUtils.get_terrain_kind_at_cell(grid, near) == Terrain.Kind.WATER:
			continue
		if heights != null and BoardSpace.surface_height_at_edge(near, -dir, heights) \
				< BoardSpace.surface_height_at_edge(cell, dir, heights) - 0.001:
			continue
		bits |= side
	return bits


func _push_mask(image: Image, rect: Rect2i) -> void:
	water_mask_built = image
	_water_mask_rect = rect
	_water_masks_pushed += 1
	# set_image unconditionally rather than branching to the cheaper ImageTexture.update() when the
	# size happens to match. Two code paths for an operation that runs when TERRAIN IS EDITED buys
	# nothing measurable, and only one of them would ever be exercised by a board that never
	# changes shape.
	_water_mask.set_image(image)
	_push_water(&"water_board_mask", _water_mask)
	_push_water(&"water_board_mask_rect",
			Vector4(rect.position.x, rect.position.y, rect.size.x, rect.size.y))
	# Travels WITH the mask rather than from _push_all_water: it is how to decode this picture, and
	# a mask pushed before its scale would be decoded through a zero.
	_push_water(&"water_board_shore_range", SHORE_RANGE)
	_push_water(&"water_board_mask_range", MASK_RANGE)


# THE ICE (#1630, #584): which cells are frozen, and which a queued freeze would freeze. OverlayMirror's
# poll calls this every frame; it builds only when the cells, or something the ice is laid on, have
# moved, and otherwise only follows a tile in flight. Each store it is drawn through is gated on that
# store's own version: the heights, the staging, the basin, and the water mask it is painted over.
#
# A column the camera has hidden (#1132) takes its ice with it, and keeps its place in the mask, so its
# neighbours grow no rim where it stood.
func show_ice(heights: BoardHeights, frozen: Array[Vector2i], queued: Array[Vector2i],
		queued_lift: float) -> void:
	var seen := [frozen, queued, queued_lift, _hidden_columns, _water_masks_pushed,
			heights.dirty.version if heights != null else 0, BoardSpace.staging_version, BoardSpace.basin_version]
	if seen == _ice_seen:
		ice.follow()
		return
	_ice_seen = seen.duplicate(true)
	# A queued freeze over ice already standing changes nothing, so it draws nothing.
	var fresh: Array[Vector2i] = []
	for cell in queued:
		if not frozen.has(cell) and not fresh.has(cell):
			fresh.append(cell)
	_push_ice_mask(frozen, fresh)
	ice.lay(ice.standing, _uncovered(frozen), IceSurface.LIFT, heights)
	ice.lay(ice.planned, _uncovered(fresh), queued_lift, heights)


func _uncovered(cells: Array[Vector2i]) -> Array[Vector2i]:
	return cells.filter(func(cell: Vector2i) -> bool: return not is_column_hidden(cell))


# RED frozen, GREEN about to be, one texel a cell, over the board mask's own rect -- one picture of where
# the cells are, the shock's way. The water shader reads the red and holds that cell's water still.
func _push_ice_mask(frozen: Array[Vector2i], queued: Array[Vector2i]) -> void:
	var size := _water_mask_rect.size.max(Vector2i.ONE)
	var image := Image.create(size.x, size.y, false, Image.FORMAT_RG8)
	for cell in frozen + queued:
		if _water_mask_rect.has_point(cell):
			var at := cell - _water_mask_rect.position
			image.set_pixelv(at, Color(1.0, 0.0, 0.0) if frozen.has(cell) else Color(0.0, 1.0, 0.0))
	ice_mask_built = image
	_ice_mask.set_image(image)
	_push_water(&"water_ice_mask", _ice_mask)


# WHERE A SHOCK'S CURRENT IS RUNNING, as a picture the water shader can read (#887).
#
# Here rather than in the effect, because "what picture does the water read" already has an owner
# and a rect: the board mask is built over `grid.get_used_rect()` and decoded through
# `water_board_mask_rect`, so the crawl rides the SAME rect and the two can never disagree about
# where a cell is. A second rect would be a second answer to that (Law #4).
#
# ONE TEXEL PER CELL holding the hop's own STEP, +1 so that zero can mean "the current never came
# here" -- which also keeps the struck cell itself distinguishable from dry board. R8 and sampled
# NEAREST at the far end, because this is a category rather than a field: a step interpolated
# between two cells is a hop that never happened.
func push_shock(grid: TileMapLayer, steps: Dictionary[Vector2i, int]) -> void:
	var rect := grid.get_used_rect() if grid != null else Rect2i()
	if rect.size.x <= 0 or rect.size.y <= 0:
		_push_shock_image(Image.create(1, 1, false, Image.FORMAT_R8))
		return
	var image := Image.create(rect.size.x, rect.size.y, false, Image.FORMAT_R8)
	image.fill(Color(0.0, 0.0, 0.0, 1.0))
	for cell in steps:
		if not rect.has_point(cell):
			continue
		# Clamped at the byte, not at the rule's own reach: the encoding is what constrains this,
		# and a current that ever ran further would silently wrap rather than saturate.
		var hop := clampi(steps[cell] + 1, 1, 255)
		image.set_pixel(cell.x - rect.position.x, cell.y - rect.position.y,
				Color(float(hop) / 255.0, 0.0, 0.0, 1.0))
	_push_shock_image(image)


func _push_shock_image(image: Image) -> void:
	_shock_mask.set_image(image)
	_push_water(&"water_shock_mask", _shock_mask)


# The crawl's CLOCK and its look. Pushed per frame while a shock is playing, because the age is the
# effect's own elapsed time -- which is what makes the water freeze under a hitstop exactly as the
# bolts above it do, rather than running on a clock of its own. A negative age is dormant.
func push_shock_clock(age: float, life: float, step_delay: float, color: Color) -> void:
	_push_water(&"water_shock_age", age)
	_push_water(&"water_shock_life", life)
	_push_water(&"water_shock_step", step_delay)
	_push_water(&"water_shock_color", color)


func _set_water_deep_color(value: Color) -> void:
	water_deep_color = value
	_push_water(&"water_deep_color", value)


func _set_water_shallow_color(value: Color) -> void:
	water_shallow_color = value
	_push_water(&"water_shallow_color", value)


func _set_water_deep_shore_darken(value: float) -> void:
	water_deep_shore_darken = value
	_push_water(&"water_deep_shore_darken", value)


func _set_water_shallow_shore_darken(value: float) -> void:
	water_shallow_shore_darken = value
	_push_water(&"water_shallow_shore_darken", value)


func _set_water_deep_bank_depth(value: float) -> void:
	water_deep_bank_depth = value
	_push_water(&"water_deep_bank_depth", value)


func _set_water_shallow_bank_depth(value: float) -> void:
	water_shallow_bank_depth = value
	_push_water(&"water_shallow_bank_depth", value)


func _set_water_deep_bank_wobble(value: float) -> void:
	water_deep_bank_wobble = value
	_push_water(&"water_deep_bank_wobble", value)


func _set_water_shallow_bank_wobble(value: float) -> void:
	water_shallow_bank_wobble = value
	_push_water(&"water_shallow_bank_wobble", value)


func _set_water_depth_range(value: float) -> void:
	water_depth_range = value
	_push_water(&"water_depth_range", value)


func _set_water_shore_fade_range(value: float) -> void:
	water_shore_fade_range = value
	_push_water(&"water_shore_fade_range", value)


func _set_water_deep_wave_speed(value: float) -> void:
	water_deep_wave_speed = value
	_push_water(&"water_deep_wave_speed", value)


func _set_water_shallow_wave_speed(value: float) -> void:
	water_shallow_wave_speed = value
	_push_water(&"water_shallow_wave_speed", value)


func _set_water_deep_wave_scale(value: float) -> void:
	water_deep_wave_scale = value
	_push_water(&"water_deep_wave_scale", value)


func _set_water_shallow_wave_scale(value: float) -> void:
	water_shallow_wave_scale = value
	_push_water(&"water_shallow_wave_scale", value)


func _set_water_deep_band_contrast(value: float) -> void:
	water_deep_band_contrast = value
	_push_water(&"water_deep_band_contrast", value)


func _set_water_shallow_band_contrast(value: float) -> void:
	water_shallow_band_contrast = value
	_push_water(&"water_shallow_band_contrast", value)


func _set_water_deep_ripple(value: float) -> void:
	water_deep_ripple = value
	_push_water(&"water_deep_ripple", value)


func _set_water_shallow_ripple(value: float) -> void:
	water_shallow_ripple = value
	_push_water(&"water_shallow_ripple", value)


func _set_water_deep_roughness(value: float) -> void:
	water_deep_roughness = value
	_push_water(&"water_deep_roughness", value)


func _set_water_shallow_roughness(value: float) -> void:
	water_shallow_roughness = value
	_push_water(&"water_shallow_roughness", value)


func _set_water_deep_specular(value: float) -> void:
	water_deep_specular = value
	_push_water(&"water_deep_specular", value)


func _set_water_shallow_specular(value: float) -> void:
	water_shallow_specular = value
	_push_water(&"water_shallow_specular", value)


func _set_water_deep_seam(value: float) -> void:
	water_deep_seam = value
	_push_water(&"water_deep_seam", value)


func _set_water_shallow_seam(value: float) -> void:
	water_shallow_seam = value
	_push_water(&"water_shallow_seam", value)


func _set_water_deep_body_shade(value: float) -> void:
	water_deep_body_shade = value
	_push_water(&"water_deep_body_shade", value)


func _set_water_shallow_body_shade(value: float) -> void:
	water_shallow_body_shade = value
	_push_water(&"water_shallow_body_shade", value)


func _set_water_shallow_bed(value: float) -> void:
	water_shallow_bed = value
	_push_water(&"water_shallow_bed", value)


func _set_water_shallow_bed_color(value: Color) -> void:
	water_shallow_bed_color = value
	_push_water(&"water_shallow_bed_color", value)


func _set_water_shallow_bed_grain(value: float) -> void:
	water_shallow_bed_grain = value
	_push_water(&"water_shallow_bed_grain", value)


func _set_water_shallow_caustics(value: float) -> void:
	water_shallow_caustics = value
	_push_water(&"water_shallow_caustics", value)


func _set_water_shallow_caustics_scale(value: float) -> void:
	water_shallow_caustics_scale = value
	_push_water(&"water_shallow_caustics_scale", value)


func _set_water_deep_foam_width(value: float) -> void:
	water_deep_foam_width = value
	_push_water(&"water_deep_foam_width", value)


func _set_water_shallow_foam_width(value: float) -> void:
	water_shallow_foam_width = value
	_push_water(&"water_shallow_foam_width", value)


func _set_water_deep_foam_color(value: Color) -> void:
	water_deep_foam_color = value
	_push_water(&"water_deep_foam_color", value)


func _set_water_shallow_foam_color(value: Color) -> void:
	water_shallow_foam_color = value
	_push_water(&"water_shallow_foam_color", value)


func _set_flame_lift(value: float) -> void:
	flame_lift = value
	_rebuild_fires()


func _set_flame_size(value: Vector2) -> void:
	flame_size = value
	_rebuild_fires()


func _set_flame_count(value: int) -> void:
	flame_count = value
	_rebuild_fires()


func _set_flame_spread(value: float) -> void:
	flame_spread = value
	_rebuild_fires()


# Baked into the material AND into the lift clamp, so this one is as dead-until-relit as the four
# above — and it is the switch #298 is argued over, which is the one that most needs looking at
# both ways without relighting the board.
func _set_flame_writes_depth(value: bool) -> void:
	flame_writes_depth = value
	_rebuild_fires()


# The lift clamp's other half, so a sweep for the same reason (#1373).
func _set_flame_ground_gap(value: float) -> void:
	flame_ground_gap = value
	_rebuild_fires()


# The emission pair and the light's two build-time values, all four dead-until-relit for the same
# reason as the geometry above: written once into a material or an OmniLight3D that is then left
# standing (#420).
func _set_flame_glow_color(value: Color) -> void:
	flame_glow_color = value
	_rebuild_fires()


func _set_flame_glow_energy(value: float) -> void:
	flame_glow_energy = value
	_rebuild_fires()


func _set_flame_light_color(value: Color) -> void:
	flame_light_color = value
	_rebuild_fires()


func _set_flame_light_range(value: float) -> void:
	flame_light_range = value
	_rebuild_fires()


# The one "a thing standing on a cell casts light" recipe — the torch's, now also the lantern's
# (#255). Only the LIGHT is shared: a flame is a hand-built emissive quad with a knob-driven
# transparency mode and a prop is a plain Sprite3D, so a common visual builder would have had to
# change one of them. The values stay each caller's own knobs; what cannot drift is the shape.
func prop_count() -> int:
	return _props.size()


# The prop standing on a cell, or null. The identity read the reconcile pin needs — a prop
# rebuilt every frame looks identical through prop_count().
func prop_at(cell: Vector2i) -> Node3D:
	return _props.get(cell)


# Every lamp the board's own things cast, lit props and burning tiles both -- for an effect that
# lights itself rather than being lit by the renderer (#508: the gas volume marches its own lamps).
# Only the LIST is kept (#1525): what is shown is asked live, and a fresh array goes out each call,
# since GasMirror sorts what it is handed.
func lights() -> Array[OmniLight3D]:
	if _lamps_stale:
		_lamp_candidates.clear()
		for root: Node3D in _props.values() + _fire_markers.values():
			for child in root.get_children():
				var light := child as OmniLight3D
				if light != null:
					_lamp_candidates.append(light)
		_lamps_stale = false
	var out: Array[OmniLight3D] = []
	for light in _lamp_candidates:
		if light.is_visible_in_tree():
			out.append(light)
	return out


# Build the prop this cell wants, or leave the standing one alone when it is already the right
# tile ON the same ground. The tile comparison is what makes REPLACEMENT work: painting a rock onto
# a tree keeps the cell in the wanted-set, so a cell-only check would leave the tree standing. The
# corners are the other half — see PROP_CORNERS_META.
#
# It REBUILDS on a corner change rather than re-placing the way _reconcile_state does, because a
# tuft's plants each sit at their own point on the tilted face: there is no one position to move.
# Identity survives everything that is not an authoring edit, which is what the reconcile pin asks.
func _reconcile_prop(grid: TileMapLayer, cell: Vector2i, heights: BoardHeights) -> void:
	var coords: Vector2i = grid.get_cell_atlas_coords(cell)
	var tile := Vector3i(grid.get_cell_source_id(cell), coords.x, coords.y)
	var corners := Vector4i.ZERO if heights == null else heights.corners_at(cell)
	var standing: Node3D = _props.get(cell)
	if standing != null:
		if standing.get_meta(PROP_TILE_META) == tile \
				and standing.get_meta(PROP_CORNERS_META) == corners:
			return
		standing.queue_free()
		_props.erase(cell)
		_lamps_stale = true
	var built := _make_prop(grid, cell, surface_point(cell, heights), heights)
	if built == null:
		return
	built.set_meta(PROP_TILE_META, tile)
	built.set_meta(PROP_CORNERS_META, corners)
	_dress_for_snow(built)   # a prop built while it snows wears the snow at once
	_dress_for_wind(built)   # ...and one built while the wind blows leans in it (#1286)
	# Every tear-out bump drops and rebuilds a staged cell's prop, so a hide written only when the
	# set changed would come back on the next landing (#1132) -- the builder asks too.
	built.visible = _prop_shown(cell)
	_props[cell] = built
	_lamps_stale = true


# Forget every standing prop, so the next reconcile rebuilds them (#272 slice 2). The dev tool's
# door after editing a per-TYPE field, and it has to exist because _reconcile_prop's diff key names
# only what the reconcile is HANDED — the cell's tile and its corners: a prop whose tile is unchanged
# is left alone, which is right for painting and blind to a field the tile itself just gained.
# Exactly the #308 shape, a poll that draws through a store its own diff key cannot see. The fix is
# the same and it is NOT to widen the key: a per-TYPE edit changes every cell of that type while no
# cell changes, so there is no per-cell fact to compare and invalidating at the source is the only
# honest answer. (#342 widened the key to the corners, which is the opposite case — a per-CELL input
# the reconcile already holds, read off the same store the build reads, so it cannot go stale.)
# One cell's prop, so the next reconcile rebuilds it where its ground now is (#521). Invalidation at
# the SOURCE, drop_props' shape, rather than widening _reconcile_prop's diff key: a tear-out changes
# where a cell renders without changing anything the key is made of, so a prop left standing keeps
# the position it had when its ground was still in the board.
func drop_prop_at(cell: Vector2i) -> void:
	_free_prop_at(cell)


func drop_props() -> void:
	for cell: Vector2i in _props.keys():
		_props[cell].queue_free()
	_props.clear()
	_lamps_stale = true


func _free_props_except(wanted: Dictionary[Vector2i, bool]) -> void:
	for cell: Vector2i in _props.keys():
		if not wanted.has(cell):
			_free_prop_at(cell)


# The single-cell twin, which is what the incremental path can use — the sweep above cannot answer
# "this one cell stopped standing up" without a set of every cell that still does.
func _free_prop_at(cell: Vector2i) -> void:
	if not _props.has(cell):
		return
	_props[cell].queue_free()
	_props.erase(cell)
	_lamps_stale = true


# --- Hole lips (#876) ---------------------------------------------------------------------------
#
# A hole is still the ABSENCE of a column (#259's ruling stands); what changed is that the absence is
# DRESSED. Every edge where a hole meets ground grows a wall hanging off that edge into the dark, so
# a chasm reads as depth rather than as a gap in the board. Where two holes meet nothing is drawn --
# that is the dev's ruling 6, and it is what makes a wide chasm one pit instead of adjacent potholes.

# Which two grid VERTICES bound the hole's edge in each direction, as offsets from the cell, IN THE
# SAME ORDER Terrain.edge_of_corners returns that edge's two heights. One table, so the vertex and
# the height it carries cannot get out of step -- two tables is how a wall ends up twisted.
# The eight pieces of a rim frame, and which cardinal each one answers to. A mid strip belongs to
# one direction, a corner to two -- and that is the whole placement rule, plus the dev's merge flag.
const RIM_PARTS: Dictionary[String, Array] = {
	"n": [Vector2i.UP],
	"s": [Vector2i.DOWN],
	"w": [Vector2i.LEFT],
	"e": [Vector2i.RIGHT],
	"nw": [Vector2i.UP, Vector2i.LEFT],
	"ne": [Vector2i.UP, Vector2i.RIGHT],
	"sw": [Vector2i.DOWN, Vector2i.LEFT],
	"se": [Vector2i.DOWN, Vector2i.RIGHT],
}

const LIP_EDGE_VERTICES: Dictionary[Vector2i, Array] = {
	Vector2i.UP: [Vector2i(0, 0), Vector2i(1, 0)],
	Vector2i.DOWN: [Vector2i(0, 1), Vector2i(1, 1)],
	Vector2i.LEFT: [Vector2i(0, 0), Vector2i(0, 1)],
	Vector2i.RIGHT: [Vector2i(1, 0), Vector2i(1, 1)],
}


# The lip's whole SHAPE, as the value its diff key compares (#308's law): per ground-facing edge, the
# direction, BOTH corner heights of the neighbour's facing edge, and the item that edge borrows. A
# key naming only some of what the build reads goes stale in silence -- repaint the cell next door
# and a lip left standing is exactly that bug.
func lip_key(grid: TileMapLayer, cell: Vector2i, heights: BoardHeights, floor_row: int) -> Array:
	var walled: Array = []
	for dir in GridUtils.CARDINAL_DIRECTIONS:
		var near: Vector2i = cell + dir
		# A side that meets GROUND needs a wall, or you see out under the board. A side that meets
		# another hole is contiguous shaft and is left open, which is what makes a wide chasm one
		# pit (dev ruling 6) -- the same mask as slice 1, applied below the board rather than at
		# the neighbour's own surface.
		if not GridUtils.has_surface(grid, near):
			continue
		# THE DIRECTION AND THE NEIGHBOUR'S TWO CORNER HEIGHTS AS ONE ENTRY, never two arrays kept
		# side by side: the shaft reads the direction and the rim reads the heights, and a pair that
		# could drift is how a rim ends up seated on the edge next door. edge_of_corners is asked of
		# the NEIGHBOUR facing back (-dir), which is its own contract for "do these two meet here?".
		walled.append([dir, Terrain.edge_of_corners(heights.corners_at(near), -dir)])
	# The FLOOR joins the key because a lowered board floor moves every shaft at once, and the depth
	# because it is a live knob -- #308's law, which is about naming everything the build reads.
	#
	# The TILE joins it for slice 2: the rim wears that tile's own cut art, so repainting hole ->
	# grass_hole has to replace a standing rim rather than leave the old ring in the new pit. Source
	# -1 is an ERASED cell, which gets no rim at all (dev, 2026-09-10) and is how a dug hole stays
	# visibly different from an authored one.
	return [walled, floor_row, lip_shaft_depth, grid.get_cell_source_id(cell),
			grid.get_cell_atlas_coords(cell), GridUtils.void_merge_at_cell(grid, cell)]


func _reconcile_lip(grid: TileMapLayer, cell: Vector2i, heights: BoardHeights,
		floor_row: int) -> void:
	var key := lip_key(grid, cell, heights, floor_row)
	var standing: Node3D = _lips.get(cell)
	if standing != null:
		if standing.get_meta(LIP_KEY_META) == key:
			return
		standing.queue_free()
		_lips.erase(cell)
	var root := Node3D.new()
	add_child(root)
	# The ONLY per-cell node in this file not placed by surface_point, and the reason is that it has
	# no cell centre to be placed at: a shaft's geometry spans shared EDGES and is built in world
	# vertices. It still takes the tear-out's offset from the same store surface_point reads (#521),
	# so a hole inside a staged fight lifts with the ground around it.
	root.position = BoardSpace.staged_offset(cell)
	_fill_lip(root, cell, key)
	root.set_meta(LIP_KEY_META, key)
	_lips[cell] = root


# The shaft under one hole: a wall on every side that meets ground, and a FLOOR under all of it.
#
# The floor is not decoration -- without it you look straight down the shaft and out of the world,
# and what you see is the SKY, which is exactly what the dev reported (pale grey-blue, the scene's
# own sky_horizon_color). A hole with ground on no side still gets one, because the middle of a wide
# chasm is the most open part of it.
func _fill_lip(root: Node3D, cell: Vector2i, key: Array) -> void:
	var walled: Array = key[0]
	var floor_row: int = key[1]
	var pieces: Array[MeshInstance3D] = []
	for entry: Array in walled:
		pieces.append(_make_lip_wall(cell, entry[0], floor_row))
	pieces.append(_make_shaft_floor(cell, floor_row))
	pieces.append_array(_rim_pieces(cell, key))
	for piece in pieces:
		if piece == null:
			continue
		piece.layers = BoardOverlays.GROUND_RENDER_LAYER   # a lip IS ground: a decal may paint a rim
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(piece)


# One edge's wall: a quad from the board's underside down to a flat shaft floor. (It hung from the
# neighbour's corner heights until #885 — see the coplanarity note below.)
#
# WINDING IS DERIVED, NOT TABLED. The wall is seen only from inside the pit, so its face has to point
# at the hole's centre; with CULL_BACK on since #559 a mis-wound quad does not look wrong, it
# disappears. Rather than hand-write four correct orders, the two candidates are compared against
# the direction the face must look and the vertices swapped if the first one points outward.
func _make_lip_wall(cell: Vector2i, dir: Vector2i, floor_row: int) -> MeshInstance3D:
	var offsets: Array = LIP_EDGE_VERTICES[dir]
	var a: Vector2i = cell + (offsets[0] as Vector2i)
	var b: Vector2i = cell + (offsets[1] as Vector2i)
	# THE WALL STARTS WHERE THE COLUMNS STOP, and that is the whole of the coplanarity fix. Every
	# ground block emits all four of its own side faces with no knowledge of its neighbours (#559),
	# so the neighbour already draws the pit's face over its whole column -- a wall hung from the
	# neighbour's SURFACE duplicates 100% of what is visible and tears against it per pixel, which
	# is what shipped in slice 1. #259 was right: the neighbours' side faces ARE the pit walls. What
	# was genuinely missing is only what lies BELOW them, where nothing else is drawn at all.
	#
	# Fixed by GEOMETRY, never by an epsilon -- the flame taught this project twice (#243/#298) and
	# the cap taught it again (#427).
	var lid_y := BoardSpace.board_underside(floor_row)
	var floor_y := lid_y - lip_shaft_depth
	var top_a := Vector3(BoardSpace.vertex_point(a, 0.0).x, lid_y, BoardSpace.vertex_point(a, 0.0).z)
	var top_b := Vector3(BoardSpace.vertex_point(b, 0.0).x, lid_y, BoardSpace.vertex_point(b, 0.0).z)
	var inward := Vector3(-float(dir.x), 0.0, -float(dir.y))
	# GODOT'S OWN CONVENTION, measured rather than recalled: the face normal of (v0, v1, v2) is
	# (v0 - v2).cross(v0 - v1) -- the NEGATIVE of the naive (v1-v0).cross(v2-v0). Getting that
	# backwards culls every wall instead of turning it round, and looks exactly like the feature
	# not being wired at all.
	if _face_normal(top_a, top_b, Vector3(top_b.x, floor_y, top_b.z)).dot(inward) < 0.0:
		var swap := top_a
		top_a = top_b
		top_b = swap
	var bottom_a := Vector3(top_a.x, floor_y, top_a.z)
	var bottom_b := Vector3(top_b.x, floor_y, top_b.z)

	var verts := PackedVector3Array([top_a, top_b, bottom_b, top_a, bottom_b, bottom_a])
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var dark := Color(lip_shaft_color.r, lip_shaft_color.g, lip_shaft_color.b, 1.0)
	# The fade is VERTEX COLOUR rather than a shader: two ramp stops is all "it goes dark down
	# there" needs, and a shader here would be a fourth material for one gradient.
	for tint in [dark, dark, Color.BLACK, dark, Color.BLACK, Color.BLACK]:
		colors.append(tint)
		normals.append(inward)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _lip_material())

	var node := MeshInstance3D.new()
	node.name = "ShaftWall"
	node.set_meta(LIP_PART_META, "wall")
	node.mesh = mesh
	return node


# The shaft's FLOOR -- one quad over the hole's own footprint, facing UP so it is seen from above
# through the mouth of the pit. Black, and at the same depth the walls fade to, so the two meet
# rather than showing a seam. Nothing else exists at this y, so it fights nothing.
func _make_shaft_floor(cell: Vector2i, floor_row: int) -> MeshInstance3D:
	var y := BoardSpace.board_underside(floor_row) - lip_shaft_depth
	var nw := BoardSpace.vertex_point(cell, 0.0)
	var se := BoardSpace.vertex_point(cell + Vector2i.ONE, 0.0)
	var a := Vector3(nw.x, y, nw.z)
	var b := Vector3(se.x, y, nw.z)
	var c := Vector3(se.x, y, se.z)
	var d := Vector3(nw.x, y, se.z)
	# Wound so the face looks UP, asked of the same rule the walls use rather than hand-ordered.
	if _face_normal(a, b, c).dot(Vector3.UP) < 0.0:
		var swap := b
		b = d
		d = swap
	var verts := PackedVector3Array([a, b, c, a, c, d])
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	for _i in range(verts.size()):
		normals.append(Vector3.UP)
		colors.append(Color.BLACK)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _lip_material())
	var node := MeshInstance3D.new()
	node.name = "ShaftFloor"
	node.set_meta(LIP_PART_META, "floor")
	node.mesh = mesh
	return node


# THE RIM (#876 slice 2): the ring cut out of the hole tile's own sprite, lying flat around the
# mouth of the pit, on the hole's own footprint.
#
# WHY NOTHING VERTICAL IS ADDED, though the dev asked for "the inner walls of the tile drop from
# that new outline". A horizontal shelf and the wall behind it project CONTIGUOUSLY at every pitch:
# a sight ray that grazes the rim's inner edge lands on the neighbour's side face exactly where the
# rim stops hiding it, so the wall already appears to drop from the outline. Drawing a real wall
# there would put a surface in the plane the neighbour's own block draws in -- the coplanarity that
# shipped in slice 1 (#885). The ask is answered by geometry that was already there.
#
# WHICH PIECES: a mid strip when its edge meets ground; a corner when EITHER of its two edges does,
# unless this cell is authored to MERGE, in which case both must. That is the dev's per-placement
# toggle (2026-09-10) -- merging drops the corners that would otherwise carry the ring's art across
# a hole-facing edge, so two mouths read as one.
func _rim_pieces(cell: Vector2i, key: Array) -> Array[MeshInstance3D]:
	var pieces: Array[MeshInstance3D] = []
	var source: int = key[3]
	# An ERASED cell has no tile and no art, so it keeps the bare pit -- the dev call of 2026-09-10,
	# and what finally makes a dug hole look different from an authored one (#874 opened on their
	# looking identical). THIS LINE IS THE RULE; the item lookup below would also refuse, because a
	# source of -1 names no item -- so a mutant deleting this survives the suite. Kept as the rule
	# rather than left to that accident, and not relied on the other way round.
	if source < 0:
		return pieces
	var coords: Vector2i = key[4]
	var merged: bool = key[5]
	var rimmed: Dictionary[Vector2i, Vector2i] = {}
	for entry: Array in key[0]:
		rimmed[entry[0]] = entry[1]
	if rimmed.is_empty():
		return pieces   # the middle of a wide chasm: nothing of this cell meets ground
	for part: String in RIM_PARTS:
		var dirs: Array = RIM_PARTS[part]
		var met := 0
		for dir: Vector2i in dirs:
			if rimmed.has(dir):
				met += 1
		if met == 0 or (merged and met < dirs.size()):
			continue
		var item := _rim_item(source, coords, part)
		if item == GridMap.INVALID_CELL_ITEM:
			continue
		var piece := _seat_rim_piece(board.mesh_library.get_item_mesh(item), cell, dirs, rimmed)
		if piece != null:
			piece.name = "Rim"
			piece.set_meta(LIP_PART_META, "rim")
			pieces.append(piece)
	return pieces


# One piece, re-cut at the heights it actually has to sit at.
#
# The library's copy is a flat quad in cell-local space, and every rim piece in the board would be
# flat if it were placed by a transform -- but a ramped neighbour's edge is TILTED and two
# neighbours of one hole routinely disagree, so the piece is rebuilt with a height PER VERTEX. Its
# footprint and its UVs are the artifact's, untouched: this moves vertices in y and nothing else.
func _seat_rim_piece(source_mesh: Mesh, cell: Vector2i, dirs: Array,
		rimmed: Dictionary[Vector2i, Vector2i]) -> MeshInstance3D:
	if source_mesh == null or source_mesh.get_surface_count() == 0:
		return null
	var arrays := source_mesh.surface_get_arrays(0)
	var flat: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var nw := BoardSpace.vertex_point(cell, 0.0)
	var seated := PackedVector3Array()
	var normals := PackedVector3Array()
	for point: Vector3 in flat:
		var fx := point.x + 0.5
		var fz := point.z + 0.5
		seated.append(Vector3(nw.x + fx * BoardSpace.CELL_SIZE,
				_rim_seat_y(fx, fz, dirs, rimmed),
				nw.z + fz * BoardSpace.CELL_SIZE))
		normals.append(Vector3.UP)
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = seated
	out[Mesh.ARRAY_NORMAL] = normals
	out[Mesh.ARRAY_TEX_UV] = arrays[Mesh.ARRAY_TEX_UV]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	mesh.surface_set_material(0, source_mesh.surface_get_material(0))
	var node := MeshInstance3D.new()
	node.mesh = mesh
	return node


# Where one vertex of a rim sits: on the ground its own PIECE answers to, sampled along that edge.
#
# A mid strip answers to one direction, so it lies flat on that neighbour and TILTS with it -- read
# from edge_of_corners' two corner heights and interpolated along the edge, never from a midpoint,
# because a ramped neighbour's edge is a slope and a midpoint seats the strip flat across it.
#
# A CORNER answers to two, and takes the LOWER. Where its neighbours disagree there is a cliff
# between them, and no seat can be flush with both -- so the frame steps at the corner, which is
# where the cliff is. Seated to the HIGHER instead it would hang in the air over the lower ground,
# and a shelf floating off a cliff reads as a bug rather than as terrain.
#
# The piece's own directions and not the vertex's POSITION, which is the draft this replaces: a mid
# strip's four vertices all sit exactly on the perpendicular bands' boundaries (the strip runs from
# corner to corner), so a position test claimed every one of them for the side edges too and the MINIMUM
# pulled the whole strip down to the lowest neighbour of the four. It seated every rim on this board
# flat, and the suite caught it.
func _rim_seat_y(fx: float, fz: float, dirs: Array,
		rimmed: Dictionary[Vector2i, Vector2i]) -> float:
	var lowest := INF
	for dir: Vector2i in dirs:
		if not rimmed.has(dir):
			continue
		var edge: Vector2i = rimmed[dir]
		var along := fx if dir == Vector2i.UP or dir == Vector2i.DOWN else fz
		lowest = minf(lowest, BoardSpace.world_y_of_height(
				lerpf(float(edge.x), float(edge.y), along)))
	# Unreachable: a piece is placed only when at least one of its own directions meets ground.
	# Kept because the alternative to a defined answer here is a vertex at infinity.
	return BoardSpace.world_y_of_height(0.0) if is_inf(lowest) else lowest


# One rim piece's meshlib id, asked of the LIBRARY by name like every other item here. A tile the
# generator has not been re-run for simply has none, and the frame is skipped rather than half-built.
func _rim_item(source: int, coords: Vector2i, part: String) -> int:
	_ensure_item_index()
	return _item_by_name.get(rim_item_name(source, coords, part), GridMap.INVALID_CELL_ITEM)


# Which way a triangle FACES, in Godot's winding convention -- the rule the rasteriser culls by, and
# the one thing about a wall a headless suite can still check. Static and pure so a test can ask it
# of three points without building a mesh.
static func _face_normal(v0: Vector3, v1: Vector3, v2: Vector3) -> Vector3:
	return (v0 - v2).cross(v0 - v1).normalized()


# One material for every wall on the board: they differ by vertex colour, not by material, which is
# atlas_mat's own reasoning one surface along. UNSHADED on purpose -- a bottomless hole that catches
# the sun on its near wall reads as a trench, and the fade is doing the work here rather than light.
func _lip_material() -> StandardMaterial3D:
	if _lip_mat == null:
		_lip_mat = StandardMaterial3D.new()
		_lip_mat.vertex_color_use_as_albedo = true
		_lip_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_lip_mat.cull_mode = BaseMaterial3D.CULL_BACK
	return _lip_mat


# Re-cut every standing lip against the current knobs. The key a lip was built from is stamped on
# its own node, so this needs neither the grid nor the heights -- which is what lets a tuning slider
# reach the board mid-battle, where no sync is running to rebuild anything.
func _recut_lips() -> void:
	for cell: Vector2i in _lips.keys():
		var root: Node3D = _lips[cell]
		if not root.has_meta(LIP_KEY_META):
			continue   # asked, not defaulted: get_meta's default arg is ignored and raises
		var key: Array = root.get_meta(LIP_KEY_META)
		for child in root.get_children():
			child.queue_free()
		_fill_lip(root, cell, key)


func _set_lip_shaft_depth(value: float) -> void:
	lip_shaft_depth = value
	_recut_lips()


func _set_lip_shaft_color(value: Color) -> void:
	lip_shaft_color = value
	_recut_lips()


func _free_lip_at(cell: Vector2i) -> void:
	if not _lips.has(cell):
		return
	_lips[cell].queue_free()
	_lips.erase(cell)


# The lips whose cell nobody named this pass -- a hole the board shrank out from under. sync()'s own
# _free_props_except reasoning, over the store that outlives a cell losing its tile.
func _free_lips_except(live: Dictionary[Vector2i, bool], lipped: Dictionary[Vector2i, bool]) -> void:
	for cell: Vector2i in _lips.keys():
		if not live.has(cell) and not lipped.has(cell):
			_free_lip_at(cell)


# The #521 doors, drop_prop_at's twins. A tear-out moves where a cell RENDERS without touching
# anything lip_key is made of, so the key would early-out and the wall would stay on the board its
# hole just left; invalidating at the source is the only honest answer, exactly as it is for props.
func drop_lip_at(cell: Vector2i) -> void:
	_free_lip_at(cell)


func drop_lips() -> void:
	for cell: Vector2i in _lips.keys():
		_lips[cell].queue_free()
	_lips.clear()


# The node on a hole's lip -- the test seam _props already has.
func lip_at(cell: Vector2i) -> Node3D:
	return _lips.get(cell)


# How many pieces of one KIND a hole's lip carries -- "wall", "floor" or "rim". The test seam, so
# no caller outside this file has to know the meta or the naming.
#
# Was shaft_parts until slice 2 hung a RIM on the same node: the shaft is what lies below the board,
# and a rim is the ring lying flat at its mouth, so the old name had stopped covering what it counts.
func lip_parts(cell: Vector2i, kind: String) -> int:
	var lip: Node3D = _lips.get(cell)
	if lip == null:
		return 0
	var found := 0
	for child in lip.get_children():
		if child.has_meta(LIP_PART_META) and child.get_meta(LIP_PART_META) == kind:
			found += 1
	return found


# The object standing on the cell that paints it, in whatever form its art asks for. The FORM is
# the only fork; everything around it — where it stands, what layer it draws on, whether it casts a
# shadow, whether it carries a light — is one answer for every prop.
#
# A TUFT is the one prop that is SEVERAL objects rather than one, so it owns its whole assembly
# below (the shape _make_fire already has) instead of being forced through a one-body path. It is
# also the only form that needs the HEIGHTS as well as the point: a one-body prop stands at `at` and
# nothing else about the ground reaches it, while a tuft's plants are spread across the cell and a
# corner cell's surface is not level under them.
func _make_prop(grid: TileMapLayer, cell: Vector2i, at: Vector3, heights: BoardHeights) -> Node3D:
	var shape := GridUtils.prop_shape_at_cell(grid, cell)
	if shape == GridUtils.PropShape.TUFT:
		return _make_tuft(grid, cell, at, heights)
	var body: GeometryInstance3D = null
	if GridUtils.SOLID_SHAPES.has(shape):
		body = _make_prop_block(grid, cell)
	# A solid tile with no geometry item falls back to the billboard — the same declared fallback
	# item_for_cell makes, for the same reason: an atlas newer than the last generator run must
	# still draw SOMETHING rather than nothing.
	if body == null:
		body = _make_prop_billboard(grid, cell)
		if body != null and GridUtils.get_terrain_kind_at_cell(grid, cell) == Terrain.Kind.TREE:
			body.set_meta(SWAY_META, true)   # a tree leans in the wind; a lantern does not (#1286)
	if body == null:
		return null

	var root := Node3D.new()
	add_child(root)
	root.position = at
	root.set_meta(OVERRIDE_META,
		GridUtils.prop_override_of(grid.get_cell_tile_data(cell), "prop_height_scale"))
	body.layers = BoardOverlays.WORLD_RENDER_LAYER
	if body is MeshInstance3D:
		body.layers |= BoardOverlays.PROP_RENDER_LAYER   # the snow's cap decal settles on its top (#1269)
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(body)

	var data := grid.get_cell_tile_data(cell)
	if GridUtils.prop_lit_of(data):
		root.set_meta(LIGHT_OVERRIDE_META, {
			"color": GridUtils.prop_color_override_of(data, "prop_light_color"),
			"energy": GridUtils.prop_override_of(data, "prop_light_energy"),
			"range": GridUtils.prop_override_of(data, "prop_light_range"),
			"height": GridUtils.prop_override_of(data, "prop_light_height"),
		})
		_add_light(root, light_color_for(data), light_energy_for(data),
			light_range_for(data), light_height_for(data))
	return root


# --- What the snow does to props (#1269, #1278) -------------------------------------------------
#
# A block prop takes its cap from the weather's decal (its body carries PROP_RENDER_LAYER); a BILLBOARD
# prop stands upright, where a decal cannot settle, so it wears an overlay sprite of SnowCapArt over its
# own art, built lazily so a board that never snows builds none. Tall grass and flowers (tufts) are
# BURIED: hidden while it snows (dev, #1278; #1274 is what pops up instead). set_snow is the one door,
# and a prop built while it snows is dressed at build.

const SNOW_CAP_NAME := "SnowCap"
var _prop_caps := false
var _prop_cap_color := Color.WHITE
var _tufts_buried := false


func set_snow(caps: bool, cap_color: Color, buries_tufts: bool) -> void:
	if caps == _prop_caps and cap_color == _prop_cap_color and buries_tufts == _tufts_buried:
		return
	_prop_caps = caps
	_prop_cap_color = cap_color
	_tufts_buried = buries_tufts
	for root: Node3D in _props.values():
		_dress_for_snow(root)
		_dress_for_wind(root)   # a cap made just now sways with its plant (#1286)


func prop_caps_shown() -> bool:
	return _prop_caps


func tufts_buried() -> bool:
	return _tufts_buried


# Whether a tuft's blade shows: its density rank (#904), and not under snow.
func _tuft_shown(sprite: Sprite3D) -> bool:
	return float(sprite.get_meta(TUFT_KEEP_META)) < tuft_density and not _tufts_buried


func _dress_for_snow(root: Node3D) -> void:
	for child in root.get_children():
		var sprite := child as Sprite3D
		if sprite == null:
			continue
		if sprite.has_meta(TUFT_META):
			sprite.visible = _tuft_shown(sprite)
			continue
		var cap := sprite.get_node_or_null(SNOW_CAP_NAME) as Sprite3D
		if cap == null and _prop_caps:
			cap = _make_cap(sprite)
		if cap != null:
			cap.visible = _prop_caps
			cap.modulate = _prop_cap_color


# The overlay: the prop sprite's own placement, drawn after it (render_priority) without a depth cut,
# so it lies on the art rather than fighting it -- measured stable on the real renderer.
func _make_cap(sprite: Sprite3D) -> Sprite3D:
	var art := SnowCapArt.cap_for(sprite.texture)
	if art == null:
		return null
	var cap := Sprite3D.new()
	cap.name = SNOW_CAP_NAME
	cap.texture = art
	cap.billboard = sprite.billboard
	cap.texture_filter = sprite.texture_filter
	cap.pixel_size = sprite.pixel_size
	cap.offset = sprite.offset
	cap.flip_h = sprite.flip_h
	cap.shaded = sprite.shaded
	cap.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	cap.render_priority = 1
	cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cap.layers = sprite.layers
	sprite.add_child(cap)
	return cap


# --- What the wind does to plants (#1286) ---------------------------------------------------------
#
# Tufts (grass, flowers, tall grass) and trees lean along the board's wind and rock on a slow gust,
# through prop_sway.gdshader -- the engine's own sprite (the ONE hand copy, sprite_material) with its
# quad sheared above the base. A plant carries that material ONLY while the wind blows, and the
# engine's own otherwise, so a calm board draws exactly what it always did. Which plants sway is marked
# at build (SWAY_META), and one material per art sheet is shared and fed the wind every frame.

const SWAY_META := "sways"
const SWAY_SHADER := preload("res://Classes/presentation/prop_sway.gdshader")
const SWAY_CAP_SHADER := preload("res://Classes/presentation/prop_sway_cap.gdshader")

var wind_kind_source := Callable()   # -> Wind.Kind, the board's wind strength
var wind_source := Callable()        # -> Vector2, the board's wind, world units a second on x / z
var _swaying := false
var _sway_clock := 0.0
var _sway_materials: Dictionary = {}   # [art RID, is a cap] -> ShaderMaterial


# A plant's sway material for its art, or its snow cap's. Static and pure, so tools/sprite_parity
# checks the very material this file hands a plant against the engine's own.
static func sway_material(texture: Texture2D, cap: bool, priority := 0) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SWAY_CAP_SHADER if cap else SWAY_SHADER
	if cap:
		material.render_priority = priority   # the engine applies it to its own material only (#317)
	material.set_shader_parameter("texture_albedo", texture)
	return material


func _sway(delta: float) -> void:
	_sway_clock += delta
	var kind: Wind.Kind = wind_kind_source.call() if wind_kind_source.is_valid() else Wind.Kind.CALM
	var look := WindLook.for_kind(kind)
	var wind: Vector2 = wind_source.call() if wind_source.is_valid() else Vector2.ZERO
	var on := look != null and wind.length() > 0.001 and (look.sway_lean > 0.0 or look.sway_flutter > 0.0)
	if on != _swaying:
		_swaying = on
		for root: Node3D in _props.values():
			_dress_for_wind(root)
	if not on:
		return
	var heading := wind.normalized()
	var lean := look.sway_lean * WindMirror.gust_at(look, _sway_clock)
	for material: ShaderMaterial in _sway_materials.values():
		material.set_shader_parameter("wind_heading", heading)
		material.set_shader_parameter("lean", lean)
		material.set_shader_parameter("flutter", look.sway_flutter)
		material.set_shader_parameter("sway_speed", look.sway_speed)
		material.set_shader_parameter("sway_time", _sway_clock)


# Every swaying plant under a prop root wears the sway material while the wind blows, its cap too, and
# the engine's own again when it drops.
func _dress_for_wind(root: Node3D) -> void:
	for child in root.get_children():
		var sprite := child as Sprite3D
		if sprite == null or not sprite.has_meta(SWAY_META):
			continue
		sprite.material_override = _sway_material_for(sprite.texture, false, 0) if _swaying else null
		var cap := sprite.get_node_or_null(SNOW_CAP_NAME) as Sprite3D
		if cap != null:
			cap.material_override = _sway_material_for(cap.texture, true, cap.render_priority) if _swaying else null


func _sway_material_for(texture: Texture2D, cap: bool, priority: int) -> ShaderMaterial:
	if texture == null:
		return null
	var key := [texture.get_rid(), cap]
	if not _sway_materials.has(key):
		_sway_materials[key] = sway_material(texture, cap, priority)
	return _sway_materials[key]


# --- Global default, per-object override (#272 slice 2) -----------------------------------------
#
# One shape, five times: an authored value wins, INHERIT falls back to this node's knob. Public
# because the Tiles tab shows what a field RESOLVES to beside what it is authored as -- an
# "inherit" row that cannot say what it inherits is a row you have to go look up.

func light_energy_for(data: TileData) -> float:
	return _resolved(GridUtils.prop_override_of(data, "prop_light_energy"), prop_light_energy)


func light_range_for(data: TileData) -> float:
	return _resolved(GridUtils.prop_override_of(data, "prop_light_range"), prop_light_range)


func light_height_for(data: TileData) -> float:
	return _resolved(GridUtils.prop_override_of(data, "prop_light_height"), prop_light_height)


func light_color_for(data: TileData) -> Color:
	var authored := GridUtils.prop_color_override_of(data, "prop_light_color")
	return prop_light_color if GridUtils.is_inherited_color(authored) else authored


func block_height_for(data: TileData) -> float:
	return _resolved(GridUtils.prop_override_of(data, "prop_height_scale"), block_height_scale)


func tuft_scale_for(data: TileData) -> float:
	return _resolved(GridUtils.prop_override_of(data, "prop_tuft_scale"), tuft_scale)


func _resolved(authored: float, fallback: float) -> float:
	return fallback if GridUtils.is_inherited(authored) else authored


# Real geometry, built by the meshlib generator: the tile's own sprite on the sides, a generated
# top face, sized to the art's opaque bounds. Null when this tile has no prop item.
func _make_prop_block(grid: TileMapLayer, cell: Vector2i) -> MeshInstance3D:
	if board == null or board.mesh_library == null:
		return null
	_ensure_item_index()
	var coords := grid.get_cell_atlas_coords(cell)
	var item_name := prop_item_name(grid.get_cell_source_id(cell), coords)
	if not _item_by_name.has(item_name):
		return null
	var node := MeshInstance3D.new()
	node.mesh = board.mesh_library.get_item_mesh(_item_by_name[item_name])
	# The mesh stands on y = 0 with its measured height, so the knob is a pure vertical stretch.
	var data := grid.get_cell_tile_data(cell)
	node.scale = Vector3(1.0, block_height_for(data), 1.0)
	return node


# A billboarded sprite of the tile's own art.
func _make_prop_billboard(grid: TileMapLayer, cell: Vector2i) -> Sprite3D:
	var texture := _prop_texture(grid, cell)
	if texture == null:
		return null
	var sprite := Sprite3D.new()
	sprite.texture = texture
	sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	# Unit sprites' discipline: cut-out alpha that WRITES DEPTH, so a unit standing behind a tree
	# sorts correctly in 3D and no render_priority has to be hand-maintained against it.
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	sprite.shaded = true
	# Tied to the TILESET's tile size, never to UnitSprite3D.texels_per_unit: a tile is one cell
	# wide BY DEFINITION, which is what makes a 1x2 lantern two cells tall and what lets a future
	# 32px sheet drop in without touching this.
	sprite.pixel_size = 1.0 / float(GridUtils.TILE_SIZE)
	# Pivot at the BASE. A Sprite3D centres on its origin, so lifting it half its own height plants
	# the bottom edge on the tile instead of burying half the prop in the ground.
	sprite.offset = Vector2(0, texture.region.size.y * 0.5)
	return sprite


# --- TUFTS (#280) -------------------------------------------------------------------------------
#
# A tuft is ONE SPRITE PER DRAWN CLUSTER, not one sprite of the tile, and that is the whole trick.
# The art is a TOP-DOWN tile: a flower's y inside it is DEPTH INTO THE CELL, not height. Stand the
# whole rectangle up and every one of those depths silently becomes an altitude — two flowers drawn
# at different depths end up one above the other, with the lower one hanging in the air. (The same
# reading error #263 made with the foreshortened fence pieces.)
#
# So the tile is decomposed: its background colour is keyed out, what remains is split into
# connected clusters, and each cluster stands up AT ITS OWN PLACE IN THE CELL — x from the cluster's
# centre column, z from its BOTTOM row, because in a top-down drawing the lowest drawn pixel is
# where the plant meets the ground.
#
# The background is the tile's OWN most common colour, measured, not a diff against a base tile:
# "which tile is this one's ground?" is a relationship the content does not declare and this must
# not invent (Law #4). It holds by construction for a tuft — ground with something on it is mostly
# ground — and it is measured at 76-96% across the authored tufts. The generator fills the cell's
# top face with that same colour (speckled), so the plants stand on the field they were cut from.

# Below this many pixels a cluster is grass TEXTURE, not an object standing on grass. Measured
# rather than picked: the shipped sheet's clusters are 2px specks or 23px-plus objects with nothing
# in between, so any threshold in that gap says the same thing. A speck is not lost by staying flat
# — a tuft tile keeps its full bake, so it is still drawn on the ground; it is only not duplicated.
# Standing every speck up as well is #311, and needs one mesh per cell to stay affordable.
const TUFT_MIN_CLUSTER_PIXELS := 4

# Keyed art + cluster list per TILE, since every cell painted with one tile stands up the same
# thing. Prolog paints over a thousand tuft cells off three tiles, so this is the difference
# between three decompositions and a thousand.
var _tuft_tiles: Dictionary[Vector3i, Dictionary] = {}


# The cell's tufts: a root on the surface with one camera-facing sprite per cluster. Null when the
# tile's art holds no cluster worth standing up, which is a supported outcome rather than an error
# — the tile simply stays the ground it already draws.
#
# No light and no shadow, unlike every other prop. LIT_PROPS is keyed on a whole prop's name and a
# tuft is not one object; shadows are a count, not a look call — a thousand tuft cells is thousands
# of shadow-map draws for plants a few pixels tall.
#
# Each plant is PLANTED AT ITS OWN POINT on the cell's surface (#342), through the same
# BoardSpace.surface_height_at a sliding sprite reads — the tuft is the one prop whose parts are
# spread across the square, so a single surface_point for the whole assembly is only right while the
# square is level. It stays upright rather than tilting with the ground: these are Y-billboards, and
# a plant grows up whatever the hill does.
func _make_tuft(grid: TileMapLayer, cell: Vector2i, at: Vector3, heights: BoardHeights) -> Node3D:
	var tiles := grid.tile_set
	if tiles == null:
		return null
	var source_id := grid.get_cell_source_id(cell)
	var atlas := tiles.get_source(source_id) as TileSetAtlasSource
	if atlas == null:
		return null
	var art := _tuft_art(atlas, source_id, grid.get_cell_atlas_coords(cell))
	var clusters: Array[Rect2i] = art.get("clusters", [] as Array[Rect2i])
	var sheet: Texture2D = art.get("texture")
	if sheet == null or clusters.is_empty():
		return null

	var root := Node3D.new()
	add_child(root)
	root.position = at
	# The tile's own override rides on the ROOT (every sprite under it came off one tile), so the
	# global setter below can re-derive rather than stomp an authored size. See OVERRIDE_META.
	var authored := GridUtils.prop_override_of(grid.get_cell_tile_data(cell), "prop_tuft_scale")
	root.set_meta(OVERRIDE_META, authored)
	# The cell's surface in the BOARD frame: `at` is this same point PLUS the tear-out (#521), and
	# the per-plant lift below is a LOCAL delta under a root that already carries it (#992).
	var ground := BoardSpace.surface_point(cell, heights)
	var keep := _keep_thresholds(clusters)
	for i in clusters.size():
		var rect: Rect2i = clusters[i]
		var sprite := _make_cluster_sprite(sheet, rect, _tuft_pixel_size(authored),
				float(GridUtils.TILE_SIZE))
		sprite.set_meta(TUFT_META, true)
		sprite.set_meta(SWAY_META, true)
		sprite.set_meta(TUFT_KEEP_META, keep[i])
		sprite.visible = _tuft_shown(sprite)
		# Its own foot, not the root's: the sprite is already placed across the cell, so the lift is
		# the surface under THAT point minus the surface under the centre — both off `ground`, never
		# off `at`, or a staged plant cancels out its own root's lift (#992). Exactly zero on a LEVEL
		# cell — i.e. on almost every cell on any board — so this moves a plant only where the ground
		# it grows on is not flat.
		sprite.position.y = BoardSpace.surface_height_at(cell,
				ground.x + sprite.position.x, ground.z + sprite.position.z, heights) - ground.y
		root.add_child(sprite)
	return root


# One cluster, standing on the cell at the spot the art draws it — every caller that stands
# decomposed art up builds its sprites here (a tile's tufts, a COVER state's bumps). The two
# densities are separate parameters on purpose: `pixel_size` is knob-scaled and sizes the art,
# `pixels_per_cell` is the art's own metric and places it, so a knob can never move a plant.
func _make_cluster_sprite(sheet: Texture2D, rect: Rect2i, pixel_size: float,
		pixels_per_cell: float) -> Sprite3D:
	var texture := AtlasTexture.new()
	texture.atlas = sheet
	texture.region = Rect2(rect)

	var sprite := Sprite3D.new()
	sprite.texture = texture
	sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	sprite.shaded = true
	sprite.layers = BoardOverlays.WORLD_RENDER_LAYER
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sprite.pixel_size = pixel_size
	sprite.offset = Vector2(0, rect.size.y * 0.5)   # planted at ITS OWN base, per cluster

	# The cluster's FOOT, in art pixels, placed on the cell: centre column and bottom edge, against
	# the art's own centre. The art covers exactly one cell by definition, so a pixel is
	# 1/pixels_per_cell of it — the density the unscaled sprite would draw at.
	var half := pixels_per_cell * 0.5
	var foot := Vector2(rect.position.x + rect.size.x * 0.5, float(rect.end.y))
	sprite.position = Vector3((foot.x - half), 0.0, (foot.y - half)) / pixels_per_cell
	return sprite


# How many world units one art pixel of a TUFT covers. Scaled through DENSITY rather than the
# node's scale: a Y-billboard rebuilds its basis from the camera, and pixel_size also scales the
# base offset, so a tuft shrinks toward the ground it stands on. Its POSITION in the cell is
# untouched by the knob, because where a flower grows is not a matter of taste.
func _tuft_pixel_size(authored: float) -> float:
	return _resolved(authored, tuft_scale) / float(GridUtils.TILE_SIZE)


# Re-stretch every standing block. The MESH children are exactly what _make_prop_block built, so a
# billboard prop and a tuft's sprites are excluded by their type rather than by a mark — the one
# case where "which nodes did I build here" is answerable without one.
#
# It RE-DERIVES from each prop's own authored override rather than writing the new global flat,
# because since #272 slice 2 a global is only the default: a blanket sweep would silently stomp an
# authored height the moment anyone touched the global slider, and the board would disagree with
# the tileset until the next repaint. Both sides run the same _resolved(), so they cannot drift.
func _set_block_height_scale(value: float) -> void:
	block_height_scale = value
	for root: Node3D in _props.values():
		for child in root.get_children():
			var mesh := child as MeshInstance3D
			if mesh != null:
				mesh.scale = Vector3(1.0, _resolved(_override_on(root), value), 1.0)


# Re-size every standing tuft. What makes tuft_scale a live knob rather than a value baked into
# whatever was built last (see the export). Same re-derivation as the block sweep above.
func _set_tuft_scale(value: float) -> void:
	tuft_scale = value
	for root: Node3D in _props.values():
		for child in root.get_children():
			var sprite := child as Sprite3D
			if sprite != null and sprite.has_meta(TUFT_META):
				sprite.pixel_size = _tuft_pixel_size(_override_on(root))


# tuft_scale's twin for the COUNT (#904). Each blade already carries the density it needs, so this
# is a visibility sweep and never a rebuild -- see the export's own note for why that is the design
# rather than a shortcut.
func _set_tuft_density(value: float) -> void:
	tuft_density = clampf(value, 0.0, 1.0)
	for root: Node3D in _props.values():
		for child in root.get_children():
			var sprite := child as Sprite3D
			if sprite != null and sprite.has_meta(TUFT_META):
				sprite.visible = _tuft_shown(sprite)


# The density each cluster needs to be planted: rank them by a stable hash of their own rect, then
# spread the ranks over [0, 1). Compared with a STRICT less-than, n blades at density d show exactly
# ceil(d * n) -- so dragging the slider off zero shows a blade immediately rather than nothing until
# d passes 1/n, which is what spreading them over (0, 1] would do. Full density plants every one and
# zero plants none, both by construction. The SAME blades survive every time, because the cluster
# list is derived from the tile art and a rebuild reproduces it exactly.
static func _keep_thresholds(clusters: Array[Rect2i]) -> PackedFloat32Array:
	var order: Array[int] = []
	order.resize(clusters.size())
	for i in clusters.size():
		order[i] = i
	order.sort_custom(func(a: int, b: int) -> bool:
		return _cluster_key(clusters[a]) < _cluster_key(clusters[b]))
	var out := PackedFloat32Array()
	out.resize(clusters.size())
	for rank in order.size():
		out[order[rank]] = float(rank) / float(order.size())
	return out


# A stable, well-mixed key for one cluster. hash() over the rect alone orders nearly-identical
# stalks nearly identically, which thins a column at a time; the multiply scatters them.
static func _cluster_key(rect: Rect2i) -> int:
	return hash(Vector2i(rect.position.x * 73856093, rect.end.y * 19349663))


# What the tile under a standing prop authored for its own size, INHERIT when it said nothing. Read
# off the node because the sweeps above have no grid — the mirror is handed one per call and stores
# none, deliberately (see sync).
func _override_on(root: Node3D) -> float:
	if not root.has_meta(OVERRIDE_META):
		return GridUtils.INHERIT
	return root.get_meta(OVERRIDE_META)


# Re-light every standing lamp — the four light globals' shared sweep (#380), on the block sweep's
# shape. Walks _props ONLY: a fire's own OmniLight lives in _fire_markers and is flame_light_*'s
# business, so tuning a lamp default can never move a fire. Each value re-derives through the same
# inherit logic the build used, off the overrides stashed at build, so an authored per-tile light
# is never stomped by a global's slider (#272 slice 2's trap).
func _restyle_prop_lights() -> void:
	for root: Node3D in _props.values():
		if not root.has_meta(LIGHT_OVERRIDE_META):
			continue   # unlit prop — no light was built
		var authored: Dictionary = root.get_meta(LIGHT_OVERRIDE_META)
		for child in root.get_children():
			var light := child as OmniLight3D
			if light == null:
				continue
			var color: Color = authored["color"]
			light.light_color = prop_light_color if GridUtils.is_inherited_color(color) else color
			light.light_energy = _resolved(authored["energy"], prop_light_energy)
			light.omni_range = _resolved(authored["range"], prop_light_range)
			light.position.y = _resolved(authored["height"], prop_light_height)


func _set_prop_light_color(value: Color) -> void:
	prop_light_color = value
	_restyle_prop_lights()


func _set_prop_light_energy(value: float) -> void:
	prop_light_energy = value
	_restyle_prop_lights()


func _set_prop_light_range(value: float) -> void:
	prop_light_range = value
	_restyle_prop_lights()


func _set_prop_light_height(value: float) -> void:
	prop_light_height = value
	_restyle_prop_lights()


# --- COVER (#326) -------------------------------------------------------------------------------
#
# The dev's ask, from the scratchpad and again in play: cover should pop up as THREE MUD BUMPS,
# not as the whole icon rotating vertical. That is #280's tuft decomposition exactly — the icon
# is drawn top-down, so a bump's y inside it is DEPTH INTO THE CELL and each cluster stands at its
# own place — pointed at a runtime state's icon instead of a baked tile.
#
# It does NOT key a background out, and that is the one real difference: a tile is opaque ground
# with things drawn on it, so the ground has to be measured and removed, while an icon already
# carries its own alpha. Clustering runs on what is drawn either way.
const COVER_ICON_MIN_CLUSTERS := 2

# One decomposition for the whole board — cover art is fixed, unlike a tuft's per-tile answer.
var _cover_art: Dictionary = {}
var _cover_art_built := false


# The bumps standing on a covered cell: a root on the surface with one billboard per drawn cluster.
# No light and no shadow, for the tufts' reasons.
func _make_cover(_cell: Vector2i, at: Vector3) -> Node3D:
	var art := _cover_bumps()
	var clusters: Array[Rect2i] = art.get("clusters", [] as Array[Rect2i])
	var sheet: Texture2D = art.get("texture")
	if sheet == null or clusters.is_empty():
		return null

	var root := Node3D.new()
	add_child(root)
	root.position = at
	for rect: Rect2i in clusters:
		root.add_child(_make_cluster_sprite(sheet, rect, _cover_pixel_size(),
				BoardOverlays.ART_PIXELS_PER_CELL))
	return root


# The cover icon and the bumps drawn in it. The TEXTURE is the 2D's own icon — one answer to
# "what does cover look like", so a re-drawn icon reaches both views — and the clusters are read
# off its decoded image.
func _cover_bumps() -> Dictionary:
	if _cover_art_built:
		return _cover_art
	_cover_art_built = true
	var icon: Texture2D = OverlayManager.TERRAIN_STATE_ICONS.get(Terrain.TileState.COVER)
	if icon == null:
		return _cover_art
	var image := icon.get_image()
	if image == null:
		return _cover_art
	if image.is_compressed():
		image.decompress()
	if image.get_format() != Image.FORMAT_RGBA8:
		image.convert(Image.FORMAT_RGBA8)
	var clusters := _clusters_of(image)
	if clusters.size() < COVER_ICON_MIN_CLUSTERS:
		# The art stopped answering "several bumps" — one popped sprite of the whole icon is the
		# thing this exists to avoid, so say so rather than shipping it.
		push_warning("Cover icon decomposes into %d cluster(s): the bumps are touching (#326)"
				% clusters.size())
	_cover_art = {"texture": icon, "clusters": clusters}
	return _cover_art


# How many world units one icon pixel covers. The ICON's metric, not the tileset's: cover is
# markup art, and BoardOverlays already declares that a 16px texture covers one cell.
func _cover_pixel_size() -> float:
	return cover_scale / BoardOverlays.ART_PIXELS_PER_CELL


# Re-size every standing bump — what makes cover_scale a live knob. Every child of a cover marker
# IS a bump, so this needs no mark of its own, unlike the tufts sharing the props tree.
func _set_cover_scale(value: float) -> void:
	cover_scale = value
	for root: Node3D in _cover_markers.values():
		for child in root.get_children():
			var sprite := child as Sprite3D
			if sprite != null:
				sprite.pixel_size = _cover_pixel_size()


# This tile's tuft art: {"texture": the tile with its background keyed out, "clusters": each
# standing thing's rect inside it}. Both fall out of one decomposition, so they are cached together
# and can never describe different pixels.
func _tuft_art(atlas: TileSetAtlasSource, source_id: int, coords: Vector2i) -> Dictionary:
	var key := Vector3i(source_id, coords.x, coords.y)
	if _tuft_tiles.has(key):
		return _tuft_tiles[key]
	var built: Dictionary = {}
	var sheet := _art_image(atlas, source_id)
	if sheet != null:
		var region := atlas.get_tile_texture_region(coords, 0)
		var keyed := Image.create_empty(region.size.x, region.size.y, false, Image.FORMAT_RGBA8)
		var ground := background_colour(sheet, region)
		for y in region.size.y:
			for x in region.size.x:
				var c := sheet.get_pixel(region.position.x + x, region.position.y + y)
				keyed.set_pixel(x, y, Color(0, 0, 0, 0) if c == ground else c)
		built = {"texture": ImageTexture.create_from_image(keyed), "clusters": _clusters_of(keyed)}
	_tuft_tiles[key] = built
	return built


# The most common colour in a region — a tuft's GROUND, by the argument above. A static both stacks
# call, for the reason opaque_bounds is one: the mirror keys this colour OUT to find the plants and
# the generator FILLS the tile's top face with it, so two answers here would stand the plants on a
# patch that does not match what they were cut from.
static func background_colour(image: Image, region: Rect2i) -> Color:
	var counts: Dictionary[Color, int] = {}
	var best := Color(0, 0, 0, 0)
	var best_seen := 0
	for y in range(region.position.y, region.end.y):
		for x in range(region.position.x, region.end.x):
			var c := image.get_pixel(x, y)
			var seen: int = counts.get(c, 0) + 1
			counts[c] = seen
			if seen > best_seen:
				best_seen = seen
				best = c
	return best


# The drawn pixels split into 8-connected clusters, each as its own rect. DIAGONALS count: pixel art
# this small draws a stem as a diagonal run, and 4-connectivity would cut one plant into three.
func _clusters_of(keyed: Image) -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	var seen: Dictionary[Vector2i, bool] = {}
	var size := Vector2i(keyed.get_width(), keyed.get_height())
	for y in size.y:
		for x in size.x:
			var start := Vector2i(x, y)
			if seen.has(start) or keyed.get_pixel(x, y).a < 0.5:
				continue
			seen[start] = true
			var stack: Array[Vector2i] = [start]
			var drawn := 0
			var lo := start
			var hi := start
			while not stack.is_empty():
				var p: Vector2i = stack.pop_back()
				drawn += 1
				lo = Vector2i(mini(lo.x, p.x), mini(lo.y, p.y))
				hi = Vector2i(maxi(hi.x, p.x), maxi(hi.y, p.y))
				for dy: int in [-1, 0, 1]:
					for dx: int in [-1, 0, 1]:
						var n := p + Vector2i(dx, dy)
						if n.x < 0 or n.y < 0 or n.x >= size.x or n.y >= size.y:
							continue
						if seen.has(n) or keyed.get_pixel(n.x, n.y).a < 0.5:
							continue
						seen[n] = true
						stack.push_back(n)
			if drawn >= TUFT_MIN_CLUSTER_PIXELS:
				out.append(Rect2i(lo, hi - lo + Vector2i.ONE))
	return out


# The tile's own art, region-cut from the tileset atlas and TRIMMED to the pixels that are actually
# drawn. Multi-cell art still comes through whole — the 1x2 lantern is a 16x32 sprite — which is
# exactly what a 1x1 top face could not carry, and why the lantern arrives with a billboard.
#
# The trim is what plants it. A tile region may carry transparent padding: the lantern's art stops
# 5 rows above its region's bottom edge, so a quad planted by the REGION left the visible lamp
# floating 5/16 of a cell in the air (reported in play 2026-08-15; present since #255, and only
# obvious once the blocks beside it started sitting correctly). Trimming is a no-op for any sprite
# that already reaches its own edges — crate, chest, rock and tree all measure a 0px gap — so this
# can only move art that was floating.
func _prop_texture(grid: TileMapLayer, cell: Vector2i) -> AtlasTexture:
	var tiles := grid.tile_set
	if tiles == null:
		return null
	var source_id := grid.get_cell_source_id(cell)
	var atlas := tiles.get_source(source_id) as TileSetAtlasSource
	if atlas == null:
		return null
	var texture := AtlasTexture.new()
	texture.atlas = atlas.texture
	texture.region = Rect2(_drawn_region(atlas, source_id, grid.get_cell_atlas_coords(cell)))
	return texture


# The tile's region narrowed to its drawn pixels, in ATLAS coordinates. Cached per tile: decoding an
# atlas sheet is not free and a prop is rebuilt whenever its cell's tile changes.
func _drawn_region(atlas: TileSetAtlasSource, source_id: int, coords: Vector2i) -> Rect2i:
	var key := Vector3i(source_id, coords.x, coords.y)
	if _drawn_regions.has(key):
		return _drawn_regions[key]
	var region := atlas.get_tile_texture_region(coords, 0)
	var image := _art_image(atlas, source_id)
	var drawn := region
	if image != null:
		var bounds := opaque_bounds(image, region)
		drawn = Rect2i(region.position + bounds.position, bounds.size)
	_drawn_regions[key] = drawn
	return drawn


# The atlas sheet as readable pixels, once per source. Imported textures arrive compressed, and
# get_pixel needs the decoded form.
func _art_image(atlas: TileSetAtlasSource, source_id: int) -> Image:
	if _art_images.has(source_id):
		return _art_images[source_id]
	var image: Image = null
	if atlas.texture != null:
		image = atlas.texture.get_image()
	if image != null:
		if image.is_compressed():
			image.decompress()
		if image.get_format() != Image.FORMAT_RGBA8:
			image.convert(Image.FORMAT_RGBA8)
	_art_images[source_id] = image
	return image


# Where a tile's art actually sits inside its region, in tile-local pixels. ONE answer to a question
# both stacks ask: the meshlib generator sizes a solid prop's geometry by it, and the mirror plants a
# billboard by it. Falls back to the whole region when nothing is drawn, so a blank tile cannot
# produce a zero-sized sprite or mesh.
static func opaque_bounds(image: Image, region: Rect2i) -> Rect2i:
	var min_p := region.size
	var max_p := Vector2i(-1, -1)
	for y in range(region.position.y, region.end.y):
		for x in range(region.position.x, region.end.x):
			if image.get_pixel(x, y).a < 0.5:
				continue
			var p := Vector2i(x, y) - region.position
			min_p = Vector2i(mini(min_p.x, p.x), mini(min_p.y, p.y))
			max_p = Vector2i(maxi(max_p.x, p.x), maxi(max_p.y, p.y))
	if max_p.x < 0:
		return Rect2i(Vector2i.ZERO, region.size)
	return Rect2i(min_p, max_p - min_p + Vector2i.ONE)


func _add_light(root: Node3D, color: Color, energy: float, omni_range: float, height: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = omni_range
	light.position = Vector3(0, height, 0)
	root.add_child(light)
	return light
