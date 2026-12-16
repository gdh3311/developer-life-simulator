extends VBoxContainer
## DevIDE: edits the real files of the company repo. Ctrl+S saves to disk.

const UITheme := preload("res://scripts/ui/ui_theme.gd")
const Drafts := preload("res://scripts/services/editor_drafts.gd")
const DEFAULT_FILE := "README.md"

var desktop: Control
var _tree: Tree
var _code: CodeEdit
var _tabs := TabBar.new()
var _open_paths: Array[String] = []
var _views := {}
var _new_files := {}
var _missing := {}
var _items := {}
var _copy: Button
var _paste: Button
var _marked_dirty := false
var _status: Label
var _current := ""
var _checkout := ""
var _saved_text := ""  # current file as last loaded/saved
var _disk_text := ""
var _loading := false
var _studio_save: Button
var _studio_preview: Button
var _draft_timer: Timer
var _conflict: HFlowContainer
var _overwrite: Button
var _discard: Button
var _confirmed_disk: Variant
var _resolution := ""
var _split := HSplitContainer.new()
var _quick := UITheme.vbox(4)
var _query := LineEdit.new()
var _results := ItemList.new()
var _paths: Array[String] = []


func _ready() -> void:
	add_theme_constant_override("separation", 0)
	_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_split)
	_build_quick_open()

	_tree = Tree.new()
	_tree.custom_minimum_size.x = 200
	_tree.hide_root = true
	_tree.add_theme_stylebox_override("panel", UITheme.box(UITheme.BG0, 0, Color(0, 0, 0, 0), 6))
	_tree.item_selected.connect(_on_tree_selected)
	_split.add_child(_tree)

	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 0)
	_split.add_child(right)
	var tab_bar := PanelContainer.new()
	tab_bar.add_theme_stylebox_override("panel", UITheme.box(UITheme.BG2, 0, Color(0, 0, 0, 0), 7))
	var tab_row := HFlowContainer.new()
	tab_row.add_theme_constant_override("h_separation", 6)
	tab_row.add_theme_constant_override("v_separation", 4)
	var quick := UITheme.button(Game.L("빠른 열기", "Quick open") + "  Ctrl+P")
	quick.pressed.connect(_open_quick)
	tab_row.add_child(quick)
	_copy = UITheme.button(Game.L("복사", "Copy"))
	_copy.tooltip_text = Game.L("선택한 코드 또는 현재 파일 전체 복사", "Copy selected code or the whole file")
	_copy.pressed.connect(_copy_code)
	tab_row.add_child(_copy)
	_paste = UITheme.button(Game.L("붙여넣기", "Paste"))
	_paste.pressed.connect(_paste_code)
	tab_row.add_child(_paste)
	_studio_save = UITheme.button(Game.L("파일 저장", "Save file"))
	_studio_save.pressed.connect(save)
	tab_row.add_child(_studio_save)
	_discard = UITheme.button("")
	_discard.pressed.connect(_resolve_draft.bind("discard"))
	tab_row.add_child(_discard)
	_studio_preview = UITheme.button(Game.L("TaskBoard로 돌아가기", "Back to TaskBoard"))
	_studio_preview.pressed.connect(func() -> void:
		if desktop != null and not _is_dirty():
			desktop.open_resource("tasks", "products"))
	tab_row.add_child(_studio_preview)
	tab_bar.add_child(tab_row)
	right.add_child(tab_bar)
	_tabs.clip_tabs = true
	_tabs.max_tab_width = 210
	_tabs.tab_close_display_policy = TabBar.CLOSE_BUTTON_SHOW_ALWAYS
	_tabs.tab_changed.connect(func(index: int) -> void:
		if index >= 0:
			open_file(_open_paths[index]))
	_tabs.tab_close_pressed.connect(_close_tab)
	_tabs.add_theme_font_size_override("font_size", 13)
	_tabs.add_theme_color_override("font_selected_color", UITheme.INK)
	_tabs.add_theme_color_override("font_unselected_color", UITheme.INK2)
	_tabs.add_theme_color_override("font_hovered_color", UITheme.INK)
	var selected := UITheme.box(UITheme.BG1, 0, UITheme.ACCENT, 7, 0)
	selected.border_width_top = 2
	_tabs.add_theme_stylebox_override("tab_selected", selected)
	_tabs.add_theme_stylebox_override("tab_unselected", UITheme.box(UITheme.SUNKEN, 0, Color.TRANSPARENT, 7))
	_tabs.add_theme_stylebox_override("tab_hovered", UITheme.box(UITheme.ACCENT_SOFT, 0, Color.TRANSPARENT, 7))
	right.add_child(_tabs)

	_code = CodeEdit.new()
	_code.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_code.gutters_draw_line_numbers = true
	_code.highlight_current_line = true
	_code.indent_size = 2
	_code.indent_use_spaces = true
	_code.auto_brace_completion_enabled = true
	_code.syntax_highlighter = ts_highlighter()
	_code.add_theme_font_override("font", UITheme.font(true))
	_code.add_theme_font_size_override("font_size", 14)
	_code.add_theme_stylebox_override("normal", UITheme.box(UITheme.BG1, 0, Color(0, 0, 0, 0), 8))
	_code.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_code.add_theme_color_override("font_color", UITheme.INK)
	_code.add_theme_color_override("current_line_color", UITheme.wash(0.04))
	_code.add_theme_color_override("line_number_color", UITheme.INK3)
	_code.text_changed.connect(_on_text_changed)
	_code.gui_input.connect(_on_code_input)
	right.add_child(_build_find_bar())
	right.add_child(_build_conflict_bar())
	right.add_child(_code)

	var status := PanelContainer.new()
	status.add_theme_stylebox_override("panel", UITheme.box(UITheme.SUNKEN, 0, Color(0, 0, 0, 0), 3))
	_status = UITheme.label("", 11, UITheme.INK2)
	_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	status.add_child(_status)
	add_child(status)
	_draft_timer = Timer.new()
	_draft_timer.one_shot = true
	_draft_timer.wait_time = 0.65
	_draft_timer.timeout.connect(Game.save_soon)
	add_child(_draft_timer)

	Workspace.repo_changed.connect(_on_repo_changed)
	_reload_tree()
	if _source_exists(DEFAULT_FILE) or has_unsaved_changes(DEFAULT_FILE):
		open_file(DEFAULT_FILE)
	else:
		_update_labels()


