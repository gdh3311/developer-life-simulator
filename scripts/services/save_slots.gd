extends RefCounted
## Read-only inspection never changes the mounted workspace or process environment.
const Store := preload("res://scripts/services/save_store.gd")
const COUNT := 3


static func valid(number: int) -> bool:
	return number >= 1 and number <= COUNT


static func directory(number: int) -> String:
	assert(valid(number))
	return "user://sandbox" if number == 1 else "user://sandbox-%d" % number


static func path(number: int) -> String:
	return directory(number).path_join("save.json")


static func complete(root: String) -> bool:
	for git in ["home/newhire/commerce-api/.git", "bot/commerce-api/.git", "ci/commerce-api/.git", "remote/commerce-api.git"]:
		for file in ["HEAD", "config"]:
			if not FileAccess.file_exists(root.path_join(git).path_join(file)):
				return false
	return true


static func _summary(result: Dictionary) -> String:
	if not result["ok"]:
		return ""
	var data: Dictionary = result["data"]
	return "%s  ·  DAY %d  %02d:%02d  ·  %s" % [str(data["player_name"]).strip_escapes().left(20), data["day"], int(data["minutes"] / 60.0), data["minutes"] % 60, Game.tx(Game.RANKS[data["rank"]])]


static func fingerprint(file: String) -> String:
	return FileAccess.get_sha256(file) if FileAccess.file_exists(file) else "-"


static func revision(file: String) -> String:
	return fingerprint(file) + "/" + fingerprint(file + ".bak")


static func inspect(number: int) -> Dictionary:
	if not valid(number):
		return {"status": "invalid"}
	var root := directory(number)
	var file := path(number)
	var defaults := Game._default_state()
	var main := Store._read_one(file, defaults)
	var backup := Store._read_one(file + ".bak", defaults)
	var info := {"status": "invalid", "main": _summary(main), "backup": _summary(backup),
		"revision": revision(file)}
	var folder := DirAccess.open(root)
	if folder == null:
		if not DirAccess.dir_exists_absolute(root) and not FileAccess.file_exists(root):
			info.status = "empty"
		return info
	folder.include_hidden = true
	if folder.get_files().is_empty() and folder.get_directories().is_empty():
		info.status = "empty"
	elif main.error == "newer_version" or backup.error == "newer_version":
		info.status = "newer"
	elif not complete(root):
		info.status = "incomplete"
	elif (main.ok and main.data.get("save_slot", 1) != number) or (backup.ok and backup.data.get("save_slot", 1) != number):
		info.status = "mismatch"
	elif main.ok:
		info.status = "ready"
	elif backup.ok:
		info.status = "recover"
	return info
