extends Object
class_name Weather

# The weather's vocabulary (#1260): which weathers exist. A board names one (ScenarioData.weather),
# what it DOES is its WeatherRules file and how it LOOKS is its WeatherLook file, one of each per
# kind and named for it -- Gas's split, for Gas's reason. A kind with no rules file does nothing: the
# sands and ashes (#1302) are looks only. The rains soak and move the air; the snows (#1269), the fogs
# (#1285) and the auroras (#1298) only move the air (#1324, WeatherRules.air).
#
# A kind's int is what a save holds, so Kind is APPEND-ONLY: rename a member freely, never reorder
# or delete one. CLEAR is the default and does nothing.

enum Kind { CLEAR, LIGHT_RAIN, RAIN, HEAVY_RAIN, THUNDERSTORM, LIGHT_SNOW, SNOW, BLIZZARD, MIST, FOG, THICK_FOG,
		FAINT_AURORA, AURORA, AETHERIC_STORM, DUST, SANDSTORM, DUST_WALL, LIGHT_ASHFALL, ASHFALL, ASH_STORM }

# How strong each kind is, 1 to 3, as its symbol's marks show it (#1690). CLEAR has none.
const STRENGTH: Dictionary[Kind, int] = {
	Kind.LIGHT_RAIN: 1, Kind.RAIN: 2, Kind.HEAVY_RAIN: 3, Kind.THUNDERSTORM: 3,
	Kind.LIGHT_SNOW: 1, Kind.SNOW: 2, Kind.BLIZZARD: 3,
	Kind.MIST: 1, Kind.FOG: 2, Kind.THICK_FOG: 3,
	Kind.FAINT_AURORA: 1, Kind.AURORA: 2, Kind.AETHERIC_STORM: 3,
	Kind.DUST: 1, Kind.SANDSTORM: 2, Kind.DUST_WALL: 3,
	Kind.LIGHT_ASHFALL: 1, Kind.ASHFALL: 2, Kind.ASH_STORM: 3,
}


static func name_of(kind: Kind) -> String:
	return Kind.keys()[kind]


# What the PLAYER calls this weather ("Heavy Rain") -- Gas.display_name's rule.
static func display_name(kind: Kind) -> String:
	return name_of(kind).capitalize()
