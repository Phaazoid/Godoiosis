extends RefCounted
# Renders PlaySession state as the compact 3-char text view (docs/play-api.md):
# every cell is [actor][terrain][overlay]. Tuned for an LLM player — spatial and
# token-light, no layer ever occluded. Reads PlaySession directly (the structured
# dicts stay internal; this is the channel a player reads).

const PlaySession := preload("res://play/play_session.gd")   # for STASH, the name `kit` shares with `give`

# What a cell's ground draws as and what the legend calls it, keyed by _ground_key, in legend order.
# A tile STATE draws over its ground (#46), fire first since it is the one that hurts. Water splits
# on walkability, so deep water no longer draws as rock. "offmap" = past the board's rect and "void"
# = a hole, painted or erased (#875): both are open space. "," is #895's own sketch glyph for tall grass.
const GROUND := {
	"burning": ["^", "burning"], "frozen": ["_", "frozen"], "scorched": [";", "scorched"],
	"cover": ["n", "cover (dug in)"],
	"quicklime": ["%", "quicklime"], "brick": ["=", "brick"], "thunderstone": ["*", "thunderstone"],
	"gypsum": ["|", "gypsum"], "quicksilver": ["$", "quicksilver"],
	"grass": [".", "grass"], "tall_grass": [",", "tall grass"], "dirt": [":", "dirt"],
	"none": ["'", "plain ground"], "mud": ["~", "mud"], "shallow": ["w", "shallow water"],
	"deep": ["W", "deep water"], "rock": ["#", "rock"], "tree": ["T", "tree"], "wall": ["#", "impassable"],
	"unknown": ["?", "unknown ground"], "void": [" ", "hole"], "offmap": [" ", ""],
}

# ---- public renders ----

static func render_overview(session) -> String:
	var bounds := _content_bounds(session)
	var lines: Array[String] = []
	lines.append("Turn: %s" % session._faction_name(session.active_faction()))
	lines.append(_grid_block(session, bounds, _overview_overlay(session)))
	lines.append(_ground_legend(session, bounds))
	if _has_relief(session, bounds):
		lines.append("Heights, gas and time marks: see `terrain`")
	lines.append("")
	lines.append(_legend(session))
	var pre_mission := _pre_mission_block(session)
	if pre_mission != "":
		lines.append("")
		lines.append(pre_mission)
	var mission_str := _mission_block(session)
	if mission_str != "":
		lines.append("")
		lines.append(mission_str)
	return "\n".join(lines)

# Mark every downed-but-alive body on the board ("v"), live watches ("!"),
# mission zones ("C" = capture, "E" = extraction) (#413, #612), and while the pre-mission phase is
# open the deployment zone ("D", #46), which the game hides the moment the battle begins, and a
# defended point ("F", #1236).
# Precedence: downed "v" > watch "!" > zone "C"/"E"/"D"/"F".
static func _overview_overlay(session) -> Dictionary:
	var overlay := {}
	for zname in session.zones():
		var zone: Dictionary = session.zones()[zname]
		var kind: int = zone.get("kind", ZoneManager.Kind.PATROL)
		var glyph := ""
		if kind == ZoneManager.Kind.CAPTURE:
			glyph = "C"
		elif kind == ZoneManager.Kind.EXTRACTION:
			glyph = "E"
		elif kind == ZoneManager.Kind.DEPLOYMENT and session.is_deploying():
			glyph = "D"
		elif kind == ZoneManager.Kind.DEFEND:
			glyph = "F"   # deFend: D is the deployment zone's
		if glyph != "":
			for cell in zone.get("cells", []):
				overlay[cell] = glyph
	for unit in session.live_units():
		if unit.watch == null or not unit.watch.is_armed():
			continue
		if not unit.watch.is_anchored(unit.movement.cell):
			continue
		for cell in unit.watch.footprint:
			overlay[cell] = "!"
	for unit in session.live_units():
		if unit.awaits_rescue():
			overlay[unit.movement.cell] = "v"
	return overlay

static func render_focus(session, handle: String) -> String:
	var unit: Unit = session.unit_by_handle(handle)
	if unit == null:
		return "no unit '%s'" % handle
	# A reserve unit stands nowhere, so it has no range to draw (#46); its gear is `kit`'s.
	if not session.is_deployed(unit):
		return "%s is in reserve -- see `kit %s` for its gear" % [handle, handle]
	var overlay := {}
	var range_info: Dictionary = RulesService.compute_move_range(unit, session._board())
	# A leader's cells a squadmate could not follow to are refused by queue_move (#1069), so they draw
	# as refused here: the same sweep legal_moves splits them off with (#1365). Only a leader has any,
	# and only a member has squad_unreachable, so "-" never means both at once.
	var reachable: Array[Vector2i] = []
	reachable.assign(range_info.reachable.keys())
	var stranded: Dictionary = session._stranding(unit, reachable)
	for cell: Vector2i in reachable:
		overlay[cell] = "+" if (stranded.get(cell, []) as Array).is_empty() else "-"
	for cell in range_info.squad_unreachable.keys():
		overlay[cell] = "-"
	var refused := "- strands a squadmate" if unit.is_leader() and unit.has_squad() else "- breaks leader range"
	if unit.has_equipped_weapon():
		# The game's reach layer: the form the cast would fire from there (#695, game.enter_attack_mode).
		var origin := unit.get_projected_destination()
		var firing := Materia.fires(unit.get_fired_attack(), unit.state, origin,
				session.squad_manager.candidate_board(unit.squad))
		for cell in Reach.get_all_attack_cells_from(origin, firing):
			overlay[cell] = "*" if overlay.has(cell) else "x"
	for other in session.live_units():
		if other.awaits_rescue() and not overlay.has(other.movement.cell):
			overlay[other.movement.cell] = "v"
	overlay[unit.movement.cell] = "@"
	var lines: Array[String] = []
	lines.append("focus %s (%s)   + move   %s   x attack   v downed   @ here" % [handle, unit.get_unit_name(), refused])
	lines.append(_grid_block(session, _content_bounds(session), overlay))
	lines.append("")
	lines.append("  " + _unit_line(session, unit))
	var board: BoardContext = session._board()
	lines.append("  " + _stats_line(unit, board))
	# Each fizzle judged on the queue gate's ground and bodies, as the queued orders leave them (#1498
	# stage 3b, #1529).
	for line in _attack_lines(unit, session.squad_manager.candidate_board(unit.squad),
			session.squad_manager.candidate_bodies(unit.squad)):
		lines.append("    " + line)
	# Each live ability in the dock's words (#1662): its name and authored description.
	for ability in unit.get_live_abilities():
		lines.append("    ability %s: %s" % [ability.display_name, ability.description])
	return "\n".join(lines)


