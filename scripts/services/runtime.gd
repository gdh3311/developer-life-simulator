extends RefCounted
## Where the external programs live and how the player's code is run (M9, docs/ADR-002-sandbox.md).
##
## Git and Node are looked up in the game's own runtime folder first (runtime/git, runtime/node next to
## the executable, or in the project while developing) and fall back to the system PATH only in a
## development checkout. Node — which runs the player's code — goes through runtime/sandbox_run.exe on
## Windows: an AppContainer with no network that can read the save slot's workspace and write only a
## scratch folder, inside a Job Object that limits processes and memory and dies with the game.
## Node's own permission flags are added on top as a second layer.

const SANDBOX_TMP := ".sandbox_tmp"

## Bundled versions (tools/runtime/fetch.ps1 pins and verifies them).
const NODE_VERSION := "26.15.0"
const GIT_VERSION := "2.56.1.windows.2"

static var _node_path := ""
static var _git_path := ""
static var _node_major := -1


## The runtime/ folder: next to the exported executable, or the project's while developing.
## DLS_RUNTIME_DIR points elsewhere (the test runner uses it so QA copies don't duplicate ~220 MB).
static func runtime_dir() -> String:
	var override := OS.get_environment("DLS_RUNTIME_DIR")
	if override != "":
		return override
	if OS.has_feature("editor") or not OS.has_feature("template"):
		return ProjectSettings.globalize_path("res://runtime")
	return OS.get_executable_path().get_base_dir().path_join("runtime")


static func bundled(rel: String) -> String:
	var p := runtime_dir().path_join(rel)
	return p if FileAccess.file_exists(p) else ""


static func git() -> String:
	if _git_path == "":
		var b := bundled("git/cmd/git.exe")
		_git_path = b if b != "" else "git"
	return _git_path


## Absolute path of node (the sandbox needs one). Bundled first, then the system install (development).
static func node() -> String:
	if _node_path == "":
		var b := bundled("node/node.exe")
		if b != "":
			_node_path = b
		else:
			var out := []
			if OS.get_name() == "Windows" and OS.execute("where", ["node"], out) == 0 and not out.is_empty():
				_node_path = String(out[0]).split("\n")[0].strip_edges()
			else:
				_node_path = "node"
	return _node_path


## Major version of the node in use (22 for a development machine's, 26 for the bundled one).
static func node_major() -> int:
	if _node_major < 0:
		var out := []
		OS.execute(node(), ["--version"], out)
		_node_major = String(out[0] if not out.is_empty() else "").trim_prefix("v").get_slice(".", 0).to_int()
	return _node_major


## Callers write the Node 22 flag names; Node 23.5+ renamed them and 26 refuses the old permission one.
static func _modern_flags(args: Array) -> Array:
	if node_major() < 24:
		return args
	var renamed := {"--experimental-permission": "--permission",
		"--experimental-test-isolation=none": "--test-isolation=none"}
	return args.map(func(a): return renamed.get(a, a))


static func sandbox_exe() -> String:
	return bundled("sandbox_run.exe") if OS.get_name() == "Windows" else ""


## DLS_SANDBOX=0 turns the sandbox off for debugging; it is on whenever the helper exists.
static func sandboxed() -> bool:
	return sandbox_exe() != "" and OS.get_environment("DLS_SANDBOX") != "0"


## Turns a node invocation into the command that actually runs: [program, args].
## `root` is the save slot's workspace (readable); only root/.sandbox_tmp is writable.
static func node_command(args: Array, root: String, timeout_sec: float, cwd := "") -> Array:
	if not sandboxed() or root == "":
		return [node(), _modern_flags(args)]
	var tmp := root.path_join(SANDBOX_TMP)
	DirAccess.make_dir_recursive_absolute(tmp)
	var flags: Array = ["--preserve-symlinks", "--preserve-symlinks-main"]   # no realpath walk up to C:\
	if not "--experimental-permission" in args:
		flags += ["--experimental-permission", "--allow-fs-read=" + _win(root) + "\\*", "--allow-fs-write=" + _win(tmp) + "\\*"]
	if "--test" in args:
		flags.append("--experimental-test-isolation=none")   # one process: no child_process needed
	var helper: Array = ["--ro", _win(root), "--rw", _win(tmp), "--temp", _win(tmp), "--cwd", _win(cwd if cwd != "" else root),
		"--mem", "1024", "--procs", "4", "--timeout", str(ceili(timeout_sec) + 2), "--", node()]
	return [sandbox_exe(), helper + _modern_flags(flags + args)]


static func _win(p: String) -> String:
	return p.replace("/", "\\")
