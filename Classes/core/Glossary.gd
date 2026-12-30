extends Object
class_name Glossary

# The game's term registry (#135): what every player-facing term MEANS, at two lengths — `short`
# is the one-line hover tooltip, `long_text` the glossary-page body. One entry carries both, so
# the tooltips and the Glossary screen can never drift apart. Read by GlossaryScreen (the page),
# MainActionMenu (menu-row hover text via ACTION_DATA "term" keys), info_panel (stat rows) and
# StateIcons (state hovers) and TileReadout (the tile hover card and the Inspect dock's tile mode),
# and PreMissionScreen and MissionStatusPanel (the air's reading, before and during the battle),
# and PreMissionCard (its Deploy toggle).
#
# Two content rules, both Law #4:
#   - Numbers are INTERPOLATED from the constants that rule them (DOWNED_TURNS, COVER_DEF, ...),
#     never retyped — tuning a value re-words the glossary for free.
#   - Elemental/terrain INTERACTIONS are composed from the authored reaction .tres data
#     (reaction_lines/terrain_reaction_lines), never hand-written — the page cannot claim what
#     the resolver doesn't do. Transmutation recipe→identity content is deliberately absent:
#     that is #75's discovery layer.
#
# THIS REGISTRY HOLDS TERMS, NOT BINDINGS. It carried a CONTROLS category from #182 until #691
# moved it to Settings -> Controls, projected from Classes/core/Controls.gd. That category was a
# THIRD hand-maintained copy beside the Input Map and the hardcoded keycode checks, and it had
# already drifted -- its 3D camera row claimed Q/E orbit and middle-drag orbits, when Q/E snap to
# detents and it is right-drag. A key belongs to the binding registry; what a WORD means belongs
# here.

enum Term {
	# Squads
	SQUAD, LEADER, COHESION, SQUAD_SIZE,
	# Stats (one per Stats.Stat, plus the derived readout rows)
	MHP, STR, LDR, DEX, PER, CON, COH, BLD, MOV, WEIGHT, DEF, DAMAGE_KIND,
	# Actions (one per MainActionMenu.ACTION_DATA row, one per MainActionMenu.CATEGORIES row --
	# a radial category is a row the player hovers and so owes a readout like any other (#467) --
	# plus ATTACK_TARGETING, the channel axis)
	EXECUTE_ORDERS, MOVE, GROUP_MOVE, ATTACK, ATTACK_TARGETING, TRANSMUTATION,
	GUARD, OVERWATCH, RESCUE, CAPTURE, SQUAD_UP, JOIN_SQUAD, LEAVE_SQUAD, DISBAND_SQUAD, WAIT, HOLD,
	CANCEL_ACTIONS, INSPECT, END_TURN,
	ACTION, RUNE, SQUAD_ACTIONS, DEPLOY, UNDEPLOY, REPOSITION, PLACEMENT,
	# Elemental -- affinity then aura, in the order a reader needs them: which elements you can touch
	# at all, then how hard you hit with one (#930 put both on screen for the first time).
	ELEMENTS, AFFINITY, AURA, WET, CHILLED, SMOKED,
	STONE_ARMOR, AQUA_RING, WIND_WALKER, ROOTED, STAGGERED, REACTIONS, ATMOSPHERE, SOURCE, EMPOWERED,
	# Terrain
	TERRAIN_KINDS, WATER_TILE, SHALLOW_WATER, BURNING, SCORCHED, FROZEN, COVER, QUICKLIME, BRICK,
	THUNDERSTONE, GYPSUM, QUICKSILVER, HELD, QUICKENED,
	# Lifecycle
	DOWNED, DROWNING, WOUNDED, CRISIS, MAIM, PROSTHETIC,
	# Missions (one per player-facing ZoneManager.Kind, #1105, then the VIP the pre-mission screen
	# marks, #1456)
	CAPTURE_ZONE, EXTRACTION_ZONE, DEPLOYMENT_ZONE, DEFEND_ZONE, VIP,
}

enum Category { SQUADS, STATS, ACTIONS, ELEMENTAL, TERRAIN, LIFECYCLE, MISSIONS }

# Player-facing category names, in page order.
const CATEGORY_NAMES: Dictionary[Category, String] = {
	Category.SQUADS: "Squads",
	Category.STATS: "Stats",
	Category.ACTIONS: "Actions",
	Category.ELEMENTAL: "Elemental",
	Category.TERRAIN: "Terrain",
	Category.LIFECYCLE: "Lifecycle",
	Category.MISSIONS: "Missions",
}

# Built lazily rather than declared const so entry text can interpolate the constants that rule
# each mechanic — a const table can't call `%` on another class's consts.
static var _entries: Dictionary = {}

static func _table() -> Dictionary:
	if _entries.is_empty():
		_entries = _build_entries()
	return _entries


# Drops the built text, so the next read interpolates the live values. A runtime writer of a value
# an entry quotes calls this (the limb-loss knobs, #1373), the catalogs' refresh() shape.
static func refresh() -> void:
	_entries = {}

static func title(term: Term) -> String:
	return _table()[term]["title"]

static func short(term: Term) -> String:
	return _table()[term]["short"]

static func long_text(term: Term) -> String:
	return _table()[term]["long"]

static func category_of(term: Term) -> Category:
	return _table()[term]["category"]

# Terms of one category, in Term declaration order (the table is built in enum order).
static func terms_in(category: Category) -> Array[Term]:
	var result: Array[Term] = []
	for term: Term in _table():
		if category_of(term) == category:
			result.append(term)
	return result

# --- Bridges from the game's own vocabularies -----------------------------------------------
# Declared maps, walked by tests/law/test_glossary_coverage.gd — a new stat or state cannot
# ship without a glossary entry, because the bridge below stops compiling or the law test reds.

static func term_for_stat(stat: Stats.Stat) -> Term:
	const MAP: Dictionary[Stats.Stat, Term] = {
		Stats.Stat.MHP: Term.MHP, Stats.Stat.STR: Term.STR, Stats.Stat.LDR: Term.LDR,
		Stats.Stat.DEX: Term.DEX, Stats.Stat.PER: Term.PER,
		Stats.Stat.CON: Term.CON, Stats.Stat.COH: Term.COH, Stats.Stat.BLD: Term.BLD,
	}
	# Stats.RETIRED have no row, and test_glossary_coverage skips exactly those (#1174).
	return MAP[stat]

static func term_for_tile_state(state: Terrain.TileState) -> Term:
	const MAP: Dictionary[Terrain.TileState, Term] = {
		Terrain.TileState.BURNING: Term.BURNING, Terrain.TileState.SCORCHED: Term.SCORCHED,
		Terrain.TileState.FROZEN: Term.FROZEN, Terrain.TileState.COVER: Term.COVER,
		Terrain.TileState.QUICKLIME: Term.QUICKLIME, Terrain.TileState.BRICK: Term.BRICK,
		Terrain.TileState.THUNDERSTONE: Term.THUNDERSTONE, Terrain.TileState.GYPSUM: Term.GYPSUM,
		Terrain.TileState.QUICKSILVER: Term.QUICKSILVER,
	}
	# Deliberately a bare lookup and not a get() with a fallback: test_glossary_coverage walks
	# every live TileState through here, so a member with no row is a red suite rather than a
	# silent wrong word. Terrain.RETIRED_STATES are the ones it skips, and they never reach a
	# reader -- TerrainStateManager.load_state_dict drops them at the door.
	return MAP[state]

