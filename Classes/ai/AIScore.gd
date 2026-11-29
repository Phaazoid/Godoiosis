extends RefCounted
class_name AIScore

# What a resolved plan is worth to one side (#1220): the AI's whole notion of "better", built by
# AITactics._score_plan. Eight terms compared LEXICOGRAPHICALLY, never summed -- a lower term speaks
# only when every higher one ties exactly, which is what makes each a ruling rather than a weight.
#
# The order is the dev's (rulings on #117, 2026-10-04/05, #1230's limbs and #1655's own harm): a
# mission-ending kill above everything, then removals, what our own attack does to our own side,
# squad breaks, saves, limbs taken, damage, and what engaging costs us last. Every term is NET --
# for the side being scored, against it otherwise -- so a marginal is one plan's score minus another.

var mission := 0    # protected units killed while the mission says they must survive (#572)
var removals := 0   # units taken off their feet, per victim
var own_harm := 0   # HP our own attacks and the drownings they cause take off our side (#1655); LOWER is better
var splits := 0     # units knocked out of their squad (#761)
var saves := 0      # bodies a heal stabilised that nobody would have rescued this turn
var limbs := 0      # limbs taken off units standing at plan start (#1230)
var damage := 0     # damage dealt plus HP actually restored; overkill and overheal worth nothing
var taken := 0      # damage our side takes from reactions; LOWER is better


static func of(mission_term: int, removal_term: int, own_harm_term: int, split_term: int, save_term: int,
		limb_term: int, damage_term: int, taken_term: int) -> AIScore:
	var out := AIScore.new()
	out.mission = mission_term
	out.removals = removal_term
	out.own_harm = own_harm_term
	out.splits = split_term
	out.saves = save_term
	out.limbs = limb_term
	out.damage = damage_term
	out.taken = taken_term
	return out


static func zero() -> AIScore:
	return AIScore.new()


func minus(other: AIScore) -> AIScore:
	return of(mission - other.mission, removals - other.removals, own_harm - other.own_harm,
			splits - other.splits, saves - other.saves, limbs - other.limbs, damage - other.damage,
			taken - other.taken)


func beats(other: AIScore) -> bool:
	if mission != other.mission:
		return mission > other.mission
	if removals != other.removals:
		return removals > other.removals
	if own_harm != other.own_harm:
		return own_harm < other.own_harm
	if splits != other.splits:
		return splits > other.splits
	if saves != other.saves:
		return saves > other.saves
	if limbs != other.limbs:
		return limbs > other.limbs
	if damage != other.damage:
		return damage > other.damage
	return taken < other.taken


func _to_string() -> String:
	return "(mission %d, removals %d, own harm %d, splits %d, saves %d, limbs %d, damage %d, taken %d)" % [
			mission, removals, own_harm, splits, saves, limbs, damage, taken]
