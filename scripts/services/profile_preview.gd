extends RefCounted
## Compare the reported profile to the saved working tree without changing either one.

const SOURCE := "src/users/displayName.ts"
const PROBE := "res://content/web/studio/profile_probe.mjs"
const SAMPLE_COUNT := 6


static func run(regression: bool) -> Dictionary:
	if not Workspace.is_ready or not Workspace.has_node_runtime():
		return {"error": Game.L("프로필을 실행하려면 준비된 저장소와 Node.js가 필요합니다.",
			"The profile preview needs a ready workspace and Node.js.")}
	var saved := Workspace.resolve(SOURCE)
	if not FileAccess.file_exists(saved):
		return {"error": Game.L("현재 작업 브랜치에서 프로필 파일을 찾을 수 없습니다.",
			"The profile file is missing from the current branch.")}
	var source_stamp := FileAccess.get_file_as_string(saved).sha256_text()
	var branch := Workspace.branch
	var stem := Workspace.root.path_join("profile-preview-%d" % Time.get_ticks_usec())
	var probe := stem + ".mjs"
	var reported := stem + ".mts"
	var reported_source := Workspace.content("m04/displayName.ts" if regression else "base/" + SOURCE)
	if not _write(probe, FileAccess.get_file_as_string(PROBE)) or not _write(reported, reported_source):
		DirAccess.remove_absolute(probe)
		DirAccess.remove_absolute(reported)
		return {"error": Game.L("미리보기 파일을 준비하지 못했습니다.", "Couldn't prepare the preview files.")}
	var result := await Workspace.run("node", ["--experimental-strip-types", "--no-warnings", probe, reported, saved], 5.0)
	DirAccess.remove_absolute(probe)
	DirAccess.remove_absolute(reported)
	if result["code"] == 0:
		for line in String(result["out"]).split("\n"):
			if not line.begins_with("CODIEN_PROFILE="):
				continue
			var parsed = JSON.parse_string(line.trim_prefix("CODIEN_PROFILE="))
			if parsed is Dictionary and parsed.get("reported") is Array and parsed["reported"].size() == SAMPLE_COUNT:
				parsed["branch"] = branch
				parsed["stamp"] = source_stamp
				return parsed
	return {"error": Game.L("프로필을 실행하지 못했습니다. 코드와 Node.js 실행 환경을 확인하세요.",
		"Couldn't run the profile preview. Check the code and your Node.js runtime.")}


static func _write(path: String, source: String) -> bool:
	if source.is_empty():
		return false
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(source)
	return file.get_error() == OK
