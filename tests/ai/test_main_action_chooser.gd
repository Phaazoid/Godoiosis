# The main-action chooser (#78): probes selectable attacks through the player's own pick slot
# (active_attack), scores each aim with a throwaway resolver pass (Law #2 as forecast), and
# walks the archetype's priority list -- first buildable candidate wins. Fixture conventions
# mirror test_rune_firing.gd (runes), test_ability_chassis_live_kit.gd (live abilities), and
# test_weapon_instance_readiness.gd (sprung weapons). Grid-free: pattern-less reach is
# Manhattan 1; the one pattern used (a self-anchored line) is pure geometry.
extends GdUnitTestSuite

const P := preload("res://tests/support/shape_fixtures.gd")

const H := preload("res://tests/support/squad_fixtures.gd")

const PLAYER := Team.Faction.PLAYER
const ENEMY := Team.Faction.ENEMY
const ATTACK_ONLY: Array = [BaseAction.ActionType.ATTACK]

var _sm: SquadManager


func before_test() -> void:
	AIProfiles.use_fixtures({"": AIProfile.new()})   # #1230: this suite owns its AI profile
	_sm = H.make_manager(self)


func after_test() -> void:
	AIProfiles.clear_fixtures()


func _board(units: Array[Unit]) -> BoardContext:
	return BoardContext.new(_sm.grid, units, _sm)


# Makes its flame out of the ambient air, so it fires anywhere (Deep Alchemy Phase 2's fizzle is not
# what the fists regression is about); _tied_fireball below is the one that needs a fire beside it.
func _fireball(power: int) -> TransmutationData:
	var t: TransmutationData = TransmutationData.new()
	t.power = power
	t.recipe = "Break(F, A) + Push(F2)"
	t.targets = EquippableData.TargetMode.UNIT
	return t


func _tied_fireball(power: int) -> TransmutationData:
	var t := _fireball(power)
	t.recipe = "Push(F2)"
	return t


func _rune_alchemist(faction: Team.Faction, cell: Vector2i, carving: TransmutationData) -> Unit:
	var u: Unit = H.spawn_solo(self, _sm, faction, cell)
	u.unit_instance.aura = { Elemental.Element.FIRE: 4 }
	var affinity: Array[Elemental.Element] = [Elemental.Element.FIRE]
	u.unit_instance.affinity = affinity
	var rune: RuneData = RuneData.new()
	rune.size = RuneData.Size.MEDIUM
	rune.inscribe(carving)
	u.equipped_weapon = rune
	return u


# Expand and resolve one queued aim the way resolve_plan would, minus the reaction catalogs
# (deterministic damage, no .tres coupling). Returns the resolved volley.
func _resolve_aim(attacker: Unit, aim: AttackAction, units: Array[Unit]) -> ResolvedPlan:
	# Both read the order's OWN stamp, exactly as resolve_plan does since #102 -- not the actor's
	# live pick, which is what let geometry and damage answer from two different attacks.
	var affected: Array[Vector2i] = Reach.get_affected_cells_from(aim.origin_cell, aim.target_cell, aim.fired_attack, null)
	var victims: Array[Unit] = RulesService.gather_attack_victims(attacker.state, affected, _board(units), aim.fired_attack)
	var plan: ResolvedPlan = ResolvedPlan.new()
	for a in AttackAction.create_volley(attacker, aim.origin_cell, aim.target_cell, victims, aim.fired_attack, affected):
		plan.attacks.append(a)
	var no_reactions: Array[ElementalReaction] = []
	PlanResolver.resolve(plan, no_reactions)
	return plan


# --- the #78 fists regression ---

func test_ai_rune_attack_fires_the_carving_not_fists() -> void:
	var fireball: TransmutationData = _fireball(5)
	var alch: Unit = _rune_alchemist(ENEMY, Vector2i(0, 0), fireball)
	var victim: Unit = H.spawn_solo(self, _sm, PLAYER, Vector2i(1, 0), { Stats.Stat.MHP: 50 })

	var units: Array[Unit] = [alch, victim]
	assert_bool(AITactics.queue_main_action(alch, _board(units), _sm, ATTACK_ONLY)).is_true()
	var aim: AttackAction = alch.squad.action_queue[0] as AttackAction
	assert_object(aim.fired_attack).is_same(fireball)   # the declare stamp -- the actual bug

	# Aura-scaled (power 5 + fire aura 4), NOT the bare-STR punch the null fallback produced.
	var plan: ResolvedPlan = _resolve_aim(alch, aim, units)
	assert_int(plan.attacks[0].resolved.damage).is_equal(9)


