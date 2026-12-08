extends Resource
class_name Campaign

# An authored chain of missions (#1724): play them in order and the roster carries from one to the
# next. CampaignRun is the run in progress; this is only the list.
#
# Missions are scenario PATHS, never references, so a renamed board cannot hard-fail the file (#596);
# missing_missions() names any path that no longer resolves, and the Mission Select row greys on it.
#
# No display_name: a campaign's identity is its FILENAME, a Roster's rule (RosterCatalog).

const CAMPAIGN_DIR := "res://Resources/Campaigns/"

@export var missions: Array[String] = []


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
	var campaign := load(path) as Campaign
	if campaign == null:
		push_error("Campaign '%s' did not load as a Campaign (%s)." % [name, path])
	return campaign


func missing_missions() -> Array[String]:
	var missing: Array[String] = []
	for path: String in missions:
		if not ResourceLoader.exists(path):
			missing.append(path)
	return missing


# Why this campaign cannot start, or "".
func start_block_reason() -> String:
	if missions.is_empty():
		return "This campaign lists no missions."
	var missing := missing_missions()
	if not missing.is_empty():
		return "Missing mission: %s" % ", ".join(missing.map(func(path: String) -> String: return ScenarioManager.display_name(path)))
	return ""