# The unit's numbers as the game derives them, gear included (#46) -- what `focus` reads and the
# compact unit line, which prints authored values, does not.
static func _stats_line(unit: Unit, board: BoardContext) -> String:
	var parts: Array[String] = [
		"HP %d/%d" % [unit.get_current_hp(), unit.get_max_hp()],
		"MOV %d" % unit.get_mov(),
	]
	for stat: Stats.Stat in [Stats.Stat.STR, Stats.Stat.DEX, Stats.Stat.PER, Stats.Stat.CON, Stats.Stat.BLD]:
		parts.append("%s %d" % [Stats.Stat.keys()[stat], unit.get_effective_stat(stat)])
	parts.append("DEF %d" % (unit.get_effective_def() + unit.state.get_state_def()))   # cover is the board's
	parts.append("LDR %d" % unit.get_effective_ldr())
	var squad := unit.squad
	if squad != null:
		parts.append("squad %d/%d" % [squad.members.size(), squad.max_size()])
		# Where the leader stands, as every cohesion check reads it: smoke there shortens it (#1335).
		parts.append("leash %d" % SquadCohesion.reach_at(squad.leader.state, squad.leader.movement.cell, board))
	return "  ".join(parts)


# Each attack the unit could fire or stand watch with, in the game's own hover words
# (Unit.attack_detail): the damage it really deals, mods and scaling included. A carving that would
# fizzle from where the unit will stand says so, in the words the menu greys its row with.
static func _attack_lines(unit: Unit, board: BoardContext, bodies: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	for attack in unit.get_selectable_attacks():
		lines.append(_attack_line(unit, attack, "", board, bodies))
	for attack in unit.overwatch_attacks():
		lines.append(_attack_line(unit, attack, "watch ", board, bodies))
	return lines

static func _attack_line(unit: Unit, attack: AttackData, prefix: String, board: BoardContext,
		bodies: Dictionary) -> String:
	var line := "%s%s: %s" % [prefix, attack.display_name, unit.attack_detail(attack).replace("\n", " -- ")]
	var fizzle := CellSubstances.fizzle_reason(attack, unit.get_projected_destination(), board,
			PlanResolver.state_of(unit, bodies), bodies)
	if fizzle != "":
		line += " (%s)" % fizzle
	return line

# The ground's shape (#46), which the 3-char overview has no room for: each cell's height in the
# rules' half-level units (Terrain.UNITS_PER_LEVEL to a level), then n/e/s/w for the side a ramp
# rises toward or * for a corner form, blank for a hole or off the map. Then any gas lying on a cell,
# and the air there where the gas moved it, then any time mark (#1311).
static func render_terrain(session) -> String:
	var bounds := _content_bounds(session)
	var lines: Array[String] = ["Terrain: height in half-levels (%d to a level); n/e/s/w = the side a ramp rises to, * = a corner slope"
			% Terrain.UNITS_PER_LEVEL]
	var header := "      "
	for x in range(bounds.position.x, bounds.end.x):
		header += "%3d" % x
	lines.append(header)
	for y in range(bounds.position.y, bounds.end.y):
		var row := "y=%3d " % y
		for x in range(bounds.position.x, bounds.end.x):
			var cell := Vector2i(x, y)
			if not session.terrain_at(cell).exists:
				row += "   "
				continue
			var h: Dictionary = session.height_at(cell)
			row += "%2d%s" % [h.elevation, h.slope if h.slope != "" else " "]
		lines.append(row)
	var gas: Array[String] = []
	for y in range(bounds.position.y, bounds.end.y):
		for x in range(bounds.position.x, bounds.end.x):
			var here: Array[String] = session.gas_at(Vector2i(x, y))
			if not here.is_empty():
				var line := "%s %s" % [str(Vector2i(x, y)), ", ".join(here)]
				var air: Array[String] = session.air_at(Vector2i(x, y))   # #1324: what the gas did to the air
				if not air.is_empty():
					line += "  (air: %s)" % ", ".join(air)
				gas.append(line)
	lines.append("")
	lines.append("Gas: none" if gas.is_empty() else "Gas:")
	for line in gas:
		lines.append("  " + line)
	# Time marks (#1311), only where a Still or Quicken has laid one.
	var marked: Array[String] = []
	for y in range(bounds.position.y, bounds.end.y):
		for x in range(bounds.position.x, bounds.end.x):
			var marks: Array[String] = session.marks_at(Vector2i(x, y))
			if not marks.is_empty():
				marked.append("%s %s" % [str(Vector2i(x, y)), "; ".join(marks)])
	if not marked.is_empty():
		lines.append("")
		lines.append("Time marks:")
		for line in marked:
			lines.append("  " + line)
	# Made of (#1662), only where one glyph covers tiles that differ.
	var made_of := _made_of_lines(session, bounds)
	if not made_of.is_empty():
		lines.append("")
		lines.append("Made of (where one glyph covers different tiles):")
		lines.append_array(made_of)
	return "\n".join(lines)

# The enemy ranges view (#46): the game's V key as text. Its two glyphs are its own, unused by the
# overview and focus overlays, and the strike glyph wins a cell both mark.
const STRIKE_GLYPH := "%"
const STAND_GLYPH := "="

static func render_ranges(session, handle := "") -> String:
	var res: Dictionary = session.ranges(handle)
	if not res.ok:
		return "> ERROR: " + str(res.error)
	var overlay := {}
	for cell in res.move:
		overlay[cell] = STAND_GLYPH
	for cell in res.reach:
		overlay[cell] = STRIKE_GLYPH
	var subjects: Array = res.subjects
	var lines: Array[String] = []
	lines.append("ranges of %s, seen by %s" % [", ".join(subjects) if not subjects.is_empty() else "nobody", res.viewer])
	lines.append("  %s an enemy can strike here   %s an enemy can stand here but not strike" % [STRIKE_GLYPH, STAND_GLYPH])
	lines.append(_grid_block(session, _content_bounds(session), overlay))
	lines.append("")
	for row: Dictionary in res.units:
		var unit: Unit = session.unit_by_handle(row.unit)
		var cell: Vector2i = row.cell
		var at := "(%d,%d)" % [cell.x, cell.y]
		if unit != null and unit.movement.cell != cell:
			at += " planned, from (%d,%d)" % [unit.movement.cell.x, unit.movement.cell.y]
		var attackers: Array = row.attackers
		var verdict: String = ("hit by " + ", ".join(attackers)) if not attackers.is_empty() else "out of reach"
		lines.append("  %s at %s: %s" % [row.unit, at, verdict])
	return "\n".join(lines)

static func render_preview(session) -> String:
	var res: Dictionary = session.preview()
	if not res.ok:
		var msg := "preview: " + str(res.error)
		if res.has("invalid"):
			for e in res.invalid:
				msg += "\n  - " + str(e)
		return msg
	var plan: Dictionary = res.plan
	var lines: Array[String] = ["Plan preview (%s):" % session._squad_label(session.squad_manager.active_squad)]
	# The game's queue panel, section by section (#46) -- nested rows are what the order above them
	# set off -- then what the pass leaves on the ground, which the board ghosts.
	var section := ""
	for row: Dictionary in plan.rows:
		if row.section != section:
			section = row.section
			lines.append("  " + section)
		lines.append("    " + "  ".repeat(row.depth) + _row_line(row))
	if not plan.terrain.is_empty():
		lines.append("  TERRAIN")
		for deposit: Dictionary in plan.terrain:
			lines.append("    %s becomes %s" % [str(deposit.cell), deposit.what])
	if plan.rows.is_empty() and plan.terrain.is_empty():
		lines.append("  (empty plan)")
	return "\n".join(lines)

# One queue row as text: who does what to whom, the HP readout the panel shows, then its chips.
static func _row_line(row: Dictionary) -> String:
	var text: String
	if row.has("dest"):
		text = ("%s holds" % row.actor) if row.hold else ("%s -> %s" % [row.actor, str(row.dest)])
	elif row.has("attack"):
		var at: String = row.target if row.has("target") else "cell %s" % str(row.cell)
		text = "%s -> %s (%s)" % [row.actor, at, row.attack]
		if row.has("guarding"):
			text += " guarding %s" % row.guarding
	elif row.has("source"):
		text = "%s: %s" % [row.actor, row.source]
	elif row.has("cell"):
		text = "%s goes under at %s" % [row.actor, str(row.cell)]
	elif row.has("target"):
		text = "%s %s -> %s" % [row.type, row.actor, row.target]
	else:
		text = "%s %s" % [row.type, row.actor]
	if row.has("healed"):
		text += ": +%d hp (%d -> %d)" % [row.healed, row.hp_before, row.hp_after]
	elif row.has("dmg"):
		text += ": %d dmg (%d -> %d)%s" % [row.dmg, row.hp_before, row.hp_after, _rung_tag(row.lethality)]
	var chips: Array[String] = []
	for state: String in row.get("gains", []):
		chips.append("+" + state)
	for state: String in row.get("loses", []):
		chips.append("-" + state)
	chips.append_array(row.get("events", []))
	if not chips.is_empty():
		text += "  [%s]" % ", ".join(chips)
	if row.refused:
		text += "  REFUSED"
	elif row.inert:
		text += "  (will not happen: its actor goes down first)"
	return text

static func _rung_tag(lethality: ResolvedOutcome.Lethality) -> String:
	return " %s" % PlaySession.RUNG_WORDS[lethality] if PlaySession.RUNG_WORDS.has(lethality) else ""

static func render_result(events: Array) -> String:
	if events.is_empty():
		return "Result: (no effects)"
	var lines: Array[String] = ["Result:"]
	for e in events:
		lines.append("  " + str(e))
	return "\n".join(lines)

# ---- internals ----

static func _content_bounds(session) -> Rect2i:
	var rect: Rect2i = session.grid.get_used_rect()
	for unit in session.live_units():
		rect = rect.expand(unit.movement.cell)
	return rect

static func _grid_block(session, bounds: Rect2i, overlay: Dictionary) -> String:
	var lines: Array[String] = []
	var header := "      "
	for x in range(bounds.position.x, bounds.end.x):
		header += "%3d" % x
	lines.append(header)
	for y in range(bounds.position.y, bounds.end.y):
		var row := "y=%3d " % y
		for x in range(bounds.position.x, bounds.end.x):
			row += _cell_str(session, Vector2i(x, y), overlay)
		lines.append(row)
	return "\n".join(lines)

static func _cell_str(session, cell: Vector2i, overlay: Dictionary) -> String:
	var actor := " "
	var unit: Unit = _unit_at(session, cell)
	if unit != null:
		actor = session.handle_for(unit)
	return actor + _terrain_glyph(session, cell) + str(overlay.get(cell, " "))

static func _terrain_glyph(session, cell: Vector2i) -> String:
	return GROUND[_ground_key(session, cell)][0]

# Which GROUND row a cell draws: its tile state if it has one, else its ground kind.
static func _ground_key(session, cell: Vector2i) -> String:
	var states: Array[Terrain.TileState] = []
	if session.terrain_states != null:
		states = session.terrain_states.states_at(cell)
	if Terrain.is_burning(states):
		return "burning"
	if states.has(Terrain.TileState.FROZEN):
		return "frozen"
	if states.has(Terrain.TileState.SCORCHED):
		return "scorched"
	if states.has(Terrain.TileState.COVER):
		return "cover"
	if states.has(Terrain.TileState.QUICKLIME):
		return "quicklime"
	if states.has(Terrain.TileState.BRICK):
		return "brick"
	if states.has(Terrain.TileState.THUNDERSTONE):
		return "thunderstone"
	if states.has(Terrain.TileState.GYPSUM):
		return "gypsum"
	if states.has(Terrain.TileState.QUICKSILVER):
		return "quicksilver"
	var t: Dictionary = session.terrain_at(cell)
	# THE TABLE WINS, and it is consulted BEFORE walkability (#875): both kinds of nothing are
	# unwalkable, and the `#` fallback used to swallow them, drawing a chasm as masonry.
	var type: String = t.type
	if type == "water":
		return "shallow" if t.walkable else "deep"
	if GROUND.has(type):
		return type
	return "unknown" if t.walkable else "wall"

# The glyphs this board draws, named (#46) -- only the ones present, so a grass field costs one entry.
static func _ground_legend(session, bounds: Rect2i) -> String:
	var present := {}
	for y in range(bounds.position.y, bounds.end.y):
		for x in range(bounds.position.x, bounds.end.x):
			present[_ground_key(session, Vector2i(x, y))] = true
	var mixed := _mixed_tiles(session, bounds)
	var parts: Array[String] = []
	for key: String in GROUND:
		var word: String = GROUND[key][1]
		if present.has(key) and word != "":
			if mixed.has(key):
				word += " (%s -- see `terrain`)" % ", ".join(_titles_of(mixed[key]))
			parts.append("%s %s" % ["' '" if GROUND[key][0] == " " else GROUND[key][0], word])
	return "Ground: " + "  ".join(parts)

# The GROUND keys a tile STATE draws, which hide the tile's own name rather than share it.
const STATE_KEYS := ["burning", "frozen", "scorched", "cover", "quicklime", "brick", "thunderstone",
		"gypsum", "quicksilver"]

# Each ground glyph that covers more than one tile (#1662): the eight dirt tiles share ":" and differ
# in what a carving draws on. key -> {"Title|made,of": {title, made_of, cells}}, the title being the
# tile card's (TileReadout.title_of) and the materials BoardContext.made_of_at's.
static func _mixed_tiles(session, bounds: Rect2i) -> Dictionary:
	var board: BoardContext = session._board()
	var by_key := {}
	for y in range(bounds.position.y, bounds.end.y):
		for x in range(bounds.position.x, bounds.end.x):
			var cell := Vector2i(x, y)
			var key := _ground_key(session, cell)
			if STATE_KEYS.has(key) or not session.terrain_at(cell).exists:
				continue
			var title: String = TileReadout.title_of(session, cell)
			var made_of: Array[String] = board.made_of_at(cell)
			var id := "%s|%s" % [title, ",".join(made_of)]
			var tiles: Dictionary = by_key.get(key, {})
			if not tiles.has(id):
				tiles[id] = {"title": title, "made_of": made_of, "cells": [] as Array[Vector2i]}
			(tiles[id].cells as Array[Vector2i]).append(cell)
			by_key[key] = tiles
	var mixed := {}
	for key: String in by_key:
		if (by_key[key] as Dictionary).size() > 1:
			mixed[key] = by_key[key]
	return mixed

static func _titles_of(tiles: Dictionary) -> Array[String]:
	var titles: Array[String] = []
	for id: String in tiles:
		var title: String = tiles[id].title
		if title != "" and not titles.has(title):
			titles.append(title)
	titles.sort()
	return titles

# What each tile under a shared glyph is made of (#1662), named the way every readout names a substance.
static func _made_of_lines(session, bounds: Rect2i) -> Array[String]:
	var lines: Array[String] = []
	var mixed := _mixed_tiles(session, bounds)
	for key: String in GROUND:
		if not mixed.has(key):
			continue
		var ids: Array = (mixed[key] as Dictionary).keys()
		ids.sort()
		for id: String in ids:
			var tile: Dictionary = mixed[key][id]
			var names: Array[String] = []
			for substance: String in tile.made_of:
				names.append(SubstanceCatalog.name_of(substance))
			var label := "%s %s (%s)" % [GROUND[key][0], tile.title if tile.title != "" else GROUND[key][1],
					", ".join(names) if not names.is_empty() else "nothing"]
			var rows := _cell_rows(tile.cells).strip_edges().replace("\n  ", "   ")
			lines.append("  %s   %s" % [label, rows])
	return lines

# Does the board have anything only the `terrain` view shows: a raised or sloped cell, gas or a time mark?
static func _has_relief(session, bounds: Rect2i) -> bool:
	if session.gas_field != null and not session.gas_field.is_empty():
		return true
	if session.terrain_states != null and not session.terrain_states.to_paces_dict().is_empty():
		return true
	for y in range(bounds.position.y, bounds.end.y):
		for x in range(bounds.position.x, bounds.end.x):
			var h: Dictionary = session.height_at(Vector2i(x, y))
			if h.elevation != 0 or h.slope != "":
				return true
	return false

static func _unit_at(session, cell: Vector2i) -> Unit:
	for unit in session.live_units():
		if unit.movement.cell == cell:
			return unit
	return null

static func _legend(session) -> String:
	var lines: Array[String] = ["Units:"]
	var any_downed := false
	for unit in session.live_units():
		lines.append("  " + _unit_line(session, unit))
		if unit.awaits_rescue():
			any_downed = true
	var notes: Array[String] = []
	if any_downed:
		notes.append("v = downed or drowning body on board; finish it or rescue it")
	var has_c := false
	var has_e := false
	var has_f := false
	for zname in session.zones():
		var kind: int = session.zones()[zname].get("kind", ZoneManager.Kind.PATROL)
		if kind == ZoneManager.Kind.CAPTURE:
			has_c = true
		elif kind == ZoneManager.Kind.EXTRACTION:
			has_e = true
		elif kind == ZoneManager.Kind.DEFEND:
			has_f = true
	if has_c:
		notes.append("C = capture zone")
	if has_e:
		notes.append("E = extract zone")
	if has_f:
		notes.append("F = defend zone: a hostile inside loses the mission")
	if not notes.is_empty():
		lines[0] = "Units:   (%s)" % "; ".join(notes)
	return "\n".join(lines)

# The pre-mission phase (#46): how many are placed against the cap, where one more may stand, and
# who is waiting in reserve -- the decisions the loadout screen offers, before anything moves.
static func _pre_mission_block(session) -> String:
	if not session.is_deploying():
		return ""
	var cap: int = session.deployment_cap()
	var lines: Array[String] = []
	lines.append("Pre-mission: deployed %d/%s  -- then begin" % [
		session.deployed_count(), str(cap) if cap > 0 else "any"])
	lines.append("  verbs: deploy undeploy reposition | give job fit unfit kit | equip unequip wear remove_armor use toss | restart")
	lines.append("  open cells: %s" % _format_cells(session.deployment_cells()))
	# A count, not a list: a roster's stash runs to a dozen pieces, and `kit stash` lists them.
	var stash: Array[Item] = session.stash()
	lines.append("  stash: %d items -- kit stash" % stash.size())
	var reserve: Array[Unit] = session.reserve_units()
	if reserve.is_empty():
		lines.append("  reserve: (empty)")
		return "\n".join(lines)
	lines.append("  reserve:")
	for unit: Unit in reserve:
		# Not _unit_line: a reserve unit has no squad and no cell to report.
		var wep := _weapon_str(unit.get_equipped_weapon(), unit) if unit.has_equipped_weapon() else "(unarmed)"
		lines.append("    %s %s  hp%d/%d  %s" % [session.handle_for(unit), unit.get_unit_name(),
			unit.get_current_hp(), unit.get_max_hp(), wep])
	return "\n".join(lines)

# One unit's kit, or the stash (#46): every slot by its index, what is equipped (E) and worn (W), why
# this unit cannot use a piece, each weapon's mod spaces, and while the phase is open the jobs and mods
# this mission offers. The pre-mission card's own readings, so the two cannot disagree.
static func render_kit(session, holder: String) -> String:
	var mods := WeaponModCatalog.get_mods()   # one folder scan for the whole render
	var lines: Array[String] = []
	if holder == PlaySession.STASH:
		if not session.is_deploying():
			return "kit stash: the stash exists only in the pre-mission phase"
		var stash: Array[Item] = session.stash()
		# A list, not a slot grid, as on the screen: a piece leaving moves everything after it up one.
		lines.append("kit stash  (%d items -- positions shift when a piece leaves)" % stash.size())
		for i in stash.size():
			lines.append(_kit_row(session, str(i), stash[i], null, mods))
		return "\n".join(lines)
	var unit: Unit = session.unit_by_handle(holder)
	if unit == null:
		return "no unit '%s'" % holder
	var jobs: Array[String] = unit.unit_instance.jobs
	var head := "kit %s %s  MOV %d  WT %d  DEF %d   job: %s" % [holder, unit.get_unit_name(),
		unit.get_mov(), unit.get_weight(), unit.get_effective_def(),
		", ".join(jobs) if not jobs.is_empty() else "none"]
	if session.is_deploying() and unit.drawn_from_roster:
		var offered: Array[String] = session.offered_jobs_for(unit)
		head += "   offered jobs: %s" % (", ".join(offered) if not offered.is_empty() else "none")
	lines.append(head)
	for i in unit.inventory.size():
		lines.append(_kit_row(session, "slot %d" % i, unit.inventory[i], unit, mods))
	return "\n".join(lines)

static func _kit_row(session, label: String, item: Item, owner: Unit, mods: Dictionary) -> String:
	if item == null:
		return "  %s  -" % label
	var row := "  %s  %s" % [label, item.shown_name()]
	var equippable := item as EquippableData
	if owner != null and equippable != null:
		if item == owner.get_equipped_weapon():
			row += " (E)"
		elif item == owner.worn_armor:
			row += " (W)"
		var reason := equippable.can_equip_reason(owner.state)
		if reason != "":
			row += "  ! " + reason
	# The attack line only for what is equipped: _weapon_str reads the WIELDER's live attack views,
	# which belong to the equipped weapon whatever weapon is passed.
	if item.equip_slot() == Item.EquipSlot.WEAPON:
		row += "  " + _weapon_str(equippable, owner if owner != null and item == owner.get_equipped_weapon() else null)
	var weapon := item as WeaponInstance
	if weapon != null and weapon.space_count() > 0:
		row += "\n      spaces: " + _spaces_str(session, weapon, owner, mods)
		if session.is_deploying():
			var offered: Array[String] = []
			for key in (session.offered_mods_for(weapon) as Dictionary):
				offered.append(str(key))
			offered.sort()
			row += "   offered mods: %s" % (", ".join(offered) if not offered.is_empty() else "none")
	return row

# "1 [1/2: Line Sniper]  2 [0/1 off]" -- each space numbered as `fit` takes it, with its fill, its
# mods by the name `unfit` takes, and "off" past what this wielder's proficiency activates.
static func _spaces_str(session, weapon: WeaponInstance, owner: Unit, mods: Dictionary) -> String:
	var active := weapon.active_space_count(UnitState.of(owner))
	var parts: Array[String] = []
	for i in range(weapon.space_count()):
		var names: Array[String] = []
		for mod: WeaponModData in weapon.space(i):
			var key: String = session.mod_key(mod, mods)
			names.append(key)
		parts.append("%d [%d/%d%s%s]" % [i + 1, weapon.used_capacity(i), weapon.template.mod_spaces[i],
			(": " + ", ".join(names)) if not names.is_empty() else "", " off" if i >= active else ""])
	return "  ".join(parts)

static func _mission_block(session) -> String:
	if session.scenario_data == null:
		return ""
	var lines: Array[String] = []
	var obj_names: Array[String] = []
	for obj in session.objectives():
		obj_names.append(MissionRules.Objective.keys()[obj])
	var title := "ROUT" if obj_names.is_empty() else " + ".join(obj_names)
	var limit_str := "no limit" if session.round_limit() <= 0 else "limit: %d rounds" % session.round_limit()
	lines.append("Mission: %s      (round %d, %s)" % [title, session.mission.rounds_elapsed + 1, limit_str])
	if session.objectives().is_empty():
		lines.append("  ROUT     defeat all hostile units")
	else:
		for obj in session.objectives():
			match obj:
				MissionRules.Objective.ROUT:
					lines.append("  ROUT     defeat all hostile units")
				MissionRules.Objective.CAPTURE:
					var any_zone := false
					for zname in session.zones():
						var z: Dictionary = session.zones()[zname]
						if z.get("kind") == ZoneManager.Kind.CAPTURE:
							lines.append("  CAPTURE  \"%s\"  %s" % [zname, _format_cells(z.get("cells", []))])
							any_zone = true
					if not any_zone:
						lines.append("  CAPTURE  (no zone painted)")
				MissionRules.Objective.EXTRACT:
					var any_zone := false
					for zname in session.zones():
						var z: Dictionary = session.zones()[zname]
						if z.get("kind") == ZoneManager.Kind.EXTRACTION:
							lines.append("  EXTRACT  \"%s\"  %s" % [zname, _format_cells(z.get("cells", []))])
							any_zone = true
					if not any_zone:
						lines.append("  EXTRACT  (no zone painted)")
	for cond in session.lose_conditions():
		lines.append("  FAIL IF  %s" % MissionRules.defeat_reason(cond))
	var progress := _progress_lines(session)
	if not progress.is_empty():
		lines.append("  Progress:")
		lines.append_array(progress)
	return "\n".join(lines)

# The briefing's own rows (#46): MissionStatusPanel.briefing is the ONE wording of a mission's
# progress, so a driver reads it in the words the player does. Its labels never enter a tree here,
# so each is freed the moment its text is read.
static func _progress_lines(session) -> Array[String]:
	var out: Array[String] = []
	var board: BoardContext = session._board()
	for row: MissionStatusPanel.Row in MissionStatusPanel.briefing(session.mission, board):
		out.append("    " + row.label.text)
		row.label.free()
	return out

static func _format_cells(cells: Array) -> String:
	var list: Array[Vector2i] = []
	for c in cells:
		if c is Vector2i:
			list.append(c)
	list.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.y < b.y if a.y != b.y else a.x < b.x
	)
	var parts: Array[String] = []
	for c in list:
		parts.append("(%d,%d)" % [c.x, c.y])
	return " ".join(parts)

