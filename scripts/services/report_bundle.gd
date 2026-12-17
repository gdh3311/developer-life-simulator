extends RefCounted
## "Make a bug report": one zip on the desktop with the build number, the system, the game log and a
## copy of the current save — with the player's real paths and Windows user name taken out, so the
## file can be sent as it is. Nothing is uploaded.

const BuildInfo := preload("res://scripts/services/build_info.gd")
const Runtime := preload("res://scripts/services/runtime.gd")
const LOG_DIR := "user://logs"


## Returns { ok, path, message }.
static func make() -> Dictionary:
	var stamp := Time.get_datetime_string_from_system().replace(":", "").replace("T", "-")
	var folder := OS.get_system_dir(OS.SYSTEM_DIR_DESKTOP)
	if folder == "" or not DirAccess.dir_exists_absolute(folder):
		folder = OS.get_user_data_dir()
	var path := folder.path_join("DLS-report-%s.zip" % stamp)
	var zip := ZIPPacker.new()
	if zip.open(path) != OK:
		return {"ok": false, "path": "", "message": Game.L("보고 파일을 만들지 못했습니다.", "Couldn't create the report file.")}
	_add(zip, "about.txt", about())
	var logs := ProjectSettings.globalize_path(LOG_DIR)
	if DirAccess.dir_exists_absolute(logs):
		var names := Array(DirAccess.get_files_at(logs))
		names.sort()
		for name in names.slice(maxi(0, names.size() - 3)):   # the current log and the two before
			_add(zip, "logs/" + name, scrub(FileAccess.get_file_as_string(logs.path_join(name))))
	for pair in [[Game.SAVE_PATH, "save.json"], ["user://settings.json", "settings.json"]]:
		if FileAccess.file_exists(pair[0]):
			_add(zip, pair[1], scrub(FileAccess.get_file_as_string(pair[0])))
	zip.close()
	return {"ok": true, "path": path, "message": Game.L("바탕 화면에 %s을(를) 만들었습니다.", "Saved %s to the desktop.") % path.get_file()}


static func about() -> String:
	var lines := [
		"Developer Life Simulator " + BuildInfo.label(),
		"OS: %s %s" % [OS.get_name(), OS.get_version()],
		"Locale: %s / game language: %s" % [OS.get_locale(), Game.lang],
		"Renderer: %s" % RenderingServer.get_video_adapter_name(),
		"Screen: %s" % str(DisplayServer.screen_get_size()),
		"Sandbox: %s" % ("on" if Runtime.sandboxed() else "off"),
		"Node: %s" % Runtime.node().get_file(),
		"Git: %s" % Runtime.git().get_file(),
		"Save slot: %d, day %d" % [Workspace.slot, int(Game.state.get("day", 0))],
	]
	return scrub("\n".join(lines) + "\n")


## Takes the player's own paths and account name out of text.
static func scrub(text: String) -> String:
	var pairs: Array = []
	for v in ["USERPROFILE", "APPDATA", "LOCALAPPDATA", "TEMP", "HOME"]:
		var p := OS.get_environment(v)
		if p.length() > 3:
			pairs.append([p, "%" + v + "%"])
	pairs.append([OS.get_user_data_dir(), "<user data>"])
	# Longest first, in both slash styles, so a longer path isn't half-replaced by a shorter one.
	pairs.sort_custom(func(a, b): return String(a[0]).length() > String(b[0]).length())
	for pair in pairs:
		var p: String = pair[0]
		text = text.replace(p, pair[1]).replace(p.replace("\\", "/"), pair[1]).replace(p.replace("/", "\\"), pair[1])
		text = text.replace(p.replace("\\", "\\\\"), pair[1])   # as written inside JSON strings
	var user := OS.get_environment("USERNAME")
	if user.length() > 1:
		text = text.replace(user, "<user>")
	return text


static func _add(zip: ZIPPacker, name: String, text: String) -> void:
	zip.start_file(name)
	zip.write_file(text.to_utf8_buffer())
	zip.close_file()