# --- a carving that would FIZZLE is no candidate (Deep Alchemy Phase 2) ---
#
# Push(F2) needs flame beside the caster, and the fixture's grass holds none. The candidate builder is
# asked directly as well as the chooser: the queue gate refuses the same carving, so "nothing queued"
# alone would pass with the AI's own filter deleted.
func test_the_ai_offers_no_candidate_for_a_carving_that_fizzles_where_it_stands() -> void:
	var tied: TransmutationData = _tied_fireball(5)
	var alch: Unit = _rune_alchemist(ENEMY, Vector2i(0, 0), tied)
	var victim: Unit = H.spawn_solo(self, _sm, PLAYER, Vector2i(1, 0), { Stats.Stat.MHP: 50 })
	var units: Array[Unit] = [alch, victim]
	var board := _board(units)
	assert_bool(alch.is_attack_fireable(tied)).override_failure_message(
			"fixture: the carving must be channelable, or the fizzle is not what refuses it").is_true()
	assert_str(CellSubstances.fizzle_reason(tied, alch.movement.cell, board, alch.state)).override_failure_message(
			"fixture: the carving must fizzle on this board").is_not_empty()

	assert_array(AITactics._attack_candidates(alch, board, alch.movement.cell, {})).override_failure_message(
			"the AI offered a carving that fizzles from where it stands").is_empty()
	assert_bool(AITactics.queue_main_action(alch, board, _sm, ATTACK_ONLY)).is_false()
	assert_bool(alch.squad.action_queue.any(func(a: BaseAction) -> bool: return a is AttackAction)) \
		.override_failure_message("an attack was queued anyway").is_false()


# --- nothing to fire, nothing queued (#1215) ---
#
# The player's ring offers no attack row to a unit with nothing selectable, so the AI may not
# punch either. Each case asks the player's own gate first, so parity is checked, not assumed.

func test_an_unarmed_unit_queues_no_attack_like_the_player() -> void:
	var attacker: Unit = H.spawn_solo(self, _sm, ENEMY, Vector2i(0, 0), {}, false)
	var victim: Unit = H.spawn_solo(self, _sm, PLAYER, Vector2i(1, 0), { Stats.Stat.MHP: 50 })
	assert_bool(attacker.can_fire_default_attack()).override_failure_message(
		"fixture: an empty hand should get no attack row from the player's ring").is_false()

	var units: Array[Unit] = [attacker, victim]
	assert_bool(AITactics.queue_main_action(attacker, _board(units), _sm, ATTACK_ONLY)).override_failure_message(
		"the AI attacked with an empty hand -- a null pick, which resolves as a bare-fist punch").is_false()
	assert_array(attacker.squad.action_queue).is_empty()


# The shipped shape: an alchemist whose aura no longer arms its rune (The Quarry's maim tax).
func test_an_aura_dry_alchemist_queues_no_attack_like_the_player() -> void:
	var alch: Unit = _rune_alchemist(ENEMY, Vector2i(0, 0), _fireball(5))
	alch.unit_instance.aura = {}
	var victim: Unit = H.spawn_solo(self, _sm, PLAYER, Vector2i(1, 0), { Stats.Stat.MHP: 50 })
	assert_array(alch.get_selectable_attacks()).override_failure_message(
		"fixture: the rune should have nothing channelable once the aura is gone").is_empty()
	assert_bool(alch.can_fire_default_attack()).override_failure_message(
		"fixture: a dry rune should get no attack row from the player's ring").is_false()

	var units: Array[Unit] = [alch, victim]
	assert_bool(AITactics.queue_main_action(alch, _board(units), _sm, ATTACK_ONLY)).override_failure_message(
		"the AI attacked with a dry rune -- a null pick, which resolves as a bare-fist punch").is_false()
	assert_array(alch.squad.action_queue).is_empty()


# --- attack selection (net-damage scoring, dev call 2026-07-22) ---

