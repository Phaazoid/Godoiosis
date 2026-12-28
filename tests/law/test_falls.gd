# Falls, shoves and tumbles (#259; canon docs/design/verticality.md -> Falls). The shove is
# AIRBORNE (dev, 2026-08-20): it flies its knockback distance at the starting elevation and the
# drop resolves where the travel ends -- so an ally can be blown OVER a hole to safety, a rise
# braces the flight, and a landing on a slope tumbles down it. Boards are hand-painted (never
# authored content); the two canon tumble examples are reproduced verbatim.
#
# Heights are in UNITS since #427 -- one level is 2 -- so every board below counts in twos. What a
# fall COSTS is still per whole level: FallRules.damage_for takes units and divides, and
# outcome.fall_levels reports levels, which is why those two numbers differ by a factor here.
extends GdUnitTestSuite

const H := preload("res://tests/support/squad_fixtures.gd")

const PLAYER := Team.Faction.PLAYER
const ENEMY := Team.Faction.ENEMY

const HOLE_TILE := Vector2i(18, 2)   # the authored VOID tile ("hole") in TestTiles
# #116's two water tiles. ONE Terrain.Kind between them -- deep is the one that declares no
# `walkable` flag, which is exactly what "too deep to stand in" means, so every rule below asks
# RulesService.drowns_in rather than a second enum member.
const DEEP_WATER := Vector2i(5, 6)
const SHALLOW_WATER := Vector2i(6, 6)

const F := preload("res://tests/support/job_fixtures.gd")

var _no_reactions: Array[ElementalReaction] = []
var _scout: JobData
var _scout_snap: Dictionary


# Waterwalk has to come from somewhere and the fixtures carry no kit, so Scout's pool is forced to
# just WATERWALK for the duration -- test_movement_cost.gd's arrangement, for its reason: this stays
# correct whatever Scout's real authored kit becomes.
func before_test() -> void:
	_scout = JobCatalog.get_job("scout")
	_scout_snap = F.snapshot(_scout)
	var ability := AbilityData.new()
	ability.id = Abilities.Id.WATERWALK
	_scout.ability_pool = [ability]


func after_test() -> void:
	F.restore(_scout, _scout_snap)


# Shover at `a_cell` with a knockback-N main; victim at `d_cell`. The board's heights arrive
# painted; VOID cells are painted onto the fixture grid by the case itself.
func _setup(heights: BoardHeights, knockback: int, a_cell: Vector2i, d_cell: Vector2i) -> Dictionary:
	var sm := H.make_manager(self, heights)
	var a := H.spawn_solo(self, sm, PLAYER, a_cell)
	var d := H.spawn_solo(self, sm, ENEMY, d_cell)
	(a.get_equipped_weapon() as WeaponInstance).template.main_attack.knockback = knockback
	return {"sm": sm, "a": a, "d": d, "grid": sm.get_node("../Grid") as TileMapLayer}


func _resolve(setup: Dictionary) -> ResolvedOutcome:
	var attack := H.stamped_attack(setup.a, setup.d)
	var plan := ResolvedPlan.new()
	var attacks: Array[AttackAction] = [attack]
	plan.attacks = attacks
	var sm: SquadManager = setup.sm
	PlanResolver.resolve(plan, _no_reactions, sm.board_source.call())
	return attack.resolved


func _path_of(outcome: ResolvedOutcome) -> Array[Vector2i]:
	return outcome.knockback_path


# --- The brace: you cannot be pushed uphill --------------------------------------------------

func test_a_shove_toward_higher_ground_stops_dead() -> void:
	var heights := BoardHeights.new()
	heights.set_cell(Vector2i(3, 0), 2)
	var s := _setup(heights, 2, Vector2i(1, 0), Vector2i(2, 0))
	assert_bool(_resolve(s).knockback_applied).is_false()


func test_the_brace_halts_a_flight_mid_way() -> void:
	var heights := BoardHeights.new()
	heights.set_cell(Vector2i(4, 0), 2)
	var s := _setup(heights, 2, Vector2i(1, 0), Vector2i(2, 0))
	var outcome := _resolve(s)
	assert_bool(outcome.knockback_to == Vector2i(3, 0)).is_true()
	assert_int(outcome.fall_damage).is_equal(0)


# --- The airborne flight over voids (the dev's own sentence) ---------------------------------

func test_you_can_blow_an_ally_over_a_hole_to_safety() -> void:
	var s := _setup(BoardHeights.new(), 2, Vector2i(1, 0), Vector2i(2, 0))
	(s.grid as TileMapLayer).set_cell(Vector2i(3, 0), 0, HOLE_TILE)
	var outcome := _resolve(s)
	assert_bool(outcome.removed).is_false()
	assert_bool(outcome.knockback_to == Vector2i(4, 0)).is_true()
	var expected: Array[Vector2i] = [Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0)]
	assert_that(_path_of(outcome)).is_equal(expected)


func test_a_flight_halted_over_the_hole_drops_in() -> void:
	var heights := BoardHeights.new()
	heights.set_cell(Vector2i(4, 0), 2)   # the brace one past the hole
	var s := _setup(heights, 2, Vector2i(1, 0), Vector2i(2, 0))
	(s.grid as TileMapLayer).set_cell(Vector2i(3, 0), 0, HOLE_TILE)
	var outcome := _resolve(s)
	assert_bool(outcome.removed).is_true()
	assert_that(outcome.lethality).is_equal(ResolvedOutcome.Lethality.KILLED)


func test_a_shove_ending_on_the_hole_removes() -> void:
	var s := _setup(BoardHeights.new(), 1, Vector2i(1, 0), Vector2i(2, 0))
	(s.grid as TileMapLayer).set_cell(Vector2i(3, 0), 0, HOLE_TILE)
	var outcome := _resolve(s)
	assert_bool(outcome.removed).is_true()
	assert_that(outcome.lethality).is_equal(ResolvedOutcome.Lethality.KILLED)


# --- No ground inside the board is a hole too (#875) -------------------------------------------
#
# The three above paint the authored `hole` tile. These ERASE the ground instead, which renders
# identically (BoardMirror clears the column for both) and used to BRACE the flight like a wall --
# a chasm's face wearing a wall's rule. The pair below is what a mutant has to break: make
# BoardContext.is_void_at answer only the authored kind and both go red.

