extends Resource
class_name GasLook

# How one gas looks (#508), in every mix the Experiments page can switch between: the volume's
# medium (what the march draws) and the pixel art (the puffs, their motion and the fog floor). One
# file per Gas.Kind under Resources/GasLooks/, named for the kind, so a look is found where the kind
# is spelled. Tuned in the inspector for now.
#
# Dumb data. GasMirror packs the volume half for the GPU and GasPuffArt draws the pixel half.

const FOLDER := "res://Resources/GasLooks/"

enum PuffShape { CUMULUS, PLUME, MOUND, STRATUS, STORM, CURL }
enum FloorPattern { DOTS, HATCH, BUBBLES, FLAKES, ZIGZAG, WAVES }
enum Extra { WISP, SOOT, BUBBLE, SNOW, ARC, CURL, HEAT }

@export_group("Volume")
@export var albedo := Color(0.96, 0.97, 1.0)
@export var extinction := 5.0             # how thick a unit of it is
@export var base_height := 0.2            # world units the thinnest gas stands
@export var column_height := 1.8          # extra height at full amount
@export var top_softness := 0.75          # how much of the column fades out up top
@export var shape_scale := 0.32           # billow noise frequency
@export var stretch := 0.65               # < 1 plumes, > 1 flat sheets
@export var erosion := 0.7                # how ragged the billow edges are
@export var rise_speed := 0.35            # world units a second the billows climb (negative sinks)
@export var coverage_boost := 1.4         # how much of the column the billows fill
@export var pool_height := 0.12           # the crisp layer on the cells, world units deep
@export var pool_density := 0.35
@export var wind_share := 0.04           # the share of the board's wind (#1286) the billows drift with
@export var emission := Color(0, 0, 0)    # a gas's own glow
@export var flash := 0.0                  # 1 = lightning strikes inside it

@export_group("Tile film")
@export var film_color := Color(1, 1, 1)
@export var film := 0.0                   # its opacity when thick; 0 = no film
@export var film_thin := 0.4              # the share of that a thin cloud shows
@export var film_marks := 0.4             # the opacity of its floor_pattern, faint inside the film
@export var film_edge := 0.5              # the opacity of the line round the patch
@export var film_edge_width := 1          # that line, in art pixels

@export_group("Shimmer")
@export var shimmer := 0.0                # world units thick gas bends what is seen through it; 0 = none
@export var shimmer_thin := 0.4           # the share of that a thin cloud bends
@export var shimmer_scale := 0.85         # ripples a world unit
@export var shimmer_speed := 0.8          # world units a second the ripples climb

@export_group("Heat curls")
@export var curls := 1                    # curls a cell shows for each level
@export var curl_height := 22.0           # art pixels
@export var curl_bend := 2.5              # art pixels a curl sways to each side
@export var curl_speed := 0.45            # how many times a second one rises and fades

@export_group("Strikes")
@export var flash_thin := 1.0             # the share of a strike's glow a thin cell's film shows
@export var arcs := 1                     # ground arcs a strike throws for each level
@export var motes := 0                    # sparks that jump off each arc
@export var motes_idle := 0.0             # the share of those that wink between strikes

@export_group("Pixel art")
@export var palette_light := Color(1, 1, 1)
@export var palette_mid := Color(0.88, 0.91, 0.97)
@export var palette_dark := Color(0.74, 0.79, 0.90)
@export var palette_ink := Color(0.58, 0.64, 0.78)
@export var puff_shape := PuffShape.CUMULUS
@export var floor_pattern := FloorPattern.DOTS
@export var extra := Extra.WISP
@export var puffs := true                 # false = no pixel cloud: its film and extras say where it is
@export var soft := false                 # no outline, a dithered fringe instead (dark gases)
@export var boil_seconds := 0.8           # how often a puff swaps to its next drawing
@export var bob := Vector2(1.2, 1.6)      # art pixels of bob, and its rate
@export var sway := 0.0                   # art pixels of side-to-side drift


