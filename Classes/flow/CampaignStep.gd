extends Resource
class_name CampaignStep

# One step of a Campaign (#1730): the mission to play, the interlude played once it is cleared, and
# whether the hub (HubCard) opens after that. Steps embed in the Campaign file, so both travel with their
# mission through every reorder.

# A scenario PATH, never a reference, so a renamed board cannot hard-fail the campaign (#596).
@export var mission: String = ""
@export var hub_after: bool = false
# A cutscene between this mission and the next, null for none: a reference, DialogBeat.timeline's way.
@export var interlude: DialogicTimeline = null


static func of(path: String, hub := false) -> CampaignStep:
	var step := CampaignStep.new()
	step.mission = path
	step.hub_after = hub
	return step