func test_erased_ground_inside_the_board_is_flown_over_like_a_painted_hole() -> void:
	var s := _setup(BoardHeights.new(), 2, Vector2i(1, 0), Vector2i(2, 0))
	(s.grid as TileMapLayer).erase_cell(Vector2i(3, 0))
	var outcome := _resolve(s)
	assert_bool(outcome.removed).is_false()
	assert_bool(outcome.knockback_to == Vector2i(4, 0)).is_true()
	var expected: Array[Vector2i] = [Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0)]
	assert_that(_path_of(outcome)).is_equal(expected)


func test_a_shove_ending_on_erased_ground_removes() -> void:
	var s := _setup(BoardHeights.new(), 1, Vector2i(1, 0), Vector2i(2, 0))
	(s.grid as TileMapLayer).erase_cell(Vector2i(3, 0))
	var outcome := _resolve(s)
	assert_bool(outcome.removed).is_true()
	assert_that(outcome.lethality).is_equal(ResolvedOutcome.Lethality.KILLED)


# The other side of the same rule, and the one that keeps it from being "anywhere with no tile".
# PAST the board's rect there is no hole -- the map simply stops, and the flight braces on it as it
# always has. Erasing a rim cell shrinks the rect; erasing an interior one digs a chasm.
func test_no_ground_past_the_boards_edge_still_braces() -> void:
	var edge: int = H.PAINTED_EXTENT   # typed local: a const read through a preload erases to Variant
	var s := _setup(BoardHeights.new(), 2, Vector2i(edge - 1, 0), Vector2i(edge, 0))
	var outcome := _resolve(s)
	assert_bool(outcome.knockback_applied).is_false()
	assert_bool(outcome.removed).is_false()


# The hole is asked BEFORE the uphill brace (#875). A `hole` tile is FLAT, so the brush may raise
# it -- and a hole above the flight level used to read as high ground and stop the shove dead:
# ground you can fall through bracing you. Reachable in shipped content, where verticality.tres and
# Terraces.tres both carry painted VOID on a multi-level board.
func test_a_hole_raised_above_the_flight_is_flown_over_not_braced() -> void:
	var heights := BoardHeights.new()
	heights.set_cell(Vector2i(3, 0), 2)
	var s := _setup(heights, 2, Vector2i(1, 0), Vector2i(2, 0))
	(s.grid as TileMapLayer).set_cell(Vector2i(3, 0), 0, HOLE_TILE)
	var outcome := _resolve(s)
	assert_bool(outcome.knockback_applied).is_true()
	assert_bool(outcome.knockback_to == Vector2i(4, 0)).is_true()
	assert_bool(outcome.removed).is_false()


# --- Drops: fall damage at the landing, DEF-blind, rung-moving -------------------------------

func test_a_drop_at_the_landing_deals_scaled_fall_damage() -> void:
	var heights := BoardHeights.new()
	heights.set_cell(Vector2i(1, 0), 4)
	heights.set_cell(Vector2i(2, 0), 4)   # victim starts on the terrace; (3,0) is ground level
	var s := _setup(heights, 1, Vector2i(1, 0), Vector2i(2, 0))
	var flat := _setup(BoardHeights.new(), 1, Vector2i(1, 0), Vector2i(2, 0))
	var outcome := _resolve(s)
	var control := _resolve(flat)
	assert_int(outcome.fall_damage).is_equal(FallRules.damage_for(4, (s.d as Unit).state))
	assert_int(outcome.damage).is_equal(control.damage + outcome.fall_damage)
	assert_bool(outcome.knockback_to == Vector2i(3, 0)).is_true()


func test_a_drop_can_change_the_rung() -> void:
	# Derive the hit's own damage from a probe (never assume the fixture's number), then give both
	# victims exactly one more HP than it: the flat twin survives, the dropped one does not.
	var hit := _resolve(_setup(BoardHeights.new(), 1, Vector2i(1, 0), Vector2i(2, 0))).damage
	var heights := BoardHeights.new()
	heights.set_cell(Vector2i(1, 0), 4)
	heights.set_cell(Vector2i(2, 0), 4)
	var s := _setup(heights, 1, Vector2i(1, 0), Vector2i(2, 0))
	var flat := _setup(BoardHeights.new(), 1, Vector2i(1, 0), Vector2i(2, 0))
	(s.d as Unit).set_current_hp(hit + 1)
	(flat.d as Unit).set_current_hp(hit + 1)
	assert_that(_resolve(flat).lethality).is_equal(ResolvedOutcome.Lethality.NONE)
	assert_bool(_resolve(s).lethality != ResolvedOutcome.Lethality.NONE).is_true()   # the fall tips it


func test_a_heavier_band_raises_fall_damage() -> void:
	var heights := BoardHeights.new()
	heights.set_cell(Vector2i(1, 0), 4)
	heights.set_cell(Vector2i(2, 0), 4)
	# A shove strong enough to still reach the drop once the ballast's band holds part of it (#120).
	var s := _setup(heights, 1 + Stats.weight_band(Stats.WEIGHT_BAND_2), Vector2i(1, 0), Vector2i(2, 0))
	var unladen := _resolve(s).fall_damage
	var ballast := H.make_weapon()
	ballast.weight = Stats.WEIGHT_BAND_2
	(s.d as Unit).add_item(ballast)
	# The scaling property, never the numbers: loading the faller into a heavier band raises the
	# same drop's cost, and the resolver reads the loaded unit.
	var laden := _resolve(s).fall_damage
	assert_int(laden).is_equal(FallRules.damage_for(4, (s.d as Unit).state))
	assert_bool(laden > unladen).is_true()


# The BAND is FallRules' unit of weight (#120), not the raw number: every unit carries a body
# weight, so a raw term would raise every fall in the game. Mass short of the next band is free.
func test_mass_within_a_band_costs_nothing_extra() -> void:
	var empty := H.spawn_unit(self, ENEMY, Vector2i(0, 0), {Stats.Stat.BLD: 0}, false)
	var near := H.spawn_unit(self, ENEMY, Vector2i(1, 0), {Stats.Stat.BLD: Stats.WEIGHT_BAND_1 - 1}, false)
	assert_int(Stats.weight_band(near.get_weight())).override_failure_message(
		"the near-band unit is already in band 1, so this case measures nothing").is_equal(0)
	assert_int(FallRules.damage_for(4, near.state)).is_equal(FallRules.damage_for(4, empty.state))


