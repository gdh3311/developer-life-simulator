extends Node

const Slots := preload("res://scripts/services/save_slots.gd")
const Desktop := preload("res://scripts/desktop/desktop.gd")
const Drafts := preload("res://scripts/services/editor_drafts.gd")
var checks := 0
var failures := 0


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)


func raw(file: String, value: String) -> void:
	var f := FileAccess.open(file, FileAccess.WRITE)
	f.store_string(value)
	f.close()


# Simulate fresh autoloads between fixtures in this single-stage suite only.
func cold_boot() -> void:
	Workspace.is_ready = false
	Workspace.slot_locked = false
	Workspace._snap.clear()
	Game._saving_enabled = false
	Game.reset_state()


func _ready() -> void:
	if not str(ProjectSettings.get_setting("application/config/name")).begins_with("codien-gameplay-qa-"):
		get_tree().quit(2)
		return
	_run.call_deferred()


func _run() -> void:
	check(Game.SAVE_PATH == "user://sandbox/save.json", "legacy path")
	check(not Workspace.select_slot(0) and not Workspace.select_slot(4), "invalid slots rejected")
	var picker := preload("res://scripts/desktop/slot_picker.gd").new()
	add_child(picker)
	for i in range(1, 4):
		check(picker.find_child("start%d" % i, true, false) != null and Slots.inspect(i).status == "empty", "boot offers each empty slot")
	picker.find_child("start1", true, false).pressed.emit()
	check(Workspace.slot_locked and Workspace.slot == 1, "startup selection locks slot")
	picker.queue_free()
	await get_tree().process_frame
	var paths := {}
	for n in range(1, 4):
		if n > 1:
			cold_boot()
			check(Game.choose_slot(n, "start", Slots.inspect(n)), "select empty slot")
		Game.state.player_name = "Player %d" % n
		check((await Workspace.prepare()).ok and Slots.complete(Workspace.root), "real Git workspace")
		check(not Workspace.select_slot(3) and not Game.choose_slot(2, "start", Slots.inspect(2)), "no live switching")
		check(not paths.has(Workspace.root) and OS.get_environment("GIT_CONFIG_GLOBAL") == Workspace.gitconfig and Workspace.origin in FileAccess.get_file_as_string(Workspace.gitconfig), "separate paths and remotes")
		paths[Workspace.root] = n
		check(Workspace.write_file("README.md", "disk%d" % n), "save working file")
		check(Drafts.store("README.md", "git:main", "disk%d" % n, "draft%d" % n), "pending draft")
		check(Game.save_initial(), "initial save")
		Game.state.day = n + 1
		check(Game._save(), "second save")
		Game.state.day += 1
		check(Game._save(), "rotate existing backup")
		check(Slots.inspect(n).status == "ready" and "DAY %d " % (n + 1) in Slots.inspect(n).backup, "slot summary")
	var one := Slots.path(1)
	var two := Slots.path(2)
	var three := Slots.path(3)
	var original := Slots.fingerprint(one)
	var backup := Slots.fingerprint(two + ".bak")
	cold_boot()
	var before := Slots.inspect(2)
	raw(two, "{")
	check(not Game.choose_slot(2, "continue", before), "stale picker rejected")
	check(Slots.inspect(2).status == "recover", "corrupt primary offers recovery")
	var desktop := Desktop.new()
	add_child(desktop)
	desktop.boot()
	desktop._boot.find_child("restore2", true, false).pressed.emit()
	desktop._boot.find_child("Cancel", true, false).pressed.emit()
	await get_tree().process_frame
	check(FileAccess.get_file_as_string(two) == "{", "cancel leaves corrupt file")
	desktop._boot.find_child("restore2", true, false).pressed.emit()
	desktop._boot.find_child("Confirm", true, false).pressed.emit()
	check(Game.last_load_recovered and Game.day() == 3 and Drafts.read("README.md", "git:main").get("text") == "draft2", "confirmed backup and drafts")
	check(Slots.fingerprint(two + ".bak") == backup and FileAccess.get_file_as_string(two + ".corrupt") == "{", "retained generations")
	check(Workspace.read_file("README.md") == "disk2", "current Git files preserved")
	desktop.queue_free()
	await get_tree().process_frame
	check((await Workspace.prepare()).ok, "remount")
	check(Game.new_game() and Slots.inspect(2).status == "empty", "selected reset")
	check(Slots.fingerprint(one) == original and Slots.inspect(3).status == "ready", "other saves retained")
	cold_boot()
	check(Game.choose_slot(3, "restore", Slots.inspect(3)) and Game.day() == 4 and FileAccess.file_exists(three + ".previous"), "manual rollback retains valid primary")
	cold_boot()
	check(DirAccess.rename_absolute(three, three + ".interrupted") == OK and Slots.inspect(3).status == "recover", "interrupted primary offers backup")
	check(DirAccess.rename_absolute(three + ".interrupted", three) == OK, "restore fixture")
	var newer := '{"save_version":999}'
	raw(three + ".bak", newer)
	check(Slots.inspect(3).status == "newer" and not Game.choose_slot(3, "continue", Slots.inspect(3)), "future backup protected")
	check(not Game.SaveStore.write(three, Game.state, Game._default_state()) and FileAccess.get_file_as_string(three + ".bak") == newer, "cannot rotate future backup")
	raw(three, newer)
	check(not Game.choose_slot(3, "reset", Slots.inspect(3)), "no reset of future save")
	raw(three, "bad")
	raw(three + ".bak", "bad")
	check(Slots.inspect(3).status == "invalid" and not Game.choose_slot(3, "restore", Slots.inspect(3)), "invalid generations")
	raw(three, FileAccess.get_file_as_string(one))
	check(Slots.inspect(3).status == "mismatch", "wrong slot")
	raw(one, '{"day":7,"story":{},"player_name":"Legacy"}')
	check(Game.choose_slot(1, "continue", Slots.inspect(1)) and Game.day() == 7 and Game.pname() == "Legacy", "legacy save in place")
	check(Workspace.read_file("README.md") == "disk1" and Game.state.editor_drafts.is_empty(), "workspace and draft isolation")
	raw(one, "{")
	check(not Game._save() and FileAccess.get_file_as_string(one) == "{", "autosave cannot replace damage")
	DirAccess.make_dir_recursive_absolute(Slots.directory(2))
	raw(two, '{"day":2,"story":{}}')
	check(Slots.inspect(2).status == "incomplete", "missing workspace")
	Sfx.stop_all()
	# The restored day-3 save starts that day's task, whose intro waits on short timers; let them run out
	# before quitting so no suspended call is left holding objects at exit.
	await get_tree().create_timer(3.0).timeout
	print("SLOTS_QA: %d checks, %d failures" % [checks, failures])
	get_tree().quit(0 if failures == 0 else 1)
