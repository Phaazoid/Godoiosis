class_name TransmutationData
extends AttackData

# An inscribed alchemy circle carved onto a rune -- the thing that actually fires. Since Deep Alchemy
# Phase 2 (docs/design/deep-alchemy.md -> What is built) it is a RECIPE in codev's notation: verbs
# with substances as their arguments, `Break(F, A) + Push(F2)`. CarvingRecipe parses it; everything
# below reads that parse:
#   cost      -- verbs, what a rune spends to hold it
#   demand    -- depth: per element, the most atoms any one verb works on (#1530), what the wielder's
#                aura must cover
#   delivered -- what the last delivering verb leaves at the target: the hit's element, and the
#                elements its damage scales off (once each)
# Shape, range, shove, power and states stay AUTHORED on AttackData; verbs never move geometry.
# Where its caster is empowered it may fire an authored EMPOWERED FORM instead (#695, EmpoweredForm):
# a delta laid over this carving, chosen in the pass by Materia.form_choice.
# NOT equippable itself -- it lives in a RuneData's `inscriptions`.

@export var recipe: String = "":
	set(value):
		recipe = value
		_parsed = null
@export var popup: String = ""
@export var icon: Texture2D
# How many rounds a Still or Quicken in the recipe marks the cells it strikes (#1311): a mark laid this
# round covers this round's tick and the next ones, this many in all. Read only by a recipe with one.
@export_range(1, 9) var time_rounds: int = 2
# materia: casting needs no fuel (ratified 2026-08-29). A verb whose argument is not present
#   fizzles -- CellSubstances.fizzle_reason, asked with the cell the cast is made from.

# What this carving becomes where its caster is empowered (#695): a delta laid over it, held inside
# this file. Null = no form, and the +1 fallback (base_damage) applies instead.
@export var empowered: EmpoweredForm = null:
	set(value):
		if empowered != null and empowered.changed.is_connected(_drop_form):
			empowered.changed.disconnect(_drop_form)
		empowered = value
		_form = null

# Set on a DERIVED form only: the carving it was laid over. A form never forms again.
var form_of: TransmutationData = null

var _parsed: CarvingRecipe
var _parsed_against := -1   # the SubstanceCatalog.version _parsed read
var _form: TransmutationData = null


# The derived carving this one fires where its caster is empowered, or null with no form (#695).
# ONE object per carving until an edit (an AI key compares instance ids): built on first ask and
# dropped when this carving or its delta emits `changed`, which every dev-tools writer does.
func empowered_carving() -> TransmutationData:
	if empowered == null:
		return null
	if _form == null:
		_form = duplicate() as TransmutationData   # shallow: shapes, looks and payload stay shared
		_form.empowered = null
		_form.form_of = self
		empowered.lay_over(_form)
		if not changed.is_connected(_drop_form):
			changed.connect(_drop_form)
		if not empowered.changed.is_connected(_drop_form):
			empowered.changed.connect(_drop_form)
	return _form


func _drop_form() -> void:
	_form = null


# The elements a caster must ALL be empowered in for the form to fire (#695 R1): the delta's own
# checklist, or, left empty, what the hit delivers -- the set base_damage's +1 reads.
func form_requires() -> Array[Elemental.Element]:
	if empowered != null and not empowered.requires.is_empty():
		return empowered.requires
	return damage_elements()


# Does the form fire for a caster empowered in `empowered_in`? Never without a form, and never for a
# carving that requires nothing (one delivering nothing with an empty checklist): binary, as canon
# says empowerment is. Materia.form_choice is the one caller that composes the ground and the vial.
func form_fires(empowered_in: Array[Elemental.Element]) -> bool:
	if empowered == null:
		return false
	var needed := form_requires()
	if needed.is_empty():
		return false
	for element: Elemental.Element in needed:
		if not empowered_in.has(element):
			return false
	return true


# The parse, cached until the recipe text or the substance catalog changes (#1622) -- the channel
# ladder runs inside queue-time gating and the AI's candidate probe, so it must not re-parse per call.
func parsed() -> CarvingRecipe:
	if _parsed == null or _parsed_against != SubstanceCatalog.version:
		_parsed = CarvingRecipe.parse(recipe)
		_parsed_against = SubstanceCatalog.version
	return _parsed


