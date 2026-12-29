extends Node3D
class_name BoardOverlays

# The 3D presentation stack's board markup (#213 / #176 stages 3+4c): the one owner
# of per-cell overlay layers. Four marker kinds — FILL (pooled unshaded quads lying
# on the cell's top face; the dev's ruling that gameplay markup must never read as
# terrain, which a lit Decal cannot honor), BRACKET (the voxel corner-bracket
# pointer), SPRITE (a ground quad with per-marker texture+tint — path arrows,
# knockback trails, terrain icons, pick markers), BILLBOARD (a camera-facing
# Sprite3D above the cell — selection icons). Layer colors deliberately mirror the
# 2D OverlayManager's constants — one declared representation per presentation
# stack (the parallel-stacks doctrine); change a color in both places or say why not.
#
# Contract: a dumb idempotent sink. set_cells/set_markers replace a layer wholesale
# and are cheap ONLY when the caller diffs first (OverlayMirror does); marker pos is
# the cell's top-face ANCHOR (the mirror's geometry), and the LAYER adds its own
# lift — board shape stays the caller's business.
#
# The layers are PARTITIONED BY WRITER, which is why there is no whole-sink wipe: battle3d owns
# HOVER (the pointer bracket, the one layer deliberately not mirrored) and OverlayMirror owns the
# rest, caching what it has pushed. Emptying every layer at once is therefore always one writer
# reaching across that line and desyncing the other's cache — the clear_all() this used to carry
# did exactly that on every board load (#318). Clear the layers you own.
#
# The mask contract: fill/sprite quads render on WORLD_RENDER_LAYER only, and
# UnitSprite3D lives on UNIT_RENDER_LAYER. All three constants live HERE; a drift test
# pins those two disjoint, and test_only_the_ground_takes_a_decal walks the live scene for
# the third. GROUND_RENDER_LAYER is the ground ALONE (#358's damp blot): a Decal
# paints whatever its cull_mask meets, and a GridMap cannot be re-layered, so the ground
# keeps layer 1 and everything else the board draws is on WORLD -- or a ground decal
# would muddy the squad ring, the move grid and every prop on the tile.

enum Layer {
	MOVE, ATTACK, ZONE_CAPTURE, ZONE_EXTRACTION, HOVER,
	INVALID_MOVE, AIM,
	TARGET_PICK, PATH_ARROWS, KNOCKBACK, TERRAIN, TERRAIN_PREVIEW, ICONS,
	ZONE_PATROL, ZONE_HIGHLIGHT, GROUND_ICONS, ATTACK_BLOCKED, SIGHT_TRACE,
	GUARD_ICONS, GUARD_LINK, WATCH_ICONS,
	ZONE_DEPLOYMENT, ZONE_DEFEND,
	REACH, THREAT, ENEMY_FOCUS_EDGE, REACH_LINES,
	COHESION_EDGE, TETHERS, TETHER_GHOST, TETHER_STRAIN, TETHER_MOMENT, TETHER_SHARDS,
	ZONE_MARKS, ZONE_EMBLEMS,
	PAYLOAD,
	TETHER_GLOW,
	QUEUED_FOOTPRINT, QUEUED_STRIKES, QUEUED_STRIKES_FOCUS, QUEUED_BADGES,
	SOURCE_EDGE,
	SOURCE_REACH,
}
enum Kind { FILL, BRACKET, SPRITE, BILLBOARD, LINE }

const GROUND_RENDER_LAYER := 1  # bit for layer index 0 — the GridMaps (fixed there) and the hole lips
const UNIT_RENDER_LAYER := 2    # bit for layer index 1 — UnitSprite3D sets this
const WORLD_RENDER_LAYER := 4   # bit for layer index 2 — everything else the board draws
# Bit for layer index 3 — the BLOCK props alone (rocks, crates, walls), beside WORLD: the snow's cap
# decal (#1269) paints what this bit meets, so nothing else may carry it.
const PROP_RENDER_LAYER := 8
# Every unit sprite (real or planning ghost) sorts ABOVE every overlay layer, structurally
# rather than by numeric luck — the 3D twin of the 2D's "tile overlays sit below
# Unit.BASE_SPRITE_INDEX". Must stay greater than any LAYERS "sort"; pinned by a test.
# It only ARBITRATES in the alpha queue, though (#317): an OPAQUE_PREPASS sprite is held above
# markup by the depth it writes instead, and it writes none where alpha is under the prepass
# threshold — which is why UnitMirror builds the translucent ghosts alpha_cut DISABLED.
const UNIT_RENDER_PRIORITY := 32
# Fire's 3D form is a STANDING effect, not markup lying on the tile face, so it sorts above every
# overlay layer — the same structural claim units make, one band below them so the flame-vs-sprite
# relationship #236 argued over is untouched. Found in play (#245): the flame set no priority at
# all, so it sat at 0 while Layer.TERRAIN sorts at 2, and painting a frost icon onto a burning
# tile drew straight over the flame. The fire read as erased; the store was perfectly correct.
#
# NAMED FOR THE BAND rather than for fire since #887, which is its third tenant -- the slam dust
# (#656) was the second, and the previous name's own comment asked for this rename when a third
# arrived. Everything standing in the world that is not markup and not a body sorts here: fire, the
# tear-out's dust, and an arc's bolts. The two laws below it still speak of fire because fire is
# what a layer drawing over this band would visibly erase.
const EFFECT_RENDER_PRIORITY := 16
# The band above the units: HUD hung in the volume over a unit's head (#229's health readout), which
# must never be sorted behind the sprite it describes. It lives HERE with the other two because the
# relationship between the bands is the thing worth pinning, and a table is the only place a
# relationship can be read at a glance. The readout claims this value and the SIX above it: five
# coplanar quads (outline, missing, fill, the predicted span, the notch) then the number's outline
# and its glyphs.
const UNIT_HUD_RENDER_PRIORITY := 48
# The band above even that (#1247): the HOVERED unit's queued-attack marks, drawn with no depth test so
# nothing on the board -- a body, a readout -- can hide the mark the player is asking about. Not a
# LAYERS sort, so every law that a layer stays under the units still holds: a marker opts in with
# `on_top` (its pointer with it), and only the queued-attack badges do. `on_top` is a TIER (#1251): 1 for
# the marks aimed at the hovered unit, 2 for its own, drawn at FOCUS_RENDER_PRIORITY + tier - 1 so its
# own come out on top.
const FOCUS_RENDER_PRIORITY := 64
# The highest `on_top` tier any marker uses.
const FOCUS_TIERS := 2


static func focus_priority(tier: int) -> int:
	return FOCUS_RENDER_PRIORITY + tier - 1
# The gas's fog floor (#508's pixel-puff style): it lies on the ground UNDER every piece of markup,
# so a move tile or a zone still reads on a gassed cell. One below the lowest LAYERS sort, and both
# its draw order and its height follow from that number the way a layer's do (gas_floor_lift).
const GAS_FLOOR_SORT := -8
# The weather's fog (#1285) sorts UNDER every piece of markup, the gas floor included (dev ruling: markup
# and rings draw over fog). The pass first, its cards one above it. A unit is held above the pass by
# drawing after it, and is crossed by a card only where the card is nearer the camera.
const FOG_RENDER_PRIORITY := GAS_FLOOR_SORT - 4
const FOG_CARD_RENDER_PRIORITY := FOG_RENDER_PRIORITY + 1
# The wind (#1286): its cloud shadows lie on the ground under the fog, and its blown specks fly over
# the fog cards -- both still under every piece of markup, so a move tile is never shaded or crossed.
const CLOUD_RENDER_PRIORITY := FOG_RENDER_PRIORITY - 1
const SPECK_RENDER_PRIORITY := FOG_CARD_RENDER_PRIORITY + 1
# The aurora (#1298): its curtains of light lie on the ground under the clouds' slot, the fog and every
# piece of markup. Its rising motes share the specks' slot, declared: the specks blow under a clear sky
# only, so the two never draw together.
const AURORA_RENDER_PRIORITY := CLOUD_RENDER_PRIORITY - 1
const MOTE_RENDER_PRIORITY := SPECK_RENDER_PRIORITY
# The dust hanging in clear air (#551) does draw beside the wind's specks, so it has a slot of its own:
# over them, and under every piece of markup and every unit, so no mote ever covers either.
const DUST_RENDER_PRIORITY := SPECK_RENDER_PRIORITY + 1
# The ice on frozen cells (#1630) is the board's own surface, so it draws first of everything see-through:
# the aurora's light, the clouds' shadows, the fog, the gas and every piece of markup lie over it.
const ICE_RENDER_PRIORITY := AURORA_RENDER_PRIORITY - 1


# A full-screen pass over the board (the fog's, the clouds', the aurora's): a 2x2 quad its shader's
# vertex stage pins to the whole screen, never culled, casting nothing, on the world's render layer so
# no ground decal paints it. Hidden until its owner shows it.
static func make_screen_pass(parent: Node, material: ShaderMaterial) -> MeshInstance3D:
	var pass_node := MeshInstance3D.new()
	var screen := QuadMesh.new()
	screen.size = Vector2(2.0, 2.0)
	pass_node.mesh = screen
	pass_node.material_override = material
	pass_node.extra_cull_margin = 16384.0
	pass_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pass_node.layers = WORLD_RENDER_LAYER
	pass_node.visible = false
	parent.add_child(pass_node)
	return pass_node

