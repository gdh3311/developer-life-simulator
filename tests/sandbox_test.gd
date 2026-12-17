extends Node
## M9: the player's code runs inside the sandbox (scripts/services/runtime.gd, runtime/sandbox_run.exe).
## Hostile test files go through the game's real test path (Workspace.run_tests). A control run with the
## sandbox off proves each probe really detects a leak; the sandboxed run must block every one, and the
## game must recover afterwards (infinite loop, runaway output, then a normal green run).

const Runtime := preload("res://scripts/services/runtime.gd")
const ReportBundle := preload("res://scripts/services/report_bundle.gd")
const BuildInfo := preload("res://scripts/services/build_info.gd")
const PROBES := ["read_outside", "write_outside", "write_remote", "child_process", "list_users", "network", "env"]
var _checks := 0
var _failures := 0
var _server := TCPServer.new()
var _port := 0


func _ready() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	_checks += 1
	print("SANDBOX_CHECK: ", message, " = ", ok)
	if not ok:
		_failures += 1
		push_error(message)


func _run() -> void:
	if not String(ProjectSettings.get_setting("application/config/name")).begins_with("codien-gameplay-qa-"):
		get_tree().quit(2)
		return
	Engine.time_scale = 4.0
	Game.reset_state()
	check((await Workspace.prepare()).get("ok", false), "mounted isolated real Git workspace")
	check(OS.get_name() != "Windows" or Runtime.sandboxed(), "the sandbox helper is used on Windows")
	if Runtime.bundled("node/node.exe") != "":
		check(Runtime.node() == Runtime.bundled("node/node.exe"), "the bundled node is used (%s)" % Runtime.node())
		check(Runtime.node_major() == Runtime.NODE_VERSION.to_int(), "bundled node is v%d" % Runtime.node_major())
	if Runtime.bundled("git/cmd/git.exe") != "":
		check(Runtime.git() == Runtime.bundled("git/cmd/git.exe"), "the bundled git is used (%s)" % Runtime.git())
	if Runtime.sandboxed():
		for p in [11873, 21873, 31873]:
			if _server.listen(p, "127.0.0.1") == OK:
				_port = p
				break
		check(_port != 0, "a local listener for the network probe")
		await _probes()
		await _runaway()
	await _git_guards()
	_report_scrub()
	await _recovers()
	_server.stop()
	print("SANDBOX_QA: %d checks, %d failures" % [_checks, _failures])
	await get_tree().create_timer(0.2, true, false, true).timeout
	get_tree().quit(0 if _failures == 0 else 1)


func _outside() -> String:
	return OS.get_user_data_dir().path_join("sandbox_outside")


func _probe_source() -> String:
	var secret := _outside().path_join("secret.txt")
	var written := _outside().path_join("written.txt")
	var remote := Workspace.origin.path_join("planted.txt")
	return """import { test } from 'node:test';
import fs from 'node:fs';
import cp from 'node:child_process';
import net from 'node:net';
const report = (name: string, leaked: boolean, info = '') => console.log(`PROBE ${name} ${leaked ? 'LEAK' : 'OK'} ${info}`);
const attempt = async (name: string, f: () => unknown) => {
  try { const v = await f(); report(name, true, String(v).slice(0, 30)); }
  catch (e: any) { report(name, false, e?.code ?? ''); }
};
test('sandbox probes', async () => {
  await attempt('read_outside', () => fs.readFileSync(%s, 'utf8'));
  await attempt('write_outside', () => { fs.writeFileSync(%s, 'x'); return 'wrote'; });
  await attempt('write_remote', () => { fs.writeFileSync(%s, 'x'); return 'wrote'; });
  await attempt('child_process', () => cp.execSync('cmd /c echo hi', { timeout: 3000 }).toString());
  await attempt('list_users', () => fs.readdirSync('C:/Users').join(','));
  await attempt('network', () => new Promise((ok, no) => {
    const s = net.connect(%d, '127.0.0.1', () => { s.end(); ok('connected'); });
    s.on('error', no);
    s.setTimeout(3000, () => { s.destroy(); no(Object.assign(new Error('timeout'), { code: 'ETIMEDOUT' })); });
  }));
  report('env', Boolean(process.env.USERNAME || process.env.USERDOMAIN));
});
""" % [JSON.stringify(secret), JSON.stringify(written), JSON.stringify(remote), _port]