func test_picks_the_higher_damage_extra_over_main() -> void:
	var attacker: Unit = H.spawn_solo(self, _sm, ENEMY, Vector2i(0, 0))
	var weapon: WeaponInstance = attacker.get_equipped_weapon() as WeaponInstance
	var heavy: WeaponAttackData = WeaponAttackData.new()
	heavy.power = 8   # main is power 3; both pattern-less -> identical Manhattan-1 reach
	var extras: Array[WeaponAttackData] = [heavy]
	weapon.template.extra_attacks = extras
	var victim: Unit = H.spawn_solo(self, _sm, PLAYER, Vector2i(1, 0), { Stats.Stat.MHP: 50 })

	var units: Array[Unit] = [attacker, victim]
	assert_bool(AITactics.queue_main_action(attacker, _board(units), _sm, ATTACK_ONLY)).is_true()
	var aim: AttackAction = attacker.squad.action_queue[0] as AttackAction
	assert_object(aim.fired_attack).is_same(heavy)


func test_prefers_a_predicted_down_at_equal_damage() -> void:
	# Minimal state-awareness (dev call 2026-07-22): removals outrank raw damage, read from
	# the resolver's own lethality prediction -- the same math the queue previews.
	var attacker: Unit = H.spawn_solo(self, _sm, ENEMY, Vector2i(1, 1), {}, true, 6)
	var sturdy: Unit = H.spawn_solo(self, _sm, PLAYER, Vector2i(0, 1), { Stats.Stat.MHP: 50 })
	var frail: Unit = H.spawn_solo(self, _sm, PLAYER, Vector2i(2, 1), { Stats.Stat.MHP: 5 })

	var units: Array[Unit] = [attacker, sturdy, frail]   # sturdy first: frail must OVERTAKE
	assert_bool(AITactics.queue_main_action(attacker, _board(units), _sm, ATTACK_ONLY)).is_true()
	var aim: AttackAction = attacker.squad.action_queue[0] as AttackAction
	assert_that(aim.target_cell).is_equal(frail.movement.cell)


func test_friendly_splash_loses_to_a_clean_shot_at_the_same_victim() -> void:
	# ForwardLine through own ally into the enemy: +6 enemy, -6 ally = net 0, against a clean
	# reach-2 shot at +3. Friendly fire is a soft penalty, not a ban, and with the bar gone (#711)
	# what it does is ORDER: the clean attack wins whenever the AI has one. It used to VETO the
	# splash outright -- that half is superseded, since a candidate no longer has to beat nothing.
	var attacker: Unit = H.spawn_solo(self, _sm, ENEMY, Vector2i(0, 0))
	var weapon: WeaponInstance = attacker.get_equipped_weapon() as WeaponInstance
	weapon.template.main_attack.power = 6
	weapon.template.main_attack.hits_allies = true
	P.line(weapon.template.main_attack, 2)
	var clean: WeaponAttackData = WeaponAttackData.new()
	clean.power = 3
	P.point(clean, 2)   # far enough to skip the ally entirely
	var extras: Array[WeaponAttackData] = [clean]
	weapon.template.extra_attacks = extras
	var _friend: Unit = H.spawn_solo(self, _sm, ENEMY, Vector2i(1, 0), { Stats.Stat.MHP: 50 })
	var victim: Unit = H.spawn_solo(self, _sm, PLAYER, Vector2i(2, 0), { Stats.Stat.MHP: 50 })

	var units: Array[Unit] = [attacker, _friend, victim]
	assert_bool(AITactics.queue_main_action(attacker, _board(units), _sm, ATTACK_ONLY)).is_true()
	var aim: AttackAction = attacker.squad.action_queue[0] as AttackAction
	assert_object(aim.fired_attack).override_failure_message(
			"the AI fired through its own ally when it had a clean shot").is_same(clean)


func test_clear_line_queues_the_same_attack() -> void:
	var attacker: Unit = H.spawn_solo(self, _sm, ENEMY, Vector2i(0, 0))
	var weapon: WeaponInstance = attacker.get_equipped_weapon() as WeaponInstance
	weapon.template.main_attack.power = 6
	weapon.template.main_attack.hits_allies = true
	P.line(weapon.template.main_attack, 2)
	var victim: Unit = H.spawn_solo(self, _sm, PLAYER, Vector2i(2, 0), { Stats.Stat.MHP: 50 })

	var units: Array[Unit] = [attacker, victim]
	assert_bool(AITactics.queue_main_action(attacker, _board(units), _sm, ATTACK_ONLY)).is_true()
	# A directional aim is a FACING (#1220): the queued cell is one step out the way it points, and
	# what it must do is reach the victim down the line.
	var plan := _sm.resolve_plan(attacker.squad, _board(units))
	var hit := false
	for a in plan.attacks:
		hit = hit or a.target == victim
	assert_bool(hit).override_failure_message("the line was not aimed down the victim's lane").is_true()