## Studio drafts (outside the Git checkout): Packet Run and the Moonlight page.
func _studio_for(path: String) -> Node:
	if path == ArcadeStudio.SOURCE:
		return ArcadeStudio
	if path == PageStudio.SOURCE:
		return PageStudio
	return null


func _source_exists(path: String) -> bool:
	var studio := _studio_for(path)
	return studio.has_source() if studio != null else FileAccess.file_exists(Workspace.resolve(path))


func _view_key(path: String, checkout: String) -> String:
	return JSON.stringify([checkout, path])


func _remember_view() -> void:
	if _current == "":
		return
	_store_draft()
	_views[_view_key(_current, _checkout)] = [
		_code.get_caret_line(), _code.get_caret_column(), _code.scroll_vertical, _code.scroll_horizontal]


func _sync_tabs() -> void:
	_tabs.set_block_signals(true)
	_tabs.tab_count = _open_paths.size()
	var names := {}
	for path in _open_paths:
		names[path.get_file()] = names.get(path.get_file(), 0) + 1
	for i in _open_paths.size():
		var path := _open_paths[i]
		var name_part := path.get_file()
		if names[name_part] > 1:
			name_part = path
		var marker := "● " if has_unsaved_changes(path) else ""
		if _missing.has(path):
			marker += "! "
		_tabs.set_tab_title(i, marker + name_part)
		_tabs.set_tab_tooltip(i, path + "\n" + Game.L("Ctrl+Tab 전환 · Ctrl+F4 닫기 (초안 유지)", "Ctrl+Tab Switch · Ctrl+F4 Close (keeps drafts)"))
	_tabs.visible = not _open_paths.is_empty()
	if _tabs.visible:
		_tabs.current_tab = _open_paths.find(_current)
		_tabs.ensure_tab_visible(_tabs.current_tab)
	_tabs.set_block_signals(false)