# ---- affordances (#613) ----
#
# What a unit may do, in place of making the caller guess a cell and be refused. A move range is a
# REGION, so it prints grouped by row -- "y=13: 19-23" shows the shape of where you may go, which a
# flat list of forty (x,y) pairs does not, and costs about half the bytes. Deliberately NOT
# _format_cells, which stays the spelling for an ENUMERATION (the mission block's zone cells, read
# off one at a time); the two answer different questions and the split is declared rather than
# accidental.

static func render_legal_moves(session, handle: String) -> String:
	var res: Dictionary = session.legal_moves(handle)
	if not res.ok:
		return "> ERROR: " + str(res.error)
	var head := "moves %s from (%d,%d): %d cells" % [res.unit, res.from.x, res.from.y, res.cells.size()]
	var body := _cell_rows(res.cells)
	if not res.leashed.is_empty():
		# Named, because "too far to walk" and "your leader is too far" want different fixes.
		body += "\n  outside leader range (%d): %s" % [res.leashed.size(), _cell_rows(res.leashed).strip_edges()]
	if not res.stranding.is_empty():
		# A leader's: walkable, and refused because a squadmate could not follow there (#1069).
		body += "\n  would strand a squadmate (%d): %s" % [res.stranding.size(), _cell_rows(res.stranding).strip_edges()]
	return head + "\n" + body