# --- the priority walk + fallback builders ---

func test_sprung_weapon_falls_through_to_reload() -> void:
	# The #73 readiness economy meets the chooser: no fireable attack -> the RELOAD
	# candidate wins the walk. Next turn the spear is armed again -- no special-casing.
	var attacker: Unit = H.spawn_solo(self, _sm, ENEMY, Vector2i(0, 0))
	var template: WeaponData = WeaponData.new()
	template.weapon_type = WeaponData.WeaponType.SPRINGSPEAR
	template.main_attack = WeaponAttackData.new()
	template.main_attack.power = 5
	template.main_attack.requires_readiness = true
	var spear: SpringspearWeaponInstance = WeaponInstance.make(template) as SpringspearWeaponInstance
	spear.ready = false   # sprung
	attacker.equipped_weapon = spear
	var _victim: Unit = H.spawn_solo(self, _sm, PLAYER, Vector2i(1, 0))

	var units: Array[Unit] = [attacker, _victim]
	var priority: Array = [BaseAction.ActionType.ATTACK, BaseAction.ActionType.RELOAD]
	assert_bool(AITactics.queue_main_action(attacker, _board(units), _sm, priority)).is_true()
	assert_int(H.given_orders(attacker.squad).size()).is_equal(1)
	assert_int(attacker.squad.action_queue[0].action_type).is_equal(BaseAction.ActionType.RELOAD)


func test_rev_capable_weapon_revs_when_nothing_else_applies() -> void:
	# Chainsword can always rev (#84) -- H.make_weapon()'s default family. No target on the
	# board and nothing to reload: REV is the only candidate left in the walk (finding #3).
	var attacker: Unit = H.spawn_solo(self, _sm, ENEMY, Vector2i(0, 0))

	var units: Array[Unit] = [attacker]
	var priority: Array = [BaseAction.ActionType.ATTACK, BaseAction.ActionType.RELOAD, BaseAction.ActionType.REV]
	assert_bool(AITactics.queue_main_action(attacker, _board(units), _sm, priority)).is_true()
	assert_int(H.given_orders(attacker.squad).size()).is_equal(1)
	assert_int(attacker.squad.action_queue[0].action_type).is_equal(BaseAction.ActionType.REV)


func test_non_rev_weapon_declines_rev() -> void:
	var attacker: Unit = H.spawn_solo(self, _sm, ENEMY, Vector2i(0, 0), {}, false)   # unarmed

	var units: Array[Unit] = [attacker]
	assert_bool(AITactics.queue_main_action(attacker, _board(units), _sm, [BaseAction.ActionType.REV])).is_false()
	assert_array(attacker.squad.action_queue).is_empty()


func test_burrow_capable_weapon_burrows_when_nothing_else_applies() -> void:
	# Drill (#726): the BURROW arm mirrors REV's. No target, nothing to reload, nothing to rev --
	# and this grid-free board has no terrain store, so cover reads 0 and the Drill's routine lets
	# it dig (the covered-cell refusal is tests/ai/test_weapon_routines.gd's, on real terrain).
	var attacker: Unit = H.spawn_solo(self, _sm, ENEMY, Vector2i(0, 0))
	var template := WeaponData.new()
	template.weapon_type = WeaponData.WeaponType.DRILL
	template.main_attack = WeaponAttackData.new()
	template.main_attack.power = 3
	attacker.equipped_weapon = WeaponInstance.make(template)

	var units: Array[Unit] = [attacker]
	var priority: Array = [BaseAction.ActionType.ATTACK, BaseAction.ActionType.RELOAD, BaseAction.ActionType.REV, BaseAction.ActionType.BURROW]
	assert_bool(AITactics.queue_main_action(attacker, _board(units), _sm, priority)).is_true()
	assert_int(H.given_orders(attacker.squad).size()).is_equal(1)
	assert_int(attacker.squad.action_queue[0].action_type).is_equal(BaseAction.ActionType.BURROW)


func test_non_drill_weapon_declines_burrow() -> void:
	var attacker: Unit = H.spawn_solo(self, _sm, ENEMY, Vector2i(0, 0))   # Chainsword: revs, never digs

	var units: Array[Unit] = [attacker]
	assert_bool(AITactics.queue_main_action(attacker, _board(units), _sm, [BaseAction.ActionType.BURROW])).is_false()
	assert_array(attacker.squad.action_queue).is_empty()