func _close_tab(index: int) -> void:
	if index < 0 or index >= _open_paths.size():
		return
	var path := _open_paths.pop_at(index) as String
	_missing.erase(path)
	if path != _current:
		_sync_tabs()
	elif not _open_paths.is_empty():
		open_file(_open_paths[mini(index, _open_paths.size() - 1)])
	else:
		_remember_view()
		_current = ""
		_checkout = ""
		_saved_text = ""
		_disk_text = ""
		_find_bar.hide()
		_set_text("")
		_code.clear_undo_history()
		_tree.deselect_all()
		_update_labels()
	_code.grab_focus()


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or not key.is_command_or_control_pressed() or _quick.visible:
		return
	var focus := get_viewport().gui_get_focus_owner()
	if focus == null or not is_ancestor_of(focus) or not is_visible_in_tree():
		return
	if key.keycode == KEY_TAB and not _open_paths.is_empty():
		var step := -1 if key.shift_pressed else 1
		open_file(_open_paths[posmod(_tabs.current_tab + step, _open_paths.size())])
	elif key.keycode == KEY_F4 and not key.echo:
		_close_tab(_tabs.current_tab)
	elif key.keycode == KEY_P:
		_open_quick()
	else:
		return
	get_viewport().set_input_as_handled()


func open_file(path: String) -> void:
	var studio_node := _studio_for(path)
	if studio_node == null:
		path = Workspace.devirtualize(path).simplify_path()
		if path in ["", "."] or ":" in path or path.is_absolute_path() or Workspace.resolve(path) == "":
			return
	elif not studio_node.has_source() and path not in _open_paths:
		return
	if _quick.visible:
		_close_quick()
	var checkout := Drafts.scope(path)
	if path not in _open_paths:
		# Chapter links can explicitly open a new test file before it exists.
		if not _source_exists(path) and path not in _paths and not has_unsaved_changes(path):
			_new_files[_view_key(path, checkout)] = true
		_open_paths.append(path)
	if path != _current or checkout != _checkout:
		_load_draft(path, checkout)
	_update_labels()
	if _items.has(path):
		_items[path].select(0)
	else:
		_tree.deselect_all()
	_code.grab_focus()
	if studio_node != null:
		if not _items.has(path):
			_reload_tree()
		return
	var resolved := Workspace.resolve(path)
	if resolved != "" and FileAccess.file_exists(resolved):
		Game.emit_event("code_viewed", {"path": path})


func save() -> void:
	if _current == "" or not _is_dirty():
		return
	if Drafts.scope(_current) != _checkout or _is_missing(_current):
		_on_repo_changed()
		return
	_disk_text = _read_source(_current)
	if _is_dirty() and _disk_text != _saved_text and _disk_text != _code.text:
		_update_labels()
		return
	_write_current()


func _write_current() -> void:
	var studio_node := _studio_for(_current)
	var studio := studio_node != null
	var saved: bool = studio_node.write_source(_code.text) if studio else Workspace.write_file(_current, _code.text)
	if saved:
		_new_files.erase(_view_key(_current, _checkout))
		_saved_text = _code.text
		_disk_text = _saved_text
		_confirmed_disk = null
		_resolution = ""
		_store_draft()
		_update_labels()
		if not studio:
			Game.emit_event("file_saved", {"path": _current})
			Workspace.refresh()
	else:
		_status.text = Game.L("파일 저장에 실패했습니다. 편집 초안을 보관했습니다.", "Couldn't save the file. Your editor draft was kept.")


func _is_dirty() -> bool:
	return _code.text != _saved_text


func has_unsaved_changes(path: String) -> bool:
	var checkout := Drafts.scope(path)
	return _is_dirty() if path == _current and checkout == _checkout else not Drafts.read(path, checkout).is_empty()


func _read_source(path: String) -> String:
	if not _source_exists(path):
		return ""
	var studio_node := _studio_for(path)
	return studio_node.read_source() if studio_node != null else Workspace.read_file(path)


func _is_missing(path: String) -> bool:
	var key := _view_key(path, Drafts.scope(path))
	if _source_exists(path):
		_new_files.erase(key)
		return false
	return not _new_files.has(key)


