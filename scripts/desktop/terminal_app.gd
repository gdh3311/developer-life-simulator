extends PanelContainer
## Terminal app: runs real git and the test runner inside the company repo.

const UITheme := preload("res://scripts/ui/ui_theme.gd")
const HELP_EN := """[color=#9aa4b5]Commands[/color]
  git <...>        git commands (status, switch -c, add, commit -m, push, pull, log, blame, diff ...)
  npm test         run the tests (or just: test)
  ls [path]        list files
  cat <file>       print a file
  touch <file>     create an empty file      mkdir <dir>   create a folder
  pwd / whoami / clear / help
[color=#6f7a8c]Tab completes commands, branches and paths · ↑/↓ history · Ctrl+R search · Ctrl+L clear · Ctrl+C cancel[/color]"""
const HELP := """[color=#9aa4b5]명령어[/color]
  git <...>        Git 명령 (status, switch -c, add, commit -m, push, pull, log, blame, diff ...)
  npm test         테스트 실행 (test 로 줄여 써도 됨)
  ls [경로]         파일 목록
  cat <파일>        파일 내용 보기
  touch <파일>      빈 파일 만들기        mkdir <폴더>   폴더 만들기
  pwd / whoami / clear / help
[color=#6f7a8c]Tab 자동 완성(명령·브랜치·경로) · ↑/↓ 이전 명령 · Ctrl+R 기록 검색 · Ctrl+L 화면 지우기 · Ctrl+C 입력 취소[/color]"""

var _out: RichTextLabel
var _prompt: Label
var _branch_chip: Label
var _input: LineEdit
var _history: Array[String] = []
var _history_pos := 0
var _draft := ""
var _draft_caret := 0
var _preview: Label
var _search_original := ""
var _search_caret := 0
var _search_query := ""
var _match_pos := -1
var _busy := false


func _ready() -> void:
	add_theme_stylebox_override("panel", UITheme.box(UITheme.SUNKEN, 0, Color(0, 0, 0, 0), 0))
	var v := UITheme.vbox(0)
	add_child(v)

	# Compact terminal status strip (branch badge + cwd + shortcut hint)
	var header := PanelContainer.new()
	var hsb := UITheme.box(UITheme.SURFACE, 0, UITheme.LINE, 0)
	hsb.set_border_width_all(0)
	hsb.border_width_bottom = 1
	hsb.content_margin_left = 12
	hsb.content_margin_right = 12
	hsb.content_margin_top = 5
	hsb.content_margin_bottom = 5
	header.add_theme_stylebox_override("panel", hsb)
	var hrow := UITheme.hbox(8)
	_branch_chip = UITheme.label("main", 11, UITheme.tint(UITheme.ACCENT), true)
	var bp := PanelContainer.new()
	var bpsb := UITheme.box(UITheme.ACCENT_SOFT, 6, Color(UITheme.ACCENT, 0.35), 0)
	bpsb.content_margin_left = 7
	bpsb.content_margin_right = 7
	bpsb.content_margin_top = 1
	bpsb.content_margin_bottom = 1
	bp.add_theme_stylebox_override("panel", bpsb)
	bp.add_child(_branch_chip)
	hrow.add_child(bp)
	hrow.add_child(UITheme.label("~/commerce-api", 11, UITheme.TEXT2, true))
	var hint := UITheme.label(Game.L("Ctrl+R 기록 검색 · ↑↓ 기록 · Tab 완성 · Ctrl+L 지우기", "Ctrl+R search · ↑↓ history · Tab complete · Ctrl+L clear"), 10, UITheme.MUTED)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hint.tooltip_text = hint.text
	hrow.add_child(hint)
	header.add_child(hrow)
	v.add_child(header)

	var body := UITheme.vbox(4)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var bm := UITheme.margin(body, 10)
	bm.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(bm)

	_out = RichTextLabel.new()
	_out.bbcode_enabled = true
	_out.scroll_following = true
	_out.selection_enabled = true
	_out.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_out.add_theme_font_override("normal_font", UITheme.font(true))
	_out.add_theme_font_size_override("normal_font_size", 14)
	body.add_child(_out)

	_preview = UITheme.label("", 14, UITheme.TEXT, true)
	_preview.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_preview.hide()
	body.add_child(_preview)

	var row := HBoxContainer.new()
	_prompt = UITheme.label("", 14, UITheme.OK, true)
	row.add_child(_prompt)
	_input = LineEdit.new()
	_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_input.flat = true
	_input.keep_editing_on_text_submit = true
	_input.add_theme_font_override("font", UITheme.font(true))
	_input.add_theme_font_size_override("font_size", 14)
	_input.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_input.text_submitted.connect(_on_submit)
	_input.text_changed.connect(_on_text_changed)
	_input.gui_input.connect(_on_input_key)
	row.add_child(_input)
	body.add_child(row)

	_print("[color=#7c8698]%s[/color]" % Game.L("WORKSTATION OS terminal — 'help' 를 입력해 보세요.", "WORKSTATION OS terminal — type 'help' to get started."))
	_update_prompt()
	Workspace.repo_changed.connect(_update_prompt)
	_input.call_deferred("grab_focus")