# Pace.Kind.NORMAL has no row (nothing to say), and test_glossary_coverage skips exactly it.
static func term_for_pace(kind: Pace.Kind) -> Term:
	const MAP: Dictionary[Pace.Kind, Term] = {Pace.Kind.HELD: Term.HELD, Pace.Kind.QUICK: Term.QUICKENED}
	return MAP[kind]

# ZoneManager.AUTHORING_KINDS have no row, and test_glossary_coverage skips exactly those.
static func term_for_zone_kind(kind: ZoneManager.Kind) -> Term:
	const MAP: Dictionary[ZoneManager.Kind, Term] = {
		ZoneManager.Kind.CAPTURE: Term.CAPTURE_ZONE,
		ZoneManager.Kind.EXTRACTION: Term.EXTRACTION_ZONE,
		ZoneManager.Kind.DEPLOYMENT: Term.DEPLOYMENT_ZONE,
		ZoneManager.Kind.DEFEND: Term.DEFEND_ZONE,
	}
	return MAP[kind]

static func term_for_element_state(state: Elemental.State) -> Term:
	const MAP: Dictionary[Elemental.State, Term] = {
		Elemental.State.WET: Term.WET,
		Elemental.State.CHILLED: Term.CHILLED,
		Elemental.State.SMOKED: Term.SMOKED,
		Elemental.State.STONE_ARMOR: Term.STONE_ARMOR,
		Elemental.State.AQUA_RING: Term.AQUA_RING,
		Elemental.State.WIND_WALKER: Term.WIND_WALKER,
		Elemental.State.ROOTED: Term.ROOTED,
		Elemental.State.STAGGERED: Term.STAGGERED,
	}
	return MAP[state]

# --- Composed interaction lists ---------------------------------------------------------------
# One line per authored reaction, read off the live catalogs so a .tres retune re-words the
# glossary for free. The count therefore always equals the catalog's — pinned by the law test.

static func reaction_lines() -> Array[String]:
	var lines: Array[String] = []
	for reaction in ReactionCatalog.get_all():
		lines.append(reaction_line(reaction))
	return lines

static func terrain_reaction_lines() -> Array[String]:
	var lines: Array[String] = []
	for reaction in TerrainReactionCatalog.get_all():
		lines.append(_terrain_reaction_line(reaction))
	return lines

# Public since #685: a queue row hovering a fired reaction explains the combo in the same composed
# words the glossary page uses, rather than growing a second phrasing of one catalog entry.
static func reaction_line(r: ElementalReaction) -> String:
	var trigger: String = Elemental.trigger_names(r.incoming_element, r.also_triggered_by)
	if r.required_state != Elemental.State.NONE:
		trigger += " vs a %s target" % Elemental.state_display_name(r.required_state)
	else:
		trigger += " on any target"
	var effects: Array[String] = []
	if r.damage_mult != 1.0:
		effects.append("x%s damage" % String.num(r.damage_mult))
	if r.damage_bonus != 0:
		effects.append("%+d damage" % r.damage_bonus)
	for state: Elemental.State in r.add_states:
		effects.append("applies %s" % Elemental.state_display_name(state))
	for state: Elemental.State in r.remove_states:
		effects.append("clears %s" % Elemental.state_display_name(state))
	if not Gas.released(r.gases).is_empty():
		effects.append(_releases(r.gases))
	return _assemble_line(trigger, effects, r.popup)

static func _terrain_reaction_line(r: TerrainReaction) -> String:
	var trigger: String = Elemental.trigger_names(r.incoming_element, r.also_triggered_by)
	if r.in_the_air:
		trigger += " in the air"   # over any tile, whatever the attack targets (#1335)
	if r.required_kind != Terrain.Kind.NONE:
		trigger += " on %s" % Terrain.kind_display_name(r.required_kind)
	if r.required_made_of != "":
		trigger += " on %s" % SubstanceCatalog.name_of(r.required_made_of)   # #1635
	if r.required_tile_state != Terrain.TileState.NONE:
		trigger += " on a %s tile" % Terrain.tile_state_display_name(r.required_tile_state)
	return _assemble_line(trigger, _terrain_effects(r), r.popup)


# What a terrain reaction DOES, worded once for the glossary page and the tile card.
static func _terrain_effects(r: TerrainReaction) -> Array[String]:
	var effects: Array[String] = []
	for state: Terrain.TileState in r.add_tile_states:
		effects.append("sets %s" % Terrain.tile_state_display_name(state))
	for state: Terrain.TileState in r.remove_tile_states:
		effects.append("clears %s" % Terrain.tile_state_display_name(state))
	if r.disperses_gas:
		effects.append("clears every gas, or blows it as far as the hit shoves or off the board")   # #1332, #1638
	if not Gas.released(r.gases).is_empty():
		effects.append(_releases(r.gases))
	return effects

# A reaction releasing gas, worded once for both kinds of reaction (#1329): "releases Steam and Smoke".
static func _releases(gases: Dictionary[Gas.Kind, Gas.Level]) -> String:
	return "releases %s" % Gas.released_names(gases)

# The interactions that can touch ONE tile — the tile hover card's list (#135 round 2). The
# kind/state gate is TerrainReaction.applies_to_tile, the same predicate the resolver's deposit
# filter runs, so the card can never list a reaction the resolver would refuse. Arrow form for
# the card's narrow column; the glossary page keeps the full sentences.
static func terrain_reactions_for(kind: Terrain.Kind, states: Array[Terrain.TileState],
		made_of: Array[String]) -> Array[String]:
	var lines: Array[String] = []
	for reaction in TerrainReactionCatalog.get_all():
		if reaction.in_the_air:
			continue   # true over every tile, so not this tile's to list (#1335); the Reactions page has it
		if not reaction.applies_to_tile(kind, states, made_of):
			continue
		var effects := _terrain_effects(reaction)
		if effects.is_empty():
			continue
		lines.append("%s → %s" % [Elemental.trigger_names(reaction.incoming_element, reaction.also_triggered_by), ", ".join(effects)])
	return lines

# What the weather's strike does to ONE tile (#1660): the effects of every reaction in `reactions`
# (WeatherStrike.reactions) this tile admits, through the same predicate as the card's list above.
static func strike_effects(reactions: Array[TerrainReaction], kind: Terrain.Kind,
		states: Array[Terrain.TileState], made_of: Array[String]) -> Array[String]:
	var effects: Array[String] = []
	for reaction in reactions:
		if reaction.applies_to_tile(kind, states, made_of):
			effects.append_array(_terrain_effects(reaction))
	return effects

