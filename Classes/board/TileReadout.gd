extends RefCounted
class_name TileReadout

# THE tile-facts builder (#1105): what a cell carries, one Section per layer. Its reader is the tile
# card (HoverInfoPanelControl), opened by clicking a tile or by a unit's Inspect. Composed fresh
# per ask and never cached, so it is always about now.
#
# Every fact comes off the store that already answers it, never a re-derivation: watches off
# OverlayManager's marked set (so a watch whose reticle is gone is never named), zones off
# ZoneManager filtered by MissionController.hidden_zone_names (so a zone whose tint is gone is never
# named), each kind heading its own section with the emblem the board wears (ZoneMarks, #955),
# meanings off Glossary, the air off GasRules and BoardContext.air_at (#1324). The GROUND section is
# HoverPresenter._tile_readout_lines, moved here unchanged.
#
# Explicit types throughout: `game` is untyped (game.gd has no class_name).

enum Layer { WATCH, ZONE, GROUND, AIR }

# PLACEHOLDER headings and side words, the dev's to rewrite.
const HEADING_GROUND := "Ground"
const HEADING_AIR := "Air"
const SIDE_WORDS: Dictionary[Team.Faction, String] = {
	Team.Faction.PLAYER: "yours",
	Team.Faction.ENEMY: "enemy",
	Team.Faction.ALLY: "allied",
	Team.Faction.NEUTRAL: "neutral",
	Team.Faction.OTHER: "hostile",
}


class Row:
	var text: String
	var note: bool   # an explanation rather than a fact -- drawn quieter

	static func make(row_text: String, is_note := false) -> Row:
		var row := Row.new()
		row.text = row_text
		row.note = is_note
		return row


class Section:
	var layer: TileReadout.Layer
	var heading: String
	var marking: Texture2D = null   # the board mark this layer wears, tinted by marking_color
	var marking_color := Color.WHITE
	var rows: Array[Row] = []


# The whole card for one cell: its name, its picture and its sections.
class Readout:
	var title: String
	var icon: Texture2D
	var sections: Array[Section] = []


static func read(game, cell: Vector2i) -> Readout:
	var readout := Readout.new()
	readout.title = title_of(game, cell)
	readout.icon = icon_of(game, cell)
	readout.sections = compose(game, cell)
	return readout


# Every section this cell has, in the card's order: the threat, then objectives, then the ground, then
# the air over it. A layer with nothing to say is absent.
static func compose(game, cell: Vector2i) -> Array[Section]:
	var sections: Array[Section] = []
	var watch := _watch_section(game, cell)
	if watch != null:
		sections.append(watch)
	sections.append_array(_zone_sections(game, cell))
	var ground := Section.new()
	ground.layer = Layer.GROUND
	ground.heading = HEADING_GROUND
	for line in ground_lines(game, cell):
		ground.rows.append(Row.make(line))
	if not ground.rows.is_empty():
		sections.append(ground)
	var air := _air_section(game, cell)
	if air != null:
		sections.append(air)
	return sections


# A flat signature of what compose() said, for a live reader to diff against.
static func signature(sections: Array[Section]) -> String:
	var parts: Array[String] = []
	for section in sections:
		parts.append(section.heading)
		if section.marking != null:
			parts.append(section.marking_color.to_html())   # a colour knob changes nothing else (#1374)
		for row in section.rows:
			parts.append(row.text)
	return "\n".join(parts)


# The card's name for this tile (2026-08-12): authored terrain_name first, kind name as the
# fallback -- the same policy the brush palette rows read (GridUtils.authored_tile_display_name), so
# the card and the palette cannot disagree. A bare unnamed NONE-kind tile stays nameless on purpose.
static func title_of(game, cell: Vector2i) -> String:
	var board: BoardContext = game._board()
	var kind: Terrain.Kind = board.terrain_kind_at(cell)
	var data: TileData = game.grid.get_cell_tile_data(cell)
	var authored: String = GridUtils.authored_tile_display_name(data)
	if authored != "":
		return authored
	return Terrain.kind_display_name(kind) if kind != Terrain.Kind.NONE else ""


# The tile's own sprite, the picture the card wears.
static func icon_of(game, cell: Vector2i) -> Texture2D:
	var source: TileSetAtlasSource = game.grid.tile_set.get_source(game.grid.get_cell_source_id(cell)) as TileSetAtlasSource
	return GridUtils.tile_sprite(source, game.grid.get_cell_atlas_coords(cell))


static func _watch_section(game, cell: Vector2i) -> Section:
	var om: OverlayManager = game.overlay_manager
	var covering: Array[Watch] = om.watches_covering(cell)
	if covering.is_empty():
		return null
	var section := Section.new()
	section.layer = Layer.WATCH
	section.heading = Glossary.title(Glossary.Term.OVERWATCH)
	section.marking = OverlayManager.WATCH_MARK_TEXTURE
	section.marking_color = OverlayManager.WATCH_MARK_COLOR
	section.rows.append(Row.make(Glossary.short(Glossary.Term.OVERWATCH), true))
	for watch in covering:
		section.rows.append(Row.make(_watch_line(watch)))
	return section


