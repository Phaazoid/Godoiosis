extends Resource
class_name CampaignSave

# A campaign run's file form (#186), carried by a SaveGame taken at camp. A DECLARED second
# representation: CampaignRun is authoritative while playing, and this is written only by
# CampaignRun.to_save() and read only by CampaignRun.from_save(). Its fields are CampaignRun's SAVED ones,
# plus FILE_ONLY_FIELDS.

# carried_order: a saved Dictionary loads back in sorted key order, and carried's order is offer order.
const FILE_ONLY_FIELDS: Array[StringName] = [&"carried_order"]

# A copy of the campaign, so a campaign edited or deleted later cannot strand the save.
@export var campaign: Campaign
@export var campaign_name := ""
@export var index := 0
@export var carried: Dictionary[String, ScenarioUnitEntry] = {}
@export var carried_order: Array[String] = []
@export var fallen: Array[String] = []
@export var stash: Array[Item] = []
@export var owns_stash := false
@export var placements: Dictionary[String, Assignment.Kind] = {}
@export var recovery_picks: Dictionary[String, Vector2i] = {}
@export var regrowing: Dictionary[String, Dictionary] = {}