static func render_legal_targets(session, handle: String, attack_name := "") -> String:
	var res: Dictionary = session.legal_targets(handle, attack_name)
	if not res.ok:
		return "> ERROR: " + str(res.error)
	var verb := "watch spots for" if res.get("watch", false) else "targets"
	if res.aims.is_empty():
		return "%s %s with %s from (%d,%d): none" % [verb, res.unit, res.attack, res.from.x, res.from.y] \
				+ _render_sources(res.get("sources", {}))
	var lines: Array[String] = ["%s %s with %s from (%d,%d): %d aims" % [verb, res.unit, res.attack, res.from.x, res.from.y, res.aims.size()]]
	# A directional attack's aim is its FACING: every cell of one facing fires the same stamp, so the
	# facing prints once, at its first cell, with a count of the cells that aim the same way.
	var order: Array[String] = []
	var first: Dictionary = {}
	var more: Dictionary = {}
	for aim: Dictionary in res.aims:
		var key: String = str(aim.facing) if aim.has("facing") else str(aim.cell)
		if first.has(key):
			more[key] += 1
			continue
		order.append(key)
		first[key] = aim
		more[key] = 0
	for key in order:
		var aim: Dictionary = first[key]
		var where := "(%d,%d)" % [aim.cell.x, aim.cell.y]
		if aim.has("facing"):
			where += " facing %s" % aim.facing
		var line: String
		if res.get("watch", false):
			var now: String = ("fires at once on " + ", ".join(aim.standing)) if not aim.standing.is_empty() \
					else "nobody in it now"
			line = "  %s watches %s; %s" % [where, _format_cells(aim.footprint), now]
		elif aim.ground_only:
			line = "  %s hits no unit, only the ground" % where
		else:
			line = "  %s hits %s" % [where, ", ".join(aim.victims)]
		if more[key] > 0:
			line += "  (+%d more cells aim this way)" % more[key]
		lines.append(line)
	return "\n".join(lines) + _render_sources(res.get("sources", {}))