# A HALF level is free (#427 ruling, dev 2026-08-23: "no fall damage for a half level fall") --
# newly expressible, so newly pinnable. The drop is real and the landing still happens.
func test_a_half_level_drop_costs_nothing() -> void:
	var heights := BoardHeights.new()
	heights.set_cell(Vector2i(1, 0), 1)
	heights.set_cell(Vector2i(2, 0), 1)   # a half level above ground; (3,0) is 0
	var s := _setup(heights, 1, Vector2i(1, 0), Vector2i(2, 0))
	var outcome := _resolve(s)
	assert_bool(outcome.knockback_to == Vector2i(3, 0)).is_true()
	assert_int(outcome.fall_damage).is_equal(0)
	assert_int(outcome.fall_levels).is_equal(0)


# --- Tumbles: the two canon examples, verbatim -----------------------------------------------

# F3 R2 R1 R0 F0 -- one unbroken flight: tumbles to F0, no fall damage anywhere on a slope.
func test_canon_example_one_tumbles_the_whole_flight() -> void:
	var heights := BoardHeights.new()
	heights.set_cell(Vector2i(1, 0), 6)                            # the shover stands level too
	heights.set_cell(Vector2i(2, 0), 6)                            # F3
	heights.set_cell(Vector2i(3, 0), 4, Terrain.RampRise.WEST)     # R2 (rises back toward F3)
	heights.set_cell(Vector2i(4, 0), 2, Terrain.RampRise.WEST)     # R1
	heights.set_cell(Vector2i(5, 0), 0, Terrain.RampRise.WEST)     # R0
	var s := _setup(heights, 1, Vector2i(1, 0), Vector2i(2, 0))    # (6,0) is F0
	var outcome := _resolve(s)
	assert_bool(outcome.knockback_to == Vector2i(6, 0)).is_true()
	assert_int(outcome.fall_damage).is_equal(0)
	var expected: Array[Vector2i] = [Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0), Vector2i(5, 0), Vector2i(6, 0)]
	assert_that(_path_of(outcome)).is_equal(expected)


# The same shape at half the pitch (#427 slice 2): a chain of GENTLE ramps, each dropping one unit.
# The tumble's continuation asks the next ramp's own climb now, so a chain that used to be spelled
# as "one level down" has to flow identically at half a level -- and the flight has to slide onto
# the first one for free, which only holds if the no-fall test reads that ramp's climb too.
func test_a_chain_of_gentle_ramps_tumbles_exactly_like_a_steep_one() -> void:
	var heights := BoardHeights.new()
	heights.set_cell(Vector2i(1, 0), 3)                               # the shover stands level
	heights.set_cell(Vector2i(2, 0), 3)                               # the shelf
	heights.set_cell(Vector2i(3, 0), 2, Terrain.RampRise.WEST, 1)     # high edge meets the shelf
	heights.set_cell(Vector2i(4, 0), 1, Terrain.RampRise.WEST, 1)
	heights.set_cell(Vector2i(5, 0), 0, Terrain.RampRise.WEST, 1)
	var s := _setup(heights, 1, Vector2i(1, 0), Vector2i(2, 0))       # (6,0) is flat ground
	var outcome := _resolve(s)
	assert_bool(outcome.knockback_to == Vector2i(6, 0)) \
		.override_failure_message("the gentle chain stopped at %s" % outcome.knockback_to).is_true()
	assert_int(outcome.fall_damage).override_failure_message(
			"a slide down gentle slopes charged fall damage").is_equal(0)
	var expected: Array[Vector2i] = [Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0), Vector2i(5, 0),
			Vector2i(6, 0)]
	assert_that(_path_of(outcome)).is_equal(expected)


# The refusal that keeps the case above honest: a flight arriving a FULL level over a gentle ramp's
# high edge is a drop, not a slide-on. Reading the constant instead of the ramp's climb makes this
# free.
func test_a_flight_landing_above_a_gentle_ramps_shoulder_still_falls() -> void:
	var heights := BoardHeights.new()
	heights.set_cell(Vector2i(1, 0), Terrain.UNITS_PER_LEVEL)
	heights.set_cell(Vector2i(2, 0), Terrain.UNITS_PER_LEVEL)         # the shelf, a level up
	heights.set_cell(Vector2i(3, 0), 0, Terrain.RampRise.WEST, 1)     # its shoulder is only 1 up
	var s := _setup(heights, 1, Vector2i(1, 0), Vector2i(2, 0))
	var outcome := _resolve(s)
	assert_int(outcome.fall_damage).override_failure_message(
			"the flight slid onto a shoulder it was above").is_greater(0)


# F3 R2 F2 ... -- the landing at F2 catches it: ends on F2, never reaches R1.
func test_canon_example_two_is_caught_by_the_landing() -> void:
	var heights := BoardHeights.new()
	heights.set_cell(Vector2i(1, 0), 6)
	heights.set_cell(Vector2i(2, 0), 6)                            # F3
	heights.set_cell(Vector2i(3, 0), 4, Terrain.RampRise.WEST)     # R2
	heights.set_cell(Vector2i(4, 0), 4)                            # F2 -- the catch
	heights.set_cell(Vector2i(5, 0), 2, Terrain.RampRise.WEST)     # R1, never reached
	var s := _setup(heights, 1, Vector2i(1, 0), Vector2i(2, 0))
	var outcome := _resolve(s)
	assert_bool(outcome.knockback_to == Vector2i(4, 0)).is_true()
	assert_int(outcome.fall_damage).is_equal(0)


# The airborne model's distinguishing case: a STRONGER shove on example two's board flies OVER
# the ramp and drops onto F2 -- one level of genuine fall, where the knockback-1 tumble was free.
func test_a_longer_flight_overflies_the_ramp_and_falls() -> void:
	var heights := BoardHeights.new()
	heights.set_cell(Vector2i(1, 0), 6)
	heights.set_cell(Vector2i(2, 0), 6)
	heights.set_cell(Vector2i(3, 0), 4, Terrain.RampRise.WEST)
	heights.set_cell(Vector2i(4, 0), 4)
	var s := _setup(heights, 2, Vector2i(1, 0), Vector2i(2, 0))
	var outcome := _resolve(s)
	assert_bool(outcome.knockback_to == Vector2i(4, 0)).is_true()
	assert_int(outcome.fall_damage).is_equal(FallRules.damage_for(2, (s.d as Unit).state))
	# No tumble here, so flight runs the whole path: the drop happens on its last cell.
	assert_int(outcome.knockback_landing_index).is_equal(outcome.knockback_path.size() - 1)