# "Brigand Archer (enemy), Longbow" -- who, whose side from the player's seat, and what fires.
static func _watch_line(watch: Watch) -> String:
	var line := "%s (%s)" % [watch.watcher.get_unit_name(), SIDE_WORDS[watch.watcher.get_faction()]]
	if watch.attack != null and watch.attack.display_name != "":
		line += ", " + watch.attack.display_name
	return line


# The gas lying on this cell, and the air it leaves here (#1324): one row per gas with its level and
# what it does to the air (GasRules.air_text, "Essence, medium: elemental aether +10%"), then each
# substance where this cell's reading (BoardContext.air_at, what a carving cast from here draws on)
# differs from the whole board's, which the corner panel already speaks for. Absent when the cell
# holds no gas.
static func _air_section(game, cell: Vector2i) -> Section:
	var board: BoardContext = game._board()
	if board.gas == null:
		return null
	var packed: int = board.gas.packed_at(cell)
	if packed == 0:
		return null
	var section := Section.new()
	section.layer = Layer.AIR
	section.heading = HEADING_AIR
	section.marking = GasPuffArt.icon(Gas.kinds_in(packed)[0])   # the first gas's puff, its tab's mark too
	for kind: Gas.Kind in Gas.kinds_in(packed):
		var level: int = Gas.level_in(packed, kind)
		var line: String = "%s, %s" % [Gas.display_name(kind), Gas.Level.keys()[level].to_lower()]
		var moves: String = GasRules.air_text(kind, level)
		if moves != "":
			line += ": " + moves
		var standing: String = GasRules.standing_text(kind, level)   # "Smoked: -2 COH" (#1335)
		if standing != "":
			line += ": " + standing
		var scald: String = GasRules.scald_text(kind, level)   # "3 damage at end of turn" (#1331)
		if scald != "":
			line += ": " + scald
		section.rows.append(Row.make(line))
	var here: Dictionary[String, int] = board.air_at(cell)
	for id: String in Atmosphere.differs(here, board.atmosphere):
		var reading: String = "%s %s" % [SubstanceCatalog.name_of(id), Atmosphere.percent_text(id, here)]
		var steps: String = Atmosphere.steps_text(id, here)
		if steps != "":
			reading += ", " + steps
		section.rows.append(Row.make(reading))
	return section


# One section per zone KIND on this cell, in the kind enum's order: headed by the kind's name and the
# emblem the board wears for it, then each zone of that kind by name, then once what the kind means.
static func _zone_sections(game, cell: Vector2i) -> Array[Section]:
	var zones: ZoneManager = game.zone_manager
	var hidden: Array[String] = game.mission_controller.hidden_zone_names()
	var by_kind: Dictionary[ZoneManager.Kind, Section] = {}
	for zone_name in zones.zone_names():
		var kind: ZoneManager.Kind = zones.kind_of(zone_name)
		if ZoneManager.AUTHORING_KINDS.has(kind) or hidden.has(zone_name):
			continue
		if not zones.contains(zone_name, cell):
			continue
		if not by_kind.has(kind):
			var section := Section.new()
			section.layer = Layer.ZONE
			section.heading = Glossary.title(Glossary.term_for_zone_kind(kind))
			section.marking = ZoneMarks.emblem_of(kind)
			section.marking_color = ZoneMarks.colour_of(kind)
			by_kind[kind] = section
		by_kind[kind].rows.append(Row.make(zone_name))
	var sections: Array[Section] = []
	for kind: ZoneManager.Kind in ZoneManager.Kind.values():
		if by_kind.has(kind):
			by_kind[kind].rows.append(Row.make(Glossary.short(Glossary.term_for_zone_kind(kind)), true))
			sections.append(by_kind[kind])
	return sections


# What this tile is MADE OF, for a carving (#1319 slice 6): the ground's substances, what a cast can take
# from them, and the vein on it. Each from the store a cast reads: CellSubstances.ground_of (the open-
# water clause included), present_from and held_from, SubstanceMap.of_vein and Vein.empowers. A tile
# made of nothing with no vein says nothing. PLACEHOLDER wording, the dev's to rewrite.
static func made_of_lines(board: BoardContext, cell: Vector2i) -> Array[String]:
	var lines: Array[String] = []
	var ground: Array[String] = CellSubstances.ground_of(cell, board)
	if not ground.is_empty():
		lines.append("Made of %s." % _listed(_substance_names(ground)))
		var lent: Array[String] = []
		for id: String in CellSubstances.present_from(ground):
			if not ground.has(id):
				lent.append(id)
		var held: Array[String] = CellSubstances.held_from(ground)
		var takes: Array[String] = []
		if not lent.is_empty():
			takes.append("A carving can draw %s from it." % _listed(_substance_names(lent)))
		if not held.is_empty():
			takes.append("An Extract draws out its %s." % _listed(_substance_names(held)))
		if not takes.is_empty():
			lines.append(" ".join(takes))
	var vein: Vein.Kind = board.vein_at(cell)
	if vein != Vein.Kind.NONE:
		var line := "%s vein" % Vein.display_name(vein)
		var source: Array[String] = SubstanceMap.authored().of_vein(vein)
		if not source.is_empty():
			line += ": a source of %s" % _listed(_substance_names(source))
		line += "."
		var empowered: Array[String] = []
		for element: Elemental.Element in Vein.empowers(vein):
			empowered.append(Elemental.display_name(element))
		if not empowered.is_empty():
			line += " Empowers %s." % _listed(empowered)
		lines.append(line)
	return lines