const LAYERS: Dictionary[Layer, Dictionary] = {
	# BLUE since #1066, and it is the player's half of a Fire Emblem readout: your unit says where it
	# may STAND in blue and where it could HIT from there in red, while an enemy is one undifferentiated
	# field. Sort 0 keeps it at the TOP of the range stack, which is what makes the intersect with an
	# enemy's purple read as tinted blue rather than as purple -- the composite the dev ruled on.
	# GRIDLINES rather than a wash since #1069 (dev, on 3D FE: "the player movement tiles don't
	# actually flood fill, only the gridlines of the tiles get the color highlights"), and since #1074
	# a line that runs to the tile's EDGE plus a faint square of the same blue inside it -- MoveGrid's
	# art, generated from four Game-tab knobs. It is STILL a Kind.FILL, so the sort, the lift, the
	# ramp tilt, the corner fold and the mirror's tint copy are untouched. Only YOUR movement range:
	# the reach under it and the enemy's field under that stay washes, on his ruling.
	# NB `"grid"` goes LAST -- see _texture_for.
	Layer.MOVE: {"color": Color(0.25, 0.45, 1.0, 0.8863), "sort": 0, "kind": Kind.FILL,
		"grid": true},
	Layer.ATTACK: {"color": Color(1, 0, 0, 0.5), "sort": 1, "kind": Kind.FILL},
	# Reach cells past the aim's vertical tolerance (#258). Shares ATTACK's sort safely: the 2D
	# splits the one layer by atlas coords, so the two cell sets are disjoint by construction and
	# can never z-fight. Colour here is only the no-mirror fallback -- OverlayMirror drives it per
	# frame as the live reach modulate x OverlayManager.BLOCKED_REACH_DIM (so no colour knob here).
	Layer.ATTACK_BLOCKED: {"color": Color(0.45, 0, 0, 0.5), "sort": 1, "kind": Kind.FILL},
	# The zone BAND sits at the bottom, with the picked-zone highlight alone above it. In 2D
	# the highlight wins by TREE ORDER (appended last); 3D has no such thing, so the sort
	# number IS the relationship and a test pins it rather than the values (#231).
	#
	# THE WHOLE NEGATIVE STACK HAS MOVED DOWN TWICE, both times for #710: slice 3 opened two slots
	# for the enemy's range tones, slice 4 two more for the dimmed CROWD beneath them, and each time
	# there were no free integers between SQUAD and MOVE. Downward, not upward: the positive side is
	# packed to 15 under the effect ceiling at 16, so lifting MOVE would cascade into it. Nothing
	# here pins a VALUE -- the laws are relationships (highlight above zones, PATROL == CAPTURE) and
	# they survive a uniform shift. What does NOT survive one is the FLOOR: _lift_of is fill_lift +
	# sort * lift_step, so the lowest sort must still clear the tile's own OPAQUE top face -- a real
	# z-fight, unlike the transparent-vs-transparent case below. At slice 3 that meant 0.02 -> 0.03;
	# at slice 4, -7 would have landed at 0.002 and fill_lift went to 0.04. The floor is a law.
	# The four PLAY kinds' rows (capture, extraction, deployment, defend) are each kind's COLOUR since
	# #955, read by ZoneMarks and tuned on the Game tab; nothing fills them, a zone draws as ZONE_MARKS.
	Layer.ZONE_CAPTURE: {"color": Color(0.3, 0.9, 1, 0.5), "sort": -7, "kind": Kind.FILL},
	Layer.ZONE_EXTRACTION: {"color": Color(0.4, 1, 0.5, 0.5), "sort": -7, "kind": Kind.FILL},
	Layer.ZONE_PATROL: {"color": OverlayManager.ZONE_PATROL_MODULATE, "sort": -7, "kind": Kind.FILL},
	# #736. In the band with the others: it is markup lying on the tile face like every zone, and it
	# is gone before any of them matter -- turn 1 stops it being drawn at all.
	Layer.ZONE_DEPLOYMENT: {"color": Color(0.65, 0.5, 1, 0.45), "sort": -7, "kind": Kind.FILL},
	# #571, and in the band for ZONE_DEPLOYMENT's reason. Reads its colour off OverlayManager rather
	# than restating it, the way ZONE_PATROL does -- the three literals above predate that rule.
	Layer.ZONE_DEFEND: {"color": OverlayManager.ZONE_DEFEND_MODULATE, "sort": -7, "kind": Kind.FILL},
	# Three literals the mirror overwrites from the 2D every poll (#710), ATTACK's shape: the
	# authored value is OverlayManager's static (or ThreatLines2D's), which a const table cannot name.
	Layer.ZONE_HIGHLIGHT: {"color": Color(1, 1, 1, 0.45), "sort": -6, "kind": Kind.FILL},
	# The PLAYER's reach (#1066): where the hovered or selected unit could hit from ONE origin
	# (#1069). Red, UNDER the blue, so it survives as the halo past the move envelope -- the same
	# relationship the enemy's own two tones had before this slice collapsed them.
	Layer.REACH: {"color": Color(1, 0.15, 0.1, 0.38), "sort": -1, "kind": Kind.FILL},
	# ...and the ENEMY's whole field under both of yours: move and reach together, ONE unbroken
	# reddish purple with no internal seam. That REPEALS #710 slice 3's pair and its ordering ruling,
	# on the dev's own instruction ("let's go with what fire emblem does"): the fine grain of "where
	# could it stand" as against "where could it hit" is a question you ask about your OWN unit.
	#
	# The ORDER is the whole design. Yours sorts ABOVE theirs, so a cell both fields cover composites
	# as blue TINTED purple rather than as purple -- which is what says "both" without a third colour
	# being authored anywhere. A sort IS a plane (_lift_of), so that is a real depth relationship and
	# not pool-allocation luck. A test pins THREAT < REACH < MOVE.
	#
	# Sorts -3 and -4 fell vacant when slice 4's dim pair went (the dev: "they shouldn't dim at
	# all"), and -5 when #1070 retired the orange squad fills for lines. #955 re-let -5 and -3 to the
	# zone marks and emblems; -4 is still vacant. They were left vacant rather than compacted: the
	# FLOOR is what a shift threatens --
	# _lift_of is fill_lift + sort * lift_step, and the -7 zones sit at 0.012 with fill_lift 0.04.
	Layer.THREAT: {"color": Color(0.72, 0.15, 0.28, 0.5), "sort": -2, "kind": Kind.FILL},
	# ...and a stroke round the OUTSIDE of the hovered enemy's whole footprint (slice 4, the dev's
	# addition to the mockup). Since #1066 it carries the WHOLE job of saying which enemy the pointer
	# is on -- every other enemy's field stays at full strength beside it, on his ruling that nothing
	# may dim. One two-point segment per outward-facing cell edge; no chaining into loops, because a
	# solid stroke draws identically either way.
	#
	# Sort 13 is the first free integer and it must be free: the rule in this table is that a layer
	# may not share a sort with any layer whose CELLS it can overlap, and a board-wide outline can
	# cross all of them. It lies ON the ground, which is what "lift_sort" says -- see _lift_of -- and
	# that number is the first ABOVE every FILL, so the stroke clears anything it can be drawn over
	# without anyone having to reason about which two layers can be up at once. Its
	# own beam parameters too ("beam"), because the shared trio is tuned for a LASER: at the sight
	# bead's width and its >1.2 bloom this would be a glowing rope around forty cells.
	Layer.ENEMY_FOCUS_EDGE: {"color": Color(1, 1, 1, 0.85), "sort": 13, "lift_sort": 5,
		"beam": "outline", "kind": Kind.LINE},
	# ...and the stroke round the aimed carving's materia SOURCES (#699), the focus edge's shape: it lies on
	# the ground above every fill, and can cross any of them. No integer under the effect ceiling is free,
	# so it SHARES the focus edge's render sort, as the tethers share theirs -- a line writes no depth --
	# and lies on its own plane (5.5) so the two strokes never sit coplanar. Each element's stroke carries
	# its own tint (ElementPalette), so the layer colour is WHITE.
	Layer.SOURCE_EDGE: {"color": Color.WHITE, "sort": 13, "lift_sort": 5.5,
		"beam": "source", "kind": Kind.LINE},
	# ...and the REACH those sources must lie in (#1319, the dev's D4): the hover cursor's bracket on the
	# cast's cell and each cell in Materia.REACH of it. `"shrink"` draws it a size inside the cell
	# (SourceReach2D.REACH_BRACKET_INSET), so it never shares a plane with the cursor's own bracket.
	# The element's colour and the flash arrive as the layer's modulate, so the authored colour is WHITE.
	Layer.SOURCE_REACH: {"color": Color.WHITE, "sort": 2, "kind": Kind.BRACKET, "shrink": true},
	# WHO CAN REACH THE CELL YOU ARE HOVERING (#1069) -- one mark per enemy whose field covers your
	# candidate destination, running enemy -> that cell, drawn ONLY while you are choosing a move.
	#
	# That REPEALS #710 slice 2's intent readout, on the dev's own ruling after looking at 3D FE:
	# "they aren't conveying enemy intent at all, just who can reach who. And they don't show all
	# the time, just during move hover mode." It is slice 1's reach lines coming back with the
	# narrower trigger that answers why slice 3 deleted them ("a bit too much") -- what was too much
	# was a board-wide beam channel standing up at rest, not the channel itself.
	#
	# ONE LAYER, where the intent pair was two. The second existed to carry "flash" for a FELLING
	# intent, and reachability cannot know lethality without running the ladder -- slice 1's lines
	# had no fatal variant either. Declared rather than forgotten; the flash channel went with it.
	#
	# Above the sight beam at 7 -- this is the authoritative readout over a cell the aim may also be
	# tracing -- and clear of the guard channels at 8/9, which
	# test_both_guard_channels_sorts_are_unshared caught the intent layer taking on its first draft.
	# Its own beam set ("mark"): this is markup that TRAVELS, so it carries the bead and is tuned
	# nothing like the sight laser. Colour arrives per draw from ThreatLines2D's one static.
	Layer.REACH_LINES: {"color": Color(1.0, 0.251, 0.784, 0.95), "sort": 11,
		"beam": "mark", "kind": Kind.LINE},
	# Above its own line at 11 and under the lawful ceiling: EFFECT_RENDER_PRIORITY is 16 and
	# ICONS holds 15, both pinned by laws in test_board_overlays. A number that drew over fire
	# would erase the flame it sits beside, which is how #245 found this rule.
	Layer.HOVER: {"color": Color(1, 0.9, 0.3, 0.9), "sort": 2, "kind": Kind.BRACKET},
	# Tiles you could walk to that the SQUAD will not let you take -- a member's past the leader's range,
	# a leader's that would strand somebody. NAVY GRIDLINES since #1070, where they were a mauve wash in
	# the enemy purple's own family: MOVE's lattice switched off, which is what "walkable, not now" is.
	# Its cells never meet MOVE's (one tile is one or the other), so sharing sort 0 cannot fight.
	Layer.INVALID_MOVE: {"color": Color(0.0, 0.1725, 0.2863, 0.851), "sort": 0, "kind": Kind.FILL,
		"grid": true},
	# THE SQUAD'S LINES (#1070), which replaced the orange SQUAD / SQUAD_RANGE fills -- see
	# SquadLines2D. The range's stroke LIES ON THE GROUND the way the enemy focus edge does, so it names
	# a lift_sort above every FILL; its sort is render priority only, and sits under the tethers because
	# a line in the air should read over one on the floor. Colours arrive per draw from SquadLines2D's
	# statics, so these entries are fallbacks. The range is the "cohesion" set and the tethers the
	# "squad" one -- two widths, one glow and one dash pattern (DASHED_BEAMS), which is what makes them
	# read as one system. All six wear a dark CASING (#1109 round 2), declared per entry by `"casing"`,
	# which goes LAST because KnobSource's colour rewriter reads `"color"` first.
	Layer.COHESION_EDGE: {"color": Color(1.0, 0.55, 0.12, 0.95), "sort": 12, "lift_sort": 6,
		"beam": "cohesion", "kind": Kind.LINE, "casing": true},
	# ...and the tethers, one layer per STATE because a layer is one material: the pluck is a uniform,
	# and only the strained tethers may shake. They hang at the body's middle and a ribbon writes no
	# depth, so the three share 14, the last free sort under ICONS. `cone_alpha` puts their arrowhead on
	# the SEE-THROUGH cone, so a tether colour's alpha fades the arrow with the shaft (dev, 2026-09-22);
	# the reach mark's stays solid, which was #1069's ruling for an intent.
	Layer.TETHERS: {"color": Color(1.0, 0.55, 0.12, 0.95), "sort": 14, "beam": "squad",
		"kind": Kind.LINE, "cone_alpha": true, "casing": true},
	Layer.TETHER_GHOST: {"color": Color(0.72, 0.42, 0.16, 0.5), "sort": 14, "beam": "squad",
		"kind": Kind.LINE, "cone_alpha": true, "casing": true},
	Layer.TETHER_STRAIN: {"color": Color(1.0, 0.18, 0.14, 0.95), "sort": 14, "beam": "squad",
		"kind": Kind.LINE, "cone_alpha": true, "casing": true},
	# ...and a membership MOMENT (#367): a tether drawing in on a join, reeling in on a leave. WHITE,
	# because each moment's own colour and fade ride its vertex colour -- several play at once, at
	# different ages, on one material. Rebuilt per frame while one is in the air (ArcLightning's shape).
	Layer.TETHER_MOMENT: {"color": Color(1, 1, 1, 1), "sort": 14, "beam": "squad", "kind": Kind.LINE, "cone_alpha": true,
		"casing": true},
	# ...and a BREAK's pieces and sparks (#367 part 2B), which are SOLID: each piece is one dash already,
	# and the squad beam marches its dashes along a stroke, which would cut a falling piece up as it fell.
	Layer.TETHER_SHARDS: {"color": Color(1, 1, 1, 1), "sort": 14, "beam": "shard", "kind": Kind.LINE,
		"casing": true},
	# ...and a death's PULSE (#1104): the warm light that runs down a dead member's tether to whoever is
	# left. A SOFT stroke, uncased and blooming ("glow"), tapered at both ends by per-point widths so it
	# reads as a light rather than a dash -- the windowed probe's finding. 14, with the tethers it runs
	# along: the icons' billboards sit at 15, and every other kind of layer sorts below them.
	Layer.TETHER_GLOW: {"color": Color(1.0, 0.72, 0.38, 1), "sort": 14, "beam": "glow", "kind": Kind.LINE},
	Layer.AIM: {"color": Color(1, 1, 0, 1), "sort": 4, "kind": Kind.FILL},
	# The aim's PAYLOAD tiles (#1058 D2b): the footprint's twin, inset a size smaller (InsetSquare), for the
	# tiles only what the attack DROPS reaches. It SHARES AIM's sort, and may: its cells are the payloads'
	# minus the aim's own, so the two are disjoint by construction and never meet on one plane -- ATTACK and
	# ATTACK_BLOCKED's arrangement. Colour here is only the fallback; the mirror copies the footprint's.
	# NB `"inset"` goes LAST -- see _texture_for.
	Layer.PAYLOAD: {"color": Color(1, 1, 0, 1), "sort": 4, "kind": Kind.FILL, "inset": true},
	Layer.TARGET_PICK: {"color": Color.WHITE, "sort": 5, "kind": Kind.SPRITE},
	# `path_style`: this layer alone wears path_arrow_style (#227); the shove trail below never does.
	Layer.PATH_ARROWS: {"color": Color.WHITE, "sort": 6, "kind": Kind.SPRITE, "path_style": true},
	Layer.KNOCKBACK: {"color": Color.WHITE, "sort": 6, "kind": Kind.SPRITE},
	# The aim's sight line (#258) -- a laser polyline at the trajectory's own heights, not cell
	# markup. Colour arrives per set_line call (the 2D SightTrace2D verdict colours, copied by the
	# mirror -- parallel-stacks rule); the entry colour is only the fallback.
	Layer.SIGHT_TRACE: {"color": Color.WHITE, "sort": 7, "kind": Kind.LINE},
	# The ground form of the selection icons (#325 experiment): membership rings + the leader's
	# crown decal lying on the cell surface. Above terrain state, below the aim pulse, pick
	# markers and arrows (a ring must never eat an arrowhead) -- AIM/TARGET_PICK/arrows each
	# moved up one to open this slot. Colour stays WHITE: the tint is per-entry (the squad hue,
	# copied off the 2D sprite), which is also why this layer can never take a GameKnobs colour row.
	Layer.GROUND_ICONS: {"color": Color.WHITE, "sort": 3, "kind": Kind.SPRITE},
	# The armed-Guard ward mark (#414) gets its OWN layer purely so it stops Z-FIGHTING the squad
	# ring, which it shared a cell and a layer with. A layer IS a plane here -- _lift_of is
	# fill_lift + sort * lift_step -- so two markers on one layer are coplanar by construction and
	# no per-marker nudge can separate them without breaking that rule (#432's own lesson).
	#
	# Sort 8 rather than 4: it may not share a sort with any layer whose CELLS it can overlap, and a
	# warded unit's cell can carry an aim fill (4), a target-pick marker (5), an arrow (6) or a sight
	# trace (7). 8 is the first free slot above all of them. Consequence, deliberate: the ward mark
	# reads OVER ground markup, which is #346's rule -- the interaction is the thing you must not
	# miss, and ambient membership yielding to it is the trade. One integer if that reads wrong.
	Layer.GUARD_ICONS: {"color": Color.WHITE, "sort": 8, "kind": Kind.SPRITE},
	# The blocker->ward arrow (#450), and its own layer for the reason the shield above has one: a
	# layer is a plane, and this trail's two cells are exactly the cells the shield, an aim fill, a
	# target-pick mark, a path arrow or a sight trace can already be sitting on.
	#
	# ABOVE the shield rather than under it, which is a decision and not the leftover integer: the
	# 2D draws these into ArrowIconOverlay, a later sibling than IconOverlay at the same z_index, so
	# the arrowhead lands over the shield there whatever this number says -- and the two views must
	# agree. Reverse BOTH (swap with 8, give the 2D link RING_Z_INDEX) if the head crowds the shield.
	Layer.GUARD_LINK: {"color": Color.WHITE, "sort": 9, "kind": Kind.SPRITE},
	# The watched-footprint threat mark (#413), and it takes a layer of its OWN for the same reason
	# the ward mark did: a layer IS a plane, so a marker that can share a CELL with another marker
	# must not share its sort. A watched cell can carry an aim fill (4), a target-pick marker (5), an
	# arrow (6), a sight trace (7), a ward mark (8) and now the ward LINK (9) -- a warded pair
	# standing in a watched line is an ordinary board state, not a corner case -- so 10 is the first
	# sort free of all of them. #413 and #450 both landed on 9 on their own branches; this is the one
	# that moved, because the link's 9 encodes a stated relationship to the shield's 8 and this does
	# not care which side of the pair it sits on, only that it is not IN it.
	# Colour stays WHITE here: OverlayMirror copies the 2D sprite's own modulate, which is the
	# knob-tuned OverlayManager.WATCH_MARK_COLOR, so a second value here could only disagree with it.
	Layer.WATCH_ICONS: {"color": Color.WHITE, "sort": 10, "kind": Kind.SPRITE},
	# Sort 2, NOT above the arrows: the 2D is the authority and it puts terrain state at
	# TERRAIN_Z_INDEX (above the board, below unit sprites) with arrows above it. At 6 this
	# was the top of the table, so freeze icons drew over path arrows and planning ghosts.
	Layer.TERRAIN: {"color": Color.WHITE, "sort": 2, "kind": Kind.SPRITE},
	# The GHOST leaves the live layer here (#894), over the aim fill (4) and under the arrows (6), as the
	# 2D draws it: an open aim ghosts what it would leave, and a fire laid where it hits lands on the very
	# tiles the fill covers. Its plane is 4.5 rather than 5 because a ghost can share a cell with a
	# target-pick mark (5), and one plane is a z-fight; the priority ties that mark's, at another height.
	Layer.TERRAIN_PREVIEW: {"color": Color.WHITE, "sort": 5, "lift_sort": 4.5, "kind": Kind.SPRITE},
	# A layer that hangs in the AIR rather than lying on the floor (the first; #1247's badges are the
	# second, beside it at 15), so it sorts above every floor layer. It sat at 0 while nothing could overlap it; #325 then put a ring
	# decal (3) directly under every crown, which drew straight over it. 15 is the top of
	# the lawful band -- a law pins every layer under EFFECT_RENDER_PRIORITY. A BILLBOARD
	# ignores _lift_of and rides billboard_lift, so this moves PRIORITY only, not geometry.
	Layer.ICONS: {"color": Color.WHITE, "sort": 15, "kind": Kind.BILLBOARD},
	# A zone's RIM (#955), per cell -- which is how a zone draws; the kind's FILL row above is only its
	# colour now, and nothing fills it. -5 is a vacated slot in the zone band's neighbourhood: above the
	# wash and the picked-zone highlight, UNDER every range tone, because a zone is ground and the
	# interaction reads over it (#346). Tint arrives per marker, so the colour here is WHITE.
	Layer.ZONE_MARKS: {"color": Color.WHITE, "sort": -5, "kind": Kind.SPRITE},
	# ...and its EMBLEM, one per zone, a slot above the edge it can share a cell with.
	Layer.ZONE_EMBLEMS: {"color": Color.WHITE, "sort": -3, "kind": Kind.SPRITE},
	# WHAT A QUEUED ATTACK LEAVES (#1247) -- see StrikeMarks2D. The footprint of one covering more than a
	# tile, in the 2D layer's tint (the aim's footprint colour at a queued mark's half strength): -4, the
	# one vacant slot, under the range fills the way the 2D tree puts it under THREAT.
	Layer.QUEUED_FOOTPRINT: {"color": Color(1, 1, 0, 0.5), "sort": -4, "kind": Kind.FILL},
	# The marks' SHAFTS, hanging at body height. Every mark carries its own colour (whose side, or a heal),
	# so the layer is WHITE and the colour rides each mark. A mark's POINTER is not here: it belongs to its
	# badge (#1253), so the two sort as one. Shares 11 with the reach marks: two hanging line layers
	# depth-sort, as the tether family's five do at 14.
	Layer.QUEUED_STRIKES: {"color": Color.WHITE, "sort": 11, "beam": "strike", "kind": Kind.LINE},
	# ...the HOVERED unit's shafts (dev, 2026-10-07: "the hovered unit's should always come to the top"),
	# above every other mark's. They stay depth-tested; their badges and pointers draw over EVERYTHING,
	# units and readouts included, at FOCUS_RENDER_PRIORITY ("on_top").
	Layer.QUEUED_STRIKES_FOCUS: {"color": Color.WHITE, "sort": 14, "beam": "strike", "kind": Kind.LINE},
	# ...and the badges: the queue row's icon, STANDING (camera-facing) between the two units, each carrying
	# its pointer. With the crowns at 15, both being things hanging in the air.
	Layer.QUEUED_BADGES: {"color": Color.WHITE, "sort": 15, "kind": Kind.BILLBOARD, "face": "camera"},
}