# "When a unit lands, if they land on a slope, they tumble down that too" (dev) -- a sideways
# ramp bends the path once, down the slope's OWN downhill.
func test_a_perpendicular_ramp_landing_bends_the_tumble() -> void:
	var heights := BoardHeights.new()
	heights.set_cell(Vector2i(3, 0), 0, Terrain.RampRise.NORTH)    # slopes up to the north
	var s := _setup(heights, 1, Vector2i(1, 0), Vector2i(2, 0))
	var outcome := _resolve(s)
	assert_bool(outcome.knockback_to == Vector2i(3, 1)).is_true()  # slid south, downhill
	var expected: Array[Vector2i] = [Vector2i(2, 0), Vector2i(3, 0), Vector2i(3, 1)]
	assert_that(_path_of(outcome)).is_equal(expected)
	# The flight/tumble split (#259 rework): flight ends on the ramp at index 1, the bend after it
	# is tumble -- what the shove animation and the 3D trail's air/ground fork read.
	assert_int(outcome.knockback_landing_index).is_equal(1)


# Tumble-then-plummet (the deferred later addition): the tumble no longer stops at a lip -- it
# falls the drop, pays fall damage for it, and keeps whatever descent waits below.
func test_the_tumble_plummets_past_a_lip() -> void:
	var heights := BoardHeights.new()
	heights.set_cell(Vector2i(1, 0), 6)
	heights.set_cell(Vector2i(2, 0), 6)
	heights.set_cell(Vector2i(3, 0), 4, Terrain.RampRise.WEST)     # R2, then a sheer 2-drop to (4,0)
	var s := _setup(heights, 1, Vector2i(1, 0), Vector2i(2, 0))
	var outcome := _resolve(s)
	assert_bool(outcome.knockback_to == Vector2i(4, 0)).is_true()  # falls the drop, not stopped
	assert_int(outcome.fall_damage).is_equal(FallRules.damage_for(4, (s.d as Unit).state))
	assert_int(outcome.fall_levels).is_equal(2)


# A plummet that lands on another ramp keeps tumbling down that one too (dev: "continue whatever
# descent awaits them").
func test_a_plummet_landing_on_a_ramp_tumbles_again() -> void:
	var heights := BoardHeights.new()
	heights.set_cell(Vector2i(1, 0), 6)
	heights.set_cell(Vector2i(2, 0), 6)
	heights.set_cell(Vector2i(3, 0), 4, Terrain.RampRise.WEST)     # R2, then a 2-drop
	heights.set_cell(Vector2i(4, 0), 0, Terrain.RampRise.WEST)     # lands on R0, tumbles again
	var s := _setup(heights, 1, Vector2i(1, 0), Vector2i(2, 0))    # (5,0) is F0, the catch
	var outcome := _resolve(s)
	assert_bool(outcome.knockback_to == Vector2i(5, 0)).is_true()
	assert_int(outcome.fall_levels).is_equal(2)
	var expected: Array[Vector2i] = [Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0), Vector2i(5, 0)]
	assert_that(_path_of(outcome)).is_equal(expected)


func test_the_tumble_stops_at_an_occupied_cell() -> void:
	var heights := BoardHeights.new()
	heights.set_cell(Vector2i(1, 0), 6)
	heights.set_cell(Vector2i(2, 0), 6)
	heights.set_cell(Vector2i(3, 0), 4, Terrain.RampRise.WEST)
	var s := _setup(heights, 1, Vector2i(1, 0), Vector2i(2, 0))
	H.spawn_solo(self, s.sm, ENEMY, Vector2i(4, 0))                # a body on the catch cell
	var outcome := _resolve(s)
	assert_bool(outcome.knockback_to == Vector2i(3, 0)).is_true()


# --- A tumble that runs off the end into a hole (#969) ----------------------------------------
#
# A hole used to share the occupied cell's `break` -- the last member of #259's conservative package
# ("a wall, a rise, an occupied cell, water, a hole or a lip stops it") still standing, after the lip
# went with tumble-then-plummet in that same arc and water went with #116. It made the two halves of
# one shove disagree: the FLIGHT flies a hole over and removes on it, the tumble walled itself off at
# the lip. Reported three times over on 2026-09-15, on a ramp chain ending in a painted `grass_hole`.
#
# The board is test_a_plummet_landing_on_a_ramp_tumbles_again's, with its catch cell replaced by the
# hole -- deliberately, so the two cases are a working/failing pair differing in exactly one term.
# That board reaches the hole having ALREADY fallen two levels off the first ramp's base, which is
# what makes the discarded fall assertable: this is the only path that could report a fall and a
# removal at once.
func test_a_tumble_that_runs_off_the_end_of_a_ramp_falls_in() -> void:
	var heights := BoardHeights.new()
	heights.set_cell(Vector2i(1, 0), 6)
	heights.set_cell(Vector2i(2, 0), 6)
	heights.set_cell(Vector2i(3, 0), 4, Terrain.RampRise.WEST)     # R2, then a 2-level drop
	heights.set_cell(Vector2i(4, 0), 0, Terrain.RampRise.WEST)     # lands on R0, tumbles again
	var s := _setup(heights, 1, Vector2i(1, 0), Vector2i(2, 0))
	(s.grid as TileMapLayer).set_cell(Vector2i(5, 0), 0, HOLE_TILE)   # ...off the end
	var outcome := _resolve(s)
	assert_bool(outcome.removed).is_true()
	assert_that(outcome.lethality).is_equal(ResolvedOutcome.Lethality.KILLED)
	assert_bool(outcome.knockback_to == Vector2i(5, 0)).override_failure_message(
			"the tumble stopped at the lip instead of entering the hole").is_true()
	var expected: Array[Vector2i] = [Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0), Vector2i(5, 0)]
	assert_that(_path_of(outcome)).is_equal(expected)
	# The fall taken on the way is DISCARDED, which is the flight's own answer: its void branch
	# returns before a drop is ever computed, so a unit flown into a hole reports no fall either.
	# Without this the row would carry a Fell chip and a Void chip at once (ActionQueueRow draws
	# them from two independent ifs), and the sibling case above proves this board really does
	# accumulate two levels before it gets here.
	assert_int(outcome.fall_levels).override_failure_message(
			"a removal reported a fall as well").is_equal(0)
	assert_int(outcome.fall_damage).is_equal(0)