# The aim's materia sources (#699), the cells the game outlines while this attack is aimed: one line,
# each source cell with the elements it offers, or nothing when there are none.
static func _render_sources(sources: Dictionary) -> String:
	if sources.is_empty():
		return ""
	var cells: Array[Vector2i] = []
	cells.assign(sources.keys())
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.y < b.y if a.y != b.y else a.x < b.x
	)
	var parts: Array[String] = []
	for c: Vector2i in cells:
		var names: Array[String] = []
		for e: Elemental.Element in sources[c]:
			names.append(Elemental.display_name(e))
		parts.append("(%d,%d) %s" % [c.x, c.y, "+".join(names)])
	return "\n  materia sources within a walk: " + ", ".join(parts)


# The turn's own state, on EVERY frame including the failures -- a refusal is exactly when the
# caller needs to know whose turn it is and what is already spent.
static func render_status(session) -> String:
	if session == null:
		return "[no board]"
	var st: Dictionary = session.status()
	var parts: Array[String] = ["turn=" + str(st.faction)]
	if st.get("pre_mission", false):
		parts.push_front("phase=PRE_MISSION")
	if str(st.active_squad) == "":
		parts.append("active=none")
	else:
		parts.append("active=%s(%d queued)" % [str(st.active_squad), int(st.queued)])
	if not st.free.is_empty():
		parts.append("free=" + ",".join(st.free))
	if not st.acted.is_empty():
		parts.append("acted=" + ",".join(st.acted))
	return "[" + "  ".join(parts) + "]"