func _load_draft(path: String, checkout: String) -> void:
	_remember_view()
	_find_bar.hide()
	_code.set_search_text("")
	_current = path
	_checkout = checkout
	if _is_missing(path):
		_missing[path] = true
	else:
		_missing.erase(path)
	_confirmed_disk = null
	_resolution = ""
	var draft := Drafts.read(path, checkout)
	_disk_text = _read_source(path)
	_saved_text = _disk_text if draft.is_empty() or (not _missing.has(path) and draft["text"] == _disk_text) else draft["base"]
	_set_text(draft.get("text", _saved_text))
	_store_draft()
	_code.clear_undo_history()
	var view: Array = _views.get(_view_key(path, checkout), [0, 0, 0, 0])
	_code.set_caret_line(mini(view[0], _code.get_line_count() - 1), false)
	_code.set_caret_column(view[1], false)
	_code.scroll_vertical = view[2]
	_code.scroll_horizontal = view[3]


func _store_draft() -> void:
	if _current != "" and Drafts.store(_current, _checkout, _saved_text, _code.text):
		_draft_timer.start()


func _exit_tree() -> void:
	if is_instance_valid(_draft_timer) and not _draft_timer.is_stopped():
		Game.save_soon()


func _build_conflict_bar() -> HFlowContainer:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_child(UITheme.wrap(Game.L("디스크의 파일이 변경됐어요. 초안을 비교한 뒤 저장하세요.", "The disk file changed. Compare it with your draft before saving."), 12, UITheme.WARN))
	var copy := UITheme.button(Game.L("디스크 버전 복사", "Copy disk version"))
	copy.pressed.connect(func() -> void: DisplayServer.clipboard_set(_read_source(_current)))
	row.add_child(copy)
	_overwrite = UITheme.button("")
	_overwrite.pressed.connect(_resolve_draft.bind("overwrite"))
	row.add_child(_overwrite)
	row.hide()
	_conflict = row
	return row


func _resolve_draft(action: String) -> void:
	if _current == "" or _is_missing(_current) or Drafts.scope(_current) != _checkout:
		_on_repo_changed()
		return
	_disk_text = _read_source(_current)
	if _resolution == action and _confirmed_disk == _disk_text:
		_resolution = ""
		_confirmed_disk = null
		if action == "overwrite":
			_write_current()
		else:
			_saved_text = _disk_text
			_set_text(_disk_text)
			_store_draft()
			_update_labels()
	else:
		_resolution = action
		_confirmed_disk = _disk_text
		_update_labels()


func _copy_code() -> void:
	var text := _code.get_selected_text() if _code.has_selection() else _code.text
	DisplayServer.clipboard_set(text)


func _paste_code() -> void:
	_code.paste()
	_code.grab_focus()


func _set_text(text: String) -> void:
	_loading = true
	var caret := _code.get_caret_line()
	_code.text = text
	_code.set_caret_line(mini(caret, _code.get_line_count() - 1))
	_loading = false


func _on_text_changed() -> void:
	if not _loading:
		_confirmed_disk = null
		_resolution = ""
		_store_draft()
		_update_labels(_marked_dirty != _is_dirty())


func _on_code_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed:
		return
	if key.keycode == KEY_S and key.is_command_or_control_pressed():
		save()
		_code.accept_event()
	elif key.keycode == KEY_F and key.is_command_or_control_pressed() and _current != "":
		_open_find()
		_code.accept_event()
	elif key.keycode == KEY_ESCAPE and _find_bar.visible:
		_find_bar.visible = false


# --- Quick open (Ctrl+P) ---------------------------------------------------------

func _build_quick_open() -> void:
	_quick.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_quick.hide()
	add_child(_quick)
	var row := UITheme.hbox(6)
	_quick.add_child(row)
	_query.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_query.keep_editing_on_text_submit = true
	_query.placeholder_text = Game.L("파일 이름 또는 경로", "File name or path")
	_query.text_changed.connect(_filter_paths)
	_query.gui_input.connect(_on_query_input)
	_query.text_submitted.connect(func(_text: String) -> void:
		var selected := _results.get_selected_items()
		if not selected.is_empty():
			_open_result(selected[0]))
	row.add_child(_query)
	var cancel := UITheme.button(Game.L("닫기", "Close") + "  Esc")
	cancel.pressed.connect(_close_quick)
	row.add_child(cancel)
	_quick.add_child(UITheme.label(Game.L("↑↓ 선택   Enter 열기   ● 편집 초안", "↑↓ Select   Enter Open   ● Editor draft"), 12, UITheme.MUTED))
	_results.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_results.focus_mode = Control.FOCUS_NONE
	_results.item_clicked.connect(func(index: int, _pos: Vector2, button: int) -> void:
		if button == MOUSE_BUTTON_LEFT:
			_open_result(index))
	_quick.add_child(_results)