# The other disjunct of is_void_at, and the only case that exercises it: erased ground inside the
# board's rect is a hole too (#875). `not has_ground` is what this one satisfies and the painted
# case above does not, so a mutant answering only the authored kind reds here alone.
func test_a_tumble_into_erased_ground_falls_in_too() -> void:
	var heights := BoardHeights.new()
	heights.set_cell(Vector2i(1, 0), 6)
	heights.set_cell(Vector2i(2, 0), 6)
	heights.set_cell(Vector2i(3, 0), 4, Terrain.RampRise.WEST)
	var s := _setup(heights, 1, Vector2i(1, 0), Vector2i(2, 0))
	(s.grid as TileMapLayer).erase_cell(Vector2i(4, 0))   # interior to PAINTED_EXTENT, so a chasm
	var outcome := _resolve(s)
	assert_bool(outcome.removed).is_true()
	assert_bool(outcome.knockback_to == Vector2i(4, 0)).is_true()


# THE REPORTED GEOMETRY, and the case any height comparison gets wrong. The board this was filed off
# paints its hole at -4 while the ramp that ends in it bottoms out at -5, so the hole sits a unit
# ABOVE the ground the body is sliding down. #875 already ruled that question for the flight --
# nothing stands on a hole at any elevation, so how high it sits is not a fact about whether it
# catches you -- and the tumble has to answer it the same way or the shove has two rules again.
func test_a_hole_painted_above_the_ramps_foot_still_swallows() -> void:
	var heights := BoardHeights.new()
	heights.set_cell(Vector2i(1, 0), 6)
	heights.set_cell(Vector2i(2, 0), 6)
	heights.set_cell(Vector2i(3, 0), 4, Terrain.RampRise.WEST)   # the ramp bottoms out at 4...
	heights.set_cell(Vector2i(4, 0), 5)                          # ...and the hole is painted above it
	var s := _setup(heights, 1, Vector2i(1, 0), Vector2i(2, 0))
	(s.grid as TileMapLayer).set_cell(Vector2i(4, 0), 0, HOLE_TILE)
	var outcome := _resolve(s)
	assert_bool(outcome.removed).override_failure_message(
			"a raised hole braced the tumble like a rise").is_true()
	assert_bool(outcome.knockback_to == Vector2i(4, 0)).is_true()


# The refusal that keeps the rule from being "anywhere with no tile" -- is_void_at's used_rect half,
# asked of the tumble this time. PAST the board's edge the map simply stops, and a tumble catches on
# it exactly as the flight braces on it. Erasing a rim cell shrinks the rect; erasing an interior one
# digs a chasm.
func test_a_tumble_stops_at_the_boards_edge_rather_than_falling_off() -> void:
	var edge: int = H.PAINTED_EXTENT   # typed local: a const read through a preload erases to Variant
	var heights := BoardHeights.new()
	heights.set_cell(Vector2i(edge - 2, 0), 6)
	heights.set_cell(Vector2i(edge - 1, 0), 6)
	heights.set_cell(Vector2i(edge, 0), 4, Terrain.RampRise.WEST)   # its downhill runs off the map
	var s := _setup(heights, 1, Vector2i(edge - 2, 0), Vector2i(edge - 1, 0))
	var outcome := _resolve(s)
	assert_bool(outcome.knockback_to == Vector2i(edge, 0)).is_true()
	assert_bool(outcome.removed).override_failure_message(
			"the board's edge removed the unit as though it were a hole").is_false()


# --- The two rules #259 deliberately does NOT change -----------------------------------------


# --- Water (#116, redesigned by #1657) --------------------------------------------------------
#
# The shoreline stop is GONE, and its replacement is #116: water CATCHES a shove instead of bracing
# it. "Water stops the shove" is still true -- one cell later, in the drink.
#
# Since #1657 the water is not damage. It takes no health and names no rung: a standing body goes
# DROWNING (out of action, on a rescue clock), a downed one stays down with the water's clock beside its own, and
# the Crisis gambit never fires for it. What a hit leaves is read through ResolvedOutcome.lifecycle_after,
# the one answer that folds the water onto the rung.

func _lifecycle(outcome: ResolvedOutcome, current := Unit.LifecycleState.ACTIVE) -> Unit.LifecycleState:
	return outcome.lifecycle_after(current)


func _arm(unit: Unit) -> void:
	unit.unit_instance.jobs.append("berserker")
	assert_bool(unit.has_live_ability(Abilities.Id.CRISIS)) \
		.override_failure_message("fixture: the Berserker job did not arm Crisis").is_true()


# Resolve one stamped attack and hand back the order, so a case can also execute it.
func _resolve_attack(sm: SquadManager, a: Unit, d: Unit) -> AttackAction:
	var attack := H.stamped_attack(a, d)
	var plan := ResolvedPlan.new()
	var attacks: Array[AttackAction] = [attack]
	plan.attacks = attacks
	PlanResolver.resolve(plan, _no_reactions, sm.board_source.call())
	return attack


func test_a_shove_into_deep_water_drowns_without_taking_health() -> void:
	var s := _setup(BoardHeights.new(), 1, Vector2i(1, 0), Vector2i(2, 0))
	(s.grid as TileMapLayer).set_cell(Vector2i(3, 0), 0, DEEP_WATER)
	var outcome := _resolve(s)
	assert_bool(outcome.knockback_to == Vector2i(3, 0)) \
		.override_failure_message("the shove should end IN the water, not dry on the bank").is_true()
	assert_bool(outcome.drowned).is_true()
	assert_that(outcome.lethality).override_failure_message(
			"fixture: the blow alone must leave the unit standing").is_equal(ResolvedOutcome.Lethality.NONE)
	assert_that(_lifecycle(outcome)).is_equal(Unit.LifecycleState.DROWNING)
	# The water took nothing: what the unit is left at is the blow's subtraction alone.
	assert_int(outcome.target_hp_after).is_equal(outcome.hp_before - outcome.damage)
	assert_int(outcome.target_hp_after).is_greater(0)


# THE #1657 regression, through the real AttackAction.execute: an armed Berserker the water takes goes
# under DROWNING with its health and never enters Crisis -- in the preview or in execution.
func test_the_water_never_sets_crisis_off() -> void:
	var s := _setup(BoardHeights.new(), 1, Vector2i(1, 0), Vector2i(2, 0))
	(s.grid as TileMapLayer).set_cell(Vector2i(3, 0), 0, DEEP_WATER)
	var d: Unit = s.d
	_arm(d)
	var attack := _resolve_attack(s.sm, s.a, d)
	var outcome := attack.resolved
	assert_bool(outcome.drowned).override_failure_message("fixture: the shove never reached the water").is_true()
	assert_that(outcome.lethality).override_failure_message(
			"the preview fired Crisis for going under").is_equal(ResolvedOutcome.Lethality.NONE)
	assert_that(_lifecycle(outcome)).is_equal(Unit.LifecycleState.DROWNING)

	await attack.execute()

	assert_bool(d.in_crisis).override_failure_message("execution fired Crisis for going under").is_false()
	assert_bool(d.is_drowning()).override_failure_message("the unit is not drowning in the lake").is_true()
	assert_int(d.get_current_hp()).override_failure_message(
			"execution's HP disagrees with the preview (Law #2)").is_equal(outcome.target_hp_after)
	assert_int(d.water_turns_remaining).is_equal(Unit.DROWNING_TURNS)