static func _substance_names(ids: Array[String]) -> Array[String]:
	var names: Array[String] = []
	for id: String in ids:
		names.append(SubstanceCatalog.name_of(id).to_lower())
	return names


# "a", "a and b", "a, b and c".
static func _listed(words: Array[String]) -> String:
	if words.size() <= 1:
		return "" if words.is_empty() else words[0]
	return "%s and %s" % [", ".join(words.slice(0, -1)), words[-1]]


# The tile card's body (#135): each dynamic state (with its live clock), the ground rules worth
# knowing (water's traversal gate, a move cost above the norm), then which elements can touch
# this tile — filtered through the SAME predicate the resolver's deposit filter runs
# (TerrainReaction.applies_to_tile, via Glossary.terrain_reactions_for). Meanings come from
# Glossary short texts, numbers from the reads the rules make — the card can't disagree with
# either. The kind itself is the card's header (title_of).
static func ground_lines(game, cell: Vector2i) -> Array[String]:
	var lines: Array[String] = []
	var board: BoardContext = game._board()
	var held: Array[Terrain.TileState] = []
	if board.terrain_states != null:
		held = board.terrain_states.states_at(cell)
	for state: Terrain.TileState in held:
		var line: String = "%s — %s" % [Terrain.tile_state_display_name(state),
			Glossary.short(Glossary.term_for_tile_state(state))]
		var turns: int = board.terrain_states.turns_remaining(cell, state)
		if turns > 0:
			line += " %d left." % turns
		lines.append(line)
	# A time mark (#1311), one line per substance it names.
	var marks: Dictionary = board.terrain_states.paces_at(cell) if board.terrain_states != null else {}
	for id: String in marks:
		var term: Glossary.Term = Glossary.term_for_pace(Pace.kind_of(marks[id]))
		var rounds: int = Pace.rounds_of(marks[id])
		lines.append("%s (%s) — %s %d %s left." % [Glossary.title(term), SubstanceCatalog.name_of(id),
			Glossary.short(term), rounds, "round" if rounds == 1 else "rounds"])
	lines.append_array(made_of_lines(board, cell))
	var kind: Terrain.Kind = board.terrain_kind_at(cell)
	if kind == Terrain.Kind.WATER:
		# One Kind, two tiles (#116) — so the card asks the same question the rules ask: water you
		# cannot stand on is the DEEP kind. Reading walkability rather than a second enum member is
		# what makes a FROZEN cell read as the shallow line for free, since is_walkable knows state.
		lines.append(Glossary.short(Glossary.Term.WATER_TILE if not board.is_walkable(cell)
			else Glossary.Term.SHALLOW_WATER))
	# The cost the rules charge, ice included (#1223), never a second read of the tile.
	var cost: int = board.move_cost_at(cell)
	if cost > 1:
		lines.append("Slow going — costs %d movement to enter." % cost)
	# Elevation (#257). Only spoken when it is non-default, so a flat board's card reads exactly as
	# it did before verticality existed — the same rule the move_cost line above follows.
	var elevation: int = board.elevation_at(cell)
	var corners: Vector4i = board.corners_at(cell)
	var rise: Terrain.RampRise = Terrain.rise_of_corners(corners)
	var climb: int = Terrain.climb_of_corners(corners)
	if rise != Terrain.RampRise.NONE:
		# BOTH ends, because a ramp's steepness is authored since #427 slice 2 — "rises east from 4"
		# no longer says where it arrives, and which heights it joins is the whole rule.
		#
		# The sideways clause went with #427 slice 3: a step is refused when the shared edge does not
		# meet, which still refuses this ramp's sides but no longer refuses a slope continuing
		# alongside it. Saying "only along that slope" would now be a card describing a rule the
		# board does not follow.
		lines.append("Ramp — rises %s from height %d to height %d."
			% [Terrain.ramp_rise_display_name(rise).to_lower(), elevation, elevation + climb])
	elif climb > 0:
		# A corner form: RampRise cannot name it, so the card says what it IS rather than reaching
		# for a direction that does not exist (#427 slice 3).
		lines.append("Corner slope — height %d rising to %d across part of the cell."
			% [elevation, elevation + climb])
	elif elevation != 0:
		lines.append("Height %d — reached only by a ramp that climbs to it." % elevation)
	lines.append_array(Glossary.terrain_reactions_for(kind, held, board.made_of_at(cell)))
	# What the weather will do to this tile at the round's end (#1660), the strike's own wording.
	var strike := WeatherStrike.card_line(board, cell)
	if strike != "":
		lines.append(strike)
	return lines