func test_priority_order_is_respected_when_both_are_buildable() -> void:
	var unit: Unit = H.spawn_solo(self, _sm, ENEMY, Vector2i(1, 1))
	var fallen: Unit = H.spawn_solo(self, _sm, ENEMY, Vector2i(0, 1))
	fallen.take_damage(12)   # fatal, sub-overkill (MHP 10) -> DOWNED
	assert_bool(fallen.is_downed()).is_true()
	var _victim: Unit = H.spawn_solo(self, _sm, PLAYER, Vector2i(2, 1), { Stats.Stat.MHP: 50 })

	var units: Array[Unit] = [unit, fallen, _victim]
	var priority: Array = [BaseAction.ActionType.RESCUE, BaseAction.ActionType.ATTACK]
	assert_bool(AITactics.queue_main_action(unit, _board(units), _sm, priority)).is_true()
	assert_int(unit.squad.action_queue[0].action_type).is_equal(BaseAction.ActionType.RESCUE)


func test_rescue_picks_the_most_urgent_clock() -> void:
	var rescuer: Unit = H.spawn_solo(self, _sm, ENEMY, Vector2i(1, 1))
	var stable: Unit = H.spawn_solo(self, _sm, ENEMY, Vector2i(0, 1))
	var urgent: Unit = H.spawn_solo(self, _sm, ENEMY, Vector2i(1, 0))
	stable.take_damage(12)
	urgent.take_damage(12)
	assert_bool(stable.is_downed() and urgent.is_downed()).is_true()
	stable.downed_turns_remaining = 3
	urgent.downed_turns_remaining = 1   # dies soonest -- listed second, must still win

	var units: Array[Unit] = [rescuer, stable, urgent]
	assert_bool(AITactics.queue_main_action(rescuer, _board(units), _sm, [BaseAction.ActionType.RESCUE])).is_true()
	var rescue: RescueAction = rescuer.squad.action_queue[0] as RescueAction
	assert_object(rescue).is_not_null()
	assert_object(rescue.target).is_same(urgent)


# Urgency is whichever clock kills first (#1779), so the water's counts too.
func test_rescue_picks_the_body_the_water_takes_first() -> void:
	var rescuer: Unit = H.spawn_solo(self, _sm, ENEMY, Vector2i(1, 1))
	var ashore: Unit = H.spawn_solo(self, _sm, ENEMY, Vector2i(0, 1))
	var sinking: Unit = H.spawn_solo(self, _sm, ENEMY, Vector2i(1, 0))
	ashore.force_down()
	sinking.force_down()
	ashore.downed_turns_remaining = 2
	sinking.water_turns_remaining = 1   # its down's clock is the longer of the two bodies'

	var units: Array[Unit] = [rescuer, ashore, sinking]
	assert_bool(AITactics.queue_main_action(rescuer, _board(units), _sm, [BaseAction.ActionType.RESCUE])).is_true()
	var rescue: RescueAction = rescuer.squad.action_queue[0] as RescueAction
	assert_object(rescue).is_not_null()
	assert_object(rescue.target).is_same(sinking)


func test_rescue_leaves_a_stabilised_body_for_the_one_still_on_a_clock() -> void:
	# #1002: a healed body is on NO clock, stored as the -1 sentinel. Read as an ordinary number
	# that is the most urgent value there is -- so the sort walks past an ally one turn from death
	# to haul someone who is in no danger at all.
	var rescuer: Unit = H.spawn_solo(self, _sm, ENEMY, Vector2i(1, 1))
	var stabilised: Unit = H.spawn_solo(self, _sm, ENEMY, Vector2i(0, 1), { Stats.Stat.MHP: 20 })
	var dying: Unit = H.spawn_solo(self, _sm, ENEMY, Vector2i(1, 0))
	stabilised.force_down()
	dying.force_down()
	stabilised.heal(8)                   # stops the clock -- listed FIRST, and must still lose
	dying.downed_turns_remaining = 1
	assert_int(stabilised.downed_turns_remaining).override_failure_message(
			"the heal left a clock running, so this is an ordinary urgency compare and proves nothing") \
			.is_equal(-1)

	var units: Array[Unit] = [rescuer, stabilised, dying]
	assert_bool(AITactics.queue_main_action(rescuer, _board(units), _sm, [BaseAction.ActionType.RESCUE])).is_true()
	var rescue: RescueAction = rescuer.squad.action_queue[0] as RescueAction
	assert_object(rescue).is_not_null()
	assert_object(rescue.target).is_same(dying)