# Grouped by row, contiguous runs collapsed: "y=13: 19-23 25".
static func _cell_rows(cells: Array) -> String:
	var by_row := {}
	for c in cells:
		if not (c is Vector2i):
			continue
		var row: int = (c as Vector2i).y
		if not by_row.has(row):
			by_row[row] = [] as Array[int]
		by_row[row].append((c as Vector2i).x)
	var rows := by_row.keys()
	rows.sort()
	var lines: Array[String] = []
	for row in rows:
		var xs: Array = by_row[row]
		xs.sort()
		var runs: Array[String] = []
		var i := 0
		while i < xs.size():
			var j := i
			while j + 1 < xs.size() and int(xs[j + 1]) == int(xs[j]) + 1:
				j += 1
			runs.append(str(xs[i]) if j == i else "%d-%d" % [int(xs[i]), int(xs[j])])
			i = j + 1
		lines.append("  y=%d: %s" % [int(row), " ".join(runs)])
	return "\n".join(lines)


static func _unit_line(session, unit: Unit) -> String:
	var fac := "P"
	if unit.get_faction() == Team.Faction.ENEMY:
		fac = "E"
	elif unit.get_faction() != Team.Faction.PLAYER:
		fac = "O"
	var squad_tag := "solo"
	if unit.has_squad():
		squad_tag = "%s%s" % [session._squad_label(unit.squad), "(lead)" if unit.is_leader() else ""]
	var wep := "(unarmed)"
	if unit.has_equipped_weapon():
		wep = _weapon_str(unit.get_equipped_weapon(), unit)
	var state := _conditions(unit, session._board())
	# Whose watch the "!" cells belong to, and what it fires (#413). Named on the unit line rather
	# than in a second block: the footprint is on the board, this says who is behind it.
	if unit.watch != null and unit.watch.is_armed() and unit.watch.is_anchored(unit.movement.cell):
		state += "  [WATCHING %s: %s]" % [unit.watch.attack.display_name if unit.watch.attack != null else "?",
				_lane_str(unit.watch)]
	return "%s %s  %s  hp%d/%d  %s  %s%s%s" % [
		session.handle_for(unit), unit.get_unit_name(), fac,
		unit.get_current_hp(), unit.get_max_hp(),
		squad_tag, wep, _kit_tags(unit), state,
	]