# What the weather's strike does anywhere (#1660), one arrow line per reaction, for the pre-mission
# box: "Burning → clears Burning, releases Steam".
static func strike_lines(reactions: Array[TerrainReaction]) -> Array[String]:
	var lines: Array[String] = []
	for reaction in reactions:
		var effects := _terrain_effects(reaction)
		if not effects.is_empty():
			lines.append("%s → %s" % [_terrain_subject(reaction), ", ".join(effects)])
	return lines

# The ground a terrain reaction acts on, named by its gates: "Burning", "Water", "Burning Grass".
static func _terrain_subject(r: TerrainReaction) -> String:
	var parts: Array[String] = []
	if r.required_tile_state != Terrain.TileState.NONE:
		parts.append(Terrain.tile_state_display_name(r.required_tile_state))
	if r.required_made_of != "":
		parts.append(SubstanceCatalog.name_of(r.required_made_of))
	if r.required_kind != Terrain.Kind.NONE:
		parts.append(Terrain.kind_display_name(r.required_kind))
	return " ".join(parts) if not parts.is_empty() else "Any ground"

static func _assemble_line(trigger: String, effects: Array[String], popup: String) -> String:
	var line: String = trigger
	if not effects.is_empty():
		line += ": " + ", ".join(effects)
	if popup != "":
		line += " (\"%s\")" % popup
	return line

# Every element the player can meet, composed from the enum so a new element auto-lists.
static func _element_roster() -> String:
	var names: Array[String] = []
	for element: Elemental.Element in Elemental.Element.values():
		if element != Elemental.Element.NONE:
			names.append(Elemental.display_name(element))
	return ", ".join(names)

# Each ambient substance's Normal and step, read off Atmosphere so a retune re-words the page (#1324).
static func _atmosphere_normals() -> String:
	var parts: Array[String] = []
	for id: String in Atmosphere.SUBSTANCES:
		parts.append("%s %d%%, a step every %d" % [SubstanceCatalog.name_of(id).to_lower(),
				Atmosphere.normal_of(id), Atmosphere.step_of(id)])
	return "; ".join(parts)

# Which smoke blinds, read off its rules file so a retune re-words the page (#1534): "medium or thick".
static func _smoke_blinds_in() -> String:
	var from := _smoke_blinds_from()
	if from <= Gas.Level.THIN:
		return "any"
	return "thick" if from >= Gas.Level.THICK else "medium or thick"

# ...and which does not, as a closing clause: "; thin smoke is harmless", or nothing when all of it blinds.
static func _smoke_harmless() -> String:
	var from := _smoke_blinds_from()
	if from <= Gas.Level.THIN:
		return ""
	return "; thin and medium smoke are harmless" if from >= Gas.Level.THICK else "; thin smoke is harmless"

static func _smoke_blinds_from() -> int:
	var rules := GasRules.for_kind(Gas.Kind.SMOKE)
	return int(rules.state_from) if rules != null else int(Gas.Level.MEDIUM)

# What each weather does to the air, read off its rules file (Atmosphere.weather_text) so a retune
# re-words the page (#1324).
static func _atmosphere_weathers() -> String:
	var parts: Array[String] = []
	for kind: Weather.Kind in Weather.Kind.values():
		for id: String in Atmosphere.SUBSTANCES:
			var line := Atmosphere.weather_text(id, kind)
			if line != "":
				parts.append(line)
	return "; ".join(parts)

# Every gas that moves the air, read off its GasRules (#1324): "Essence adds 5% aether a level".
static func _atmosphere_gases() -> String:
	var parts: Array[String] = []
	for kind: Gas.Kind in Gas.Kind.values():
		var rules := GasRules.for_kind(kind)
		if rules == null:
			continue
		for id: String in Atmosphere.SUBSTANCES:
			var points := int(rules.air.get(id, 0))
			var substance := SubstanceCatalog.name_of(id).to_lower()
			if points > 0:
				parts.append("%s adds %d%% %s a level" % [Gas.display_name(kind), points, substance])
			elif points < 0:
				parts.append("%s lowers %s by %d%% a level" % [Gas.display_name(kind), substance, -points])
	return "; ".join(parts)

# --- The entries ------------------------------------------------------------------------------

