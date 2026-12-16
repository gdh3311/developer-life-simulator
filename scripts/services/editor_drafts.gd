extends RefCounted
## Autosaved editor drafts are scoped to a checkout and never change the working copy.

static func scope(path: String) -> String:
	return "studio" if path.begins_with("studio://") else "git:" + Workspace.branch


static func _key(path: String, checkout: String) -> String:
	return JSON.stringify([checkout, path])


static func read(path: String, checkout: String) -> Dictionary:
	var data: Variant = Game.state["editor_drafts"].get(_key(path, checkout), {})
	if data is Dictionary and data.get("base") is String and data.get("text") is String:
		return data
	return {}


static func store(path: String, checkout: String, base: String, text: String) -> bool:
	var key := _key(path, checkout)
	if base == text:
		return Game.state["editor_drafts"].erase(key)
	var updated := {"base": base, "text": text}
	if Game.state["editor_drafts"].get(key) == updated:
		return false
	Game.state["editor_drafts"][key] = updated
	return true
