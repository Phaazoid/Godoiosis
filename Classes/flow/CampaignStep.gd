extends Resource
class_name CampaignStep

# One step of a Campaign (#1730): the mission to play, and whether the hub (HubCard) opens after it is
# cleared. Steps embed in the Campaign file, so a flag travels with its mission through every reorder.

# A scenario PATH, never a reference, so a renamed board cannot hard-fail the campaign (#596).
@export var mission: String = ""
@export var hub_after: bool = false


static func of(path: String, hub := false) -> CampaignStep:
	var step := CampaignStep.new()
	step.mission = path
	step.hub_after = hub
	return step