func _open_quick() -> void:
	_query.clear()
	_split.hide()
	_quick.show()
	_reload_tree()
	_query.grab_focus()


func _close_quick() -> void:
	_quick.hide()
	_split.show()
	_code.grab_focus()


func _filter_paths(query: String) -> void:
	_results.clear()
	var needle := query.strip_edges()
	for path in _paths:
		if needle != "" and path.findn(needle) == -1:
			continue
		var prefix := "●  " if has_unsaved_changes(path) else ""
		var index := _results.add_item(prefix + path)
		_results.set_item_metadata(index, path)
		_results.set_item_tooltip(index, path)
	if _results.item_count == 0:
		_results.add_item(Game.L("일치하는 파일이 없습니다", "No matching files"), null, false)
		_results.set_item_disabled(0, true)
	else:
		_results.select(0)
		_results.ensure_current_is_visible()


func _on_query_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed:
		return
	if key.keycode == KEY_ESCAPE:
		_query.accept_event()
		_close_quick()
	elif key.keycode in [KEY_UP, KEY_DOWN]:
		_query.accept_event()
		var step := 1 if key.keycode == KEY_DOWN else -1
		var selected := _results.get_selected_items()
		if not selected.is_empty():
			_results.select(clampi(selected[0] + step, 0, _results.item_count - 1))
			_results.ensure_current_is_visible()


func _open_result(index: int) -> void:
	if not _quick.visible or _results.is_item_disabled(index):
		return
	var path: String = _results.get_item_metadata(index)
	var studio := _studio_for(path)
	var exists: bool = studio.has_source() if studio != null else FileAccess.file_exists(Workspace.resolve(path))
	if not exists:
		_reload_tree()
		return
	open_file(path)
	if studio == null:
		_reload_tree()


# --- Find (Ctrl+F) ---------------------------------------------------------------

var _find_bar: PanelContainer
var _find_edit: LineEdit
var _find_count: Label


func _build_find_bar() -> Control:
	_find_bar = PanelContainer.new()
	_find_bar.add_theme_stylebox_override("panel", UITheme.box(UITheme.BG2, 0, Color(0, 0, 0, 0), 6))
	_find_bar.visible = false
	var row := UITheme.hbox(8)
	row.add_child(UITheme.label(Game.L("찾기", "Find"), 12, UITheme.MUTED))
	_find_edit = LineEdit.new()
	_find_edit.custom_minimum_size.x = 260
	_find_edit.placeholder_text = Game.L("검색어 · Enter 다음 · Shift+Enter 이전 · Esc 닫기", "Search · Enter next · Shift+Enter previous · Esc close")
	_find_edit.text_changed.connect(func(_t: String) -> void: _find(true, false))
	_find_edit.text_submitted.connect(func(_t: String) -> void: _find(false, Input.is_key_pressed(KEY_SHIFT)))
	_find_edit.gui_input.connect(func(e: InputEvent) -> void:
		var k := e as InputEventKey
		if k != null and k.pressed and k.keycode == KEY_ESCAPE:
			_find_bar.visible = false
			_code.set_search_text("")
			_code.grab_focus())
	row.add_child(_find_edit)
	_find_count = UITheme.label("", 12, UITheme.TEXT2)
	row.add_child(_find_count)
	_find_bar.add_child(row)
	return _find_bar


func _open_find() -> void:
	_find_bar.visible = true
	var sel := _code.get_selected_text()
	if sel != "" and not "
" in sel:
		_find_edit.text = sel
	_find_edit.grab_focus()
	_find_edit.select_all()
	_find(true, false)