# The marks this carving lays on each cell it strikes (#1311): substance -> Pace.mark(kind, time_rounds).
# Empty for a recipe with no Still or Quicken, which is every carving but the time pair's.
func time_marks() -> Dictionary[String, Vector2i]:
	var marks: Dictionary[String, Vector2i] = {}
	var paces := parsed().paces()
	for id: String in paces:
		marks[id] = Pace.mark(paces[id], time_rounds)
	return marks


# Why the recipe cannot be carved, or "" -- the parse's own words.
func recipe_error() -> String:
	return parsed().error


# What this carving asks of each element (its hungriest verb's atoms, per element).
func demand() -> Dictionary[Elemental.Element, int]:
	return parsed().demand()


func demand_of(element: Elemental.Element) -> int:
	return parsed().demand().get(element, 0)

func tier() -> int:
	return distinct_elements().size()

# The elements the recipe asks for, first-seen order -- ties in primary_element go to the first named.
func distinct_elements() -> Array[Elemental.Element]:
	var result: Array[Elemental.Element] = []
	result.assign(parsed().demand().keys())
	return result

# Capacity a rune spends to hold this carving: its verbs (Phase 2, 2026-10-11 -- each verb brings its
# own argument slots, so counting the arguments too would count one carving twice). Derived from the
# recipe, never author-set (#60).
func cost() -> int:
	return parsed().verb_count()


# The elements a hit's damage scales off: those in what it delivers, ONCE each, so a one-element hit
# scales exactly as a one-sigil carving did. First-seen order.
func damage_elements() -> Array[Elemental.Element]:
	return parsed().damage_elements()

# The elements a materia source must offer to empower this carving, what the aim's source outline (#699)
# marks: a formed carving's form_requires (form_fires' checklist), a formless one's delivered elements
# (what base_damage's +1 reads), none for a damageless formless carving. A derived form asks its base.
func empowering_elements() -> Array[Elemental.Element]:
	if form_of != null:
		return form_of.empowering_elements()
	if empowered != null:
		return form_requires()
	var none: Array[Elemental.Element] = []
	if deals_no_damage:
		return none
	return damage_elements()

# Aura scaling: power + the wielder's aura in each element of what this carving delivers, once each
# (Fireball's flame scales off fire once). A wildcard-covered (0-aura) element adds nothing.
# A utility carving (#126) skips the scaling entirely: aura still GATES channeling, it just
# never adds damage to a damageless effect.
#
# `empowered_in` (#694) is the elements the caster may draw materia from where they stand — PASSED,
# never looked up, because a carving has no board and must not grow one (Law #4). It is +1
# EFFECTIVE aura in each delivered element it matches, the same once-each the wielder's aura gets.
#
# It is SCALING ONLY. Nothing here may reach the channeling ladder below: the anchor, the deficit
# and the wildcard pools all read wielder.get_element_aura directly, and RuneData.can_equip_reason
# derives from channel_block_reason — so leaving that accessor alone is what keeps empowerment out
# of all three at once. Never make get_element_aura position-aware.
#
# `air` is the board's atmosphere bonus (#1324, Atmosphere.bonus_of), passed for empowered's reason.
# It is added after the damageless guard, so a utility carving stays at 0, and floored there.
#
# A FORM REPLACES THE +1 (#695 R2): a carving with an empowered form, and the form itself, take none,
# however partly the caster is empowered. Only a formless carving reads `empowered_in`.
func base_damage(wielder: UnitState, empowered_in: Array[Elemental.Element] = [], air := 0) -> int:
	if deals_no_damage:
		return 0
	var scaling := plus_one_elements(empowered_in).size()
	for e: Elemental.Element in damage_elements():
		scaling += wielder.get_element_aura(e)
	return maxi(0, power + scaling + air)


# The elements that each add 1 where the caster is empowered in `empowered_in`: base_damage's own
# count, named so a readout can say WHICH (#1319 slice 5). None for a carving with a form, or for the
# form itself: a form replaces the +1.
func plus_one_elements(empowered_in: Array[Elemental.Element]) -> Array[Elemental.Element]:
	var counted: Array[Elemental.Element] = []
	if empowered != null or form_of != null:
		return counted
	for e: Elemental.Element in empowering_elements():
		if empowered_in.has(e):
			counted.append(e)
	return counted