const FILL_TEXTURE_PATH := "res://Art/LookDev/cell_fill.png"
# Colocated with its only consumer rather than in a shaders folder the project does not have.
const SIGHT_BEAM_SHADER_PATH := "res://Classes/presentation/sight_beam.gdshader"
# ...and the SOLID cone's own (#1069). A second file rather than a flag on the one above, because
# what a volume must not have -- the rim falloff and `depth_draw_never` -- are a fragment constant
# and a render_mode, and render_mode is per shader file. See that file's header.
const REACH_CONE_SHADER_PATH := "res://Classes/presentation/reach_cone.gdshader"
# ...and its SEE-THROUGH twin (#1070 follow-up), for a layer whose spec carries `cone_alpha`: a third
# file for the same reason, since blending and back-face culling are render_mode too.
const REACH_CONE_ALPHA_SHADER_PATH := "res://Classes/presentation/reach_cone_alpha.gdshader"
# ...and the CASING round a cased layer's cone (#1109 round 2): an inverted hull, which needs its FRONT
# faces culled -- a fourth file, for the same reason.
const REACH_CONE_CASING_SHADER_PATH := "res://Classes/presentation/reach_cone_casing.gdshader"
# ...and the see-through cone with NO DEPTH TEST (#1247), for an `on_top` layer: a fifth file, since
# depth testing is render_mode too.
const REACH_CONE_ON_TOP_SHADER_PATH := "res://Classes/presentation/reach_cone_on_top.gdshader"
# The fixed world direction the cone's facets are shaded against. NOT the camera and NOT a knob:
# the shade is baked into vertex colour when a mark is rebuilt (on a hover change), so a
# camera-relative bake is stale the instant the rig orbits, and a direction is three sliders nobody
# drags. Over the left shoulder and well above, which is where the diorama's own key light sits.
const CONE_LIGHT := Vector3(-0.45, 0.85, 0.35)
# The 2D art's metric: a 16px texture covers exactly one board cell.
const ART_PIXELS_PER_CELL := 16.0

# How much of a column the hover selector encloses (#427 slice 2 follow-up). An ENUM rather than a
# row count because the vocabulary is fixed and because a knob carrying `options` renders as a
# picker (DevWidgets.add_knob_row) -- LookKnobs' tonemap_mode is the same shape.
#
# LEVEL is one whole block, which is what the selector marked before slice 2 re-metricked a GridMap
# row to a HEIGHT UNIT. HALF is one unit, for reading a half-step apart from the level it sits in.
enum SelectorDepth { LEVEL, HALF }

# Eye-knobs (the tuning rule); read when markers build/place. The bracket's three are baked into its
# shared mesh, so each re-shapes the brackets already standing (#1373).
@export var bracket_arm := 0.22: set = _set_bracket_arm
@export var bracket_thickness := 0.04: set = _set_bracket_thickness
@export var bracket_scale := 1.02: set = _set_bracket_scale
# NOT a plain field: the HOVER layer only repaints when the pointer CELL changes (battle3d's
# _update_pointer early-outs on an unchanged one), so turning this with the mouse still would move
# nothing until you nudged it -- a knob that appears to do nothing is the one failure that makes a
# knob worthless (#324's rule, where every flame value rebuilds what is already standing).
@export var selector_depth: SelectorDepth = SelectorDepth.LEVEL: set = _set_selector_depth
# The stack's ZERO, not its bottom: the lowest sort is negative, so the real floor is
# fill_lift + min_sort * lift_step and THAT is what must clear the tile's opaque top face.
# Raised twice as the negative stack moved down for #710: 0.02 -> 0.03 at slice 3 (the floor landed
# at exactly 0.0), 0.03 -> 0.04 at slice 4 (it landed at 0.002). The law demands a whole lift_step.
#
# These four are baked in by whoever HANDS this node its markup (OverlayMirror, GasMirror's floor), so
# each setter bumps geometry_version and the composers re-hand everything (#1373).
@export var fill_lift := 0.04: set = _set_fill_lift          # quad height above the top face — the z-fight gap
@export var lift_step := 0.004: set = _set_lift_step         # per-sort spacing so stacked layers never coincide
# The crown's clearance above its unit's HEAD -- the art's top, or the health readout's top while one is
# up (#1070). It was a height above the CELL, which let a readout grow up through the crown; at 0.225
# a crown over the standard sprite with no readout up sits exactly where the old 0.85 put it.
@export var billboard_lift := 0.225: set = _set_billboard_lift
@export var billboard_pixel_size := 1.0 / 32.0: set = _set_billboard_pixel_size

# How a path arrow sits on its tile (#227), a live swap so the dev can compare them in play. FLAT lies
# on the ground like all markup; RAISED is the same quad path_arrow_height higher; LEANING tips it
# path_arrow_lean degrees up off its ground toward the camera, and turns with the camera.
enum PathArrowStyle { FLAT, RAISED, LEANING }
@export var path_arrow_style: PathArrowStyle = PathArrowStyle.FLAT: set = _set_path_arrow_style
@export var path_arrow_height := 0.25: set = _set_path_arrow_height   # RAISED only; world units, a cell is 1.0
@export var path_arrow_lean := 35.0: set = _set_path_arrow_lean       # LEANING only; degrees

# Bumped whenever a number something UPSTREAM composes into what it hands this node moves: a lift, a
# billboard's size or clearance, a beam width a cone's radius is a multiple of. Monotonic and
# non-consuming, BoardSpace.basin_version's shape, so a composer gates on it (#308) rather than on a
# copy of the numbers.
var geometry_version := 0
# What the hover bracket turns when the pointer is over something the 2D calls INVALID (#245).
# A knob because there is nothing to mirror here: 2D says "invalid" with a negative-icon TEXTURE,
# and a bracket has no texture to swap, so the colour is a fresh aesthetic call.
@export var invalid_bracket_color := Color(1.0, 0.3, 0.3, 0.9)

# The sight beam's shape (#506). Each one re-applies on write rather than being read at build time:
# a knob that only takes effect on the next rebuild is a slider the dev drags with nothing moving,
# and a standing trace does not rebuild until the pointer does. The pools may not exist yet when a
# setter runs (member initializers, and a LINE pool is built lazily by set_line), which is why
# _apply_beam_params tolerates an empty one instead of guarding at each call site.
#
# COLOUR is deliberately absent: it arrives per draw as the aim's verdict tint, copied from
# SightTrace2D so the flat view and the diorama cannot disagree about what "blocked" looks like.
# Brightness is here rather than folded into that colour -- see the shader's own note. WIDTH is the
# whole offset: the screen-pixel FLOOR that used to sit beside it is gone, and the shader says why.
#
# THE `: set = _name` SUFFIX IS REQUIRED, NOT A STYLE CHOICE, and tidying these three into inline
# `set(value):` blocks silently breaks the file. `KnobSource.DECLARATION_LINE` carries that suffix
# but has no clause for a block, so it matches an inline-block declaration anyway and eats the
# trailing colon with the value -- Save rewrites `x := 0.06:` to `x := 0.99` and leaves the block
# beneath it orphaned, i.e. a parse error in the script the whole 3D stack hangs off, written
# silently the first time the dev tunes a beam and presses Save. Measured, not reasoned.
@export var beam_width := 0.075: set = _set_beam_width              # world units; a cell is 1.0
@export var beam_softness := 1.1: set = _set_beam_softness         # edge falloff exponent
@export var beam_intensity := 3.9: set = _set_beam_intensity       # ALBEDO multiplier; >1.2 blooms
# The focus outline's own two (slice 4), same re-apply contract as the trio above. Thin and UNLIT
# by comparison, because this is board markup rather than a laser: at the bead's width and bloom a
# stroke around forty cells reads as a rope of light laid over the terrain.
@export var outline_width := 0.03: set = _set_outline_width
@export var outline_intensity := 1.0: set = _set_outline_intensity
# The source outline's own width (#699): it names ground to stand by rather than whose field you point
# at, and at the focus edge's 0.03 the mock could not be seen. It shares the focus edge's glow.
@export var source_line_width := 0.1: set = _set_source_line_width
# ...and the reach mark's own set (#1042, renamed with the channel at #1069), which is neither:
# wider than a stroke, dimmer than a laser, and the only beam in the game that MOVES.
@export var mark_width := 0.055: set = _set_mark_width
@export var mark_intensity := 2.4: set = _set_mark_intensity
# The BEAD -- one bright pulse running enemy -> victim, which is what says which end is which
# without the cone having to be read. Speed and length are in CELLS, so a mark of any length
# pulses at the same pace; `bead_gap` is how far apart two beads run, so a long mark can hold more
# than one. Zero length is no bead at all.
@export var bead_speed := 3.4: set = _set_bead_speed
@export var bead_length := 0.55: set = _set_bead_length
@export var bead_gap := 9.0: set = _set_bead_gap
# THE CONE'S OWN THREE (#1069), because a SOLID has a property a ribbon does not: which way its
# faces point. Everything else about the mark -- length, base width, colour, bow, inset -- is
# already tunable and unchanged; these are the values that had no home while the cone was a
# tapering ribbon whose rim faded to nothing.
#
# The glow is SPLIT from the shaft's rather than shared, and that is the one number #1069 did not
# carry over. `mark_intensity` is 2.4, which is right for a ribbon whose rim reaches zero alpha --
# most of its area is far dimmer than the multiplier says. A solid surface at 2.4 is 2.4 EVERYWHERE,
# past the diorama's glow_hdr_threshold of 1.2 across the whole face, so it blooms into a white blob
# and the shading below is invisible.
@export var cone_intensity := 1.0: set = _set_cone_intensity
# The FLOOR of the baked facet shading: 1.0 is flat and unreadable, 0.0 is hard black on a facet
# pointing away from the light. What sells a cone as a volume rather than a silhouette.
@export var cone_shading := 0.45: set = _set_cone_shading
# Radial segments round the cone. Low reads as a cut gem, high as smooth; the base cap uses the
# same count, so this is the whole shape's resolution.
@export var cone_facets := 12: set = _set_cone_facets
# The squad lines' own pair (#1070). The glow is shared by the range's stroke and the three tether
# layers so the two read as one system; the WIDTH is the tethers' alone since the dev found the
# range's dashes too faint on the ground (2026-09-22), which cohesion_line_width answers. Near the
# bloom threshold, like the outline -- these are markup. The DASHES are not here: they are
# SquadLines2D statics, because the flat view draws them too.
@export var squad_line_width := 0.035: set = _set_squad_line_width
@export var squad_line_intensity := 0.95: set = _set_squad_line_intensity
@export var cohesion_line_width := 0.035: set = _set_cohesion_line_width
# The dark CASING's width, world units EACH side (#1109 round 2), on every layer declaring `"casing"`.
# Its colour is SquadLines2D.CASING_COLOR, since the flat view draws the casing too.
@export var squad_casing_width := 0.015: set = _set_squad_casing_width
# A death's PULSE light (#1104): its width at the middle (world units; the ends taper to nothing), its
# brightness (past the diorama's 1.2 glow threshold, so it blooms) and its own falloff -- softer than
# the shared one, which is tuned for a laser.
@export var pulse_glow_width := 0.18: set = _set_pulse_glow_width
@export var pulse_glow_intensity := 2.6: set = _set_pulse_glow_intensity
@export var pulse_glow_softness := 1.6: set = _set_pulse_glow_softness


func _set_pulse_glow_width(value: float) -> void:
	pulse_glow_width = value
	_apply_beam_params()


func _set_pulse_glow_intensity(value: float) -> void:
	pulse_glow_intensity = value
	_apply_beam_params()


func _set_pulse_glow_softness(value: float) -> void:
	pulse_glow_softness = value
	_apply_beam_params()


func _set_squad_line_width(value: float) -> void:
	squad_line_width = value
	_apply_beam_params()
	geometry_version += 1   # a tether's arrowhead radius is a multiple of this, composed upstream


# A material uniform on the ribbons AND geometry on the arrowheads' hulls, so it has to do both.
func _set_squad_casing_width(value: float) -> void:
	squad_casing_width = value
	_apply_beam_params()
	_rebuild_cones()