## Highlights every match and moves the caret to the next (or previous) one.
func _find(from_start: bool, backwards: bool) -> void:
	var q := _find_edit.text
	_code.set_search_text(q)
	_code.queue_redraw()
	if q == "":
		_find_count.text = ""
		return
	var count := _code.text.countn(q)
	_find_count.text = Game.L("%d개", "%d found") % count
	if count == 0:
		return
	var line := 0 if from_start else _code.get_caret_line()
	var col := 0 if from_start else _code.get_caret_column()
	var flags := TextEdit.SEARCH_BACKWARDS if backwards else 0
	if backwards:
		col = maxi(0, col - q.length() - 1)
	var hit := _code.search(q, flags, line, col)
	if hit.x == -1:
		return
	_code.set_caret_line(hit.y)
	_code.set_caret_column(hit.x + (0 if backwards else q.length()))
	_code.select(hit.y, hit.x, hit.y, hit.x + q.length())
	_code.center_viewport_to_caret()


func _update_labels(refresh_tabs := true) -> void:
	var dirty := _is_dirty()
	var studio := _studio_for(_current) != null
	var missing := _missing.has(_current)
	var empty := _current == ""
	if refresh_tabs:
		_marked_dirty = dirty
		_sync_tabs()
		if _items.has(_current):
			_items[_current].set_text(0, _current.get_file() + ("  ●" if dirty else ""))
			_items[_current].set_tooltip_text(0, _current)
	_code.editable = not empty and not missing
	_code.placeholder_text = Game.L("파일 트리에서 선택하거나 Ctrl+P로 열기", "Choose a file or press Ctrl+P") if empty else ""
	_copy.disabled = empty
	_paste.disabled = not _code.editable
	var external := dirty and not missing and _disk_text != _saved_text and _disk_text != _code.text
	_conflict.visible = external
	_overwrite.text = Game.L("덮어쓰기 확인", "Confirm overwrite") if _resolution == "overwrite" else Game.L("초안으로 덮어쓰기…", "Overwrite with draft…")
	_discard.visible = dirty and not missing
	_discard.text = Game.L("버리기 확인", "Confirm discard") if _resolution == "discard" else Game.L("초안 버리기…", "Discard draft…")
	_studio_save.disabled = not dirty or external or missing
	_studio_preview.visible = studio and desktop != null and not missing
	_studio_preview.disabled = dirty
	_studio_preview.tooltip_text = Game.L("저장한 코드로 제품 업무의 자동 테스트를 실행하세요.", "Run the product ticket's automated tests on the saved source.")
	var conflict := "<<<<<<<" in _code.text or ">>>>>>>" in _code.text
	_status.text = "  ⎇ %s   ·   %s   ·   %s   ·   %s%s" % [
		"Studio" if studio else Workspace.branch, _current, Game.L("편집 초안", "editor draft") if dirty else Game.L("파일 저장됨", "file saved"), Game.L("Ctrl+S 파일 저장", "Ctrl+S to save file"),
		Game.L("   ·   ⚠ 충돌 표시(<<<<<<< >>>>>>>)가 남아 있습니다", "   ·   ⚠ conflict markers (<<<<<<< >>>>>>>) remain") if conflict else ""]
	if empty:
		_status.text = Game.L("  Ctrl+P 빠른 열기   ·   닫은 탭의 초안은 유지됩니다", "  Ctrl+P Quick open   ·   Closed tabs keep their drafts")
	elif missing:
		_status.text = Game.L("  파일 없음 · 읽기 전용   ·   ", "  Missing file · Read only   ·   ") + _current
	_status.get_parent().add_theme_stylebox_override("panel", UITheme.box(Color(UITheme.WARN, 0.22) if conflict or missing else UITheme.SUNKEN, 0, Color(0, 0, 0, 0), 3))


## Branch switches etc. change files on disk: reload the open file unless it has unsaved edits.
func _on_repo_changed() -> void:
	_missing.clear()
	for path in _open_paths:
		if _is_missing(path):
			_missing[path] = true
	if _current != "":
		var checkout := Drafts.scope(_current)
		var disk := _read_source(_current)
		_confirmed_disk = null
		_resolution = ""
		_disk_text = disk
		if checkout != _checkout:
			_load_draft(_current, checkout)
		elif not _is_dirty():
			_saved_text = disk
			if _code.text != disk:
				_set_text(disk)
		elif _code.text == disk and not _missing.has(_current):
			_saved_text = disk
			_store_draft()
	_update_labels()
	_reload_tree()