# A BLOW that would set Crisis off still does (dev, #1657: only the water never fires it), and the
# unit it stands back up is still in the lake -- in Crisis AND drowning.
func test_a_blow_that_fires_crisis_into_the_water_leaves_it_drowning_in_crisis() -> void:
	var sm := H.make_manager(self)
	# Power 5 + the fixture's STR 5 meets the fixture's MHP 10 exactly: a would-be-down, not overkill.
	var a := H.spawn_solo(self, sm, PLAYER, Vector2i(1, 0), {}, true, 5)
	var d := H.spawn_solo(self, sm, ENEMY, Vector2i(2, 0))
	(a.get_equipped_weapon() as WeaponInstance).template.main_attack.knockback = 1
	(sm.get_node("../Grid") as TileMapLayer).set_cell(Vector2i(3, 0), 0, DEEP_WATER)
	_arm(d)
	var attack := _resolve_attack(sm, a, d)
	assert_that(attack.resolved.lethality).override_failure_message(
			"fixture: the blow alone should fire the gambit").is_equal(ResolvedOutcome.Lethality.CRISIS)
	assert_bool(attack.resolved.drowned).is_true()
	assert_that(_lifecycle(attack.resolved)).is_equal(Unit.LifecycleState.DROWNING)

	await attack.execute()

	assert_bool(d.in_crisis).is_true()
	assert_bool(d.is_drowning()).override_failure_message("the gambit swam the unit out of the lake").is_true()
	assert_int(d.get_current_hp()).is_equal(attack.resolved.target_hp_after)


# A blow that downs the unit as it lands in the water: down, on both clocks at full (#1779).
func test_a_blow_that_downs_into_the_water_starts_both_clocks() -> void:
	var sm := H.make_manager(self)
	var a := H.spawn_solo(self, sm, PLAYER, Vector2i(1, 0), {}, true, 5)
	var d := H.spawn_solo(self, sm, ENEMY, Vector2i(2, 0))
	(a.get_equipped_weapon() as WeaponInstance).template.main_attack.knockback = 1
	(sm.get_node("../Grid") as TileMapLayer).set_cell(Vector2i(3, 0), 0, DEEP_WATER)
	var attack := _resolve_attack(sm, a, d)
	assert_that(attack.resolved.lethality).override_failure_message(
			"fixture: the blow alone should down the unit").is_equal(ResolvedOutcome.Lethality.DOWNED)
	assert_bool(attack.resolved.drowned).is_true()
	assert_that(_lifecycle(attack.resolved)).is_equal(Unit.LifecycleState.DOWNED)

	await attack.execute()

	assert_bool(d.is_downed()).is_true()
	assert_int(d.downed_turns_remaining).is_equal(Unit.DOWNED_TURNS)
	assert_int(d.water_turns_remaining).is_equal(Unit.DROWNING_TURNS)


# A blow that is limb-sized on its own still takes the limb when it also throws the unit in the lake.
func test_a_big_blow_that_also_drowns_takes_the_limb() -> void:
	var sm := H.make_manager(self)
	var a := H.spawn_solo(self, sm, PLAYER, Vector2i(1, 0), {}, true, LethalityRules.LIMB_LOSS_DAMAGE)
	var d := H.spawn_solo(self, sm, ENEMY, Vector2i(2, 0), {Stats.Stat.MHP: 200})
	(a.get_equipped_weapon() as WeaponInstance).template.main_attack.knockback = 1
	var grid := sm.get_node("../Grid") as TileMapLayer
	grid.set_cell(Vector2i(3, 0), 0, DEEP_WATER)
	var outcome := _resolve({"sm": sm, "a": a, "d": d, "grid": grid})
	assert_int(outcome.damage).override_failure_message("fixture blow is not limb-sized") \
		.is_greater_equal(LethalityRules.LIMB_LOSS_DAMAGE)
	assert_bool(outcome.drowned).is_true()
	assert_int(outcome.severed_limb).is_not_equal(-1)


func test_the_flight_stops_in_the_FIRST_water_cell() -> void:
	var s := _setup(BoardHeights.new(), 3, Vector2i(1, 0), Vector2i(2, 0))
	for x in [3, 4, 5]:
		(s.grid as TileMapLayer).set_cell(Vector2i(x, 0), 0, DEEP_WATER)
	var outcome := _resolve(s)
	# NOT the void's fly-over: a hole cannot catch you and a lake can, and stopping at the water's
	# EDGE is what keeps the body inside a rescuer's reach.
	assert_bool(outcome.knockback_to == Vector2i(3, 0)).is_true()
	var expected: Array[Vector2i] = [Vector2i(2, 0), Vector2i(3, 0)]
	assert_that(_path_of(outcome)).is_equal(expected)


func test_a_shove_into_shallow_water_is_only_a_shove() -> void:
	var s := _setup(BoardHeights.new(), 1, Vector2i(1, 0), Vector2i(2, 0))
	(s.grid as TileMapLayer).set_cell(Vector2i(3, 0), 0, SHALLOW_WATER)
	var outcome := _resolve(s)
	assert_bool(outcome.knockback_to == Vector2i(3, 0)).is_true()
	assert_bool(outcome.drowned).is_false()
	assert_that(_lifecycle(outcome)).is_equal(Unit.LifecycleState.ACTIVE)


func test_a_waterwalker_is_shoved_onto_the_water_and_stands() -> void:
	var s := _setup(BoardHeights.new(), 1, Vector2i(1, 0), Vector2i(2, 0))
	(s.d as Unit).unit_instance.add_job("scout")
	(s.grid as TileMapLayer).set_cell(Vector2i(3, 0), 0, DEEP_WATER)
	var outcome := _resolve(s)
	assert_bool(outcome.knockback_to == Vector2i(3, 0)) \
		.override_failure_message("water it can stand on must not brace the shove").is_true()
	assert_bool(outcome.drowned).is_false()
	assert_that(_lifecycle(outcome)).is_equal(Unit.LifecycleState.ACTIVE)


