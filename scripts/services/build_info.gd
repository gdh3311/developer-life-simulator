extends RefCounted
## The build's version and number. tools/build/export_windows.ps1 writes res://build.json (git commit,
## date, build number) before exporting; a development checkout has none and shows "dev".

const PATH := "res://build.json"

static var _info: Dictionary = {}


static func info() -> Dictionary:
	if _info.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH)) if FileAccess.file_exists(PATH) else null
		_info = parsed if parsed is Dictionary else {}
		_info["version"] = String(ProjectSettings.get_setting("application/config/version", "0.0.0"))
		if not _info.has("build"):
			_info["build"] = "dev"
	return _info


## "0.9.0 (build 12 · 8a244de)" or "0.9.0 (dev)".
static func label() -> String:
	var i := info()
	if String(i["build"]) == "dev":
		return "%s (dev)" % i["version"]
	return "%s (build %s · %s)" % [i["version"], i["build"], String(i.get("commit", "?"))]