func _set_cohesion_line_width(value: float) -> void:
	cohesion_line_width = value
	_apply_beam_params()


func _set_squad_line_intensity(value: float) -> void:
	squad_line_intensity = value
	_apply_beam_params()


func _set_mark_width(value: float) -> void:
	mark_width = value
	_apply_beam_params()
	geometry_version += 1   # the reach cone's and a badge pointer's radius are multiples of this


func _set_fill_lift(value: float) -> void:
	fill_lift = value
	geometry_version += 1


func _set_lift_step(value: float) -> void:
	lift_step = value
	geometry_version += 1


func _set_billboard_lift(value: float) -> void:
	billboard_lift = value
	geometry_version += 1


func _set_billboard_pixel_size(value: float) -> void:
	billboard_pixel_size = value
	geometry_version += 1


func _set_path_arrow_style(value: PathArrowStyle) -> void:
	path_arrow_style = value
	_restyle_path_arrows()


func _set_path_arrow_height(value: float) -> void:
	path_arrow_height = value
	_restyle_path_arrows()


func _set_path_arrow_lean(value: float) -> void:
	path_arrow_lean = value
	_restyle_path_arrows()


func _set_bracket_arm(value: float) -> void:
	bracket_arm = value
	_reshape_brackets()


func _set_bracket_thickness(value: float) -> void:
	bracket_thickness = value
	_reshape_brackets()


func _set_bracket_scale(value: float) -> void:
	bracket_scale = value
	_reshape_brackets()


func _set_mark_intensity(value: float) -> void:
	mark_intensity = value
	_apply_beam_params()


func _set_bead_speed(value: float) -> void:
	bead_speed = value
	_apply_beam_params()


func _set_bead_length(value: float) -> void:
	bead_length = value
	_apply_beam_params()


func _set_bead_gap(value: float) -> void:
	bead_gap = value
	_apply_beam_params()


func _set_cone_intensity(value: float) -> void:
	cone_intensity = value
	_apply_beam_params()


func _set_cone_shading(value: float) -> void:
	cone_shading = value
	_rebuild_cones()


func _set_cone_facets(value: int) -> void:
	cone_facets = maxi(value, 3)
	_rebuild_cones()


func _set_beam_width(value: float) -> void:
	beam_width = value
	_apply_beam_params()


func _set_outline_width(value: float) -> void:
	outline_width = value
	_apply_beam_params()


func _set_outline_intensity(value: float) -> void:
	outline_intensity = value
	_apply_beam_params()


func _set_source_line_width(value: float) -> void:
	source_line_width = value
	_apply_beam_params()


func _set_beam_softness(value: float) -> void:
	beam_softness = value
	_apply_beam_params()


func _set_beam_intensity(value: float) -> void:
	beam_intensity = value
	_apply_beam_params()

var fill_texture: Texture2D

# MoveGrid's art at the diorama's resolution (#1074), shared by every marker on a `"grid"` layer and
# replaced wholesale by restyle_grid. Lazy -- a board that never shows a move range pays nothing.
var _grid_texture: ImageTexture
# ...and InsetSquare's, for the payload layer (#1058 D2b). Same lazy, wholesale-replaced shape.
var _inset_texture: ImageTexture

var _leaned_to := Basis.IDENTITY   # the camera turn the leaning path arrows were last placed for (#227)
var _beams_animating := true   # the last composed photosensitivity read; see poll_beam_motion

var _markers: Dictionary[Layer, Array] = {}       # layer -> node pool (all kinds)
var _cells: Dictionary[Layer, Array] = {}         # set_cells layers: the current cell list
var _marker_data: Dictionary[Layer, Array] = {}   # set_markers layers: the current entries
var _lines: Dictionary[Layer, Array] = {}   # LINE layers: the current segments (Array[PackedVector3Array])
# A LINE layer's SOLID cones (#1069): a second node beside the ribbon, because the cone is opaque
# geometry on a different shader and a material carries one shader. Kept out of the `_markers` pool
# so nothing that walks a pool -- visibility, colour, the beam sweep -- has to learn there are two
# kinds of node in it; `_cone_batches` is what a knob change re-emits from, the way `intent_shafts`
# is what a mark knob re-derives from one layer up.
var _cones: Dictionary[Layer, MeshInstance3D] = {}
# ...and a CASED layer's outline round those cones (#1109 round 2): a third node, on a third shader,
# for the reason the cone has a second.
var _cone_hulls: Dictionary[Layer, MeshInstance3D] = {}
var _cone_batches: Dictionary[Layer, Array] = {}
var _cone_colors: Dictionary[Layer, Color] = {}
var _layer_colors: Dictionary[Layer, Color] = {}  # runtime fill colors (set_layer_modulate)
# ...except a zone KIND's (#1374), held at class level: the flat view's marks, the tile card and the
# objectives panel read it through ZoneMarks.colour_of, a static with no node to ask. Still one store
# per layer -- a kind layer's runtime colour lives here and never in _layer_colors.
static var _kind_colors: Dictionary[Layer, Color] = {}
# Per-CELL colours on a FILL layer, over the layer's own (set_cell_colors) -- the aim's flash (#1057).
var _cell_colors: Dictionary[Layer, Dictionary] = {}
var _bracket_mesh: ArrayMesh
var _quad_mesh: PlaneMesh
# The folded quads corner-cell markup lies on (#427 slice 4 follow-up), keyed by the cell's SHAPE --
# its corners relative to the low one -- so a whole board of corner cells costs at most twelve masks
# times two climbs. See _surface_mesh for why a transform cannot carry the fold.
var _bent_meshes: Dictionary[Vector4i, ArrayMesh] = {}


func _ready() -> void:
	if fill_texture == null:
		fill_texture = load(FILL_TEXTURE_PATH) as Texture2D


# What art a FILL layer draws with. The default is the wash every markup layer has always worn; a
# layer marked `"grid"` wears MoveGrid's generated lattice instead (#1069, re-cut by #1074), which is
# how MOVE draws as GRIDLINES without becoming a second render Kind -- every law this table already
# carries (the sort, the lift, the ramp tilt, the corner-cell fold, set_layer_modulate, the mirror's
# per-frame tint copy) goes on applying to it untouched, because it IS still a fill. A layer marked
# `"inset"` wears InsetSquare's (#1058 D2b) on the same terms.
#
# The key is declared LAST on its LAYERS line, and that is not style: KnobSource's colour rewriter
# is a regex requiring `"color"` to be an entry's FIRST key, so a key ahead of it would make every
# colour save in the dev panel fail silently.
func _texture_for(spec: Dictionary) -> Texture2D:
	if spec.get("grid", false):
		return grid_texture()
	if spec.get("inset", false):
		return inset_texture()
	return fill_texture


func grid_texture() -> Texture2D:
	if _grid_texture == null:
		_grid_texture = ImageTexture.create_from_image(MoveGrid.image(MoveGrid.ART_TEXELS))
	return _grid_texture


# A turned MoveGrid knob (#1074): a fresh texture, handed to every standing grid marker, so the range
# already on the board changes this frame -- a knob that only took effect on the next hover would be
# a slider the dev drags with nothing moving.
#
# A NEW object rather than ImageTexture.update() on the old one, which would have spared the pool
# walk: the suite runs on the dummy renderer, where update() never reaches the pixels a read sees, so
# an in-place write is a wire no headless case can observe. Measured -- both cases that pin this went
# red against a correct update() and green against this.
func restyle_grid() -> void:
	if _grid_texture == null:
		return
	_grid_texture = ImageTexture.create_from_image(MoveGrid.image(MoveGrid.ART_TEXELS))
	for layer: Layer in LAYERS:
		if not LAYERS[layer].get("grid", false):
			continue
		for node: Node3D in _pool_for(layer):
			var material := (node as MeshInstance3D).material_override as StandardMaterial3D
			material.albedo_texture = _grid_texture


func inset_texture() -> Texture2D:
	if _inset_texture == null:
		_inset_texture = ImageTexture.create_from_image(InsetSquare.image(MoveGrid.ART_TEXELS))
	return _inset_texture


# A turned inset knob (#1058 D2b): restyle_grid's shape and its reason for a new object.
func restyle_inset() -> void:
	if _inset_texture == null:
		return
	_inset_texture = ImageTexture.create_from_image(InsetSquare.image(MoveGrid.ART_TEXELS))
	for layer: Layer in LAYERS:
		if not LAYERS[layer].get("inset", false):
			continue
		for node: Node3D in _pool_for(layer):
			var material := (node as MeshInstance3D).material_override as StandardMaterial3D
			material.albedo_texture = _inset_texture


# Replaces the layer's cells wholesale (idempotent — calling twice with the same
# set changes nothing; extras from a previous, larger set are hidden, not leaked).
# FILL/BRACKET layers only — variant layers go through set_markers.
#
# `heights` is what lets a fill LIE ON a ramp rather than hang level through it (#281). Taken as a
# parameter rather than held, the way BoardMirror.sync takes it: null reads as flat, which is what
# the headless Play boards and the pooled-clear path both want.
func set_cells(layer: Layer, cells: Array[Vector3i], heights: BoardHeights = null) -> void:
	var spec: Dictionary = LAYERS[layer]
	if spec["kind"] != Kind.FILL and spec["kind"] != Kind.BRACKET:
		push_error("set_cells on a %s layer — use set_markers" % Kind.keys()[spec["kind"]])
		return
	_cells[layer] = cells.duplicate()
	var pool: Array = _pool_for(layer)
	while pool.size() < cells.size():
		pool.append(_make_marker(layer))
	for i in pool.size():
		var marker := pool[i] as Node3D
		if i < cells.size():
			marker.visible = true
			marker.transform = _marker_transform(spec, cells[i], heights)
			# A FILL rides the surface, so on a corner cell the fold is in its MESH rather than in
			# the transform above (#427 slice 4 follow-up). A BRACKET marks a VOLUME and keeps its
			# box. Assigned unconditionally because the pool is reused: a marker that was on a
			# corner and is now on flat ground has to be handed the flat quad back.
			if spec["kind"] == Kind.FILL:
				(marker as MeshInstance3D).mesh = _surface_mesh(_corners_under(cells[i], heights))
		else:
			marker.visible = false
	# A reused quad keeps whatever colour its LAST cell wore, so per-cell colours follow the cells.
	if not _cell_colors.get(layer, {}).is_empty():
		_paint(layer)


# Replaces a variant layer wholesale: one entry per marker, {"pos": Vector3 (the
# cell's top-face anchor), "texture": Texture2D, "modulate": Color, "basis": Basis
# (optional — how the surface under it is tilted, identity on flat ground),
# "corners": Vector4i (optional — the SHAPE of the cell it lies on, so a corner
# cell's fold reaches the mesh; absent or ZERO means it lies on nothing, which is
# what an airborne marker wants)}. Same idempotent-pool contract as set_cells.
# SPRITE/BILLBOARD layers only.
func set_markers(layer: Layer, markers: Array[Dictionary]) -> void:
	var spec: Dictionary = LAYERS[layer]
	if spec["kind"] != Kind.SPRITE and spec["kind"] != Kind.BILLBOARD:
		push_error("set_markers on a %s layer — use set_cells" % Kind.keys()[spec["kind"]])
		return
	_marker_data[layer] = markers.duplicate()
	var pool: Array = _pool_for(layer)
	while pool.size() < markers.size():
		pool.append(_make_marker(layer))
	for i in pool.size():
		var node := pool[i] as Node3D
		if i < markers.size():
			node.visible = true
			_apply_marker(spec, node, markers[i])
		else:
			node.visible = false


# Runtime recolor of a FILL or BRACKET layer's pool (the heal-green reach, the aim pulse —
# colors the 2D layer modulates live; and the hover bracket's invalid red, #245). Skip-if-equal
# so a per-frame poll is free. Both kinds are a MeshInstance3D with a StandardMaterial3D
# override, which is why one loop serves them; SPRITE/BILLBOARD carry per-marker tints instead
# and would need their entry data rewritten, not their pool.
func set_layer_modulate(layer: Layer, color: Color) -> void:
	var spec: Dictionary = LAYERS[layer]
	if spec["kind"] != Kind.FILL and spec["kind"] != Kind.BRACKET:
		push_error("set_layer_modulate is for FILL and BRACKET layers")
		return
	if layer_modulate(layer) == color:
		return
	_runtime_colors(layer)[layer] = color
	_paint(layer)


# Per-CELL colours on a FILL layer (#1057 part 2): each named cell wears its own colour and every
# other cell the layer's. The aim's travel-order flash is the one caller -- OverlayMirror hands in
# the 2D's levels as colours every frame -- and an EMPTY map puts the whole layer back to its own
# colour. Each fill quad already carries its own material, so this is paint, not geometry.
func set_cell_colors(layer: Layer, colors: Dictionary[Vector3i, Color]) -> void:
	if LAYERS[layer]["kind"] != Kind.FILL:
		push_error("set_cell_colors is for FILL layers")
		return
	if _cell_colors.get(layer, {}) == colors:
		return
	_cell_colors[layer] = colors.duplicate()
	_paint(layer)


# The one place a FILL/BRACKET pool is coloured: a cell's own colour if it has one, else the layer's.
# set_cells, set_layer_modulate and set_cell_colors all end here, so neither a reused quad nor a
# layer recolour can strand a stale per-cell tint.
func _paint(layer: Layer) -> void:
	var base: Color = layer_modulate(layer)
	var cells: Array = _cells.get(layer, [])
	var own: Dictionary = _cell_colors.get(layer, {})
	var pool := _pool_for(layer)
	for i in pool.size():
		var material := (pool[i] as MeshInstance3D).material_override as StandardMaterial3D
		var color: Color = base
		if i < cells.size() and own.has(cells[i]):
			color = own[cells[i]]
		material.albedo_color = color


# The colour a FILL quad is actually drawn in at `cell`, read off its material -- what the player
# sees, rather than what was asked for. Null-safe: a cell the layer does not hold answers clear.
func drawn_color(layer: Layer, cell: Vector3i) -> Color:
	var cells: Array = _cells.get(layer, [])
	var i := cells.find(cell)
	var pool := _pool_for(layer)
	if i < 0 or i >= pool.size():
		return Color(0, 0, 0, 0)
	return ((pool[i] as MeshInstance3D).material_override as StandardMaterial3D).albedo_color


# Replaces a LINE layer's polyline wholesale -- one pooled MeshInstance3D whose ImmediateMesh is
# rebuilt per call (a hovered aim changes every mouse move; a ribbon rebuild of ~15 points is
# nothing). Points arrive in WORLD space at the trajectory's own heights; fewer than 2 hides it.
#
# The centreline is emitted TWICE per point (#506) -- same position, side flag 0 then 1 -- and
# sight_beam.gdshader pushes the pair apart to face the camera. So the mesh is a TRIANGLE_STRIP of
# 2N vertices, and what it stores is still just the centreline: `line_of` and every caller upstream
# are unchanged, which is what let the ribbon land without touching Reach or OverlayMirror.
func set_line(layer: Layer, points: PackedVector3Array, color: Color) -> void:
	var segments: Array[PackedVector3Array] = []
	if points.size() >= 2:
		segments.append(points)
	set_lines(layer, segments, color)


