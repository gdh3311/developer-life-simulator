extends Node
## Real process restart at an unfinished introduction, plus independent file recovery cases.

const Store := preload("res://scripts/services/save_store.gd")
const Editor := preload("res://scripts/desktop/ide_app.gd")
const DRAFT := "Draft saved in the editor before restarting.\n"
var _checks := 0
var _failures := 0
var _stage := "before"


func _ready() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		push_error(message)


func write_raw(path: String, content: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(content)
	f.close()


func _key(code: Key, ctrl := false, unicode := 0, shift := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.ctrl_pressed = ctrl
	event.shift_pressed = shift
	event.unicode = unicode
	event.pressed = true
	get_viewport().push_input(event)
	event = event.duplicate()
	event.pressed = false
	get_viewport().push_input(event)


func _type_query(text: String) -> void:
	for character in text:
		_key(character.to_upper().unicode_at(0) as Key, false, character.unicode_at(0))


func _quick_open_checks(editor: Editor) -> void:
	editor.size = Vector2(700, 400)
	editor._code.grab_focus()
	await get_tree().process_frame
	_key(KEY_P, true)
	await get_tree().process_frame
	check(editor._quick.visible and editor._query.has_focus(), "Ctrl+P focuses quick open")
	_type_query("no-such-file.zzz")
	await get_tree().process_frame
	check(editor._query.text == "no-such-file.zzz" and editor._results.is_item_disabled(0), "unmatched query shows a disabled result")
	_key(KEY_ENTER)
	check(editor._query.has_focus() and editor._results.is_item_disabled(0), "empty search results cannot open a file")
	_key(KEY_ESCAPE)
	check(editor._code.has_focus() and editor._current == "README.md" and editor._code.text.begins_with(DRAFT), "Esc returns to the unchanged draft")
	_key(KEY_P, true)
	await get_tree().process_frame
	_type_query("SrC/")
	await get_tree().process_frame
	var results := editor._results
	check(results.item_count > 1 and results.get_item_text(0).begins_with("src/"), "case insensitive folder search")
	_key(KEY_DOWN)
	check(results.is_selected(1), "Down selects the second result")
	_key(KEY_UP)
	check(results.is_selected(0), "Up selects the first result")
	_key(KEY_DOWN)
	var target: Variant = results.get_item_metadata(1)
	_key(KEY_ENTER)
	check(editor._current == target and editor._code.has_focus(), "Enter opens the selected result and restores code focus")
	check(editor.has_unsaved_changes("README.md") and DRAFT not in Workspace.read_file("README.md"), "quick open preserves the pending draft off disk")
	check(ArcadeStudio.start_project(), "prepare an available Studio source")
	_key(KEY_P, true)
	await get_tree().process_frame
	_type_query("PACKET_LEVEL")
	await get_tree().process_frame
	check(results.item_count == 1 and results.get_item_metadata(0) == ArcadeStudio.SOURCE, "Studio sources share the file search")
	var click := InputEventMouseButton.new()
	click.position = results.global_position + Vector2(20, 12)
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	get_viewport().push_input(click, true)
	click.pressed = false
	get_viewport().push_input(click, true)
	check(editor._current == ArcadeStudio.SOURCE and editor._code.has_focus(), "click opens a Studio result and focuses code")
	_key(KEY_P, true)
	await get_tree().process_frame
	_type_query("rEAdMe.MD")
	await get_tree().process_frame
	check(results.get_item_text(0) == "●  README.md", "filename search marks an inactive draft")
	_key(KEY_ENTER)
	check(editor._code.text.begins_with(DRAFT), "quick open restores the draft")
	_key(KEY_F, true)
	check(editor._find_edit.has_focus(), "Ctrl+F still opens in-file find")
	_key(KEY_ESCAPE)
	_key(KEY_P, true)
	await get_tree().process_frame
	_type_query("README.md")


func _tab_checks(editor: Editor) -> void:
	var tabs := editor._tabs
	var first := "qa/a/shared.ts"
	var second := "qa/b/shared.ts"
	var long_text := ("long line ".repeat(20) + "\n").repeat(100)
	check(Workspace.write_file(first, long_text) and Workspace.write_file(second, "second"), "create duplicate basename fixtures")
	editor._reload_tree()
	editor._items[first].select(0)
	await get_tree().process_frame
	check(editor._current == first and editor._code.has_focus(), "tree opens a new focused tab")
	editor._code.set_caret_line(35)
	editor._code.set_caret_column(30)
	editor._code.insert_text_at_caret("!")
	await get_tree().process_frame
	editor._code.scroll_vertical = 32
	editor._code.scroll_horizontal = 40
	var first_index := tabs.current_tab
	editor.open_file(second)
	var count := tabs.tab_count
	editor.open_file("./" + second)
	check(tabs.tab_count == count and tabs.get_tab_title(first_index) == "● " + first and tabs.get_tab_title(tabs.current_tab) == second, "reuse normalized paths and distinguish duplicate names with dirty marker")
	_key(KEY_TAB, true, 0, true)
	await get_tree().process_frame
	check(editor._current == first and editor._code.get_caret_line() == 35 and editor._code.get_caret_column() == 31, "reverse cycling restores the caret")
	check(editor._code.scroll_vertical == 32 and editor._code.scroll_horizontal == 40, "restore both scroll offsets")
	_key(KEY_TAB, true)
	check(editor._current == second and editor._code.get_caret_line() == 0, "forward cycling restores a different caret")
	_key(KEY_TAB, true)
	check(editor._current == "README.md", "Ctrl+Tab wraps to first tab")
	await get_tree().process_frame
	var click := InputEventMouseButton.new()
	click.position = tabs.global_position + tabs.get_tab_rect(1).get_center()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	get_viewport().push_input(click, true)
	click.pressed = false
	get_viewport().push_input(click, true)
	check(tabs.current_tab == 1 and editor._current == editor._open_paths[1], "mouse selects the visible tab")
	editor.open_file(second)
	await get_tree().process_frame
	var active := tabs.current_tab
	tabs.ensure_tab_visible(first_index)
	var rect := tabs.get_tab_rect(first_index)
	# TabBar checks the actual pointer on release. Send window coordinates through Input.
	click.position = get_viewport().get_final_transform() * (tabs.global_position + Vector2(rect.end.x - 16, rect.get_center().y))
	var motion := InputEventMouseMotion.new()
	motion.position = click.position
	motion.global_position = motion.position
	Input.parse_input_event(motion)
	await get_tree().process_frame
	click.global_position = click.position
	click.pressed = true
	Input.parse_input_event(click.duplicate())
	await get_tree().process_frame
	click.pressed = false
	Input.parse_input_event(click.duplicate())
	await get_tree().process_frame
	check(tabs.tab_count == count - 1, "close button at %s mouse %s active %d" % [rect, tabs.get_local_mouse_position(), tabs.current_tab])
	check(tabs.current_tab == active - 1 and editor._current == second and editor.has_unsaved_changes(first) and Workspace.read_file(first) == long_text, "closing a background tab retains the draft off disk")
	editor.open_file(first)
	check("!" in editor._code.text, "reopening restores a closed draft")
	check(DirAccess.remove_absolute(Workspace.resolve(first)) == OK, "remove a fixture externally")
	editor._on_repo_changed()
	_key(KEY_S, true)
	check(not editor._code.editable and editor.has_unsaved_changes(first) and not FileAccess.file_exists(Workspace.resolve(first)), "missing file stays read-only without losing or writing a draft")
	Workspace.write_file(first, long_text)
	editor._on_repo_changed()
	_key(KEY_S, true)
	check(editor._code.editable and not editor.has_unsaved_changes(first) and "!" in Workspace.read_file(first), "Ctrl+S saves only the restored file")
	for path in editor._paths.duplicate():
		editor.open_file(path)
	await get_tree().process_frame
	await get_tree().process_frame
	check(tabs.tab_count > 8 and tabs.get_offset_buttons_visible() and tabs.get_tab_rect(tabs.current_tab).end.x <= tabs.size.x, "many tabs scroll to the active file")
	check(editor.size.x <= 700 and editor.size.y <= 400 and editor._code.size.y >= 100 and tabs.get_global_rect().end.x <= editor.get_global_rect().end.x, "tab overflow fits the compact editor")
	for i in tabs.tab_count:
		_key(KEY_F4, true)
	check(tabs.tab_count == 0 and editor._current == "" and not editor._code.editable, "last close leaves a safe empty editor")
	_key(KEY_P, true)
	await get_tree().process_frame
	_type_query("README.md")
	await get_tree().process_frame
	_key(KEY_ENTER)
	check(tabs.tab_count == 1 and editor._current == "README.md", "quick open works from empty state (%s, %s)" % [editor._query.text, editor._current])


func _run() -> void:
	if not String(ProjectSettings.get_setting("application/config/name")).begins_with("codien-gameplay-qa-"):
		get_tree().quit(2)
		return
	var args := OS.get_cmdline_user_args()
	if "--stage" in args:
		_stage = args[args.find("--stage") + 1]
	if _stage == "before":
		Game.reset_state()
		Game.state["player_name"] = "Saved Developer"
		var prepared := await Workspace.prepare()
		check(prepared["ok"], "isolated workspace prepared")
		Engine.time_scale = 0.0
		Story.start_new()
		check(not Game.state["chat"].any(func(m: Dictionary) -> bool: return m["key"] == "d1_hello"), "checkpoint precedes the first delayed choice")
		var editor := Editor.new()
		add_child(editor)
		editor._code.insert_text_at_caret(DRAFT)
		await get_tree().process_frame
		check(editor.has_unsaved_changes("README.md") and DRAFT not in Workspace.read_file("README.md"), "typing creates a draft without writing the Git file")
		editor.open_file("package.json")
		editor._code.insert_text_at_caret(DRAFT)
		_key(KEY_F4, true)
		check(editor._current == "README.md" and editor.has_unsaved_changes("package.json"), "closing a dirty active tab keeps its draft")
		Game._save()
		await finish()
		return
	Engine.time_scale = 8.0
	check(Game.load_game(), "loaded the previous process's checkpoint")
	check((await Workspace.prepare())["ok"], "mounted the previous process's Git workspace")
	var restored := Editor.new()
	add_child(restored)
	check(restored._code.text.begins_with(DRAFT) and restored.has_unsaved_changes("README.md"), "a real process restart restores the pending editor draft")
	check(restored._tabs.tab_count == 1 and restored.has_unsaved_changes("package.json") and DRAFT not in Workspace.read_file("package.json"), "closed drafts survive restart while tabs reset")
	await _quick_open_checks(restored)
	check((await Workspace.git(["switch", "-c", "qa/draft-other"]))["code"] == 0, "make a separate checkout for the branching check")
	check(restored._quick.visible and restored._results.get_item_text(0) == "README.md", "branch switch updates filtered draft markers")
	check(not restored.has_unsaved_changes("package.json"), "other checkout hides closed drafts")
	_key(KEY_ESCAPE)
	check(DRAFT not in restored._code.text, "a draft belonging to main does not appear on another branch")
	check((await Workspace.git(["switch", "main"]))["code"] == 0, "return to the checkout that owns the draft")
	check(restored._code.text.begins_with(DRAFT), "returning to the branch restores its draft")
	restored.open_file("package.json")
	check(restored._code.text.begins_with(DRAFT), "closed background draft reopens on its own branch after restart")
	restored.open_file("README.md")
	var original := Workspace.read_file("README.md")
	check(Workspace.write_file("README.md", original + "\nNew disk version\n"), "simulate disk changes from another app")
	restored.save()
	check(restored._conflict.visible and "New disk version" in Workspace.read_file("README.md"), "ordinary save preserves the external edit and shows a conflict")
	restored._overwrite.pressed.emit()
	restored.open_file("package.json")
	check(not restored._conflict.visible and restored._resolution == "", "switching tabs clears a pending overwrite")
	restored.open_file("README.md")
	check(restored._conflict.visible and restored._resolution == "" and "New disk version" in Workspace.read_file("README.md"), "returning rechecks the disk without carrying confirmation")
	restored._discard.pressed.emit()
	check(restored.has_unsaved_changes("README.md"), "discard first asks for confirmation")
	restored._discard.pressed.emit()
	check(not restored.has_unsaved_changes("README.md") and "New disk version" in restored._code.text, "confirmed discard loads the disk version")
	Workspace.write_file("README.md", original)
	await _tab_checks(restored)
	restored.queue_free()
	await get_tree().process_frame
	var language := Game.lang
	Game.lang = "en"
	var english := Editor.new()
	add_child(english)
	english.size = Vector2(700, 400)
	english.open_file("package.json")
	_key(KEY_F, true)
	await get_tree().process_frame
	await get_tree().process_frame
	check(english._find_bar.visible and english._discard.visible and english.size.x <= 700 and english.size.y <= 400 and english._code.size.y >= 100, "English find bar and draft actions fit with tabs")
	english.queue_free()
	Game.lang = language
	await get_tree().process_frame
	await Story.resume()
	check(Game.pending_choice("d1_hello"), "the missing welcome choice is restored after process restart")
	var welcome_count: int = Game.state["chat"].filter(func(m: Dictionary) -> bool: return m["key"] == "d1_hello").size()
	await Story.resume()
	check(Game.state["chat"].filter(func(m: Dictionary) -> bool: return m["key"] == "d1_hello").size() == welcome_count, "repeated resume does not duplicate a choice")
	var identity: Dictionary = Story.active.objectives.filter(func(o: Dictionary) -> bool: return o["id"] == "identity")[0]
	check("Saved Developer" in identity["guide"]["ko"] and not "%s" in identity["guide"]["en"], "name-dependent tutorial guides survive resume")
	var original_repo := Workspace.repo
	Workspace.repo = Workspace.root.path_join("missing-repo")
	var desktop := preload("res://scripts/desktop/desktop.gd").new()
	add_child(desktop)
	desktop.boot()
	await get_tree().create_timer(0.05, true, false, true).timeout
	check("기존 파일은 유지" in desktop._boot_log.text and Game.has_save(), "missing repository stops boot without silently resetting saved progress")
	Workspace.repo = original_repo
	desktop.queue_free()
	await get_tree().process_frame
	Story.active = null
	for argv in [["config", "user.name", "Recovery Developer"], ["config", "user.email", "recovery@example.invalid"], ["switch", "-c", "qa/history"]]:
		check((await Workspace.git(argv))["code"] == 0, "prepare real checkout history")
	check(Workspace.write_file("history_marker.txt", "committed evidence"), "create isolated history fixture")
	check((await Workspace.git(["add", "."]))["code"] == 0, "stage real history fixture")
	check((await Workspace.git(["commit", "-m", "test: one actual commit"]))["code"] == 0, "create one actual player commit")
	var commits_before := Game.stat("commits")
	await Workspace.git(["switch", "main"])
	Workspace._seen_commits.clear()  # Same in-memory cache state as a fresh process.
	await Workspace.git(["switch", "qa/history"])
	check(Game.stat("commits") == commits_before, "checking out old work after restart cannot fabricate a new commit")
	check(Workspace.write_file("uncommitted.txt", "preserve my work"), "create uncommitted player work")
	Game._save()
	check((await Workspace._git_in(Workspace.repo, ["switch", "main"]))["code"] == 0, "simulate an external branch change after saving")
	await Workspace.prepare()
	check(Workspace.restore_changed and Workspace.branch == "main", "checkpoint mismatch is detected without rewinding Git")
	check(Workspace.read_file("uncommitted.txt") == "preserve my work", "mounting a changed workspace preserves uncommitted files")
	var defaults: Dictionary = Game._default_state()
	var dir := "user://qa_saves"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var path := dir.path_join("save.json")
	var first := defaults.duplicate(true)
	check(Store.write(path, first, defaults), "initial versioned save is written")
	var second := first.duplicate(true)
	second["day"] = 2
	check(Store.write(path, second, defaults), "new save retains the previous generation")
	check(Store.read(path, defaults)["data"]["day"] == 2, "latest valid state is loaded")
	write_raw(path, "{ interrupted write")
	var recovered := Store.read(path, defaults)
	check(recovered["ok"] and recovered.get("recovered", false) and recovered["data"]["day"] == 1, "corrupt primary recovers the valid previous generation")
	check(Store.write(path, second, defaults), "recovered state can be written without destroying the backup")
	check(FileAccess.file_exists(path + ".corrupt"), "corrupt original is retained for inspection")
	check(Store._read_one(path + ".bak", defaults)["data"]["day"] == 1, "corrupt primary never replaces a valid backup")
	check(DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) == OK, "simulate interruption between backup and rename in isolated files")
	check(Store.read(path, defaults)["ok"], "missing primary still recovers the backup")
	var legacy := first.duplicate(true)
	legacy.erase("save_version")
	legacy.erase("investigations")
	legacy["rel"] = {"daniel": {"tech": 33}}
	write_raw(path, JSON.stringify(legacy))
	var migrated := Store.read(path, defaults)
	check(migrated["ok"] and migrated["data"]["save_version"] == Store.VERSION, "legacy version zero is migrated")
	check(migrated["data"]["rel"]["daniel"]["tech"] == 33 and migrated["data"]["rel"]["daniel"].has("work") and migrated["data"].has("investigations"), "migration preserves values and fills nested defaults")
	var future := first.duplicate(true)
	future["save_version"] = Store.VERSION + 1
	var future_text := JSON.stringify(future)
	write_raw(path, future_text)
	check(Store.read(path, defaults)["error"] == "newer_version", "newer versions are not silently replaced by an older backup")
	check(not Store.write(path, first, defaults) and FileAccess.get_file_as_string(path) == future_text, "writing cannot overwrite a newer-version primary")
	for invalid in [{"day": "2", "story": {}}, {"day": 1, "story": {"m": {"status": "active", "obj": []}}}, {"day": 1, "story": {}, "rank": 50}, {"day": 1, "story": {}, "minutes": true}]:
		write_raw(path, JSON.stringify(invalid))
		check(not Store._read_one(path, defaults)["ok"], "invalid state shape is rejected")
	# The previous completed day cannot be paid twice by repeated transitions.
	Game.state["day_done"] = true
	var money := Game.money()
	Game.next_day()
	var paid := Game.money()
	Game.next_day()
	check(paid > money and Game.money() == paid and Game.day() == 2, "double transition cannot duplicate a salary")
	Game.state["day_done"] = true
	check(Game.claim_salary(), "completed day's salary can be claimed")
	var claimed := Game.money()
	check(not Game.claim_salary() and Game.money() == claimed, "ending re-entry cannot pay the same day twice")
	# Resume a saved merge after rewards were applied but before the closing dialogue ended.
	Game.reset_state()
	Game.state_reset.emit()
	Game.state["day"] = 2
	var merged_pr := CodeHub._new_pr("me", "fix/saved", "Saved merge", "", "daniel")
	merged_pr["state"] = "merged"
	Game.state["story"]["d2_04"] = {"status": "active", "obj": {"merged": true}, "data": {"pr": merged_pr["id"], "_merge_reward": true, "_intro_complete": true}}
	Game.state["story"]["d2_05"] = {"status": "skipped", "obj": {}, "data": {}}
	var before_rewards: Dictionary = Game.state["rel"].duplicate(true)
	await Story.resume()
	await get_tree().create_timer(0.7, true, false, true).timeout
	check(Story.status("d2_04") == "done", "saved post-merge dialogue reaches mission completion")
	check(Game.state["rel"] == before_rewards, "resuming post-merge dialogue does not grant rewards twice")
	# Resume between the retrospective answer and the performance-review prompt.
	Game.reset_state()
	Game.state_reset.emit()
	Game.state["day"] = 4
	Game.state["story"]["d4_08"] = {"status": "done", "obj": {}, "data": {}}
	Game.state["story"]["d4_09"] = {"status": "skipped", "obj": {}, "data": {}}
	Game.state["story"]["d4_10"] = {"status": "active", "obj": {"retro": true}, "data": {"_intro_complete": true}}
	await Story.resume()
	check(Game.pending_choice("d4_review"), "performance review prompt resumes after an interrupted retro")
	for message in Game.state["chat"]:
		if message["key"] == "d4_review":
			Game.answer(int(message["id"]), "thanks")
	var finish_deadline := Time.get_ticks_msec() + 3000
	while not Game.state["day_done"] and Time.get_ticks_msec() < finish_deadline:
		await get_tree().process_frame
	check(Story.status("d4_10") == "done" and Game.state["day_done"], "resumed performance review finishes the chapter")
	var chapter_events := [0]
	var on_chapter := func() -> void: chapter_events[0] += 1
	Story.chapter_finished.connect(on_chapter)
	await Story.resume()
	check(chapter_events[0] == 1 and Game.day() == 4, "loading a completed chapter restores the ending instead of an extra work day")
	Story.chapter_finished.disconnect(on_chapter)
	# A new game cancels the old mission's delayed dialogue.
	Engine.time_scale = 0.0
	Story.active = null
	Game.reset_state()
	Game.state_reset.emit()
	Game.state["player_name"] = "Abandoned Developer"
	Story.start_new()
	Game.reset_state()
	Game.state_reset.emit()
	Game.state["player_name"] = "Current Developer"
	Story.start_new()
	Engine.time_scale = 8.0
	await get_tree().create_timer(0.4, true, false, true).timeout
	check(not Game.state["chat"].any(func(m: Dictionary) -> bool: return "Abandoned Developer" in Game.tx(m["text"])), "abandoned mission coroutines do not post into a new game")
	check(Game.state["chat"].filter(func(m: Dictionary) -> bool: return m["key"] == "d1_hello").size() == 1, "only the current introduction remains")
	await finish()


func finish() -> void:
	while Sfx._music.stream == null:
		await get_tree().process_frame
	Game._save()
	Sfx.stop_all()
	await get_tree().create_timer(0.1, true, false, true).timeout
	print("RECOVERY_QA: %d checks, %d failures" % [_checks, _failures])
	get_tree().quit(0 if _failures == 0 else 1)