# --- Channeling: anchor + wildcards (dev, 2026-08-10 — REPLACES the 2026-07-04 temper/leeway
# model; repeal record in transmutation-model-proposal.md -> Temper & channeling) ---
# The temper no longer gates channeling AT ALL — it clamps what can be INSCRIBED (RuneData) and
# keys pool B below, nothing else. Lore: runestone is alkahest fallout, tunable to any element.
# Two rules:
#   ANCHOR    — real aura >= 1 in at least one of THIS CARVING's elements. Wildcards never
#               substitute. (Subsumes the Rebecca rule per-carving; a maim-taxed pool at 0
#               loses the anchor.)
#   COVERAGE  — total deficit <= wildcard capacity. Two pools that NEVER stack, so capacity is
#               whichever is better: every rune grants +1 (pool A); a rune tempered in an
#               element you hold grants your SPARE temper aura instead (pool B) — spare, not
#               all, so a carving's own temper demand is measured against capacity first.
# No strain, no HP price, nothing spent — aura is a stat measured against, never a resource
# (fork 3). The old strain math (recoil HP per forced point) left the system entirely; it is
# preserved in the "strain as a job ability" issue if it ever returns as a job passive.

# Summed aura shortfall across ALL the carving's elements — what wildcards must cover.
func total_deficit(wielder: UnitState) -> int:
	var deficit := 0
	for e in distinct_elements():
		deficit += maxi(0, demand_of(e) - wielder.get_element_aura(e))
	return deficit

# max(pool A, pool B): the universal +1, or spare temper aura on a matching rune — never both.
func wildcard_capacity(wielder: UnitState, temper: Elemental.Element) -> int:
	var spare := wielder.get_element_aura(temper) - demand_of(temper)
	return maxi(1, spare)

# THE channeling ladder, and the only one (#166). It answers WHY rather than just whether, so the
# menu can grey a carving and say what it needs — the boolean below is derived from it, which is
# what stops the refusal and its explanation from ever drifting apart (Law #4; #108's lesson that a
# seam unable to say what content needs grows a second one). "" = channelable.
#
# Every refusal branch builds its string only on the way out, so the success path — the one that
# runs inside queue-time gating and the AI's candidate probe — allocates nothing.
func channel_block_reason(wielder: UnitState, temper: Elemental.Element) -> String:
	var anchored := false
	for e in distinct_elements():
		if wielder.get_element_aura(e) >= 1:
			anchored = true
			break
	if not anchored:
		return "Needs aura in %s" % _element_list_text()
	var deficit := total_deficit(wielder)
	var capacity := wildcard_capacity(wielder, temper)
	if deficit > capacity:
		return "Needs %d wildcard%s (have %d)" % [deficit, "" if deficit == 1 else "s", capacity]
	return ""

func can_channel(wielder: UnitState, temper: Elemental.Element) -> bool:
	return channel_block_reason(wielder, temper).is_empty()


# The channelling verdict as ONE sentence, whichever way it falls (#1019) -- what a readout prints
# beside the ring, so the picture's marks and the words under it come from one walk.
#
# THE LADDER IS ASKED FIRST AND ITS ANSWER IS RETURNED VERBATIM. The positive half is built only when
# the ladder comes back empty, which is can_channel's own derivation one line up: worded
# independently, a refusal and its explanation are two answers to one question and drift the first
# time either is edited (Law #4; #166's whole reason for the ladder existing).
func aura_text(wielder: UnitState, temper: Elemental.Element) -> String:
	var refusal := channel_block_reason(wielder, temper)
	if refusal != "":
		return refusal
	# THE WHOLE POOL IS WHAT DAMAGE READS (#1319 D7): the wielder's aura in each element the hit scales
	# off, once each -- base_damage's own count. Aura in an element it only spends is not damage.
	var pools: Array[String] = []
	var scaling := 0
	for e: Elemental.Element in damage_elements():
		var depth := wielder.get_element_aura(e)
		if depth > 0:
			pools.append("%s %d" % [Elemental.display_name(e), depth])
			scaling += depth
	# A utility carving suppresses scaling outright, so its aura buys nothing and claiming a number
	# here would promise damage the resolver never adds (deals_no_damage, #126).
	if scaling == 0 or deals_no_damage:
		return "Channels on %s." % demand_text()
	var named := pools[-1]
	if pools.size() > 1:
		named = "%s and %s" % [", ".join(pools.slice(0, -1)), pools[-1]]
	return "Channels on %s. Your %s add%s %d damage." % [demand_text(), named,
			"s" if pools.size() == 1 else "", scaling]