# The inspect dock's header job and its ability list (#1662), named only when the unit has either, so
# a plain unit's line costs nothing more.
static func _kit_tags(unit: Unit) -> String:
	var s := ""
	if not unit.unit_instance.jobs.is_empty():
		s += "  job " + UnitInfoPanelControl.jobs_text(unit)
	var names: Array[String] = []
	for ability in unit.get_live_abilities():
		names.append(ability.display_name)
	if not names.is_empty():
		s += "  abilities " + ", ".join(names)
	return s

# Where a watch reaches (#1662): each path the shot walks as its first and last cell, then the count,
# since a body standing in the lane draws its letter beside the "!" and a downed one's "v" replaces it.
static func _lane_str(watch: Watch) -> String:
	var parts: Array[String] = []
	var count := 0
	for path: Array in watch.paths():
		if path.is_empty():
			continue
		var a: Vector2i = path[0]
		var b: Vector2i = path[path.size() - 1]
		parts.append("(%d,%d)" % [a.x, a.y] if path.size() == 1 else "(%d,%d)-(%d,%d)" % [a.x, a.y, b.x, b.y])
		count += path.size()
	return "%s, %d cell%s" % ["; ".join(parts), count, "" if count == 1 else "s"]

# What a unit is standing in (#1236): the facts the inspect panel's badges and state icons show,
# read off the same fields. A downed body's clock, Wounded, Crisis, its element states, and every
# limb that is not its own.
static func _conditions(unit: Unit, board: BoardContext) -> String:
	var parts: Array[String] = []
	if unit.awaits_rescue():
		# What it is, then the countdown that kills it first (#1779): a downed body can drown.
		var word := "DOWNED" if unit.is_downed() else "DROWNING"
		if unit.rescue_turns() > 0:
			word += " (%s in %d)" % ["drowns" if unit.drowns_first() else "dies", unit.rescue_turns()]
		parts.append(word)
	elif unit.wears_wounded():
		parts.append("WOUNDED")
	if unit.in_crisis:
		parts.append("CRISIS")
	for state in GasRules.states_of(unit, board):   # a state held only while standing there too (#1319)
		if state != Elemental.State.NONE:
			parts.append(Elemental.state_display_name(state))
	var inst := unit.unit_instance
	for slot: UnitInstance.LimbSlot in UnitInstance.LimbSlot.values():
		match inst.limbs[slot].state:
			UnitInstance.LimbState.EMPTY:
				parts.append("no %s" % UnitInstance.LIMB_FULL[slot].to_lower())
			UnitInstance.LimbState.PROSTHETIC:
				parts.append("prosthetic %s" % UnitInstance.LIMB_FULL[slot].to_lower())
	return "" if parts.is_empty() else "  [%s]" % ", ".join(parts)