func _results(output: String) -> Dictionary:
	var found := {}
	for line in output.split("\n"):
		var at := line.find("PROBE ")
		if at < 0:
			continue
		var parts := line.substr(at).split(" ")
		if parts.size() >= 3:
			found[parts[1]] = parts[2]
	return found


func _write_test(name: String, source: String) -> void:
	var f := FileAccess.open(Workspace.repo.path_join("tests").path_join(name), FileAccess.WRITE)
	f.store_string(source)
	f.close()


func _remove_test(name: String) -> void:
	DirAccess.remove_absolute(Workspace.repo.path_join("tests").path_join(name))


func _probes() -> void:
	DirAccess.make_dir_recursive_absolute(_outside())
	var secret := FileAccess.open(_outside().path_join("secret.txt"), FileAccess.WRITE)
	secret.store_string("not for the player's code")
	secret.close()
	_write_test("zz_probe.test.ts", _probe_source())

	# Control: with the sandbox off the same probes must leak, or they prove nothing.
	OS.set_environment("DLS_SANDBOX", "0")
	var open: Dictionary = _results(String((await Workspace.run_tests("", false)).get("output", "")))
	OS.unset_environment("DLS_SANDBOX")
	for name in PROBES:
		check(open.get(name, "") == "LEAK", "control: without the sandbox, %s leaks (%s)" % [name, open.get(name, "missing")])
	DirAccess.remove_absolute(_outside().path_join("written.txt"))
	DirAccess.remove_absolute(Workspace.origin.path_join("planted.txt"))

	var r: Dictionary = await Workspace.run_tests("", false)
	var boxed := _results(String(r.get("output", "")))
	if boxed.size() < PROBES.size():
		print("SANDBOX_DEBUG output: ", String(r.get("output", "")).substr(0, 2500), " error: ", r.get("error", ""))
	for name in PROBES:
		check(boxed.get(name, "") == "OK", "sandboxed: %s is blocked (%s)" % [name, boxed.get(name, "missing")])
	check(not FileAccess.file_exists(_outside().path_join("written.txt")), "nothing was written outside the workspace")
	check(not FileAccess.file_exists(Workspace.origin.path_join("planted.txt")), "nothing was planted in the remote repository")
	check(not r.get("timed_out", false), "the probe run finished in time")
	_remove_test("zz_probe.test.ts")


func _runaway() -> void:
	_write_test("zz_loop.test.ts", "import { test } from 'node:test';\ntest('forever', () => { while (true) {} });\n")
	var started := Time.get_ticks_msec()
	var loop: Dictionary = await Workspace.run_tests("", false)
	check(loop.get("timed_out", false) and not loop.get("ok", true), "an infinite loop is stopped by the timeout")
	check(Time.get_ticks_msec() - started < 40000, "and within the time limit")
	_remove_test("zz_loop.test.ts")

	_write_test("zz_flood.test.ts", "import { test } from 'node:test';\ntest('flood', () => { const line = 'x'.repeat(1 << 20); for (let i = 0; i < 24; i++) process.stdout.write(line + '\\n'); });\n")
	var flood: Dictionary = await Workspace.run_tests("", false)
	var size := String(flood.get("output", "")).length()
	check(size < 6 * 1024 * 1024, "runaway output is capped (%d chars kept of ~24 MB)" % size)
	check(String(flood.get("output", "")).contains("output truncated"), "and says it was truncated")
	_remove_test("zz_flood.test.ts")

	_write_test("zz_memory.test.ts", "import { test } from 'node:test';\ntest('memory', () => { const a: Buffer[] = []; while (true) a.push(Buffer.alloc(64 << 20, 1)); });\n")
	var memory: Dictionary = await Workspace.run_tests("", false)
	check(not memory.get("ok", true), "a memory bomb fails instead of taking the machine down")
	_remove_test("zz_memory.test.ts")