# The same layer carrying SEVERAL polylines (#710's threat lines): one pooled mesh, one surface
# per segment. Each segment is its own MARK, so nothing chains between them.
func set_lines(layer: Layer, segments: Array[PackedVector3Array], color: Color) -> void:
	var marks: Array[Array] = []
	for points in segments:
		marks.append([points])
	set_marks(layer, marks, color)


# A layer carrying several MARKS, each of which may be several strokes (#1059's intent: a bowed arc
# and the cone at its victim's end). One pooled mesh, one surface per stroke.
#
# DISTANCE CHAINS WITHIN A MARK AND RESTARTS BETWEEN THEM, which is the whole reason this exists
# rather than a longer `set_lines`: the bead is a window in world distance, so the cone has to
# continue the arc's measure or each stroke runs its own little pulse. Chained, the bead sweeps the
# arc and arrives through the cone.
#
# `widths` is shaped like `marks` -- a per-point scale for each stroke -- and empty means every
# stroke is drawn at the layer's own width, which is what `set_lines` and its three other layers want.
#
# `tints` (one per mark, empty = white = unchanged) ride the vertex colour, so one layer can draw marks
# of different colours and fades at once (#367's moments). `starts` (one per mark, empty = 0) is how
# far along its line a mark BEGINS, so a part-drawn tether's dashes sit where the whole one's would.
# A cone entry may carry its own "tint" the same way.
func set_marks(layer: Layer, marks: Array[Array], color: Color,
		widths: Array[Array] = [], cones: Array[Dictionary] = [], tints: Array[Color] = [],
		starts: PackedFloat32Array = PackedFloat32Array()) -> void:
	var spec: Dictionary = LAYERS[layer]
	if spec["kind"] != Kind.LINE:
		push_error("set_marks on a %s layer" % Kind.keys()[spec["kind"]])
		return
	var flat: Array[PackedVector3Array] = []
	for strokes in marks:
		for stroke: PackedVector3Array in strokes:
			flat.append(stroke)
	_lines[layer] = flat
	var pool: Array = _pool_for(layer)
	if pool.is_empty():
		pool.append(_make_marker(layer))
	var node := pool[0] as MeshInstance3D
	var mesh := node.mesh as ImmediateMesh
	mesh.clear_surfaces()
	var drawn := false
	var batch: Array[Dictionary] = []
	for m in marks.size():
		var strokes: Array = marks[m]
		var scales: Array = widths[m] if m < widths.size() else []
		var cone: Dictionary = cones[m] if m < cones.size() else {}
		# A SOLID cone is not a ribbon, so its own stroke is dropped from the strip pass and the
		# shaft simply ENDS where the cone's base begins -- no overlap to z-fight and no tapering
		# ribbon left inside the volume. `_lines` still holds every stroke, because that store is
		# the geometry this layer represents rather than a list of what got rasterized how.
		var strip_count: int = strokes.size()
		if not cone.is_empty() and strip_count > 1:
			strip_count -= 1
		var tint: Color = tints[m] if m < tints.size() else Color.WHITE
		var travelled: float = starts[m] if m < starts.size() else 0.0
		for s in strip_count:
			var stroke: PackedVector3Array = strokes[s]
			var scale: PackedFloat32Array = PackedFloat32Array() if s >= scales.size() else scales[s]
			if add_beam_strip(mesh, stroke, tint, travelled, scale):
				drawn = true
			travelled += _stroke_length(stroke)
		if not cone.is_empty():
			# The bead's measure CONTINUES across the join: the cone starts at the distance the
			# shaft ended at, which is the same chaining set_marks has always done between strokes.
			var entry := cone.duplicate()
			entry["dist"] = travelled
			batch.append(entry)
	node.visible = drawn
	(node.material_override as ShaderMaterial).set_shader_parameter("beam_color", color)
	_cone_batches[layer] = batch
	_cone_colors[layer] = color
	_emit_cones(layer)


# Re-emit every layer's cones from the stored batch. The `restyle` shape one level down: a facet
# count or a shading floor is baked into the MESH, so turning either has to rebuild it -- where
# cone_intensity is a material uniform and rides _apply_beam_params like every other beam number.
# Without this those two would be #264's born-dead sliders.
func _rebuild_cones() -> void:
	for layer: Layer in _cone_batches:
		_emit_cones(layer)
	_reapply_pointers()


func _emit_cones(layer: Layer) -> void:
	var batch: Array = _cone_batches.get(layer, [])
	var node := _cone_for(layer)
	var mesh := node.mesh as ImmediateMesh
	mesh.clear_surfaces()
	var drawn := false
	for entry: Dictionary in batch:
		if add_beam_cone(mesh, entry["base"], entry["tip"], float(entry["radius"]),
				float(entry.get("dist", 0.0)), cone_shading, cone_facets, entry.get("tint", Color.WHITE)):
			drawn = true
	node.visible = drawn
	var color: Color = _cone_colors.get(layer, Color.WHITE)
	(node.material_override as ShaderMaterial).set_shader_parameter("beam_color", color)
	if LAYERS[layer].get("casing", false):
		_emit_hulls(layer, batch, color)


# The CASING round each of a cased layer's cones (#1109 round 2): one larger cone per arrowhead, the same
# shape grown by the casing width, drawn inside-out behind it. Unshaded and flat -- a shade of 1.0 bakes
# white -- carrying only each cone's own tint ALPHA, so a fading moment fades its outline.
func _emit_hulls(layer: Layer, batch: Array, color: Color) -> void:
	var node := _hull_for(layer)
	var mesh := node.mesh as ImmediateMesh
	mesh.clear_surfaces()
	var drawn := false
	if squad_casing_width > 0.0:
		for entry: Dictionary in batch:
			var hull := casing_cone(entry["base"], entry["tip"], float(entry["radius"]), squad_casing_width)
			var tint: Color = entry.get("tint", Color.WHITE)
			if add_beam_cone(mesh, hull["base"], hull["tip"], float(hull["radius"]), 0.0, 1.0, cone_facets,
					Color(1.0, 1.0, 1.0, tint.a)):
				drawn = true
	node.visible = drawn
	(node.material_override as ShaderMaterial).set_shader_parameter("beam_color", color)


# The cone that wraps another by `width` all round: the SAME apex angle, its base pushed back by
# `width` and its tip out by `width / sin(half_angle)`, which is exactly what puts every point of the
# slanted face `width` outside the original's. Static and pure, so a case can state a cone and check
# the wrap; zero width is the cone it was given.
static func casing_cone(base: Vector3, tip: Vector3, radius: float, width: float) -> Dictionary:
	var axis := tip - base
	var length := axis.length()
	if length <= 0.0 or radius <= 0.0 or width <= 0.0:
		return {"base": base, "tip": tip, "radius": radius}
	axis /= length
	var half_angle := atan2(radius, length)
	var grown_base := base - axis * width
	var grown_tip := tip + axis * (width / sin(half_angle))
	return {"base": grown_base, "tip": grown_tip,
		"radius": grown_base.distance_to(grown_tip) * tan(half_angle)}