func _update_prompt() -> void:
	if _preview.visible:
		_prompt.text = Game.L("검색 (Ctrl+R 이전 · Enter 편집 · Esc 취소) ", "Search (Ctrl+R older · Enter edit · Esc cancel) ")
	else:
		_prompt.text = "newhire@%s:~/commerce-api (%s)$" % [Game.employer_name().to_lower(), Workspace.branch]
	if _branch_chip != null:
		_branch_chip.text = "⎇ " + Workspace.branch


func _print(bbcode: String) -> void:
	_out.append_text(UITheme.bbcode(bbcode) + "\n")


static func _esc(text: String) -> String:
	return text.replace("[", "[lb]")


const COMMANDS := ["git", "npm", "test", "ls", "cat", "touch", "mkdir", "pwd", "whoami", "clear", "help"]
const BRANCH_SUBCOMMANDS := ["switch", "checkout", "merge", "rebase", "branch", "log", "diff", "show", "cherry-pick", "pull", "push"]


func _on_input_key(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed:
		return
	if key.ctrl_pressed and key.keycode == KEY_R:
		_input.accept_event()
		if not _busy and not key.echo:
			if _preview.visible:
				_find_history(true)
			else:
				_search_original = _input.text
				_search_caret = _input.caret_column
				_preview.show()
				_update_prompt()
				_set_input("", "")
				_find_history()
		return
	if _preview.visible:
		if key.keycode == KEY_ESCAPE or (key.ctrl_pressed and key.keycode == KEY_C and not _input.has_selection()):
			_input.accept_event()
			_finish_search(false)
			return
		if key.keycode in [KEY_TAB, KEY_UP, KEY_DOWN]:
			_input.accept_event()
			return
	if key.keycode == KEY_TAB:
		_input.accept_event()
		if not _busy:
			_complete()
		return
	if key.ctrl_pressed and key.keycode == KEY_L:
		_out.clear()
		_input.accept_event()
		return
	if key.ctrl_pressed and key.keycode == KEY_C and not _input.has_selection():
		_print("[color=#3ddc84]$[/color] " + _esc(_input.text) + "^C")
		_input.clear()
		_history_pos = _history.size()
		_input.accept_event()
		return
	if _history.is_empty():
		return
	if key.keycode == KEY_UP:
		if _history_pos == _history.size():
			_draft = _input.text
			_draft_caret = _input.caret_column
		_history_pos = maxi(_history_pos - 1, 0)
	elif key.keycode == KEY_DOWN:
		if _history_pos == _history.size():
			_input.accept_event()
			return
		_history_pos += 1
	else:
		return
	if _history_pos == _history.size():
		_input.text = _draft
		_input.caret_column = _draft_caret
	else:
		_set_input(_history[_history_pos], "")
	_input.accept_event()


func _on_text_changed(_text: String) -> void:
	if _preview.visible and _input.text != _search_query:
		_find_history()


func _find_history(older := false) -> void:
	# LineEdit can defer text_changed until after another key arrives.
	if _input.text != _search_query:
		_search_query = _input.text
		older = false
	if not older:
		_match_pos = -1
	var previous := _match_pos
	var end := previous if older else _history.size()
	for i in range(end - 1, -1, -1):
		if _search_query.is_empty() or _history[i].findn(_search_query) >= 0:
			_match_pos = i
			break
	if _match_pos < 0:
		_preview.text = Game.L("일치하는 명령 없음", "No matching command")
	elif _match_pos == previous:
		_preview.text = Game.L("가장 오래된 기록 · ", "Oldest match · ") + _history[_match_pos]
	else:
		_preview.text = _history[_match_pos]
	_preview.tooltip_text = _preview.text
	_preview.add_theme_color_override("font_color", UITheme.TEXT if _match_pos >= 0 else UITheme.ERR)


func _finish_search(load_match: bool) -> void:
	_preview.hide()
	_update_prompt()
	if load_match:
		_set_input(_history[_match_pos], "")
		_history_pos = _history.size()
	else:
		_input.text = _search_original
		_input.caret_column = _search_caret


## Bash-like Tab completion: commands, git subcommands, branch names and repo paths.
## A unique match completes in place; several matches are listed.
func _complete() -> void:
	var text := _input.text.left(_input.caret_column)
	var rest := _input.text.substr(_input.caret_column)
	var words := text.split(" ")
	var word := words[-1]
	var sub := words[1] if words.size() > 1 else ""
	var candidates: Array = []
	if words.size() == 1:
		candidates = COMMANDS
	elif words[0] == "npm" and words.size() == 2:
		candidates = ["test"]
	elif words[0] == "git" and words.size() == 2:
		candidates = Workspace.GIT_ALLOWED
	elif words[0] in ["cat", "ls", "touch", "mkdir"] or (words[0] == "git" and sub in ["add", "restore", "rm", "blame"]):
		candidates = _path_candidates(word)
	elif words[0] == "git" and sub in ["push", "pull"] and words.size() == 3:
		candidates = ["origin"]
	elif words[0] == "git" and sub in BRANCH_SUBCOMMANDS:
		candidates = await Workspace.local_branches()
		if sub in ["merge", "rebase", "log", "diff", "show"]:
			for b in await Workspace.remote_branches():
				candidates.append("origin/" + b)
		if word.contains(".") or (word.contains("/") and not word.begins_with("origin/")):
			candidates = _path_candidates(word)
	if _preview.visible or _input.text != text + rest or _input.caret_column != text.length():
		return
	var matches: Array = candidates.filter(func(c: String) -> bool: return c.begins_with(word))
	if matches.is_empty():
		return
	if matches.size() == 1:
		var done: String = matches[0]
		var suffix := "" if done.ends_with("/") else " "
		_set_input(text.left(text.length() - word.length()) + done + suffix, rest)
		return
	var common: String = matches[0]
	for m in matches:
		while not String(m).begins_with(common):
			common = common.left(common.length() - 1)
	if common.length() > word.length():
		_set_input(text.left(text.length() - word.length()) + common, rest)
	else:
		_print("[color=#6f7a8c]%s[/color]" % _esc("  ".join(PackedStringArray(matches))))


func _set_input(before: String, after: String) -> void:
	_input.text = before + after
	_input.caret_column = before.length()


## Repo-relative paths matching a partial path ("src/us" → "src/users/").
func _path_candidates(word: String) -> Array:
	var dir := word.get_base_dir() if word.contains("/") else ""
	var full := Workspace.resolve(dir)
	if full == "" or not DirAccess.dir_exists_absolute(full):
		return []
	var prefix := (dir + "/") if dir != "" else ""
	var result: Array = []
	for d in DirAccess.get_directories_at(full):
		if d != ".git":
			result.append(prefix + d + "/")
	for f in DirAccess.get_files_at(full):
		result.append(prefix + f)
	return result


func _on_submit(line: String) -> void:
	if _busy:
		return
	if _preview.visible:
		if line != _search_query:
			_find_history()
		if _match_pos >= 0:
			_finish_search(true)
		return
	_input.clear()
	_history_pos = _history.size()
	line = line.strip_edges()
	_print("[color=#3ddc84]$[/color] " + _esc(line))
	if line == "":
		return
	_history.append(line)
	_history_pos = _history.size()
	_busy = true
	_input.editable = false
	await _execute(tokenize(line))
	_busy = false
	_input.editable = true
	_input.grab_focus()


func _execute(argv: PackedStringArray) -> void:
	if not Workspace.is_ready:
		_print("[color=#e06c75]%s[/color]" % Game.L("워크스페이스가 준비되지 않았습니다.", "The workspace isn't ready."))
		return
	var cmd := argv[0]
	Game.emit_event("cmd", {"argv": Array(argv)})
	match cmd:
		"help":
			_print(Game.L(HELP, HELP_EN))
		"clear":
			_out.clear()
		"pwd":
			_print(Workspace.V_REPO)
		"whoami":
			_print("newhire  (%s · %s · %s)" % [Game.pname(), Game.rank_name(), Game.employer_name()])
		"cd":
			_print("[color=#7c8698]%s[/color]" % Game.L("이 터미널은 ~/commerce-api 저장소에서 동작합니다.", "This terminal works inside the ~/commerce-api repository."))
		"ls":
			_ls(argv[1] if argv.size() > 1 else "")
		"cat":
			_cat(argv[1] if argv.size() > 1 else "")
		"touch", "mkdir":
			await _make(cmd, argv[1] if argv.size() > 1 else "")
		"git":
			var args: Array = Array(argv.slice(1)).map(func(a: String) -> String:
				return Workspace.devirtualize(a) if a.begins_with(Workspace.V_REPO) or a.begins_with("~/") else a)
			var why := Workspace.check_git_args(args)
			if why != "":
				_print("[color=#f5a524]%s[/color]" % _esc(why))
				return
			var r := await Workspace.git(args)
			Game.emit_event("command_finished", {"argv": Array(argv), "code": r["code"], "out": r["out"]})
			var text := String(r["out"]) + String(r["err"])
			if r["timed_out"]:
				text += "\n(시간 초과로 중단됨)"
			text = text.strip_edges(false, true)
			if text != "":
				_print(_esc(text))
			if "problem with the editor" in text or "Aborting commit due to empty" in text:
				_print("[color=#7c8698]%s[/color]" % Game.L("팁: 커밋 메시지는 -m 으로 바로 적어 주세요.  git commit -m \"fix: ...\"", "Tip: write the commit message with -m.  git commit -m \"fix: ...\""))
			if "Please tell me who you are" in text or "Author identity unknown" in text:
				_print("[color=#f5a524]%s[/color]" % Game.L("팁: 먼저 내 정보를 설정하세요.  git config user.name \"이름\"  /  git config user.email \"me@nexora.dev\"", "Tip: set your identity first.  git config user.name \"Name\"  /  git config user.email \"me@nexora.dev\""))
		"test", "npm":
			if cmd == "npm" and (argv.size() < 2 or argv[1] != "test"):
				_print(Game.L("이 터미널에서는 npm test 만 지원합니다.", "Only npm test is supported here."))
			else:
				await _run_tests()
		_:
			_print("[color=#e06c75]command not found:[/color] %s  [color=#7c8698](help)[/color]" % _esc(cmd))


func _ls(rel: String) -> void:
	var dir := Workspace.resolve(rel)
	if dir == "" or not DirAccess.dir_exists_absolute(dir):
		_print(Game.L("ls: 경로를 찾을 수 없습니다: ", "ls: no such path: ") + _esc(rel))
		return
	var items: Array[String] = []
	for d in DirAccess.get_directories_at(dir):
		if d != ".git":
			items.append("[color=#61afef]%s/[/color]" % d)
	for f in DirAccess.get_files_at(dir):
		items.append(_esc(f))
	_print("  ".join(items))


func _make(cmd: String, rel: String) -> void:
	var p := Workspace.resolve(rel)
	if rel == "" or p == "" or p == Workspace.repo:
		_print(Game.L("%s: 경로를 입력하세요.", "%s: give a path.") % cmd)
		return
	if cmd == "mkdir":
		DirAccess.make_dir_recursive_absolute(p)
	elif not FileAccess.file_exists(p):
		Workspace.write_file(rel, "")
	await Workspace.refresh()


func _cat(rel: String) -> void:
	var p := Workspace.resolve(rel)
	if rel == "" or p == "" or not FileAccess.file_exists(p):
		_print(Game.L("cat: 파일을 찾을 수 없습니다: ", "cat: no such file: ") + _esc(rel))
		return
	_print(_esc(FileAccess.get_file_as_string(p).strip_edges(false, true)))


func _run_tests() -> void:
	_print("[color=#7c8698]> node --test tests/[/color]")
	var r := await Workspace.run_tests()
	if r.has("error") and not r.has("tests"):
		_print("[color=#e06c75]%s[/color]" % _esc(r["error"]))
		return
	for t in r["tests"]:
		if t["ok"]:
			_print("  [color=#3ddc84]✓[/color] " + _esc(t["name"]))
		else:
			_print("  [color=#e06c75]✗ %s[/color]" % _esc(t["name"]))
			for d in t["detail"]:
				_print("      [color=#7c8698]%s[/color]" % _esc(d))
	if r["tests"].is_empty():
		_print(_esc(String(r["output"]).strip_edges()))
	if r.has("error"):
		_print("[color=#e06c75]%s[/color]" % _esc(r["error"]))
	var color := "#3ddc84" if r["ok"] else "#e06c75"
	_print("[color=%s]%s[/color]" % [color, Game.L("통과 %d · 실패 %d", "%d passed · %d failed") % [r["passed"], r["failed"]]])


## Splits a command line into arguments, honouring "double" and 'single' quotes.
static func tokenize(line: String) -> PackedStringArray:
	var args := PackedStringArray()
	var cur := ""
	var quote := ""
	var has_token := false
	for ch in line:
		if quote != "":
			if ch == quote:
				quote = ""
			else:
				cur += ch
		elif ch == "\"" or ch == "'":
			quote = ch
			has_token = true
		elif ch == " " or ch == "\t":
			if has_token or cur != "":
				args.append(cur)
			cur = ""
			has_token = false
		else:
			cur += ch
	if has_token or cur != "":
		args.append(cur)
	return args