func test_frozen_water_catches_the_shove_without_drowning_anyone() -> void:
	var s := _setup(BoardHeights.new(), 1, Vector2i(1, 0), Vector2i(2, 0))
	var grid := s.grid as TileMapLayer
	grid.set_cell(Vector2i(3, 0), 0, DEEP_WATER)
	# The shared fixture board carries no state store, so this case supplies one -- the ONLY thing
	# it changes about the board, so the ice is genuinely what the assertions below are reading.
	var sm: SquadManager = s.sm
	var states: TerrainStateManager = auto_free(TerrainStateManager.new())
	var freeze := ResolvedCellEffect.new()
	freeze.cell = Vector2i(3, 0)
	freeze.states_added.append(Terrain.TileState.FROZEN)
	states.apply(freeze)
	sm.board_source = func() -> BoardContext:
		return BoardContext.new(grid, sm._all_units(), sm, states, null, BoardHeights.new())
	var outcome := _resolve(s)
	# The ice is solid ground (#109's whole point), and drowns_in asks can_traverse, which reads tile
	# STATE -- so this comes out right with no ice clause anywhere in the shove.
	assert_bool(outcome.knockback_to == Vector2i(3, 0)).is_true()
	assert_bool(outcome.drowned).is_false()
	assert_that(_lifecycle(outcome)).is_equal(Unit.LifecycleState.ACTIVE)


# A body already down that the water takes STAYS down (dev, #1657: the water is no longer a death), and
# the water's clock starts beside its own (#1779).
func test_a_body_already_down_stays_down_in_the_water_on_both_clocks() -> void:
	# A 0-damage shove, because that is the only kind a downed body ever takes: a damaging hit
	# finishes it where it lies (#126), and the resolver's provisional rung then leaves nothing to
	# shove. So this is the REPOSITION case.
	var sm := H.make_manager(self)
	var a := H.spawn_solo(self, sm, PLAYER, Vector2i(1, 0))
	var d := H.spawn_solo(self, sm, ENEMY, Vector2i(2, 0))
	var main := (a.get_equipped_weapon() as WeaponInstance).template.main_attack
	main.knockback = 1
	# `deals_no_damage`, not power 0: power is only one term, and the family's stat blend puts the
	# wielder's own numbers on top -- a 0-power swing still lands damage, which would finish the body
	# where it lies and leave nothing to shove.
	main.deals_no_damage = true
	(sm.get_node("../Grid") as TileMapLayer).set_cell(Vector2i(3, 0), 0, DEEP_WATER)
	d.force_down()
	d.tick_downed_countdown()
	var down := d.downed_turns_remaining
	var attack := _resolve_attack(sm, a, d)
	assert_bool(attack.resolved.knockback_to == Vector2i(3, 0)) \
		.override_failure_message("the body should be pushed into the water, not left on the bank") \
		.is_true()
	assert_that(_lifecycle(attack.resolved, Unit.LifecycleState.DOWNED)).is_equal(Unit.LifecycleState.DOWNED)

	await attack.execute()

	assert_bool(d.is_downed()).override_failure_message("the water finished the body").is_true()
	assert_int(d.downed_turns_remaining).is_equal(down)
	assert_int(d.water_turns_remaining).is_equal(Unit.DROWNING_TURNS)


# --- Out of the water again (#1779) ---
#
# A shove that takes a body out of deep water and lands it where it does not drown is ASHORE: decided
# once in the resolver, read by execution. The victim starts in the water at (2, 0), shoved along +x.

func _in_the_water(knockback := 1, stats := {}, harmless := false) -> Dictionary:
	var sm := H.make_manager(self)
	var a := H.spawn_solo(self, sm, PLAYER, Vector2i(1, 0))
	var d := H.spawn_solo(self, sm, ENEMY, Vector2i(2, 0), stats)
	var main := (a.get_equipped_weapon() as WeaponInstance).template.main_attack
	main.knockback = knockback
	main.deals_no_damage = harmless
	var grid := sm.get_node("../Grid") as TileMapLayer
	grid.set_cell(Vector2i(2, 0), 0, DEEP_WATER)
	return {"sm": sm, "a": a, "d": d, "grid": grid}


func test_a_shove_out_of_the_water_stands_a_drowner_back_up() -> void:
	var s := _in_the_water(1, {Stats.Stat.MHP: 60})
	var d: Unit = s.d
	d.go_under()
	var attack := _resolve_attack(s.sm, s.a, d)
	assert_bool(attack.resolved.ashore).override_failure_message("the preview leaves the unit drowning on dry land").is_true()
	assert_bool(attack.resolved.drowned).is_false()
	assert_that(_lifecycle(attack.resolved, Unit.LifecycleState.DROWNING)).is_equal(Unit.LifecycleState.ACTIVE)

	await attack.execute()

	assert_bool(d.is_active()).override_failure_message("execution left the unit drowning on dry land").is_true()
	assert_int(d.get_current_hp()).is_equal(attack.resolved.target_hp_after)
	assert_int(d.rescue_turns()).is_equal(-1)
	assert_bool(d.squad.has_acted).override_failure_message(
			"getting back up works like a rescue: the turn is spent").is_true()


func test_a_shove_out_of_the_water_leaves_a_downed_body_down() -> void:
	var s := _in_the_water(1, {}, true)
	var d: Unit = s.d
	d.force_down()
	d.go_under()
	var attack := _resolve_attack(s.sm, s.a, d)
	assert_bool(attack.resolved.ashore).is_true()
	assert_that(_lifecycle(attack.resolved, Unit.LifecycleState.DOWNED)).is_equal(Unit.LifecycleState.DOWNED)

	await attack.execute()

	assert_bool(d.is_downed()).is_true()
	assert_int(d.water_turns_remaining).override_failure_message("a body on dry land is still drowning").is_equal(-1)
	assert_int(d.downed_turns_remaining).is_equal(Unit.DOWNED_TURNS)
	assert_bool(d.squad.has_acted).override_failure_message("a body that stayed down spent a turn").is_false()