# One SOLID cone: a radial fan from `base` to `tip` plus the base cap, emitted as triangles onto a
# shared ImmediateMesh. Static and pure so a case can state a base, a tip and a radius and read the
# vertices back, rather than photographing a viewport.
#
# The FACET SHADE is baked per triangle into the vertex colour, which is the only channel that can
# vary inside one unshaded draw -- UnitHealthBar._build_cube_mesh's trick, and the reason this is
# not a lit StandardMaterial3D (the dev's unshaded ruling for board markup, which
# test_board_overlays enforces over every material under this node).
#
# UV2.x carries the vertex's own distance ALONG THE AXIS from `dist_start`, so the shaft's bead runs
# into the cone and up to the tip as one continuous sweep instead of restarting at the base.
#
# `tint` multiplies into that shade (#367), so one layer's cones can differ in colour and fade. White,
# the default, leaves every vertex exactly the (shade, shade, shade, 1) it always was.
static func add_beam_cone(mesh: ImmediateMesh, base: Vector3, tip: Vector3, radius: float,
		dist_start := 0.0, shading := 0.45, facets := 12, tint := Color.WHITE) -> bool:
	var axis := tip - base
	var length := axis.length()
	if length <= 0.0 or radius <= 0.0 or facets < 3:
		return false
	axis /= length
	# Any perpendicular will do -- the cone is radially symmetric, so the ring's starting angle is
	# arbitrary. UP unless the axis is nearly vertical, which a steeply bowed mark's tail can be.
	var seed := Vector3.UP if absf(axis.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	var u := axis.cross(seed).normalized()
	var v := axis.cross(u)
	var light := CONE_LIGHT.normalized()
	var ring := PackedVector3Array()
	for i in facets:
		var a := TAU * float(i) / float(facets)
		ring.append(base + (u * cos(a) + v * sin(a)) * radius)
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in facets:
		var j := (i + 1) % facets
		_cone_face(mesh, tip, ring[i], ring[j], base, axis, light, dist_start, shading, tint)
		# The cap, wound the other way so its own face normal points back down the axis and it
		# shades as the underside rather than as a copy of the side above it.
		_cone_face(mesh, base, ring[j], ring[i], base, axis, light, dist_start, shading, tint)
	mesh.surface_end()
	return true


static func _cone_face(mesh: ImmediateMesh, a: Vector3, b: Vector3, c: Vector3, base: Vector3,
		axis: Vector3, light: Vector3, dist_start: float, shading: float, cone_tint: Color) -> void:
	var normal := (b - a).cross(c - a)
	if normal.length_squared() > 0.0:
		normal = normal.normalized()
	var lit: float = shading + (1.0 - shading) * maxf(normal.dot(light), 0.0)
	var tint := Color(lit * cone_tint.r, lit * cone_tint.g, lit * cone_tint.b, cone_tint.a)
	# EMITTED a, c, b: `normal` above is the OUTWARD one, and Godot's front face is (v0-v2)x(v0-v1),
	# the opposite turn (measured, #876) -- so emitting a, b, c made the outside a BACK face. Harmless
	# on the opaque cone, which culls nothing; the see-through one culls back faces and would have
	# drawn the cone's inside.
	for p: Vector3 in [a, c, b]:
		mesh.surface_set_color(tint)
		mesh.surface_set_normal(normal)
		mesh.surface_set_uv(Vector2(0.0, 0.5))
		mesh.surface_set_uv2(Vector2(dist_start + (p - base).dot(axis), 0.0))
		mesh.surface_add_vertex(p)


static func _stroke_length(points: PackedVector3Array) -> float:
	var total := 0.0
	for i in range(1, points.size()):
		total += points[i].distance_to(points[i - 1])
	return total


# ONE RIBBON, APPENDED to a mesh as its own surface -- the recipe sight_beam.gdshader is fed, and
# since #887 the one spelling of it. Returns whether anything was built; fewer than two points is
# nothing to draw rather than an error, which is what a blocked-at-source trace produces.
#
# STATIC AND APPENDING, both for the second caller: ArcLightning holds a whole storm of these on ONE
# mesh (a surface per bolt) and rebuilds it every frame, so it owns the clear and cannot be handed a
# node. `tint` rides in the VERTEX COLOUR rather than the material, which is precisely what lets one
# material draw twenty bolts at twenty different ages -- see the shader's own note. The overlay
# layer passes white and is unchanged by it.
# `dist_start` is how far along its MARK this stroke begins, in world units, and it rides UV2.x as
# a running WORLD distance beside UV.x's normalized one. It is a second measure rather than a
# rescaling of the first because they answer different questions: UV.x is "how far through this
# ribbon" (the falloff's and a future wipe's), UV2.x is "how far from the enemy" -- the only one a
# bead can travel at a constant pace whatever the mark's length. Left at its default it is simply
# the stroke's own length, which is what every pre-#1042 caller wants.
#
# `widths` is a per-point WIDTH SCALE (#1059's cone, which tapers to nothing at the victim). A
# ribbon's width is a material uniform, so a shaft and a cone on one layer cannot differ by one --
# and UV2.y is the only free per-vertex channel. It carries `scale - 1.0` rather than `scale`, so
# ZERO MEANS UNCHANGED and the sight beam and ArcLightning's bolts are untouched by construction
# rather than by care; an empty array is the same thing said at the call site.
static func add_beam_strip(mesh: ImmediateMesh, points: PackedVector3Array,
		tint := Color.WHITE, dist_start := 0.0,
		widths := PackedFloat32Array()) -> bool:
	if points.size() < 2:
		return false
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	_add_ribbon(mesh, points, tint, dist_start, widths)
	mesh.surface_end()
	return true


# MANY ribbons as ONE surface, a tint each (#1308's pops). The vertex either side of each gap is added
# twice, which joins the ribbons with triangles of no area. False, and no surface, when no line has two
# points.
static func add_beam_strips(mesh: ImmediateMesh, lines: Array[PackedVector3Array], tints: Array[Color]) -> bool:
	var end := Vector3.INF
	for i in lines.size():
		if lines[i].size() < 2:
			continue
		var joined := end != Vector3.INF
		if joined:
			mesh.surface_add_vertex(end)   # the last vertex again: its colour, normal and UVs are still set
		else:
			mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		_add_ribbon(mesh, lines[i], tints[i], 0.0, PackedFloat32Array(), joined)
		end = lines[i][-1]
	if end == Vector3.INF:
		return false
	mesh.surface_end()
	return true


# One ribbon's vertices, into the surface already begun. `joined` adds its first one twice, to follow
# another ribbon.
static func _add_ribbon(mesh: ImmediateMesh, points: PackedVector3Array, tint: Color, dist_start: float,
		widths: PackedFloat32Array, joined := false) -> void:
	var tangents := beam_tangents(points)
	var last := float(points.size() - 1)
	var travelled := dist_start
	for i in points.size():
		# UV.x is the position along the beam, UV.y the side flag the shader remaps to -1/+1.
		var along := float(i) / last
		if i > 0:
			travelled += points[i].distance_to(points[i - 1])
		var scale: float = 1.0 if i >= widths.size() else widths[i]
		var measure := Vector2(travelled, scale - 1.0)
		mesh.surface_set_color(tint)
		mesh.surface_set_normal(tangents[i])
		mesh.surface_set_uv(Vector2(along, 0.0))
		mesh.surface_set_uv2(measure)
		mesh.surface_add_vertex(points[i])
		if joined and i == 0:
			mesh.surface_add_vertex(points[0])
		mesh.surface_set_color(tint)
		mesh.surface_set_normal(tangents[i])
		mesh.surface_set_uv(Vector2(along, 1.0))
		mesh.surface_set_uv2(measure)
		mesh.surface_add_vertex(points[i])


# A bolt's ribbon instance under `parent`: an ImmediateMesh add_beam_strip fills, worn with the sight
# beam's shader in the effect band, on the WORLD layer (so no decal paints it), casting nothing.
# Hoisted from ArcLightning when the weather's sky bolts became the second drawer of a bolt (#1260).
# `cull_margin` is slack for the width the shader adds in the vertex stage, which the mesh's own
# bounds know nothing about.
static func make_ribbon(parent: Node, cull_margin: float) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = ImmediateMesh.new()
	var material := ShaderMaterial.new()
	material.shader = load(SIGHT_BEAM_SHADER_PATH) as Shader
	# Fire's band (#245), whose name says "effect" rather than "flame": a bolt is a standing effect
	# in the world, over every markup layer and under the bodies.
	material.render_priority = EFFECT_RENDER_PRIORITY
	instance.material_override = material
	instance.extra_cull_margin = cull_margin
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.layers = WORLD_RENDER_LAYER
	instance.visible = false
	parent.add_child(instance)
	return instance


# The direction the ribbon is "along" at each point. Interior points AVERAGE their two segments
# rather than taking one: a lob's arc bends at every sample, and a tangent that jumps between
# segments splits the strip open at each joint. Endpoints have one segment and use it. A
# zero-length segment (coincident samples, which a shot blocked at t=0 can produce) contributes
# nothing instead of poisoning the average with a NaN.
#
# Static since #887 -- it reads no instance state and never did, and the arc builds its bolts
# outside this node entirely.
static func beam_tangents(points: PackedVector3Array) -> PackedVector3Array:
	var tangents := PackedVector3Array()
	var count := points.size()
	for i in count:
		var back := Vector3.ZERO
		var ahead := Vector3.ZERO
		if i > 0:
			back = points[i] - points[i - 1]
			if back.length_squared() > 0.0:
				back = back.normalized()
			else:
				back = Vector3.ZERO
		if i < count - 1:
			ahead = points[i + 1] - points[i]
			if ahead.length_squared() > 0.0:
				ahead = ahead.normalized()
			else:
				ahead = Vector3.ZERO
		var joint := back + ahead
		if joint.length_squared() > 0.0:
			tangents.append(joint.normalized())
		else:
			tangents.append(Vector3.FORWARD)
	return tangents


# Pushes the four shape knobs at every built beam. Called by each setter AND by _make_line, which
# is the half that is easy to miss: the LINE pool is built lazily on the first set_line, so a knob
# written before any aim was hovered would otherwise be dropped and the beam would come up with the
# shader's own defaults instead of the authored ones.
func _apply_beam_params() -> void:
	for layer: Layer in _markers:
		if LAYERS[layer]["kind"] != Kind.LINE:
			continue
		for node: Node3D in _markers[layer]:
			_style_beam((node as MeshInstance3D).material_override as ShaderMaterial, LAYERS[layer])
	# ...and the cones beside them, which carry the bead's own three so the pulse stays one sweep.
	for layer: Layer in _cones:
		_style_cone((_cones[layer] as MeshInstance3D).material_override as ShaderMaterial, LAYERS[layer])
	# ...and the pointers hung on badges (#1253).
	for layer: Layer in _markers:
		if LAYERS[layer]["kind"] != Kind.BILLBOARD:
			continue
		for node: Node3D in _markers[layer]:
			var pointer := pointer_of(node)
			if pointer != null:
				_style_cone(pointer.material_override as ShaderMaterial, LAYERS[layer])
	# ...and the casing round them, whose colour is a SquadLines2D static a knob can move.
	for layer: Layer in _cone_hulls:
		((_cone_hulls[layer] as MeshInstance3D).material_override as ShaderMaterial) \
			.set_shader_parameter("casing_color", SquadLines2D.CASING_COLOR)


# A squad-line knob moved (#1070) -- the dashes live on SquadLines2D, so nothing here would otherwise
# notice. Re-pushes every beam, which is what every setter above does for its own.
func restyle_squad_lines() -> void:
	_apply_beam_params()


# The pluck (#1070): how far the middle of every STRAINED tether is displaced right now, in world
# units. Pushed each frame by OverlayMirror while a shake rings; zero stills it. Only this layer's
# material reads it, which is the whole reason the strained tethers are a layer of their own.
func set_tether_shake(amount: float) -> void:
	for node: Node3D in _markers.get(Layer.TETHER_STRAIN, []):
		((node as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("shake", amount)


# The beam sets that march dashes (#1070): the tethers and the range's stroke, which have their own
# widths and one pattern -- the pattern is what makes them one system.
const DASHED_BEAMS: Array[String] = ["squad", "cohesion", "strike"]


# A LINE layer may name its own set (slice 4). The shared trio is tuned for a LASER -- the sight
# bead's width and an intensity whose own comment reads ">1.2 blooms" -- and the focus outline is
# markup, so inheriting them made it a glowing rope around forty cells. Softness stays shared, but
# for the one set that IS a light rather than a line -- a death's PULSE ("glow", #1104), whose probe
# only read as a light once its falloff was softer than the laser's.
#
# Three tenants since #1042, so the binary fork became a named lookup rather than a second ternary
# per parameter -- a fourth adds a row here and nothing else.
func _style_beam(material: ShaderMaterial, spec: Dictionary = {}) -> void:
	if material == null:
		return
	var width := beam_width
	var intensity := beam_intensity
	match spec.get("beam", "") as String:
		"outline":
			width = outline_width
			intensity = outline_intensity
		"source":
			width = source_line_width
			intensity = outline_intensity
		"mark", "strike":
			width = mark_width
			intensity = mark_intensity
		"squad", "shard":
			width = squad_line_width
			intensity = squad_line_intensity
		"cohesion":
			width = cohesion_line_width
			intensity = squad_line_intensity
		"glow":
			width = pulse_glow_width
			intensity = pulse_glow_intensity
	material.set_shader_parameter("beam_width", width)
	material.set_shader_parameter("beam_softness",
			pulse_glow_softness if spec.get("beam", "") == "glow" else beam_softness)
	material.set_shader_parameter("beam_intensity", intensity)
	# The bead rides ONLY the layers that ask for it; everything else reads a zero length and the
	# shader's whole motion branch drops out. `motion` is the composed photosensitivity read.
	var carries_bead: bool = spec.get("beam", "") == "mark"
	material.set_shader_parameter("bead_length", bead_length if carries_bead else 0.0)
	material.set_shader_parameter("bead_speed", bead_speed)
	material.set_shader_parameter("bead_gap", maxf(bead_gap, 0.001))
	# ...and the marching DASHES ride only the squad's lines (#1070), off the same statics the flat
	# view cuts its dashes from. A zero period is a solid stroke, which is every other layer.
	var dashed: bool = DASHED_BEAMS.has(spec.get("beam", ""))
	material.set_shader_parameter("dash_period",
			SquadLines2D.dash_period() * BoardSpace.CELL_SIZE if dashed else 0.0)
	material.set_shader_parameter("dash_fill", clampf(SquadLines2D.DASH_FILL, 0.0, 1.0))
	material.set_shader_parameter("dash_speed", SquadLines2D.DASH_SPEED * BoardSpace.CELL_SIZE)
	material.set_shader_parameter("motion", 1.0 if beams_animating() else 0.0)
	# ...and the dark CASING (#1109 round 2), only on a layer that DECLARES one. Every other beam reads a
	# zero width, which is the shader's original path untouched.
	var cased: bool = spec.get("casing", false)
	material.set_shader_parameter("casing_width", squad_casing_width if cased else 0.0)
	material.set_shader_parameter("casing_color", SquadLines2D.CASING_COLOR)


# The CONE's material (#1069), which is a different shader from the shaft's and therefore a
# different push. It shares the bead's three numbers so the pulse runs off the shaft and into the
# cone as one sweep, and takes its own intensity -- see cone_intensity's own note for why that one
# may not be inherited.
#
# The bead reaches a cone ONLY on a layer whose shaft carries one (#1070): a squad tether ends in the
# same solid cone, and handing it the reach mark's pulse would light an arrowhead whose shaft is dark.
func _style_cone(material: ShaderMaterial, spec: Dictionary = {}) -> void:
	if material == null:
		return
	material.set_shader_parameter("cone_intensity", cone_intensity)
	# The see-through cone declares no bead at all, so it is handed none rather than a zero.
	if spec.get("beam", "") != "mark":
		return
	material.set_shader_parameter("bead_length", bead_length)
	material.set_shader_parameter("bead_speed", bead_speed)
	material.set_shader_parameter("bead_gap", maxf(bead_gap, 0.001))
	material.set_shader_parameter("motion", 1.0 if beams_animating() else 0.0)


# The one composed read of "may board markup MOVE", #217's standing rule in BoardMirror's
# `_flame_animating` shape: the authored rate ANDed with the player's own choice. A frozen mark is
# not a mark with a cue missing -- the cone still says which way it runs, and the flash holds
# at its ALPHA peak (see the shader), so a felling mark stays the louder of the two.
# Static since #1070, whose flat-view squad lines are the first 2D markup that moves: they read this
# rather than asking PlayerSettings themselves, so the two views cannot disagree about whether a dash
# may crawl.
static func beams_animating() -> bool:
	return not PlayerSettings.is_on(PlayerSettings.Setting.PHOTOSENSITIVITY)


# PlayerSettings has no changed signal by design (callers poll it), so the mirror polls this once a
# frame and it re-pushes only on a real flip.
func poll_beam_motion() -> void:
	var animating := beams_animating()
	if animating == _beams_animating:
		return
	_beams_animating = animating
	_apply_beam_params()


func line_of(layer: Layer) -> PackedVector3Array:
	var segments: Array = _lines.get(layer, [])
	if segments.is_empty():
		return PackedVector3Array()
	return (segments[0] as PackedVector3Array).duplicate()


func lines_of(layer: Layer) -> Array[PackedVector3Array]:
	var out: Array[PackedVector3Array] = []
	out.assign(_lines.get(layer, []))
	return out


func clear(layer: Layer) -> void:
	var spec: Dictionary = LAYERS[layer]
	if spec["kind"] == Kind.SPRITE or spec["kind"] == Kind.BILLBOARD:
		set_markers(layer, [])
	elif spec["kind"] == Kind.LINE:
		set_line(layer, PackedVector3Array(), LAYERS[layer]["color"])
	else:
		set_cells(layer, [])


func cells_of(layer: Layer) -> Array[Vector3i]:
	var current: Array[Vector3i] = []
	current.assign(_cells.get(layer, []))
	return current


func markers_of(layer: Layer) -> Array[Dictionary]:
	var current: Array[Dictionary] = []
	current.assign(_marker_data.get(layer, []))
	return current


func layer_modulate(layer: Layer) -> Color:
	return _runtime_colors(layer).get(layer, LAYERS[layer]["color"])


# A zone kind's layer colour as the board wears it now (#1374), for a reader with no BoardOverlays.
static func kind_color(layer: Layer) -> Color:
	return _kind_colors.get(layer, LAYERS[layer]["color"])


# Which store holds a layer's runtime colour: a zone kind's is class-level, every other layer's is this node's.
func _runtime_colors(layer: Layer) -> Dictionary[Layer, Color]:
	return _kind_colors if ZoneMarks.LAYER_OF_KIND.values().has(layer) else _layer_colors


# What a LINE layer's beam is actually carrying right now -- `layer_modulate`'s twin for the
# parameters a shader holds rather than a modulate. It exists because the beam's motion is composed
# from two places (the authored rate and the player's photosensitivity choice) and the only honest
# question about that wire is what reached the MATERIAL, not what the composer answered.
func beam_parameter(layer: Layer, name: StringName) -> Variant:
	var pool: Array = _markers.get(layer, [])
	if pool.is_empty():
		return null
	var material := (pool[0] as MeshInstance3D).material_override as ShaderMaterial
	return null if material == null else material.get_shader_parameter(name)


# The same question of a layer's SOLID cone (#1069), which is a second node on a second shader and
# so answers about different uniforms -- `cone_intensity` where the ribbon has `beam_intensity`.
func cone_parameter(layer: Layer, name: StringName) -> Variant:
	if not _cones.has(layer) or not is_instance_valid(_cones[layer]):
		return null
	var material := (_cones[layer] as MeshInstance3D).material_override as ShaderMaterial
	return null if material == null else material.get_shader_parameter(name)


# ...and the material itself, for the question a parameter cannot answer: WHICH cone a layer draws,
# the solid or the see-through one, and at what render priority.
func cone_material_of(layer: Layer) -> ShaderMaterial:
	if not _cones.has(layer) or not is_instance_valid(_cones[layer]):
		return null
	return (_cones[layer] as MeshInstance3D).material_override as ShaderMaterial


# A layer's cone geometry as it was actually emitted: one entry per triangle VERTEX, each
# {"point", "shade", "dist"}. Flat rather than grouped, because what a case asks of it is a
# property of the whole surface (every vertex carries a baked shade; the tip continues the shaft's
# measure), and grouping would invite a case to reach for "the third triangle", which is an
# ordering nothing promises.
func cone_vertices_of(layer: Layer) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not _cones.has(layer) or not is_instance_valid(_cones[layer]):
		return out
	var mesh := (_cones[layer] as MeshInstance3D).mesh as ImmediateMesh
	if mesh == null:
		return out
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var uv2: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
		for i in points.size():
			out.append({
				"point": points[i],
				"shade": 1.0 if i >= colors.size() else colors[i].r,
				"color": Color.WHITE if i >= colors.size() else colors[i],
				"dist": 0.0 if i >= uv2.size() else uv2[i].x,
			})
	return out


# ...and a cased layer's arrowhead CASING (#1109 round 2): its material, and its geometry in the
# cone_vertices_of shape. Null and empty on a layer that has never built one.
func hull_material_of(layer: Layer) -> ShaderMaterial:
	if not _cone_hulls.has(layer) or not is_instance_valid(_cone_hulls[layer]):
		return null
	return (_cone_hulls[layer] as MeshInstance3D).material_override as ShaderMaterial


func hull_vertices_of(layer: Layer) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not _cone_hulls.has(layer) or not is_instance_valid(_cone_hulls[layer]):
		return out
	var mesh := (_cone_hulls[layer] as MeshInstance3D).mesh as ImmediateMesh
	if mesh == null:
		return out
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		for i in points.size():
			out.append({"point": points[i],
				"color": Color.WHITE if i >= colors.size() else colors[i]})
	return out


# The AUTHORED colour, ignoring any runtime override — what a layer goes back TO. Distinct from
# layer_modulate() above, which answers what it is right NOW; a caller restoring a tint needs this
# one, or it would "restore" to whatever it last set.
func authored_color(layer: Layer) -> Color:
	var color: Color = LAYERS[layer]["color"]
	return color


func marker_count(layer: Layer) -> int:
	var pool: Array = _markers.get(layer, [])
	var visible_count := 0
	for marker: Node3D in pool:
		if marker.visible:
			visible_count += 1
	return visible_count


# --- Marker construction -----------------------------------------------------------

func _pool_for(layer: Layer) -> Array:
	if not _markers.has(layer):
		_markers[layer] = []
	return _markers[layer]


# A BRACKET marks a cell VOLUME and stays axis-aligned; a FILL is ground markup and rides the
# surface, tilt included (#281). The clearance itself is VERTICAL and not along the surface's own
# normal (#432) -- see _lift_of, where the direction turns out to be the whole question on a slope.
#
# The bracket's TOP FACE sits on the cell's surface and its depth reaches DOWN from there (#427
# slice 2 follow-up). It used to be cell_center, which was the same statement while a mirror cell
# was a CUBE -- slice 2 made a row half a level, left the bracket a level tall, and so hung it a
# QUARTER of a level high at both ends: proud of the block on top, short of the floor underneath.
# Dev, with screenshots: "it hovers a half height too high ... hovering above a block, and not going
# to the floor." The same law the brush ghost states, deliberately worded the same way, because the
# two are the only things in the stack that draw a volume rather than lie on one.
#
# No `heights` needed: cell.y is already the picked column's TOP row (battle3d's _tops), so the
# surface is right there.
func _marker_transform(spec: Dictionary, cell: Vector3i, heights: BoardHeights) -> Transform3D:
	# Both forms sit on the DRAWN surface, which the water basin drops below the rules height on a
	# flat water cell (#654). Zero everywhere else.
	var drop := BoardSpace.basin_drop(BoardSpace.flat(cell))
	if spec["kind"] == Kind.BRACKET:
		var centre := BoardSpace.cell_center(cell)
		centre.y = BoardSpace.surface_y(cell.y) - selector_half_height() - drop
		var basis := Basis.IDENTITY
		if spec.get("shrink", false):
			var share := 1.0 - 2.0 * SourceReach2D.REACH_BRACKET_INSET
			basis = basis.scaled(Vector3(share, 1.0, share))
		return Transform3D(basis, centre)
	var surface := BoardSpace.lie_on(cell, _corners_under(cell, heights))
	return Transform3D(surface.basis, surface.origin + Vector3.UP * (_lift_of(spec) - drop))


# The CORNERS a cell's markup lies on, since #427 slice 3 -- not a rise and a climb, because markup
# on a corner form has to follow a DIAGONAL downhill, which the cardinal pair could not describe.
func _corners_under(cell: Vector3i, heights: BoardHeights) -> Vector4i:
	return Vector4i.ZERO if heights == null else heights.corners_at(BoardSpace.flat(cell))


# Which mesh lies on these corners (#427 slice 4 follow-up). The shared flat quad for a PLANAR form,
# which is flat ground and every cardinal ramp -- so nearly every cell on nearly every board is
# untouched and pays one predicate.
#
# A corner form is not planar, and lie_on says so by handing back an identity basis: an affine
# transform maps a plane to a plane, so the fold cannot live in the transform and lives HERE, in four
# vertices at their true heights. That is the whole fix -- a tilted flat quad crossed the ground by a
# quarter of the climb at every corner, which is what the z-fighting on a corner tile's flat half was.
#
# THE MESH CALLS THE QUERY: vertex heights and the diagonal both come from Terrain.height_at_uv, the
# same function the cap meshes are cut by (slice 3's law). Two triangulations of one quad meet at all
# four corners and differ only INSIDE, so a markup quad that split the other way would sit up to a
# quarter of the climb off the ground it is drawn on -- and PlaneMesh's own split is fixed SW--NE,
# which is the wrong one whenever NE and SW differ.
func _surface_mesh(corners: Vector4i) -> Mesh:
	if _quad_mesh == null:
		_quad_mesh = PlaneMesh.new()
		_quad_mesh.size = Vector2.ONE * BoardSpace.CELL_SIZE
	if Terrain.is_planar_form(corners):
		return _quad_mesh
	# Keyed by the SHAPE, not the cell: a form is a mask plus a climb, so twelve non-cardinal masks
	# times two climbs is the whole cache, however big the board.
	var low := Terrain.low_of_corners(corners)
	var shape := corners - Vector4i(low, low, low, low)
	if _bent_meshes.has(shape):
		return _bent_meshes[shape]
	var mesh := _build_bent_mesh(shape)
	_bent_meshes[shape] = mesh
	return mesh


# The four corners in PlaneMesh's own frame: u east across the cell, v south down it, which is the
# frame Terrain.height_at_uv answers in. Measured off PlaneMesh rather than assumed, so a bent quad
# and a flat one carry the same art the same way up.
const QUAD_UVS: Array[Vector2] = [
	Vector2(0.0, 0.0),   # NW
	Vector2(1.0, 0.0),   # NE
	Vector2(1.0, 1.0),   # SE
	Vector2(0.0, 1.0)    # SW
]


func _build_bent_mesh(shape: Vector4i) -> ArrayMesh:
	var centre := Terrain.height_at_uv(shape, 0.5, 0.5)
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var normals := PackedVector3Array()
	for uv in QUAD_UVS:
		verts.append(Vector3(
			(uv.x - 0.5) * BoardSpace.CELL_SIZE,
			(Terrain.height_at_uv(shape, uv.x, uv.y) - centre) * BoardSpace.ROW_HEIGHT,
			(uv.y - 0.5) * BoardSpace.CELL_SIZE))
		uvs.append(uv)
		normals.append(Vector3.UP)   # unshaded markup: declared to match PlaneMesh, never lit
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = fold_index(shape)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


# The two triangles of a cell's quad over QUAD_UVS, shared with the ice (IceSurface). The diagonal joins
# the two EQUAL corners, exactly as height_at_uv splits -- so the drawn quad and the queried surface
# cannot disagree. Winding replicates PlaneMesh's for each case, which is what keeps the face pointing
# up; the vertex ORDER is the whole of it, since a bent quad is two triangles and the wrong pair would
# tent the wrong way.
static func fold_index(corners: Vector4i) -> PackedInt32Array:
	if corners.y == corners.w:
		return PackedInt32Array([2, 3, 1, 3, 0, 1])   # NE-SW split: (SE,SW,NE) + (SW,NW,NE)
	return PackedInt32Array([0, 1, 2, 0, 2, 3])       # NW-SE split: (NW,NE,SE) + (NW,SE,SW)


# Per-sort spacing keeps coplanar stacked fills apart; render_priority (set at
# construction) keeps the alpha blend order stable regardless.
#
# Applied STRAIGHT UP, never along the surface's normal (#432). What the lift buys is a shared
# PLANE -- every marker on a layer the same distance off the ground, which is what lets one
# ribbon run through several of them -- and BoardSpace.surface_height_at already meets exactly at
# shared edges, so a CONSTANT vertical offset stays continuous wherever the ground is. A normal
# lift does not: a ramp's leans, so it decomposed into half up and half DOWNHILL, sliding every
# marker out of its own cell by lift*sin(slope) and stepping the plane at every flat-to-ramp edge.
# The price is that a 45-degree slope's PERPENDICULAR clearance is cos(45) of the flat ground's
# -- fill_lift is the knob if a ramp ever speckles.
# A layer may name the sort its GEOMETRY hangs at separately from the one its material sorts by
# (slice 4). For a FILL the two are the same thing and always will be. For a LINE they never were:
# set_lines applies no lift at all and `sort` has only ever meant render priority there, so the
# focus outline -- which lies ON the ground rather than hanging at EYE_HEIGHT like an intent beam --
# would take its height from a priority chosen to clear the beams, a tenth of a cell off the terrain
# it outlines. Relational either way: it moves with fill_lift instead of becoming a second number.
func _lift_of(spec: Dictionary) -> float:
	return fill_lift + spec.get("lift_sort", spec["sort"]) * lift_step


# How far off its surface the gas's fog floor lies: a plane of the same stack, at GAS_FLOOR_SORT.
func gas_floor_lift() -> float:
	return fill_lift + GAS_FLOOR_SORT * lift_step


# How far off its surface this layer's markup sits. Public because a marker that has to MEET other
# markers rather than lie beside them -- the knockback drop pointer, which joins the flat arrows at
# a right angle -- has to land in the plane they were lifted INTO, not on the raw surface (#431).
# Since #432 that plane is the surface plus this, straight up, on a slope as much as on the flat.
func marker_lift(layer: Layer) -> float:
	return _lift_of(LAYERS[layer])


# Where a billboard hung over `base` actually draws -- its centre. Public so the Squad Up count can sit
# beside the crown without a second spelling of how high the crown hangs (#1070).
func billboard_point(base: Vector3) -> Vector3:
	return base + Vector3(0.0, billboard_lift, 0.0)


# A badge's POINTER (#1253): the see-through cone hung ON the badge, so the two draw as one. A layer's
# cones are one mesh at the layer's priority, which put every queued-attack arrow at 11 under every
# badge at 15 -- a far badge painted over a near arrow. Hung here, the pointer takes the sprite's own
# priority and depth test and sorts at the sprite's own point, a nudge UNDER it (the flat view draws a
# pointer before its badge too), so back-to-front keeps each pair together at every tier.
const POINTER_NODE := &"Pointer"
const POINTER_SORT_NUDGE := 0.001


func _apply_pointer(sprite: Sprite3D, pointer: Dictionary, spec: Dictionary) -> void:
	var node := pointer_of(sprite)
	if pointer.is_empty():
		if node != null:
			node.visible = false
		return
	if node == null:
		node = MeshInstance3D.new()
		node.name = POINTER_NODE
		node.mesh = ImmediateMesh.new()
		node.material_override = ShaderMaterial.new()
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.layers = WORLD_RENDER_LAYER
		node.sorting_use_aabb_center = false
		node.sorting_offset = -POINTER_SORT_NUDGE
		sprite.add_child(node)
	var material := node.material_override as ShaderMaterial
	var shader := load(REACH_CONE_ON_TOP_SHADER_PATH if sprite.no_depth_test else REACH_CONE_ALPHA_SHADER_PATH) as Shader
	if material.shader != shader:
		material.shader = shader
	material.render_priority = sprite.render_priority
	material.set_shader_parameter("beam_color", Color.WHITE)
	_style_cone(material, spec)
	var mesh := node.mesh as ImmediateMesh
	mesh.clear_surfaces()
	node.visible = add_beam_cone(mesh, pointer["base"] - sprite.position, pointer["tip"] - sprite.position,
			float(pointer["radius"]), 0.0, cone_shading, cone_facets, pointer.get("tint", Color.WHITE))


# The pointer hung on a badge, or null. Public so a case can ask about the pair.
static func pointer_of(badge: Node3D) -> MeshInstance3D:
	return badge.get_node_or_null(NodePath(POINTER_NODE)) as MeshInstance3D


# Every badge's pointer re-hung from the marker it rides on: cone shading and facets are baked into
# the mesh, so a knob turning either has to rebuild it as _rebuild_cones does a layer's.
func _reapply_pointers() -> void:
	for layer: Layer in _marker_data:
		if LAYERS[layer]["kind"] != Kind.BILLBOARD:
			continue
		var markers: Array = _marker_data[layer]
		var pool: Array = _pool_for(layer)
		for i in mini(markers.size(), pool.size()):
			_apply_pointer(pool[i] as Sprite3D, (markers[i] as Dictionary).get("pointer", {}), LAYERS[layer])


func _apply_marker(spec: Dictionary, node: Node3D, marker: Dictionary) -> void:
	var pos: Vector3 = marker["pos"]
	var texture: Texture2D = marker["texture"]
	var tint: Color = marker.get("modulate", Color.WHITE)
	if spec["kind"] == Kind.BILLBOARD:
		var sprite := node as Sprite3D
		# Four optional keys (#1247, #1253), each written back to its default when absent because the pool
		# is reused: `exact` hangs the sprite AT pos rather than billboard_lift over it, `pixel_size`
		# sizes it, `on_top` (a tier) lifts it over everything into the focus band, and `pointer` hangs
		# a cone on it ({base, tip, radius, tint}, in this node's space).
		sprite.position = pos if marker.get("exact", false) else billboard_point(pos)
		sprite.pixel_size = float(marker.get("pixel_size", billboard_pixel_size))
		var tier: int = marker.get("on_top", 0)
		sprite.no_depth_test = tier > 0
		sprite.render_priority = focus_priority(tier) if tier > 0 else int(spec["sort"])
		sprite.texture = texture
		sprite.modulate = tint
		_apply_pointer(sprite, marker.get("pointer", {}), spec)
		return
	# Orientation and art scale are ONE write: a basis carries scale, so assigning them separately
	# would have whichever came second wipe the other. Both are set unconditionally because the
	# marker nodes are POOLED — a quad that was on a ramp and is now on flat ground, or that had art
	# and now has none, would otherwise keep the tilt and the size of whatever it drew last.
	var quad := node as MeshInstance3D
	# Which surface this marker LIES on, if it lies on one at all (#427 slice 4 follow-up). Carried
	# ALONGSIDE the basis rather than instead of it: the knockback drop pointer supplies an
	# orientation of its own and STANDS in the world, so `basis` stays "how this is oriented" and
	# `corners` is "the ground it lies flat against" -- absent when there is none, which is flat.
	quad.mesh = _surface_mesh(marker.get("corners", Vector4i.ZERO))
	var tilt: Basis = marker.get("basis", Basis.IDENTITY)
	var art := Vector3.ONE
	if texture != null:
		var size: Vector2 = texture.get_size() / ART_PIXELS_PER_CELL
		art = Vector3(size.x, 1.0, size.y)
	# The layer lift goes straight UP whatever the marker lies on (#432; _lift_of holds the why).
	# Riding the marker's own basis.y instead leaned a ramp's markers downhill out of their cells.
	# A marker that already carries its lift says so with a ZERO lift_dir -- and those two are the
	# only values the key has, now that the direction is no longer a free choice: the knockback drop
	# pointer's ends are the neighbouring arrows' own DRAWN points, so lifting it again would double
	# the clearance and float it off the join it exists to make (#431).
	var lift_dir: Vector3 = marker.get("lift_dir", Vector3.UP)
	quad.transform = Transform3D(tilt * Basis.from_scale(art), pos + lift_dir * _lift_of(spec))
	if spec.get("path_style", false):
		match path_arrow_style:
			PathArrowStyle.RAISED:
				quad.position.y += path_arrow_height
			PathArrowStyle.LEANING:
				quad.transform = _leaned(quad.transform, marker.get("corners", Vector4i.ZERO))
	var material := quad.material_override as StandardMaterial3D
	material.albedo_texture = texture
	material.albedo_color = tint
	# The drop pointer's one render exception, off by default so every flat marker is unchanged:
	# it is double-sided, because it stands in the world rather than lying on a face and free
	# orbit reaches both of its sides (and its consistent band makes the basis left-handed on one
	# travel sign). Reset each time because the markers are pooled. It does NOT skip the depth
	# test: a marker that wins against every surface is an x-ray, visible through the platform
	# the camera panned behind (#431) -- what the pointer needed was to stop being coplanar with
	# a wall, which it now is by position rather than by opting out of depth.
	material.cull_mode = BaseMaterial3D.CULL_DISABLED if marker.get("double_sided", false) \
			else BaseMaterial3D.CULL_BACK
	_apply_atlas_uv(material, texture)


# A flat arrow tipped toward the camera (#227): turned about the camera's own level axis, never past
# squarely facing it (a ramp can already face it), then raised just enough that no corner dips below
# the tile it lies on. The ground is asked at each tipped corner
# (Terrain.height_at_uv), so a ramp or a corner cell clears by its own slope.
func _leaned(placed: Transform3D, corners: Vector4i) -> Transform3D:
	var looker := _looker()
	var right := Vector3(looker.x.x, 0.0, looker.x.z).normalized()
	var facing := placed.basis.y.slide(right).signed_angle_to(looker.z.slide(right), right)
	var tipped := Basis(right, clampf(facing, 0.0, deg_to_rad(path_arrow_lean))) * placed.basis
	var middle := Terrain.height_at_uv(corners, 0.5, 0.5)
	var folded := not Terrain.is_planar_form(corners)
	var rise := 0.0
	for uv in QUAD_UVS:
		var corner := Vector3(uv.x - 0.5, 0.0, uv.y - 0.5) * BoardSpace.CELL_SIZE
		if folded:   # a corner cell's quad carries its fold in the mesh, never in the basis
			corner.y = (Terrain.height_at_uv(corners, uv.x, uv.y) - middle) * BoardSpace.ROW_HEIGHT
		corner = tipped * corner
		var over := Vector2(corner.x, corner.z) / BoardSpace.CELL_SIZE + Vector2(0.5, 0.5)
		over = over.clamp(Vector2.ZERO, Vector2.ONE)
		var ground := (Terrain.height_at_uv(corners, over.x, over.y) - middle) * BoardSpace.ROW_HEIGHT
		rise = maxf(rise, ground - corner.y)
	return Transform3D(tipped, placed.origin + Vector3.UP * rise)


# Which way the camera looks from: its right is the axis a leaning arrow tips about, its back what the
# arrow tips toward. Level, south of the board, when nothing is looking.
func _looker() -> Basis:
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	return Basis.IDENTITY if camera == null else camera.global_basis


# Place the arrows already standing again, from their own entries: a style or slider moved, or the
# camera turned under a leaning one.
func _restyle_path_arrows() -> void:
	if not _marker_data.has(Layer.PATH_ARROWS):
		return
	_leaned_to = _looker()
	var markers: Array = _marker_data[Layer.PATH_ARROWS]
	var pool: Array = _pool_for(Layer.PATH_ARROWS)
	for i in mini(markers.size(), pool.size()):
		_apply_marker(LAYERS[Layer.PATH_ARROWS], pool[i] as Node3D, markers[i])


# Once a frame from the mirror, after the arrows are handed over. A leaning arrow is the one marker
# whose placement depends on the camera, so it is placed again only when the camera has turned.
func poll_path_arrows() -> void:
	if path_arrow_style == PathArrowStyle.LEANING and not _looker().is_equal_approx(_leaned_to):
		_restyle_path_arrows()


# A 3D material samples the WHOLE image behind an AtlasTexture -- a region is a 2D-only notion --
# so a cut from a multi-tile sheet arrives as the entire sheet squeezed into one cell (#316). The
# region is re-expressed as UVs here. The RESET on the plain-texture path is the load-bearing
# half: the marker nodes are pooled, so a quad that drew a cut would keep those UVs over its next
# art. Sprite3D is not affected -- it reads the region itself -- so BILLBOARD needs none of this.
func _apply_atlas_uv(material: StandardMaterial3D, texture: Texture2D) -> void:
	var cut := texture as AtlasTexture
	var sheet := Vector2.ZERO
	if cut != null and cut.atlas != null:
		sheet = cut.atlas.get_size()
	if sheet.x <= 0.0 or sheet.y <= 0.0:
		material.uv1_scale = Vector3.ONE
		material.uv1_offset = Vector3.ZERO
		return
	var region: Rect2 = cut.region
	material.uv1_scale = Vector3(region.size.x / sheet.x, region.size.y / sheet.y, 1.0)
	material.uv1_offset = Vector3(region.position.x / sheet.x, region.position.y / sheet.y, 0.0)


func _make_marker(layer: Layer) -> Node3D:
	var spec: Dictionary = LAYERS[layer]
	match spec["kind"] as Kind:
		Kind.BRACKET:
			# The runtime colour, not the authored one: a bracket built AFTER a set_layer_modulate
			# (the pool grows on demand) would otherwise come back gold on a red layer.
			return _make_bracket(layer_modulate(layer))
		Kind.BILLBOARD:
			return _make_billboard(spec)
		Kind.LINE:
			return _make_line(spec)
		Kind.SPRITE:
			return _make_quad(spec, null, Color.WHITE)
		_:
			return _make_quad(spec, _texture_for(spec), layer_modulate(layer))


# The one fill/sprite recipe: an unshaded alpha quad lying on the cell's top face —
# markup, never terrain (the dev's unshaded ruling; a Decal's albedo modulates the
# lit surface, which is why 4c retired decals).
func _make_quad(spec: Dictionary, texture: Texture2D, color: Color) -> MeshInstance3D:
	if _quad_mesh == null:
		_quad_mesh = PlaneMesh.new()
		_quad_mesh.size = Vector2.ONE * BoardSpace.CELL_SIZE
	var instance := MeshInstance3D.new()
	instance.mesh = _quad_mesh
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.albedo_texture = texture
	material.albedo_color = color
	material.render_priority = spec["sort"]
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.layers = WORLD_RENDER_LAYER
	add_child(instance)
	return instance


# The sight beam: an ImmediateMesh ribbon, rebuilt by set_line and widened toward the camera by
# sight_beam.gdshader. This WAS a 1-px engine line strip, and the note here said the upgrade would
# be "a camera-facing ribbon built here, with nothing upstream changing" -- #506 is that upgrade,
# and the prediction held: only this function and set_line changed.
#
# extra_cull_margin exists because the mesh's AABB is computed from the CENTRELINE while the shader
# draws outside it. Without the margin a beam whose centreline leaves the frustum pops out while
# its visible width is still on screen. The value is generous next to any sane beam width -- this
# is one small mesh, so there is nothing to save by trimming it.
func _make_line(spec: Dictionary) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = ImmediateMesh.new()
	var material := ShaderMaterial.new()
	material.shader = load(SIGHT_BEAM_SHADER_PATH) as Shader
	material.render_priority = spec["sort"]
	instance.material_override = material
	instance.extra_cull_margin = 1.0
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.layers = WORLD_RENDER_LAYER
	add_child(instance)
	_style_beam(material, spec)
	return instance


# The SOLID cone's node (#1069), built lazily beside the ribbon's on the first mark that carries
# one. Deliberately NOT in the layer's `_markers` pool: everything that walks a pool -- set_cells,
# set_markers, the visibility sweep, _apply_beam_params -- would have to learn that one entry is a
# different shader with different uniforms, and a pool with two kinds of node in it is exactly the
# sort of thing the next reader gets wrong.
#
# No render_priority on the SOLID cone: its shader writes no ALPHA, so it is opaque geometry that
# depth-tests against the world like any object, which is the whole point of the second shader. The
# SEE-THROUGH one blends, so it takes its layer's sort exactly as the layer's ribbons do.
func _cone_for(layer: Layer) -> MeshInstance3D:
	if _cones.has(layer) and is_instance_valid(_cones[layer]):
		return _cones[layer]
	var instance := MeshInstance3D.new()
	instance.mesh = ImmediateMesh.new()
	var material := ShaderMaterial.new()
	if LAYERS[layer].get("cone_alpha", false):
		material.shader = load(REACH_CONE_ALPHA_SHADER_PATH) as Shader
		material.render_priority = LAYERS[layer]["sort"]
	else:
		material.shader = load(REACH_CONE_SHADER_PATH) as Shader
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.layers = WORLD_RENDER_LAYER
	add_child(instance)
	_style_cone(material, LAYERS[layer])
	_cones[layer] = instance
	return instance


# The cone's CASING node (#1109 round 2), built lazily beside it on a cased layer. One render priority
# UNDER its layer: it writes no depth, so at the cone's own priority the two would sort by distance and
# the hull's far side could draw over the arrowhead it outlines.
func _hull_for(layer: Layer) -> MeshInstance3D:
	if _cone_hulls.has(layer) and is_instance_valid(_cone_hulls[layer]):
		return _cone_hulls[layer]
	var instance := MeshInstance3D.new()
	instance.mesh = ImmediateMesh.new()
	var material := ShaderMaterial.new()
	material.shader = load(REACH_CONE_CASING_SHADER_PATH) as Shader
	material.render_priority = int(LAYERS[layer]["sort"]) - 1
	material.set_shader_parameter("casing_color", SquadLines2D.CASING_COLOR)
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.layers = WORLD_RENDER_LAYER
	add_child(instance)
	_cone_hulls[layer] = instance
	return instance



func _make_billboard(spec: Dictionary) -> Sprite3D:
	var sprite := Sprite3D.new()
	# An ICON faces the camera outright ("face": "camera", #1247): FIXED_Y keeps a figure upright and
	# so squashes a disc into an ellipse at the board's pitch.
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED if spec.get("face", "") == "camera" \
			else BaseMaterial3D.BILLBOARD_FIXED_Y
	sprite.pixel_size = billboard_pixel_size
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.shaded = false
	sprite.render_priority = spec["sort"]
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sprite.layers = WORLD_RENDER_LAYER
	add_child(sprite)
	return sprite


func _make_bracket(color: Color) -> MeshInstance3D:
	if _bracket_mesh == null:
		_bracket_mesh = _build_bracket_mesh()
	var instance := MeshInstance3D.new()
	instance.mesh = _bracket_mesh
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = color
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.layers = WORLD_RENDER_LAYER
	add_child(instance)
	return instance


# How many ROWS of column the selector encloses -- the enum in the units the geometry works in.
func selector_depth_rows() -> int:
	return 1 if selector_depth == SelectorDepth.HALF else Terrain.UNITS_PER_LEVEL


# Half the COLUMN the selector marks -- the volume ITSELF, before bracket_scale swells the drawn box
# around it. The scale belongs to the mesh and not to the placement, exactly as on X and Z where the
# cell's own half is 0.5 * CELL_SIZE and only the mesh multiplies it: fold it in here and the box
# grows downward only, so it sits (scale - 1) * half a row low. Caught by
# test_the_selector_encloses_the_whole_block, which measures the CENTRE for this reason.
func selector_half_height() -> float:
	return 0.5 * float(selector_depth_rows()) * BoardSpace.ROW_HEIGHT


# Turning the knob has to move what is ALREADY on screen -- see the export's own note. Both halves
# are needed and neither implies the other: the box is a different HEIGHT (a new mesh) and it hangs
# from a different POINT (a new transform), and a pool that never repaints would show whichever half
# was forgotten.
func _set_selector_depth(value: SelectorDepth) -> void:
	selector_depth = value
	_reshape_brackets()
	for layer: Layer in _markers:
		if LAYERS[layer]["kind"] != Kind.BRACKET:
			continue
		var cells: Array = _cells.get(layer, [])
		var pool: Array = _markers[layer]
		for i in mini(pool.size(), cells.size()):
			var bracket := pool[i] as MeshInstance3D
			if bracket != null:
				var cell: Vector3i = cells[i]
				bracket.transform = _marker_transform(LAYERS[layer], cell, null)


# A fresh bracket mesh handed to every bracket already standing: its shape is baked into the one
# shared mesh, so a knob that changes it has to replace that mesh or nothing on screen moves. With
# nothing standing it only drops the cache, and the next bracket builds at the new shape.
func _reshape_brackets() -> void:
	_bracket_mesh = null
	for layer: Layer in _markers:
		if LAYERS[layer]["kind"] != Kind.BRACKET:
			continue
		if _bracket_mesh == null:
			_bracket_mesh = _build_bracket_mesh()
		for bracket in _markers[layer]:
			if bracket is MeshInstance3D:
				(bracket as MeshInstance3D).mesh = _bracket_mesh


# Three short arms per corner, eight corners: the voxel's corners, nothing else. NOT a cube since
# #427 slice 2 -- X and Z span a CELL, Y spans however many ROWS the selector is set to, because a
# mirror row is half a level and a cube would enclose the wrong volume.
func _build_bracket_mesh() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := Vector3(0.5 * BoardSpace.CELL_SIZE, selector_half_height(),
			0.5 * BoardSpace.CELL_SIZE) * bracket_scale
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var corner := Vector3(sx, sy, sz) * half
				_add_arm(st, corner, Vector3(-sx, 0, 0))
				_add_arm(st, corner, Vector3(0, -sy, 0))
				_add_arm(st, corner, Vector3(0, 0, -sz))
	st.commit(mesh)
	return mesh


func _add_arm(st: SurfaceTool, corner: Vector3, inward: Vector3) -> void:
	var arm_end := corner + inward * bracket_arm
	var lo := Vector3(minf(corner.x, arm_end.x), minf(corner.y, arm_end.y), minf(corner.z, arm_end.z))
	var hi := Vector3(maxf(corner.x, arm_end.x), maxf(corner.y, arm_end.y), maxf(corner.z, arm_end.z))
	var pad := Vector3.ONE * (bracket_thickness * 0.5)
	pad -= inward.abs() * (bracket_thickness * 0.5)  # no padding along the arm's own axis
	lo -= pad
	hi += pad
	_add_box(st, lo, hi)


func _add_box(st: SurfaceTool, lo: Vector3, hi: Vector3) -> void:
	var corners := [
		Vector3(lo.x, lo.y, lo.z), Vector3(hi.x, lo.y, lo.z),
		Vector3(hi.x, lo.y, hi.z), Vector3(lo.x, lo.y, hi.z),
		Vector3(lo.x, hi.y, lo.z), Vector3(hi.x, hi.y, lo.z),
		Vector3(hi.x, hi.y, hi.z), Vector3(lo.x, hi.y, hi.z),
	]
	var faces := [
		[4, 5, 6, 7, Vector3.UP], [3, 2, 1, 0, Vector3.DOWN],
		[7, 6, 2, 3, Vector3.BACK], [5, 4, 0, 1, Vector3.FORWARD],
		[6, 5, 1, 2, Vector3.RIGHT], [4, 7, 3, 0, Vector3.LEFT],
	]
	for face: Array in faces:
		var normal: Vector3 = face[4]
		for index in [0, 1, 2, 0, 2, 3]:
			st.set_normal(normal)
			st.set_uv(Vector2.ZERO)
			st.add_vertex(corners[face[index]])