# HOW COMFORTABLY this channels, which is the THIRD answer the ladder already computes and throws
# away (#1022, dev: *"red for pressure spray since the unit cannot cast, yellow for zap cannon since
# it can only be cast with the extra slot, none for fireball since it can be comfortably cast"*).
#
# IT LIVES HERE RATHER THAN ON THE CARD for #166's own reason, one rung further up: a surface can
# only grey what the data layer can explain, and a card re-deriving total_deficit/wildcard_capacity
# for itself would be a second answer to *how close to the line is this* -- one that goes on saying
# "comfortable" the first time either pool's rule is edited.
#
# NOBODY CARRYING IT READS AS CLEAR, matching the card's own "no verdict" state: channeling is a
# property of the PAIRING, so with one half missing there is no discomfort to report.
enum Channel { CLEAR, WILDCARD, REFUSED }


func channel_state(wielder: UnitState, temper: Elemental.Element) -> Channel:
	if wielder == null:
		return Channel.CLEAR
	if channel_block_reason(wielder, temper) != "":
		return Channel.REFUSED
	# A DEFICIT WITH NO REFUSAL means the wildcards are carrying it -- the ladder passed COVERAGE, so
	# the shortfall is real and something is paying for it that the recipe did not ask for.
	return Channel.WILDCARD if total_deficit(wielder) > 0 else Channel.CLEAR

# "Fire or Earth" — the anchor refusal names what would open the carving.
func _element_list_text() -> String:
	var names: Array[String] = []
	for e in distinct_elements():
		names.append(Elemental.display_name(e))
	return " or ".join(names)

# What the recipe asks of the wielder, in words ("Fire 3, Air 1").
func demand_text() -> String:
	var parts: Array[String] = []
	for e in distinct_elements():
		parts.append("%s %d" % [Elemental.display_name(e), demand_of(e)])
	return ", ".join(parts)

# The HIT half alone: what this carving does, with neither its recipe nor its wildcard count
# (#1022). Split out because the rune card's rows draw both of those as MARKS -- the recipe as cost
# bars, the wildcards as the row's own tint -- and printing them again underneath would be the same
# fact twice on one row. Extracted rather than re-spelled, so "Damage 11, Blunt (unit)" exists once
# and the hover readout below and the row cannot word it two ways.
func effect_text(wielder: UnitState) -> String:
	return "%s %s" % [hit_text(base_damage(wielder), delivered_kind()), targets_text()]

# What this carving DOES for this wielder, for the menu's hover readout (#166) — the carving's
# answer to the role ArmorData.mechanical_text plays for a worn piece. Itemized per wielder because
# both numbers depend on them: damage scales off their aura, wildcards off their gaps. The EFFECT leads
# and the recipe is not here (#1319 D1): the formula is the rune card's own `Recipe:` line.
func mechanical_text(wielder: UnitState, _temper: Elemental.Element) -> String:
	var text := _summary_text(wielder)
	var form_line := form_text(wielder)
	return text if form_line == "" else "%s\n%s" % [text, form_line]

# The first line: the effect, then the wildcards it leans on.
func _summary_text(wielder: UnitState) -> String:
	var parts: Array[String] = [effect_text(wielder)]
	var deficit := total_deficit(wielder)
	if deficit > 0:
		parts.append("Wildcards %d" % deficit)
	return "  ·  ".join(parts)

# What `reading`'s air moves this carving by, per substance it draws from the air (#1324): the one
# composition the pass stamps and every readout words. Nothing for a carving that deals no damage.
func air_steps(reading: Dictionary) -> Dictionary[String, int]:
	if deals_no_damage:
		return {} as Dictionary[String, int]
	return Atmosphere.steps_for(parsed(), reading)

# "Fireball +2 here" (#1319): what the board's air does to this carving, before any cell is known.
# "" where the air moves it by nothing. A gas on the caster's cell can move the hit further.
func air_line(reading: Dictionary) -> String:
	var bonus := Atmosphere.bonus_of(air_steps(reading))
	if bonus == 0:
		return ""
	return "%s %+d here" % [display_name if display_name != "" else recipe, bonus]

# The readout where there is NO BOARD (#1319): the gear hover and the rune card. mechanical_text's
# lines with what the carving needs beyond the air between them (CellSubstances.needs_text), since no
# cell is there to fizzle it. With nobody holding it, the needs line and the form's, unnumbered.
func boardless_text(wielder: UnitState) -> String:
	var lines: Array[String] = []
	if wielder != null:
		lines.append(_summary_text(wielder))
	var needs := CellSubstances.needs_text(self, wielder)
	if needs != "":
		lines.append(needs)
	var form_line := form_text(wielder)
	if form_line != "":
		lines.append(form_line)
	return "\n".join(lines)

