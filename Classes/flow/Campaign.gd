extends Resource
class_name Campaign

# An authored chain of missions (#1724): play them in order and the roster carries from one to the
# next. CampaignRun is the run in progress; this is only the list.
#
# Each step (CampaignStep, #1730) names a mission, its interlude and whether the hub opens after it.
# Missions are scenario PATHS, never references, so a renamed board cannot hard-fail the file (#596);
# an interlude IS a reference, which is why the load is ContentRepair's;
# missing_missions() names any path that no longer resolves, and the Mission Select row greys on it.
#
# No display_name: a campaign's identity is its FILENAME, a Roster's rule (RosterCatalog).

const CAMPAIGN_DIR := "res://Resources/Campaigns/"

@export var steps: Array[CampaignStep] = []


static func saved_campaigns() -> Array[String]:
	var names: Array[String] = []
	for file: String in ResourceDir.files_with_extension(CAMPAIGN_DIR, ".tres"):
		names.append(file.trim_suffix(".tres"))
	return names


static func campaign_path(name: String) -> String:
	return "%s%s.tres" % [CAMPAIGN_DIR, name]


static func resolve(name: String) -> Campaign:
	var path := campaign_path(name)
	if name == "" or not ResourceLoader.exists(path):
		push_error("Campaign '%s' does not exist (%s)." % [name, path])
		return null
	var campaign := from_file(path)
	if campaign == null:
		push_error("Campaign '%s' did not load as a Campaign (%s)." % [name, path])
	return campaign


# The one load. Tolerant (#608): a step's interlude is a reference, and a timeline renamed or deleted
# since loads as no interlude rather than failing the campaign.
static func from_file(path: String) -> Campaign:
	return ContentRepair.load_tolerant(path) as Campaign


# The missions in order, for a reader that wants only the paths.
func mission_paths() -> Array[String]:
	var paths: Array[String] = []
	for step: CampaignStep in steps:
		paths.append(step.mission if step != null else "")
	return paths


func missing_missions() -> Array[String]:
	var missing: Array[String] = []
	for path: String in mission_paths():
		if not ResourceLoader.exists(path):
			missing.append(path)
	return missing


# Does a camp follow this step (#1730)? Never after the last mission, whatever its flag says.
func hub_follows(step: int) -> bool:
	return step >= 0 and step < steps.size() - 1 and steps[step] != null and steps[step].hub_after


# Why no camp follows this step, or "" (#1754).
func hub_block_reason(step: int) -> String:
	if hub_follows(step):
		return ""
	return "No camp follows the last mission." if step == steps.size() - 1 \
			else "Tick Hub after first: no camp follows this mission."


# Why this campaign cannot start, or "".
func start_block_reason() -> String:
	if steps.is_empty():
		return "This campaign lists no missions."
	var missing := missing_missions()
	if not missing.is_empty():
		return "Missing mission: %s" % ", ".join(missing.map(func(path: String) -> String: return ScenarioManager.display_name(path)))
	return ""
