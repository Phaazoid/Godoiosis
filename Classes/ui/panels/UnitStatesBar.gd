extends HBoxContainer
class_name UnitStatesBar

# The inspect panel's states bar (#6): one icon per state the unit is in. Handed the board so a state
# held only while standing somewhere (smoke's Smoked, #1319) is drawn with the rest.

func set_unit(unit: Unit, board: BoardContext = null) -> void:
	if unit == null:
		StateIcons.populate(self, [])
		return
	StateIcons.populate(self, GasRules.states_of(unit, board), unit.state)
