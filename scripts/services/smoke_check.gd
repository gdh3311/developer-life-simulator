extends RefCounted
## `DeveloperLifeSimulator.exe --headless -- --smoke`: checks an installed build on this machine and
## quits. Exit code 0 = fine. Run it with APPDATA pointed at an empty folder to keep real saves untouched
## (tools/build/smoke_windows.ps1 does this).

const Runtime := preload("res://scripts/services/runtime.gd")
const BuildInfo := preload("res://scripts/services/build_info.gd")


static func requested() -> bool:
	return "--smoke" in OS.get_cmdline_user_args()


static func run(tree: SceneTree) -> void:
	var failed: Array[String] = []   # a lambda can't change a captured int, but can append
	var report := func(ok: bool, what: String) -> void:
		print("SMOKE ", "OK  " if ok else "FAIL", " ", what)
		if not ok:
			failed.append(what)
	print("SMOKE build ", BuildInfo.label())
	report.call(OS.has_feature("template"), "running as an exported build")
	for f in ["res://content/ci/en/c02/ci_requests.test.ts", "res://content/commerce-api/en/c02/request_probe.mjs", "res://content/desk/catalog.json"]:
		report.call(FileAccess.get_file_as_string(f).length() > 0, "packed: " + f)
	report.call(Runtime.bundled("node/node.exe") != "", "bundled node next to the executable")
	report.call(Runtime.bundled("git/cmd/git.exe") != "", "bundled git next to the executable")
	report.call(Runtime.sandboxed(), "sandbox helper present")
	Game.reset_state()
	var started := Time.get_ticks_msec()
	var mounted: Dictionary = await Workspace.prepare()
	report.call(mounted.get("ok", false), "company workspace created (%.1f s) %s" % [(Time.get_ticks_msec() - started) / 1000.0, mounted.get("message", "")])
	if mounted.get("ok", false):
		var status: Dictionary = await Workspace.git(["status", "--short", "--branch"])
		report.call(int(status.get("code", 1)) == 0, "git works in the workspace")
		started = Time.get_ticks_msec()
		var tests: Dictionary = await Workspace.run_tests("", false)
		report.call(tests.get("ok", false) and int(tests.get("passed", 0)) > 0,
			"player tests run in the sandbox (%d passed, %.1f s)" % [int(tests.get("passed", 0)), (Time.get_ticks_msec() - started) / 1000.0])
		var shown := Workspace.virtualize(Workspace.repo + " " + Workspace.root)
		report.call(not OS.get_environment("USERNAME") in shown, "paths shown to the player are virtual (%s)" % shown)
	print("SMOKE %s (%d failures)" % ["PASSED" if failed.is_empty() else "FAILED", failed.size()])
	tree.quit(0 if failed.is_empty() else 1)