static func _build_entries() -> Dictionary:
	var e: Dictionary = {}

	# Squads
	e[Term.SQUAD] = {"category": Category.SQUADS, "title": "Squad",
		"short": "Units fight as squads: queue orders for the members, then execute the plan together.",
		"long": "Every unit belongs to exactly one squad, even when alone. Queue orders for its "
			+ "members, then Execute Orders runs the whole plan. Once a squad has acted it is "
			+ "spent for the turn."}
	e[Term.LEADER] = {"category": Category.SQUADS, "title": "Leader",
		"short": "The unit a squad forms around: capacity comes from its LDR, and the cohesion leash anchors to it.",
		"long": "The squad's anchor. Capacity comes from the leader's effective LDR (%d effective "
			% Squad.MEMBER_LDR_COST
			+ "LDR per member beyond the leader), every member must stay within cohesion range of "
			+ "the leader, and Group Move plans the whole formation around the leader's destination."}
	e[Term.COHESION] = {"category": Category.SQUADS, "title": "Cohesion",
		"short": "The leash: squadmates must stay in the leader's COH range, counted by walkable path, not straight line.",
		"long": "How far a squadmate may stand from its leader, measured in movement steps over "
			+ "terrain the member can actually cross. A wall between you breaks cohesion even when "
			+ "you are close. Orders that would break the leash are refused before they queue."}
	e[Term.SQUAD_SIZE] = {"category": Category.SQUADS, "title": "Squad Size (SQD)",
		"short": "Members over capacity. Capacity is 1 plus the leader's effective LDR, %d per member."
			% Squad.MEMBER_LDR_COST,
		"long": "How many units a squad can hold: the leader plus one member per %d effective LDR "
			% Squad.MEMBER_LDR_COST
			+ "the leader carries. A stronger leader fields a bigger squad."}

	# Stats
	e[Term.MHP] = {"category": Category.STATS, "title": "Max HP (MHP)",
		"short": "The health pool. CON's band shifts the ceiling.",
		"long": "Hit points. Reaching 0 does not simply kill. What actually happens is decided by "
			+ "the stakes ladder: see Downed, Crisis and Maim under Lifecycle."}
	e[Term.STR] = {"category": Category.STATS, "title": "Strength (STR)",
		"short": "Raw power. Weapon damage draws on it through each weapon's scaling blend.",
		"long": "Every weapon blends its damage from STR, DEX, PER and CON in its own proportions, "
			+ "and heavy melee leans hardest on STR."}
	e[Term.LDR] = {"category": Category.STATS, "title": "Leadership (LDR)",
		"short": "Buys squad capacity: one squadmate per %d effective LDR." % Squad.MEMBER_LDR_COST,
		"long": "A leader's effective LDR sets how many units their squad can hold (%d per member "
			% Squad.MEMBER_LDR_COST
			+ "beyond the leader). PER's band nudges effective LDR up or down."}
	e[Term.DEX] = {"category": Category.STATS, "title": "Dexterity (DEX)",
		"short": "Agility. Its band adds or removes MOV, and weapon blends draw on it.",
		"long": "Feeds weapon scaling blends, and its band shifts movement range. A point or two "
			+ "of DEX is the cheapest way to move further."}
	e[Term.PER] = {"category": Category.STATS, "title": "Perception (PER)",
		"short": "Awareness. Nudges effective LDR, and weapon blends draw on it.",
		"long": "Feeds weapon scaling blends, and its band nudges effective Leadership. A sharp-eyed "
			+ "leader runs a slightly bigger squad."}
	e[Term.CON] = {"category": Category.STATS, "title": "Constitution (CON)",
		"short": "Toughness: shifts max HP and multiplies worn armor into DEF.",
		"long": "Its band shifts max HP, worn armor blocks in proportion to CON (the same plate "
			+ "protects a tough unit more), and weapon blends draw on it."}
	e[Term.COH] = {"category": Category.STATS, "title": "Cohesion (COH)",
		"short": "Leash length as a leader: how far squadmates may stand, in path distance.",
		"long": "Read off the leader only. See Cohesion under Squads for how the leash works."}
	e[Term.BLD] = {"category": Category.STATS, "title": "Build (BLD)",
		"short": "A unit's weight",
		"long": "A unit's weight. This plus what the unit is carrying add to get a unit's total weight."}
	e[Term.MOV] = {"category": Category.STATS, "title": "Movement (MOV)",
		"short": "Tiles per move: base %d, shifted by DEX's band, and one fewer for each weight band."
			% UnitInstance.JOBLESS_MOV_BASE,
		"long": ("How far a unit walks in one move order. Base %d, shifted by DEX's band, and one tile "
			+ "fewer for each weight band the unit reaches. Losing a leg halves it; losing both pins it to 1.")
			% UnitInstance.JOBLESS_MOV_BASE}
	e[Term.WEIGHT] = {"category": Category.STATS, "title": "Weight (WT)",
		"short": "A total of a unit's BLD and the weight of what they are carrying.",
		"long": ("Build plus the weight of every item in the inventory, equipped or not. Weight is "
			+ "counted in bands, at %d and at %d. Each band a unit reaches adds 1 damage per level it falls. "
			+ "Heavier units are harder to push, but can't move as far and take more fall damage.")
			% [Stats.WEIGHT_BAND_1, Stats.WEIGHT_BAND_2]}
	e[Term.DEF] = {"category": Category.STATS, "title": "Defense (DEF)",
		"short": "Subtracted from incoming damage: armor scaled by CON, plus terrain cover.",
		"long": "Damage mitigation. Worn armor contributes its power scaled by CON, dug-in Cover "
			+ "adds +%d, and the total comes straight off every incoming hit. " % Terrain.COVER_DEF
			+ "Armor only answers the damage KINDS it covers; Cover stops everything."}
	e[Term.DAMAGE_KIND] = {"category": Category.STATS, "title": "Damage kinds",
		"short": "How a hit arrives: blunt, slash, pierce, fire, shock, cold or corrosion. Armor covers some kinds and not others.",
		"long": "Every damaging attack delivers ONE kind. Pierce is a point (spear, bullet), slash a "
			+ "line (blade), blunt a plane (hammer, fist); fire, shock, cold and corrosion are not "
			+ "physical at all. Armor lists the kinds its DEF applies to, and a kind it does not "
			+ "list goes straight through."}

	# Actions — the short line doubles as the action menu's hover tooltip.
	e[Term.EXECUTE_ORDERS] = {"category": Category.ACTIONS, "title": "Execute Orders",
		"short": "Run the squad's queued plan: moves together, then attacks, then reactions, then rescues and the rest.",
		"long": "Runs everything the squad has queued, in fixed phases: all moves land at once, then "
			+ "attacks, then reactions, then the side actions. The queue panel previews exactly what "
			+ "will happen; execution never deviates from it."}
	e[Term.MOVE] = {"category": Category.ACTIONS, "title": "Move",
		"short": "Walk this unit. Moving must be ordered before its main action, never after.",
		"long": "Queues a walk within the unit's MOV range. A unit that has already queued its main "
			+ "action for the turn can no longer add a move. Plan the approach first."}
	e[Term.GROUP_MOVE] = {"category": Category.ACTIONS, "title": "Group Move",
		"short": "Move the whole squad as a formation around the leader's destination.",
		"long": "Pick a destination for the leader and the squad plans itself around it, everyone "
			+ "keeping cohesion. Destinations the squad cannot follow to are marked before you click."}
	# Also the action ring's kit slice, whatever is equipped (#1044), so it covers everything in it.
	e[Term.ATTACK] = {"category": Category.ACTIONS, "title": "Attack",
		"short": "Everything the weapon or rune in hand can do: its attacks, and extras like reload, rev and burrow.",
		"long": "Holds every attack the equipped weapon or rune can make, plus whatever else a "
			+ "weapon can do: reloading a magazine, revving a motor, digging in. Greyed entries say "
			+ "what they are missing. Each unit gets one main action per turn, so attacking, rescuing "
			+ "and the other mains are exclusive."}
	e[Term.ATTACK_TARGETING] = {"category": Category.ACTIONS, "title": "Attack Targeting",
		"short": "Every attack strikes units, tiles, or both. Its readout says which in parentheses.",
		"long": "Every attack's hover readout ends with its targeting channel. (unit): hits whoever "
			+ "stands in the affected cells, leaving the ground untouched. (tile): changes the "
			+ "ground itself and never touches units directly. (unit/tile): does both at once."}
	e[Term.RUNE] = {"category": Category.ACTIONS, "title": "Rune",
		"short": "What an alchemist fights with: a stone inscribed with carvings, each paid for with aura.",
		"long": "Equipped in place of a weapon. A rune carries inscribed carvings, and firing one "
			+ "channels the wielder's elemental aura. Its carvings are listed under Attack, and one "
			+ "the wielder cannot pay for is listed greyed, with the reason."}
	e[Term.TRANSMUTATION] = {"category": Category.ACTIONS, "title": "Transmutation",
		"short": "Fire a carving inscribed on the equipped rune, paid for with elemental aura.",
		"long": "A rune carries inscribed carvings; firing one channels the wielder's elemental "
			+ "aura. A carving the wielder cannot pay for is listed greyed, with the reason. "
			+ ("A carving also needs what it works on %s of the caster, or it fizzles "
				% Materia.reach_text())
			+ "and does nothing. The air is everywhere, so carvings that work on the air never "
			+ "fizzle, but it holds only a little of anything: a carving that needs more than that "
			+ "needs a real source within reach, such as open water, a fire or the ground. One that "
			+ "would fizzle is listed greyed too, naming what it needs."}
	# The action ring's two invented categories (#467). Move, Attack and Inspect reuse the verb
	# terms of the same name; these two name a grouping the game had no word for before the ring.
	# A third, "Turn", died in round 2 along with the category — the turn's verbs are the HUD's.
	e[Term.ACTION] = {"category": Category.ACTIONS, "title": "Action",
		"short": "Spending the turn on something other than an attack: guard, rescue, capture, wait.",
		"long": "A unit spends its turn on one main action. Act gathers the ones that are not "
			+ "swinging a weapon, plus Wait, which spends the squad's turn on nothing at all."}
	e[Term.SQUAD_ACTIONS] = {"category": Category.ACTIONS, "title": "Squad",
		"short": "Forming and breaking squads: squad up, join, leave, disband.",
		"long": "Changing who marches with whom. A squad's shape is fixed once it has orders "
			+ "queued or has acted, so these are offered only while it is still free to change."}
	# Guard vs DEF, said plainly in both halves: the mechanic is named Guard precisely so it never
	# reads as the stat, and the glossary is where the two sit side by side (#414).
	e[Term.GUARD] = {"category": Category.ACTIONS, "title": "Guard",
		"short": "Bodyguard a nearby ally: the next hit that would land on them lands on you instead.",
		"long": "Guard is an ACTION, not the DEF stat. Pick an ally within %d, and you become their "
			% Abilities.GUARD_BASE_RANGE
			+ "bodyguard: the next damaging hit aimed at them resolves against YOU instead, against "
			+ "your DEF and armor. They take nothing. It catches exactly one hit, and lapses when "
			+ "your next turn begins."}
	# Guard's other half (#413): a reactive ATTACK where Guard is a reactive defense. The two share
	# a lifetime sentence on purpose, so learning one teaches the other.
	e[Term.OVERWATCH] = {"category": Category.ACTIONS, "title": "Overwatch",
		"short": "Aim now, fire later: the first enemy who walks into the aimed cells takes the shot.",
		"long": "Aim an attack the ordinary way, but hold your fire. The cells you aimed at stay "
			+ "watched, marked on the board for both sides, and the first ACTIVE enemy who ENTERS "
			+ "one takes that attack where they stand. It fires exactly once and is then spent, and "
			+ "lapses when your next turn begins. Leaving the cell you aimed from drops it."}
	e[Term.RESCUE] = {"category": Category.ACTIONS, "title": "Rescue",
		"short": "Stand an adjacent downed ally back up.",
		"long": "Revives an adjacent downed ally before their clock runs out, at whatever health "
			+ "they have. The rescued unit is out of formation and spent for the turn, but alive."}
	e[Term.CAPTURE] = {"category": Category.ACTIONS, "title": "Capture Point",
		"short": "Claim the capture zone this unit stands on, or will stand on after its move.",
		"long": "Claims the objective zone at the unit's destination. Only available when the "
			+ "mission declares a capture objective there."}
	e[Term.SQUAD_UP] = {"category": Category.ACTIONS, "title": "Squad Up",
		"short": "Form a squad, or grow your own, with units in cohesion range.",
		"long": "From a solo unit, forms a squad with it as leader; from a squad leader, adds to "
			+ "that squad. Recruits must be solo units of the same faction within cohesion range, "
			+ "and there must be room (see Squad Size). Pick as many as you like, one after another; "
			+ "right-click to stop. Nobody involved may have queued orders or an already-spent turn."}
	e[Term.JOIN_SQUAD] = {"category": Category.ACTIONS, "title": "Join Squad",
		"short": "Join an existing squad whose leader is in cohesion range.",
		"long": "Adds this unit to a formed squad with room left (see Squad Size). The joiner must "
			+ "be within the leader's cohesion range."}
	e[Term.LEAVE_SQUAD] = {"category": Category.ACTIONS, "title": "Leave Squad",
		"short": "Leave the current squad and go solo.",
		"long": "The unit steps out of its squad into a squad of its own. Its old squad keeps its "
			+ "plan; the leaver starts fresh."}
	# Not an ACTION_DATA verb: the deploy ring's unit rows (MainActionMenu.show_deploy_menu) and the
	# pre-mission card's Deploy toggle both read it, as Undeploy's opposite number (#1452).
	e[Term.DEPLOY] = {"category": Category.ACTIONS, "title": "Deploy",
		"short": "Put this unit on the board before the mission starts.",
		"long": "Only during the pre-mission phase, and only for units the mission's roster offers. "
			+ "Click an empty cell of the deployment zone and pick who stands there, or press Deploy "
			+ "on a unit's card to put it on the first free cell. Every unit deployed counts against "
			+ "the deployment cap."}
	e[Term.UNDEPLOY] = {"category": Category.ACTIONS, "title": "Undeploy",
		"short": "Take this unit back off the board before the mission starts.",
		"long": "Only during the pre-mission phase, and only for units drawn from the mission's "
			+ "roster. The unit goes back among those the roster offers, its cell frees up, and it "
			+ "stops counting against the deployment cap."}
	e[Term.REPOSITION] = {"category": Category.ACTIONS, "title": "Reposition",
		"short": "Move this unit to another cell in the deployment zone.",
		"long": "Only during the pre-mission phase. The zone lights up and the unit goes wherever "
			+ "you click: an empty cell, or one another of your placed units holds, in which case "
			+ "the two trade places. This is not a MOVE; no turn has started and nothing is spent."}
	e[Term.PLACEMENT] = {"category": Category.ACTIONS, "title": "Placement",
		"short": "Where this unit stands before the battle, and whether it comes at all.",
		"long": "The pre-mission phase's own slice of the ring: move the unit inside the "
			+ "deployment zone, or take it back off the board entirely."}
	e[Term.DISBAND_SQUAD] = {"category": Category.ACTIONS, "title": "Disband Squad",
		"short": "Dissolve the squad: every member goes solo.",
		"long": "The leader dissolves the whole formation. Every member becomes a squad of one."}
	e[Term.WAIT] = {"category": Category.ACTIONS, "title": "Wait",
		"short": "Spend the whole squad's turn without acting.",
		"long": "Marks the whole squad as having acted this turn without doing anything. Once the "
			+ "squad has orders, Hold takes its place in the menu, and that one is about a single unit."}
	e[Term.HOLD] = {"category": Category.ACTIONS, "title": "Hold",
		"short": "This unit stays where its orders leave it and takes no action.",
		"long": "The unit keeps the move it was given, if it has one, and does nothing else when the "
			+ "squad's orders are executed. It does not end the squad's turn, and you can click the "
			+ "unit again to give it an action after all."}
	e[Term.CANCEL_ACTIONS] = {"category": Category.ACTIONS, "title": "Cancel Actions",
		"short": "Clear this unit's queued orders.",
		"long": "Removes everything this unit has queued this turn. The rest of the squad's plan "
			+ "stays put."}
	e[Term.INSPECT] = {"category": Category.ACTIONS, "title": "Inspect",
		"short": "Open the full readout: stats, limbs, abilities, inventory.",
		"long": "Docks the full panel for this unit: stats with their breakdowns, limb state, "
			+ "abilities and carried gear. Works on any unit, friend or foe."}
	e[Term.END_TURN] = {"category": Category.ACTIONS, "title": "End Turn",
		"short": "Pass play to the next faction.",
		"long": "Ends your faction's turn. Squads that have not acted give up their activation."}

	# Elemental
	e[Term.ELEMENTS] = {"category": Category.ELEMENTAL, "title": "Elements",
		"short": "Attacks can carry an element; on impact it reacts with what the target already holds.",
		"long": "The elements: %s. An attack tagged with one deposits it on impact, " % _element_roster()
			+ "where it reacts with whatever state the target already holds. See Reactions. Fire, "
			+ "Water, Earth, Air and Aether are the five an alchemist channels. The others come from "
			+ "what a carving makes out of them. Lightning hits as Shock, and ice hits as Ice. "
			+ "Heat warms without burning. It melts, dries and boils, but never sets anything alight."}
	e[Term.AFFINITY] = {"category": Category.ELEMENTAL, "title": "Affinity",
		"short": "Which elements a unit can ever channel. Inherited, fixed for life, and not the "
			+ "same thing as how deep they run.",
		"long": "Alchemy runs in the blood: an affinity is the right to grow aura in an element, and "
			+ "it is set at birth. Most alchemists carry one, a few carry several, and the set is "
			+ "ORDERED. Someone with no affinity at all can carry a rune but never wield one."}
	e[Term.AURA] = {"category": Category.ELEMENTAL, "title": "Aura",
		"short": "How deep a unit's pull on an element runs. It scales every transmutation they "
			+ "channel through it.",
		"long": "A pool per element, seeded at birth and grown rarely. A carving asks for aura in the "
			+ "elements its recipe names. Wildcards can make up a shortfall, as long as the wielder "
			+ "holds some aura in at least one of those elements. Its damage scales off the wielder's "
			+ "aura in each element of what it delivers, so a Fireball, which delivers flame, scales "
			+ "off Fire. Every lost limb docks a point off the deepest pool."}
	e[Term.WET] = {"category": Category.ELEMENTAL, "title": "Wet",
		"short": "Soaked through, and a conductor. Some elements react hard with a wet target.",
		"long": "The soaked condition, left by a water attack or by being in water. Harmless on its "
			+ "own; the danger is what reacts with it, and that a wet body CONDUCTS. Electricity "
			+ "touching water or a soaked unit travels through every water tile and wet unit beside "
			+ "it, your own squad included."}
	e[Term.CHILLED] = {"category": Category.ELEMENTAL, "title": "Chilled",
		"short": "Cold-slowed: %+d DEX until it thaws after the unit's next turn."
			% int(Elemental.paired_stat_mods(Elemental.State.CHILLED).get(Stats.Stat.DEX, 0)),
		"long": "The cold-slowed condition, left by ice. %+d DEX while it lasts, normally through "
			% int(Elemental.paired_stat_mods(Elemental.State.CHILLED).get(Stats.Stat.DEX, 0))
			+ "the unit's next activation, twice that when the ice caught it soaked. Fire ends the "
			+ "chill early, painfully: the sudden swing from cold to heat is its own reaction."}
	# #1335: held while standing in smoke, so its clock is the cloud's, not the unit's.
	e[Term.SMOKED] = {"category": Category.ELEMENTAL, "title": "Smoked",
		"short": "Can't see: %+d COH while standing in %s smoke."
			% [int(Elemental.paired_stat_mods(Elemental.State.SMOKED).get(Stats.Stat.COH, 0)), _smoke_blinds_in()],
		"long": "Smoke blinds whoever stands in it. A leader who can't see holds its squad closer: "
			+ "%+d COH, so a member left too far away splits off. It lasts exactly as long as the "
			% int(Elemental.paired_stat_mods(Elemental.State.SMOKED).get(Stats.Stat.COH, 0))
			+ "unit stands in %s smoke%s. A burning plant gives " % [_smoke_blinds_in(), _smoke_harmless()]
			+ "off thick smoke, and an Air hit clears it."}
	# #113: the conditions an attack gives. Their numbers are their files', so a retune re-words these.
	e[Term.STONE_ARMOR] = {"category": Category.ELEMENTAL, "title": "Stone Armor",
		"short": "Clad in rock for more Defence, until a blunt hit breaks it.",
		"long": "A shell of stone over whatever the unit already wears: %s, more from an empowered "
			% Elemental.effect_text(Elemental.State.STONE_ARMOR)
			+ "cast. A blunt hit breaks it, though the armor still counts against that hit. Walking "
			+ "past rock starts its turns over, and they don't run down while the unit stands beside "
			+ "some. A second cast starts them over too, and keeps the stronger armor."}
	e[Term.AQUA_RING] = {"category": Category.ELEMENTAL, "title": "Aqua Ring",
		"short": "Ringed in moving water: a slash does no damage.",
		"long": "Moving water turns a blade aside: %s, whatever the blade is and however hard it "
			% Elemental.effect_text(Elemental.State.AQUA_RING)
			+ "swings. It stops nothing else, a fall included, and the unit is left Wet, which "
			+ "electricity likes. Walking past open water starts its turns over, and they don't run "
			+ "down while the unit stands beside some."}
	e[Term.WIND_WALKER] = {"category": Category.ELEMENTAL, "title": "Wind Walker",
		"short": "The wind at its back: its next move goes further.",
		"long": "The wind carries the unit's next move: %s, more from an empowered cast. It waits "
			% Elemental.effect_text(Elemental.State.WIND_WALKER)
			+ "for that move however long it takes. Holding still or being shoved doesn't use it up."}
	e[Term.ROOTED] = {"category": Category.ELEMENTAL, "title": "Rooted",
		"short": "Stone has it by the feet. It can still attack and counter.",
		"long": "Stone holds the unit where it stands: %s. It can still attack, counter and use anything "
			% Elemental.effect_text(Elemental.State.ROOTED)
			+ "it carries. Any hit that deals damage frees it, even one its Defence soaks up whole. A shove "
			+ "moves it without freeing it. A Group Move leaves it behind, and it still has to be in reach "
			+ "of its leader."}
	e[Term.STAGGERED] = {"category": Category.ELEMENTAL, "title": "Staggered",
		"short": "Reeling. It can still move and act.",
		"long": "The unit can't hit back: %s. It can still move and act on its own turn. Someone else in "
			% Elemental.effect_text(Elemental.State.STAGGERED)
			+ "its squad who isn't Staggered still counters."}
	e[Term.REACTIONS] = {"category": Category.ELEMENTAL, "title": "Reactions",
		"short": "Element meets state, always the same way: reactions are fixed rules, never chance.",
		"long": "When an attack's element meets a state the target holds, the reaction changes "
			+ "damage and states by fixed, deterministic rules, with no dice anywhere. The current "
			+ "authored reactions are listed below, straight from the data the resolver itself "
			+ "reads."}
	# #1324. Names no carving's recipe: which carving draws what is #75's discovery layer.
	e[Term.ATMOSPHERE] = {"category": Category.ELEMENTAL, "title": "Atmosphere",
		"short": "What the air over this map holds. A carving that draws a substance from the air "
			+ "hits 1 harder for each step above Normal and 1 softer for each step below, in the air "
			+ "where its caster stands. Thin air never makes it fizzle.",
		"long": "Every map has its own air. The pre-mission screen shows it under Conditions, and "
			+ "during the battle the corner panel lists whatever is off Normal. A "
			+ "carving draws from the air whatever its recipe needs and did not make itself. For "
			+ "each step a substance sits above Normal, a carving that draws it hits 1 harder, or "
			+ "heals 1 more. For each step below, it hits 1 softer, down to nothing. A carving fed "
			+ "by a real source nearby takes nothing from the air. Normal, and the size of one "
			+ "step: %s." % _atmosphere_normals()
			+ " Some weather moves it while it falls, and is named beside whatever it moved: "
			+ "%s." % _atmosphere_weathers()
			+ " Some gases move it only on the tiles they lie on, and fade back as they thin: "
			+ "%s. Click a tile to see the air there." % _atmosphere_gases()}
	# #1319 slice 5. The reach is Materia's own words; which cells offer what is Materia.sources_at.
	e[Term.SOURCE] = {"category": Category.ELEMENTAL, "title": "Source",
		"short": "Something on the board a carving can draw on: open water, rock, anything alight, "
			+ "or a vein. It counts %s of the caster." % Materia.reach_text(),
		"long": "A carving works on material. If its recipe needs something the air cannot give, "
			+ "it fizzles unless a source of it lies %s of where the cast is made. " % Materia.reach_text()
			+ "Open water is a source of Water, rock of Earth, and anything alight of Fire. A vein is a "
			+ "source of its own element, and the only kind there is for Air and Aether. Some weather is "
			+ "a source over the whole map. While you aim a carving, the sources you could walk to are "
			+ "outlined in their element's colour, and corner brackets mark how near one has to be."}
	e[Term.EMPOWERED] = {"category": Category.ELEMENTAL, "title": "Empowered",
		"short": "A carving cast beside a source of an element it draws on. It hits 1 harder for each "
			+ "such element, or fires as its stronger form if it has one.",
		"long": "A carving is empowered in an element when a source of that element lies %s of " % Materia.reach_text()
			+ "its caster as it is cast. A plain carving hits 1 harder for each element it is empowered "
			+ "in, and the damage number in the queue says which. A carving with an empowered form "
			+ "fires that form instead, once it is empowered in every element the form asks for. The "
			+ "form replaces the bonus. A vial empowers its own element wherever the caster stands, and "
			+ "is burned only by a cast it changed. The air and the weather never empower."}

	# Terrain
	e[Term.TERRAIN_KINDS] = {"category": Category.TERRAIN, "title": "Terrain",
		"short": "Ground types set movement cost and rules. Hover any unusual tile for its effect.",
		"long": "Every tile has a ground type (grass, dirt, mud, rock, tree, water) setting its "
			+ "movement cost and rules. Attacks can also change tiles: fire leaves grass burning, "
			+ "ice freezes water. Hovering a tile that is anything other than ordinary shows what "
			+ "it does."}
	e[Term.WATER_TILE] = {"category": Category.TERRAIN, "title": "Deep water",
		"short": "Too deep to stand in. Shoved in, a unit is drowning, with %d turns to be pulled out."
			% Unit.DROWNING_TURNS,
		"long": "Nothing walks into deep water, but a unit SHOVED in, or standing on ice that melts, "
			+ "goes under and is DROWNING: it loses no health, but has %d turns to be rescued. "
			% Unit.DROWNING_TURNS
			+ "A rescuer beside the water drags the body out onto dry ground next to them."}
	e[Term.SHALLOW_WATER] = {"category": Category.TERRAIN, "title": "Shallow water",
		"short": "Wadeable, but slow going, and you come out WET.",
		"long": "Shallow water is waded at the same cost as mud, and anyone who crosses it, is "
			+ "shoved into it or begins a battle standing in it is WET. It is deep water, not this, that drowns. Waterwalk "
			+ "keeps you dry, and so does crossing it once it is frozen."}
	# No fixed duration in this text since #890: a fire lasts as long as its FUEL, so how long it
	# burns is a property of the ground and differs from one to the next. The tile hover reads the
	# live clock and is where a player learns the number for the ground actually under the cursor.
	e[Term.BURNING] = {"category": Category.TERRAIN, "title": "Burning",
		"short": "On fire: %d damage to whoever stands here at end of turn."
			% Terrain.BURNING_TILE_DAMAGE,
		"long": "This ground is on fire: anyone standing on it takes %d damage at the end of the "
			% Terrain.BURNING_TILE_DAMAGE
			+ "turn, unless insulated against fire. Fire burns as long as its ground has fuel, so "
			+ "grass goes out on its own and a fire on bare stone does not. It spreads to whatever "
			+ "it can burn beside it, one tile a round."}
	e[Term.SCORCHED] = {"category": Category.TERRAIN, "title": "Scorched",
		"short": "Burnt out. Safe to stand on, and it will not catch again.",
		"long": "This ground has already burned. Nothing here is left to burn, so fire cannot take "
			+ "it a second time from any direction. That makes the ground a fire has crossed the "
			+ "safest place on a burning field, and the only firebreak that makes itself."}
	e[Term.FROZEN] = {"category": Category.TERRAIN, "title": "Frozen",
		"short": "Frozen solid. Frozen water can be walked on, and nothing melts it but fire.",
		"long": "Ice. Frozen water is walkable ground for any unit, permanently, unless burned away."}
	e[Term.COVER] = {"category": Category.TERRAIN, "title": "Cover",
		"short": "Dug-in ground: +%d DEF to the occupant. Destroyed by attacks, never by time."
			% Terrain.COVER_DEF,
		"long": "Entrenchment, dug by a burrowing weapon. Whoever stands here gains +%d DEF. It "
			% Terrain.COVER_DEF
			+ "never expires, but a destructive hit removes it."}
	# The ground reactions' states (#1635). Each names what the ground BECAME; the reaction lines on the
	# card say which hit does what.
	e[Term.QUICKLIME] = {"category": Category.TERRAIN, "title": "Quicklime",
		"short": "Burnt lime that holds the fire that made it. Water sets it loose as scalding steam.",
		"long": "Limestone a fire has burnt. The fire that burnt it stays bound in the lime, and water "
			+ "sets it loose: a splash of water on quicklime slakes it in a burst of scalding steam, and "
			+ "the stone is plain limestone again. A carving that extracts fire can draw on it too."}
	e[Term.BRICK] = {"category": Category.TERRAIN, "title": "Brick",
		"short": "Clay soil baked hard by fire. It stays brick.",
		"long": "Clay soil a fire has baked. The fire is bound into the brick for good, so nothing "
			+ "sets it free, and brick never goes back to clay."}
	e[Term.THUNDERSTONE] = {"category": Category.TERRAIN, "title": "Thunderstone",
		"short": "Sand fused to glass by lightning, still holding the strike. A carving that extracts lightning draws it out.",
		"long": "Sand that lightning has struck and fused into glass. The strike stays in the stone, "
			+ "and a carving that extracts lightning can draw on it when cast beside it, with no "
			+ "lightning of its own to carry."}
	e[Term.GYPSUM] = {"category": Category.TERRAIN, "title": "Gypsum",
		"short": "Lime that vitriol has eaten into soft white stone. It stays gypsum.",
		"long": "Chalky soil or limestone a vitriol hit has corroded. The vitriol is bound into the "
			+ "stone for good, so nothing sets it free, and gypsum never goes back to lime. On "
			+ "limestone the hit fizzes, giving off a thin smoke."}
	e[Term.QUICKSILVER] = {"category": Category.TERRAIN, "title": "Quicksilver",
		"short": "Cinnabar roasted by fire, its quicksilver pooled in the ground. A carving that needs quicksilver draws on it.",
		"long": "Cinnabar a fire has roasted. The fire burns the sulfur out of the ore as a thin "
			+ "smoke and leaves its quicksilver lying in the ground, and a carving that needs "
			+ "quicksilver can draw on it when cast beside it, with none of its own to carry."}
	# A time mark (#1311). The tile card prefixes the substance it names, which is what "it" means here.
	e[Term.HELD] = {"category": Category.TERRAIN, "title": "Held",
		"short": "Nothing made of it changes at the round's end: a fire here neither spreads nor burns down.",
		"long": "A Still carving holds what it names on the tiles it strikes, for a few rounds. Anything "
			+ "there made of that substance stays as it is at the round's end: a fire's countdown stops "
			+ "and it spreads nothing, and a gas keeps its strength and spills nothing. A held fire still "
			+ "burns whoever stands in it, and a hit can still change the tile. Whatever arrives later is "
			+ "held too, from the next round."}
	e[Term.QUICKENED] = {"category": Category.TERRAIN, "title": "Quickened",
		"short": "Anything made of it runs twice at the round's end: a fire here spreads twice and burns down twice as fast.",
		"long": "A Quicken carving hurries what it names on the tiles it strikes, for a few rounds. The "
			+ "round runs anything there made of that substance twice: a fire spreads two tiles and burns "
			+ "down twice as fast, and a gas spills and fades twice. Where a Still and a Quicken reach "
			+ "the same thing, the Still wins."}

	# Lifecycle.
	e[Term.DOWNED] = {"category": Category.LIFECYCLE, "title": "Downed",
		"short": "Felled, not dead: %d turns to be rescued before dying. A hit that meets their health kills."
			% Unit.DOWNED_TURNS,
		"long": "A hit that would fell a unit downs it instead. A "
			+ "downed unit is helpless: it dies when its %d-turn clock runs out, and a hit that "
			% Unit.DOWNED_TURNS
			+ "meets the health it has left finishes it early. Healing stops the clock, and rescue "
			+ "stands it back up. In deep water it is on the water's clock as well, which healing "
			+ "never stops: whichever runs out first kills it."}
	# Its own state, not a down (#1657): the water takes no health and never sets off Crisis.
	e[Term.DROWNING] = {"category": Category.LIFECYCLE, "title": "Drowning",
		"short": "In water too deep to stand in: can't act, and drowns in %d turns unless rescued."
			% Unit.DROWNING_TURNS,
		"long": "A unit in water too deep to stand in is drowning. It can't act and loses no "
			+ "health, but it drowns when its %d-turn clock runs out, and healing does not stop "
			% Unit.DROWNING_TURNS
			+ "the clock. A rescuer beside the water drags it out, back on its feet at the health "
			+ "it had. A shove that lands it on solid ground gets it out too. A downed unit in the "
			+ "water has the same clock beside its own, and a shove out leaves it down."}
	e[Term.WOUNDED] = {"category": Category.LIFECYCLE, "title": "Wounded",
		"short": "This unit injures more easily",
		"long": "After going down once, a unit becomes wounded.  A wounded unit can be maimed more easily."}
	e[Term.CRISIS] = {"category": Category.LIFECYCLE, "title": "Crisis",
		"short": "Last stand.  Boosted stats, but next down kills",
		"long": "Crisis mode.  Instead of going down, take a last stand.  A unit in crisis mode gains "
			+ "boosted stats at the cost of their safety net - for the rest of the battle, going down "
			+ "means instant death."}
	# One sentence serves both lengths (dev, 2026-10-02). The numbers are the live knobs.
	var maim: String = ("Hits of %d damage or over take a limb, %d while wounded."
		% [LethalityRules.LIMB_LOSS_DAMAGE, LethalityRules.LIMB_LOSS_DAMAGE_WOUNDED])
	e[Term.MAIM] = {"category": Category.LIFECYCLE, "title": "Maim", "short": maim, "long": maim}
	e[Term.PROSTHETIC] = {"category": Category.LIFECYCLE, "title": "Prosthetic",
		"short": "A built replacement for a lost limb, with its own stat value.",
		"long": "A crafted limb installed in place of a lost one, carrying its own stat value, "
			+ "usually weaker than what it replaces, occasionally not."}

	# Missions (#1105). PLACEHOLDER text, the dev's to rewrite. The capture line reads the verb's
	# name off its own entry, built above, so renaming the action renames this.
	e[Term.CAPTURE_ZONE] = {"category": Category.MISSIONS, "title": "Capture zone",
		"short": "An objective. Move a unit inside and use %s to claim the whole zone."
			% e[Term.CAPTURE]["title"],
		"long": "Taking it is a main action. One unit standing anywhere inside claims the whole "
			+ "zone for good, even with enemies nearby. The objective list counts how many you hold."}
	e[Term.EXTRACTION_ZONE] = {"category": Category.MISSIONS, "title": "Extraction zone",
		"short": "An objective. It is met once every unit of yours still alive stands inside.",
		"long": "Every one of your surviving units has to be inside an extraction zone. A downed "
			+ "unit inside counts. If the map has more than one, any of them will do."}
	e[Term.DEPLOYMENT_ZONE] = {"category": Category.MISSIONS, "title": "Deployment zone",
		"short": "Where you may place your units before the battle begins.",
		"long": "Before the first turn your units can be placed and moved anywhere inside it. It "
			+ "stops being shown once the battle starts."}
	e[Term.DEFEND_ZONE] = {"category": Category.MISSIONS, "title": "Defended point",
		"short": "If an enemy stands anywhere in here, the mission is lost.",
		"long": "The mission fails when a hostile unit ends up on any tile of a defended point. "
			+ "Keep them out."}
	e[Term.VIP] = {"category": Category.MISSIONS, "title": "VIP",
		"short": "A VIP must survive: if they fall, the mission is lost. A VIP on your roster always "
			+ "deploys.",
		"long": "A unit this mission says must survive. If a VIP dies, the mission is lost. A VIP "
			+ "from your roster is always part of your force: they start on the board, and cannot be "
			+ "sent back to the reserve."}

	return e