func _reload_tree() -> void:
	_items.clear()
	_tree.clear()
	_paths.clear()
	var root := _tree.create_item()
	var top := _tree.create_item(root)
	top.set_text(0, "commerce-api")
	top.set_selectable(0, false)
	var folders := {"": top}
	var files := Workspace.list_files()
	files.sort()
	for path in files:
		_paths.append(path)
		var parent := _ensure_folder(folders, String(path).get_base_dir())
		var item := _tree.create_item(parent)
		_items[path] = item
		var drafted := not Drafts.read(path, Drafts.scope(path)).is_empty()
		item.set_text(0, String(path).get_file() + ("  ●" if drafted else ""))
		if drafted:
			item.set_tooltip_text(0, Game.L("편집 초안 있음", "Editor draft available"))
		item.set_metadata(0, path)
		if path == _current:
			item.select(0)
	var drafts := [ArcadeStudio, PageStudio].filter(func(s: Node) -> bool: return s.has_source())
	if not drafts.is_empty():
		var studio := _tree.create_item(root)
		studio.set_text(0, "NEXORA Studio")
		studio.set_selectable(0, false)
		for s in drafts:
			_paths.append(s.SOURCE)
			var source := _tree.create_item(studio)
			_items[s.SOURCE] = source
			source.set_text(0, String(s.SOURCE).get_file() + ("  ●" if has_unsaved_changes(s.SOURCE) else ""))
			source.set_metadata(0, s.SOURCE)
			if _current == s.SOURCE:
				source.select(0)
	if _quick.visible:
		_filter_paths(_query.text)


func _ensure_folder(folders: Dictionary, dir: String) -> TreeItem:
	if folders.has(dir):
		return folders[dir]
	var parent := _ensure_folder(folders, dir.get_base_dir() if "/" in dir else "")
	var item := _tree.create_item(parent)
	item.set_text(0, dir.get_file())
	item.set_selectable(0, false)
	folders[dir] = item
	return item


func _on_tree_selected() -> void:
	var item := _tree.get_selected()
	if item == null or item.get_metadata(0) == null:
		return
	var path: String = item.get_metadata(0)
	if path != _current:
		open_file(path)


## Code colours from the palette (ART_DIRECTION 5.4): coral keywords, sage strings, graphite-blue
## types, oak numbers, muted comments. Dark mode uses lighter versions of the same hues.
const CODE_COLORS := {
	"light": {"keyword": "c94a2f", "type": "3e5c8a", "string": "4f7a55", "number": "9a6e45", "function": "22252c", "member": "6b4f8a", "symbol": "5b606b", "comment": "9097a3"},
	"dark": {"keyword": "ff8a6e", "type": "8fb0e0", "string": "a6c9a3", "number": "e0b07e", "function": "ece7df", "member": "c4a8e6", "symbol": "a9aeb8", "comment": "6e7480"},
}


static func ts_highlighter() -> CodeHighlighter:
	var c: Dictionary = CODE_COLORS["light" if UITheme.is_light() else "dark"]
	var h := CodeHighlighter.new()
	h.number_color = Color(c["number"])
	h.symbol_color = Color(c["symbol"])
	h.function_color = Color(c["function"])
	h.member_variable_color = Color(c["member"])
	for k in ["type", "export", "function", "return", "const", "let", "if", "else", "async", "await",
			"import", "from", "new", "throw", "null", "undefined", "true", "false", "for", "of", "in"]:
		h.add_keyword_color(k, Color(c["keyword"]))
	for k in ["string", "number", "boolean", "void"]:
		h.add_keyword_color(k, Color(c["type"]))
	h.add_color_region("\"", "\"", Color(c["string"]))
	h.add_color_region("'", "'", Color(c["string"]))
	h.add_color_region("`", "`", Color(c["string"]))
	h.add_color_region("//", "", Color(c["comment"]), true)
	h.add_color_region("/*", "*/", Color(c["comment"]))
	return h