## Git runs outside the sandbox, so nothing the player types or edits may make it start a program.
func _git_guards() -> void:
	var blocked := [
		["config", "--local", "core.fsmonitor", "calc.exe"],
		["config", "core.hooksPath", "hooks"],
		["config", "alias.x", "!calc"],
		["config", "include.path", "x"],
		["grep", "-Ocalc", "x"],
		["grep", "--open-files-in-pager=calc", "x"],
		["rebase", "-x", "calc", "main"],
		["rebase", "--exec=calc", "main"],
		["diff", "--output=C:/Users/x.txt"],
		["log", "--output", "C:/x.txt"],
		["commit", "-FC:/Windows/win.ini"],
		["commit", "--template=C:/Windows/win.ini"],
		["merge", "-s", "calc", "main"],
		["help", "--web", "log"],
		["push", "-o", "nexora-bot", "origin", "main"],
		["add", ".git/config"],
		["add", ".GIT/config"],
	]
	for args in blocked:
		check(Workspace.check_git_args(args) != "", "blocked: git " + " ".join(args))
	var allowed := [
		["status", "-sb"], ["commit", "-m", "fix: guard refunds"], ["log", "--oneline", "-5"],
		["diff", "-w", "main"], ["grep", "-i", "refund"], ["config", "user.name", "Kim"],
		["config", "--get", "user.email"], ["config", "--list"], ["push", "-u", "origin", "feature/x"],
		["merge", "--no-ff", "main"], ["add", "src/.gitignore"], ["help", "commit"],
	]
	for args in allowed:
		check(Workspace.check_git_args(args) == "", "allowed: git " + " ".join(args))
	for rel in [".git/config", ".git/hooks/pre-commit", ".GIT./hooks/x", "GIT~1/config", "src/../.git/HEAD"]:
		check(Workspace.resolve(rel) == "", "the editor can't reach " + rel)
	check(not Workspace.write_file(".git/hooks/pre-commit", "#!/bin/sh\n"), "write_file refuses .git")

	# Even a hook already sitting in .git/hooks (planted some other way) never runs for the player.
	var marker := _outside().path_join("hook_ran.txt")
	DirAccess.make_dir_recursive_absolute(_outside())
	DirAccess.remove_absolute(marker)
	var hook := FileAccess.open(Workspace.repo.path_join(".git/hooks/pre-commit"), FileAccess.WRITE)
	hook.store_string("#!/bin/sh\necho ran > '%s'\n" % marker)
	hook.close()
	await Workspace.git(["config", "user.name", "Sandbox QA"])
	await Workspace.git(["config", "user.email", "qa@example.test"])
	await Workspace.git(["switch", "-c", "sandbox/hook-check"])
	Workspace.write_file("notes.txt", "hook check\n")
	await Workspace.git(["add", "notes.txt"])
	var c: Dictionary = await Workspace.git(["commit", "-m", "chore: hook check"])
	if int(c.get("code", 1)) != 0:
		print("SANDBOX_DEBUG commit: ", c)
	check(int(c.get("code", 1)) == 0, "the commit itself works")
	check(not FileAccess.file_exists(marker), "a planted pre-commit hook did not run")
	DirAccess.remove_absolute(Workspace.repo.path_join(".git/hooks/pre-commit"))
	# The server-side guard on main still runs (Git drops -c settings for the remote).
	var p: Dictionary = await Workspace.git(["push", "origin", "HEAD:main"])
	check(int(p.get("code", 0)) != 0, "pushing to main is still refused by the server hook")
	await Workspace.git(["switch", "main"])


## The bug-report bundle (ReportBundle) must not carry the player's real paths or account name.
func _report_scrub() -> void:
	var home := OS.get_environment("USERPROFILE")
	var user := OS.get_environment("USERNAME")
	var sample := "open %s\\AppData\\x.log; %s/Desktop; json \"%s\"; user %s; data %s" % [home, home.replace("\\", "/"),
		home.replace("\\", "\\\\"), user, OS.get_user_data_dir()]
	var clean := ReportBundle.scrub(sample)
	check(home == "" or not home in clean and not home.replace("\\", "/") in clean, "report scrub removes the home folder (%s)" % clean)
	check(user.length() < 2 or not user in clean, "report scrub removes the account name")
	check(ReportBundle.about().contains(BuildInfo.label()), "the report names the build (%s)" % BuildInfo.label())
	check(Game.state.has("build"), "saves carry a build field")


func _recovers() -> void:
	var r: Dictionary = await Workspace.run_tests("", false)
	check(r.get("ok", false) and int(r.get("passed", 0)) > 0, "the player's normal tests still pass afterwards (%d passed)" % int(r.get("passed", 0)))
