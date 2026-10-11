extends RefCounted
## reference/ sits beside game/, outside res://, because it describes the
## prototype rather than being part of the game. Only tests read it, and only
## from a source checkout; nothing in an exported build may depend on it.


static func dir() -> String:
	return ProjectSettings.globalize_path("res://").path_join("../reference").simplify_path()


static func prototype_path() -> String:
	return ProjectSettings.globalize_path("res://").path_join("../prototype/valence.html").simplify_path()


## parsed JSON, or null if the file is missing or doesn't parse
static func json(name: String) -> Variant:
	var path := dir().path_join(name)
	if not FileAccess.file_exists(path):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(path))