# What this carving becomes where its caster is empowered (#695), as one line for every readout that
# names it: "Beside a source of Fire: becomes Fireburst (Damage 8)". "" with no form, or with one that
# can never fire. The number is the form's own (it takes no +1), so it needs a wielder; the kind is
# left off because a form cannot change it.
func form_text(wielder: UnitState) -> String:
	var form := empowered_carving()
	var needed := form_requires()
	if form == null or needed.is_empty():
		return ""
	var line := "Beside a source%s of %s: becomes %s" % [
			"s" if needed.size() > 1 else "", form_requires_text(), form.display_name]
	if wielder != null and not form.deals_no_damage:
		line += " (%s)" % form.hit_text(form.base_damage(wielder), form.delivered_kind()).get_slice(",", 0)
	elif form.state_text() != "":
		line += " (%s)" % Elemental.effect_text(form.applies_state, form.state_amount)
	return line

# form_requires in words, "Fire and Air": the one spelling the readout line and the queue's chip share.
func form_requires_text() -> String:
	var names: Array[String] = []
	for e in form_requires():
		names.append(Elemental.display_name(e))
	return " and ".join(names)

# Load-time guard: the recipe parses, and is small enough to ever fit on a rune (the largest
# circle cap, L, is the global ceiling -- RuneData owns the per-size knobs).
func is_legal() -> bool:
	return parsed().is_legal() and cost() <= RuneData.max_circle_cap()

# The most-demanded element sets the headline identity, and a rune's temper (Fire 3 / Air 1 is fire).
func primary_element() -> Elemental.Element:
	var best := Elemental.Element.NONE
	var best_count := 0
	for e in distinct_elements():
		var count := demand_of(e)
		if count > best_count:
			best = e
			best_count = count
	return best

# Outgoing hit tags for the combinatrix: the element each delivered substance carries (flame is
# FIRE, lightning SHOCK, ice ICE -- SubstanceMap read backwards). Replaces the old flourish table.
func get_elements() -> Array[Elemental.Element]:
	return parsed().hit_elements().duplicate()


# A carving's authored elements ARE its outgoing tags (#900) -- derived from the recipe rather than
# stored, so a carving that delivers lightning is a shock attack and the Attack Editor's look section
# appears with it. Nothing else to compose: a carving carries no mods.
func authored_elements() -> Array[Elemental.Element]:
	return get_elements()


# Where a carving's own fields sit in the Attack Editor's form (#825). The recipe gets a SECTION
# rather than a row inside Identity: it is the carving's whole grammar, its bespoke UI carries the
# derived readouts, and what it resolves to is the first thing worth seeing after the name.
static func property_sections() -> Array[Dictionary]:
	var sections := AttackData.property_sections()
	AttackData.in_section(sections, "Identity", PackedStringArray(["popup", "icon"]))
	sections.insert(1, {"title": "Recipe", "fields": PackedStringArray(["recipe", "time_rounds"])})
	sections.append({"title": "Empowered form", "fields": PackedStringArray(["empowered"])})
	return sections


# The carving's own rows (#473). The recipe gets a bespoke row with live readouts in the Attack
# Editor, and still owes text -- the editor tips the block it draws. AttackData's shared fields merge in.
static func property_tips() -> Dictionary:
	var tips := AttackData.property_tips()
	tips.merge({
		"popup": "Floating text shown over the target when this carving lands. Blank = nothing.",
		"icon": "The carving's icon in the rune and attack menus.",
		"recipe": "The carving in codev's notation: verbs with substances as their arguments, joined by +. Break(F, A) + Push(F2) frees fire from the air and pushes the flame. Break and Bind take two arguments; Extract, Infuse, Push, Pull, Spread, Focus, Quicken and Still take one. Each verb costs one slot of rune capacity; the aura the wielder must cover is, per element, the most atoms any one verb works on (its arguments together); what the last verb leaves at the target is what the hit carries and scales off.",
		"time_rounds": "How many rounds a Still or Quicken in the recipe holds or hurries what it names in the cells this carving strikes. 2 = this round's end and the next. Does nothing for a recipe without either verb.",
		"empowered": "What this carving becomes where its caster is empowered in every element the form requires: a change laid over the carving (name, shape, power, shove, condition strength, tile effect, gas), never a second carving. Empty = no form; the carving gets +1 per empowered element instead.",
	})
	return tips