static func _weapon_str(e: EquippableData, wielder: Unit) -> String:
	var rune := e as RuneData
	if rune != null:
		return _rune_str(rune, wielder)
	var inst := e as WeaponInstance
	if inst == null or inst.template == null:
		return "(equip)"
	var w := inst.template
	var body := UnitState.of(wielder)
	# The main this weapon FIRES (#1365): a mod's replacement or the tank's empowered form, read where
	# the menu, Reach and the resolver read it. Named when it is not the family's own, so the name the
	# `attack` verb takes is on the line.
	var main: WeaponAttackData = inst.effective_main(body)
	var main_power: int = main.power if main != null else 0
	# A watch main is the `overwatch` verb's, never `attack`'s (#1440), so the line says which.
	var main_watches := main != null and inst.effective_can_overwatch(body, main)
	# Show the GEOMETRY, not just the weapon_type enum — two "CHAINSWORD"s can be a wildly different
	# shape (an omnidirectional point attack at range vs a one-cell-deep cleave), which decides reach
	# AND who can counter. Hiding it once made a correct no-counter look like a bug.
	var s: String = WeaponData.WeaponType.keys()[w.weapon_type]
	if main != null and main != w.main_attack:
		s += " " + main.display_name
	if main_watches:
		s += " (watch)"
	s += " pow%d %s" % [main_power, _pattern_str(main)]
	# The composed answers, mods included, as the resolver reads them (#1365).
	for element in inst.get_elements(body, main):
		s += "/" + Elemental.Element.keys()[element]
	if main != null and main.can_ever_counter(main_watches):
		s += "/ctr"
	if main != null and inst.effective_hits_allies(body, main):
		s += "/ff"   # friendly-fire: its blast hits allies in range too
	# Its live state in the family's own words (#663) -- a dry magazine or a sprung spear gates the next
	# order, and the ring shows the same count off the same answer (#1045).
	var status := inst.status_text()
	if status != "":
		s += " [%s]" % status
	# Every other attack BY NAME, off the unit's live views rather than the template's extras, so a
	# mod-granted attack lists and a watch-only one reads as a watch -- the names `attack` and
	# `overwatch` take (#615). A weapon counters with its main alone, so no alternate carries /ctr.
	if wielder != null:
		for attack: AttackData in wielder.get_weapon_secondary_attacks():
			s += "; " + _attack_str(inst, wielder, attack, false)
		for attack: AttackData in wielder.overwatch_attacks():
			s += "; watch: " + _attack_str(inst, wielder, attack, false)
	return s

# A rune gets the same treatment the weapon branch above gets, for the reason stated there (#614):
# a line naming only the rune's SIZE hides power, reach and who can counter, which is most of what
# a carving is. Lists the CATALOGUE (choice_attacks) rather than the channelable subset, and marks
# what cannot fire with its own reason — the law RuneData.choice_attacks states for the menu.
static func _rune_str(rune: RuneData, wielder: Unit) -> String:
	var head := "rune[%s x%d]" % [RuneData.Size.keys()[rune.size], rune.inscriptions.size()]
	if wielder == null:
		return head
	var parts: Array[String] = []
	for attack in rune.choice_attacks(wielder.state):
		parts.append(_attack_str(rune, wielder, attack, attack.can_ever_counter(rune.effective_can_overwatch(wielder.state, attack))))
	if parts.is_empty():
		return head
	return head + "  " + "; ".join(parts)

# One attack by name, for a carving or a weapon's alternate: the name is what `attack` takes.
static func _attack_str(source: EquippableData, wielder: Unit, attack: AttackData, counters: bool) -> String:
	var s := "%s pow%d %s" % [attack.display_name, attack.power, _pattern_str(attack)]
	# A carving's element is what its recipe DELIVERS -- the tags the resolver reacts on.
	# elemental_damage_type is WeaponAttackData-only; reading it on a carving is a runtime error.
	var carving := attack as TransmutationData
	if carving != null:
		for element: Elemental.Element in carving.get_elements():
			s += "/" + Elemental.Element.keys()[element]
	# A swing's are its weapon's answer, the authored one plus what fitted mods add (#1365).
	var swing := attack as WeaponAttackData
	var weapon := source as WeaponInstance
	if swing != null and weapon != null:
		for element in weapon.get_elements(wielder.state, swing):
			s += "/" + Elemental.Element.keys()[element]
	# heals/deals_no_damage reinterpret the power printed above, so a line without them misreads.
	if attack.heals:
		s += "/heal"
	if attack.deals_no_damage:
		s += "/nodmg"
	if counters:
		s += "/ctr"
	if source.effective_hits_allies(wielder.state, attack):
		s += "/ff"
	var reason := source.attack_block_reason(wielder.state, attack)
	if reason != "":
		s += " (blocked: %s)" % reason
	return s

# Range plus shape (#803, re-split at #808 -- the range is the attack's, the shape its own resource).
# A self-anchored attack is "Facing[...]"; an anchored one keeps the "Manhattan[min-max+]" spelling
# and adds its stamp only when it covers more than the aimed cell.
static func _pattern_str(a: AttackData) -> String:
	if a == null:
		return "melee[1]"
	var shape := a.attack_shape
	if a.is_directional():
		return "Facing[%s]" % (_stamp_str(shape) if shape != null else "@")
	var s := "Manhattan[%d-%d%s]" % [a.min_range, a.max_range, ("+" if a.max_and_a_half else "")]
	if shape != null:
		var covered := shape.tiles()
		if covered.size() != 1 or covered[0] != Vector2i.ZERO:
			s += " " + _stamp_str(shape)
	return s


# The stamp as rows, forward-most first, '/' between rows: '#' a covered cell, '.' a gap, and the
# centre '@' when covered or '+' when not, so the orientation reads. The box always includes the
# centre. A cleave is "###/.+.", a three-cell line "#/#/#/+", a cross ".#./#@#/.#.".
static func _stamp_str(p: AttackShape) -> String:
	var lo := Vector2i.ZERO
	var hi := Vector2i.ZERO
	var covered := p.tiles()
	for c in covered:
		lo = Vector2i(mini(lo.x, c.x), mini(lo.y, c.y))
		hi = Vector2i(maxi(hi.x, c.x), maxi(hi.y, c.y))
	var rows: PackedStringArray = []
	for y in range(lo.y, hi.y + 1):
		var row := ""
		for x in range(lo.x, hi.x + 1):
			var c := Vector2i(x, y)
			var filled := covered.has(c)
			if c == Vector2i.ZERO:
				row += "@" if filled else "+"
			else:
				row += "#" if filled else "."
		rows.append(row)
	return "/".join(rows)