# The blow is judged before the water, so a drowner downed by the hit that lands it ashore stays down.
func test_a_blow_that_downs_a_drowner_ashore_leaves_it_down() -> void:
	var s := _in_the_water()
	var d: Unit = s.d
	d.go_under()
	d.set_current_hp(1)
	var attack := _resolve_attack(s.sm, s.a, d)
	assert_that(attack.resolved.lethality).override_failure_message(
			"fixture: the blow alone should down the unit").is_equal(ResolvedOutcome.Lethality.DOWNED)
	assert_bool(attack.resolved.ashore).is_true()
	assert_that(_lifecycle(attack.resolved, Unit.LifecycleState.DROWNING)).is_equal(Unit.LifecycleState.DOWNED)

	await attack.execute()

	assert_bool(d.is_downed()).is_true()
	assert_int(d.water_turns_remaining).is_equal(-1)
	assert_int(d.downed_turns_remaining).is_equal(Unit.DOWNED_TURNS)


# One deep tile to the next is still in the water: nothing ends and nothing restarts.
func test_a_shove_along_the_lake_does_not_restart_the_clock() -> void:
	var s := _in_the_water(1, {Stats.Stat.MHP: 60})
	var d: Unit = s.d
	(s.grid as TileMapLayer).set_cell(Vector2i(3, 0), 0, DEEP_WATER)
	d.go_under()
	d.tick_downed_countdown()
	var clock := d.water_turns_remaining
	var attack := _resolve_attack(s.sm, s.a, d)
	assert_that(attack.resolved.knockback_path.back()).override_failure_message("fixture: the shove moved nobody") \
		.is_equal(Vector2i(3, 0))
	assert_bool(attack.resolved.ashore).is_false()

	await attack.execute()

	assert_bool(d.is_drowning()).is_true()
	assert_int(d.water_turns_remaining).override_failure_message("a push along the lake restarted the clock").is_equal(clock)


# Nobody comes ashore who does not live to: a hole takes the body, or the fall finishes it.
func test_a_drowner_shoved_into_a_hole_is_never_ashore() -> void:
	var s := _in_the_water(1, {Stats.Stat.MHP: 60})
	(s.grid as TileMapLayer).erase_cell(Vector2i(3, 0))
	(s.d as Unit).go_under()
	var outcome := _resolve_attack(s.sm, s.a, s.d).resolved
	assert_bool(outcome.removed).override_failure_message("fixture: the shove never reached the hole").is_true()
	assert_bool(outcome.ashore).is_false()


# A shove that lands a unit already on land is no news.
func test_a_shove_on_dry_land_is_not_ashore() -> void:
	var outcome := _resolve(_setup(BoardHeights.new(), 1, Vector2i(1, 0), Vector2i(2, 0)))
	assert_bool(outcome.knockback_applied).is_true()
	assert_bool(outcome.ashore).is_false()


# The plan does not FELL a unit it stands back up: the health bar's alarm reads this.
func test_coming_ashore_is_not_a_fall() -> void:
	var s := _in_the_water(1, {Stats.Stat.MHP: 60})
	(s.d as Unit).go_under()
	var plan := ResolvedPlan.new()
	var attacks: Array[AttackAction] = [H.stamped_attack(s.a, s.d)]
	plan.attacks = attacks
	PlanResolver.resolve(plan, _no_reactions, (s.sm as SquadManager).board_source.call())
	assert_that(PlanResolver.projected_lifecycle(s.d, plan.hypo)).is_equal(Unit.LifecycleState.ACTIVE)
	assert_bool(PlanResolver.plan_fells(s.d, plan.hypo)).is_false()


func test_a_tumble_that_bottoms_out_in_a_lake_ends_in_the_lake() -> void:
	var heights := BoardHeights.new()
	heights.set_cell(Vector2i(1, 0), 2)
	heights.set_cell(Vector2i(2, 0), 2)
	heights.set_cell(Vector2i(3, 0), 0, Terrain.RampRise.WEST)   # a ramp down toward the water
	var s := _setup(heights, 1, Vector2i(1, 0), Vector2i(2, 0))
	(s.grid as TileMapLayer).set_cell(Vector2i(4, 0), 0, DEEP_WATER)
	var outcome := _resolve(s)
	assert_bool(outcome.knockback_to == Vector2i(4, 0)) \
		.override_failure_message("the slide should carry on into the water, not stop dry above it") \
		.is_true()
	assert_bool(outcome.drowned).is_true()
	assert_that(_lifecycle(outcome)).is_equal(Unit.LifecycleState.DROWNING)


func test_a_fall_into_water_pays_the_fall_and_the_water_takes_nothing() -> void:
	# ONE level, off the constant rather than a number. The victim is given HEADROOM so the swing plus
	# the fall leave it standing, which is what makes the water's own share visible (it is none).
	var heights := BoardHeights.new()
	heights.set_cell(Vector2i(1, 0), Terrain.UNITS_PER_LEVEL)
	heights.set_cell(Vector2i(2, 0), Terrain.UNITS_PER_LEVEL)
	var sm := H.make_manager(self, heights)
	var a := H.spawn_solo(self, sm, PLAYER, Vector2i(1, 0))
	var d := H.spawn_solo(self, sm, ENEMY, Vector2i(2, 0), {Stats.Stat.MHP: 200})
	(a.get_equipped_weapon() as WeaponInstance).template.main_attack.knockback = 1
	var grid := sm.get_node("../Grid") as TileMapLayer
	grid.set_cell(Vector2i(3, 0), 0, DEEP_WATER)   # at the board floor
	var outcome := _resolve({"sm": sm, "a": a, "d": d, "grid": grid})
	assert_int(outcome.fall_damage) \
		.override_failure_message("a drop into water is still a drop").is_greater(0)
	assert_bool(outcome.drowned).is_true()
	assert_int(outcome.target_hp_after).is_equal(outcome.hp_before - outcome.damage)
	assert_int(outcome.target_hp_after).is_greater(0)
	assert_that(_lifecycle(outcome)).is_equal(Unit.LifecycleState.DROWNING)



# A hit that alone kills leaves nothing to shove (the pre-#259 rule, judged provisionally).
func test_a_killing_hit_still_never_shoves() -> void:
	var sm := H.make_manager(self)
	var a := H.spawn_solo(self, sm, PLAYER, Vector2i(1, 0), {}, true, 25)   # overkill past the ceiling
	var d := H.spawn_solo(self, sm, ENEMY, Vector2i(2, 0))
	(a.get_equipped_weapon() as WeaponInstance).template.main_attack.knockback = 2
	var s := {"sm": sm, "a": a, "d": d}
	var outcome := _resolve(s)
	assert_that(outcome.lethality).is_equal(ResolvedOutcome.Lethality.KILLED)
	assert_bool(outcome.knockback_applied).is_false()
