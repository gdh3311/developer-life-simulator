extends RefCounted
## The ATLAS cutover console shown at the top of Docs during chapter 11's console steps (c11_02, c11_04,
## c11_05). Buttons call the mission's operate(); names are Cutover_<action> for tests.

const UITheme := preload("res://scripts/ui/ui_theme.gd")
const STEPS := ["c11_02", "c11_04", "c11_05", "c12_03"]


static func shows(m: RefCounted) -> bool:
	return m != null and m.id in STEPS and m.is_current()


static func add_to(root: Container, m: RefCounted) -> void:
	if not shows(m):
		return
	var card := UITheme.card_now()
	var v := UITheme.vbox(8)
	root.add_child(card)
	card.add_child(v)
	v.add_child(UITheme.bold(Game.L("운영 문서 연습", "Runbook rehearsal") if m.id == "c12_03" else Game.L("ATLAS 전환 콘솔", "ATLAS cutover console"), 16))
	var controls: Array = []
	match m.id:
		"c11_02":
			controls = _first_seller(v, m)
		"c11_04":
			controls = _windows(v, m)
		"c11_05":
			controls = _criteria(v, m)
		"c12_03":
			controls = _rehearsal(v, m)
	for action in controls:
		var b := UITheme.button(Game.L(action[1], action[2]), action[3] if action.size() > 3 else "default")
		b.name = "Cutover_" + action[0]
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		b.pressed.connect(m.operate.bind(action[0]))  # operate() emits objectives_changed; Docs re-renders
		v.add_child(b)
	if m.data().has("feedback"):
		v.add_child(UITheme.wrap(Game.tx(m.data().feedback), 13, UITheme.ACCENT))


static func _first_seller(v: VBoxContainer, m: RefCounted) -> Array:
	var run: Dictionary = m.data().get("run", {"steps": [], "samples": 0})
	var names := {"freeze": ["쓰기 정지", "Writes frozen"], "move": ["M17 이관", "M17 moved"], "verify": ["대조", "Reconciled"], "open": ["경로 전환", "Route switched"]}
	var line := []
	for s in ["freeze", "move", "verify", "open"]:
		line.append(("✓ " if s in run.steps else "· ") + Game.L(names[s][0], names[s][1]))
	v.add_child(UITheme.wrap("   ".join(line), 14))
	if m.is_done("cutover"):
		return []
	var auto: bool = m.automatic("ledger_evidence")
	v.add_child(UITheme.label(Game.L("원장 대조: 자동", "Ledger reconciliation: automatic") if auto else Game.L("원장 대조: 표본 %d/3 (수동)", "Ledger reconciliation: sample %d/3 (manual)") % int(run.samples), 13, UITheme.OK if auto else UITheme.TEXT2))
	var controls := [["freeze", "M17 쓰기 정지", "Freeze M17 writes"], ["move", "M17 이관", "Move M17"], ["verify", "원장 대조", "Reconcile the ledger"], ["open", "경로 전환", "Switch the route"]]
	if not auto:
		controls.insert(2, ["sample", "표본 한 건 대조 (+20분)", "Match one sample (+20 min)"])
	return controls


static func _windows(v: VBoxContainer, m: RefCounted) -> Array:
	var aligned: bool = m.data().get("aligned", false)
	var rows := [
		[Game.L("지원", "Support"), "10:05", Game.L("문의 14건", "14 tickets"), Game.L("문의 12건", "12 tickets")],
		[Game.L("운영", "Ops"), "09:55", Game.L("이관 62%", "62% moved"), Game.L("이관 64%", "64% moved")],
		[Game.L("개발", "Dev"), "10:10", Game.L("오류 0 · 재시도 3", "0 errors · 3 retries"), Game.L("오류 0 · 재시도 2", "0 errors · 2 retries")],
	]
	for r in rows:
		v.add_child(UITheme.label("%s  ·  %s  ·  %s" % [r[0], "10:00 KST" if aligned else r[1], r[3] if aligned else r[2]], 14, UITheme.OK if aligned else UITheme.TEXT))
	return [] if aligned else [["align", "세 창을 10:00 KST로 맞추기", "Align all three to 10:00 KST", "primary"]]


static func _criteria(v: VBoxContainer, m: RefCounted) -> Array:
	var controls := []
	for metric in m.METRICS:
		var key: String = metric[0]
		var value: String = m.metric(key)
		var how := Game.L("자동", "automatic") if m.automatic(key) else Game.L("수동", "by hand")
		var colour: Color = UITheme.MUTED if value == "?" else (UITheme.OK if value == "0" else UITheme.WARN)
		v.add_child(UITheme.label("%s  ·  %s  (%s · %s 0)" % [Game.L(metric[1], metric[2]), value, how, Game.L("기준", "limit")], 14, colour))
		if value == "?":
			var extra: bool = key in (m.contract().get("extra_checks", []) as Array)
			controls.append(["check_" + key, "%s 직접 확인 (+%d분)" % [metric[1], 40 if extra else 20], "Check %s by hand (+%d min)" % [metric[2].to_lower(), 40 if extra else 20]])
	if m.is_done("decide"):
		return []
	controls.append(["complete", "계속 · 나머지 판매자도 전환", "Continue · move the remaining sellers", "primary"])
	controls.append(["phased", "축소 · M17만 유지", "Scale back · keep only M17"])
	controls.append(["restored", "되돌림 · 기존 경로로", "Roll back · to the old route"])
	return controls


## Chapter 12: the next owner follows only the runbook and stops at the first line it lacks.
static func _rehearsal(v: VBoxContainer, m: RefCounted) -> Array:
	# Only what the runbook actually says is listed; a missing line shows up when Jiwoo stops there.
	var gaps: Array = m.missing()
	var stopped := String(m.data().get("stopped", ""))
	for line in m.RUNBOOK:
		var key: String = line[0]
		if key == stopped:
			v.add_child(UITheme.label("✗ " + Game.L(line[1] + " · 문서에 없음", line[2] + " · not in the runbook"), 14, UITheme.WARN))
		elif not key in gaps:
			v.add_child(UITheme.label(("✓ " if m.is_done("rehearse") else "· ") + Game.L(line[1], line[2]), 14, UITheme.OK if m.is_done("rehearse") else UITheme.TEXT))
	if m.is_done("rehearse"):
		return []
	var controls := [["rehearse", "지우에게 처음부터 맡겨 보기 (+15분)", "Let Jiwoo run it from the start (+15 min)", "primary"]]
	if stopped != "":
		for line in m.RUNBOOK:
			if line[0] == stopped:
				controls.append(["fix_" + stopped, "'%s' 줄 채우기 (+10분)" % line[1], "Fill in '%s' (+10 min)" % line[2]])
	return controls