# The Look rows on the Air & gas page, for a gas drawn as a film. "extra" names the one extra a row is about,
# and the row shows only on a look that wears it (row_shows), so no slider moves nothing.
const ROWS: Array[Dictionary] = [
	{"group": "Look: tiles", "prop": "film_color", "label": "Film colour",
		"tip": "The colour laid on every tile this gas is on, and of the line round them."},
	{"group": "Look: tiles", "prop": "film", "label": "Film when thick", "min": 0.0, "max": 1.0, "step": 0.01,
		"tip": "How opaque the film is where the gas is thick. Zero draws no film."},
	{"group": "Look: tiles", "prop": "film_thin", "label": "Film: thin's share", "min": 0.0, "max": 1.0, "step": 0.01,
		"tip": "How much of that a thin tile shows; medium sits halfway. Lower sets thin and thick further apart."},
	{"group": "Look: tiles", "prop": "film_marks", "label": "Film marks", "min": 0.0, "max": 1.0, "step": 0.01,
		"tip": "How strong the gas's own marks are inside the film: waves for heat haze, zigzags for ozone. They keep it from reading as a move or attack range. Zero leaves a plain film."},
	{"group": "Look: tiles", "prop": "film_edge", "label": "Edge line", "min": 0.0, "max": 1.0, "step": 0.01,
		"tip": "How strong the line round the outside of the patch is. It never draws between two tiles of the same gas."},
	{"group": "Look: tiles", "prop": "film_edge_width", "label": "Edge line width", "min": 0, "max": 4, "step": 1,
		"tip": "How wide that line is, in art pixels."},
	{"group": "Look: shimmer", "prop": "shimmer", "label": "Ripple when thick", "min": 0.0, "max": 0.3, "step": 0.005,
		"tip": "How far thick gas bends what is seen through it, in tiles. Zero bends nothing and costs nothing."},
	{"group": "Look: shimmer", "prop": "shimmer_thin", "label": "Ripple: thin's share", "min": 0.0, "max": 1.0, "step": 0.01,
		"tip": "How much of that a thin tile bends."},
	{"group": "Look: shimmer", "prop": "shimmer_scale", "label": "Ripples per tile", "min": 0.1, "max": 3.0, "step": 0.05,
		"tip": "How fine the ripples are: higher packs more into a tile."},
	{"group": "Look: shimmer", "prop": "shimmer_speed", "label": "Ripple climb", "min": 0.0, "max": 3.0, "step": 0.05,
		"tip": "How fast the ripples climb, in tiles a second."},
	{"group": "Look: curls", "prop": "palette_light", "label": "Curl colour", "extra": Extra.HEAT,
		"tip": "The curl itself. The gas's pattern under held Alt uses it too."},
	{"group": "Look: curls", "prop": "palette_ink", "label": "Curl shadow", "extra": Extra.HEAT,
		"tip": "The darker pixel down the curl's right side. The marks inside the film use it too, and so does held Alt's pattern."},
	{"group": "Look: curls", "prop": "curls", "label": "Curls per level", "min": 0, "max": 3, "step": 1, "extra": Extra.HEAT,
		"tip": "How many wisps of hot air rise from a tile for each level of the gas."},
	{"group": "Look: curls", "prop": "curl_height", "label": "Curl height", "min": 4.0, "max": 32.0, "step": 1.0, "extra": Extra.HEAT,
		"tip": "How tall a curl stands, in art pixels. A tile is 32 wide."},
	{"group": "Look: curls", "prop": "curl_bend", "label": "Curl sway", "min": 0.0, "max": 8.0, "step": 0.25, "extra": Extra.HEAT,
		"tip": "How far a curl bows to each side, in art pixels."},
	{"group": "Look: curls", "prop": "curl_speed", "label": "Curl speed", "min": 0.05, "max": 2.0, "step": 0.05, "extra": Extra.HEAT,
		"tip": "How many times a second a curl rises and fades."},
	{"group": "Look: strikes", "prop": "palette_light", "label": "Arc colour", "extra": Extra.ARC,
		"tip": "The hot core of an arc and of a mote. The marks inside the film use it too, and so does held Alt's pattern."},
	{"group": "Look: strikes", "prop": "palette_dark", "label": "Arc rim", "extra": Extra.ARC,
		"tip": "The dimmer pixels round an arc. The gas's pattern under held Alt uses it too."},
	{"group": "Look: strikes", "prop": "palette_mid", "label": "Mote colour", "extra": Extra.ARC,
		"tip": "The arms of a mote. The gas's pattern under held Alt uses it too."},
	{"group": "Look: strikes", "prop": "flash", "label": "Strike glow", "min": 0.05, "max": 3.0, "step": 0.05, "extra": Extra.ARC,
		"tip": "How brightly a strike lights the film. When each strike falls is not a knob."},
	{"group": "Look: strikes", "prop": "flash_thin", "label": "Strike glow: thin's share", "min": 0.0, "max": 1.0, "step": 0.01, "extra": Extra.ARC,
		"tip": "How much of that glow a thin tile shows."},
	{"group": "Look: strikes", "prop": "arcs", "label": "Arcs per level", "min": 0, "max": 3, "step": 1, "extra": Extra.ARC,
		"tip": "How many small arcs jump along the ground at a strike, for each level of the gas."},
	{"group": "Look: strikes", "prop": "motes", "label": "Motes per arc", "min": 0, "max": 10, "step": 1, "extra": Extra.ARC,
		"tip": "How many sparks jump off each arc."},
	{"group": "Look: strikes", "prop": "motes_idle", "label": "Motes between strikes", "min": 0.0, "max": 1.0, "step": 0.01, "extra": Extra.ARC,
		"tip": "The share of those sparks that also wink on their own between strikes. High, and it starts to look like snow."},
]


static var _looks_by_kind: Dictionary = {}


static func for_kind(kind: Gas.Kind) -> GasLook:
	if not _looks_by_kind.has(kind):
		var path := FOLDER + Gas.name_of(kind) + ".tres"
		var look := load(path) as GasLook if ResourceLoader.exists(path) else null
		if look == null:
			push_error("GasLook: no look at %s" % path)
			look = GasLook.new()
		_looks_by_kind[kind] = look
	return _looks_by_kind[kind]


func palette() -> Array[Color]:
	return [palette_light, palette_mid, palette_dark, palette_ink]


# Whether the volume draws it at all: a gas that is only a film on its tiles asks for no march.
func has_cloud() -> bool:
	return extinction > 0.0


func row_shows(row: Dictionary) -> bool:
	return not puffs and (not row.has("extra") or row["extra"] == extra)
