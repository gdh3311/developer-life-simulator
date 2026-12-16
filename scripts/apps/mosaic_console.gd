extends RefCounted
const UITheme := preload("res://scripts/ui/ui_theme.gd")


static func add_to(root: Container, m: RefCounted) -> void:
	var replay: bool = m.id == "c10_03"
	if not m.is_current() or (replay and not m.is_done("merged")):
		return
	var card := UITheme.card_now()
	var v := UITheme.vbox(8)
	root.add_child(card)
	card.add_child(v)
	v.add_child(UITheme.bold(Game.L("모자이크 마켓 · 모의 콘솔", "Mosaic Market · simulation console"), 16))
	var controls := []
	if replay:
		v.add_child(UITheme.wrap(Game.L("환불 04/01 08:20 −07 → 수신 16:01 UTC\n결제 04/02 00:10 +09 → 수신 16:03 UTC\n어떤 상태를 정산에 쓰나요?",
			"Refund 04/01 08:20 −07 → received 16:01 UTC\nPaid 04/02 00:10 +09 → received 16:03 UTC\nWhich state goes to settlement?"), 14))
		controls = [["arrival", "수신 순 · 결제", "Arrival · paid"], ["event", "발생 순 · 환불", "Event time · refunded"]]
	else:
		var run: Dictionary = m.data().get("run", {})
		var old: Dictionary = run.get("old", {"M17": 500, "M18": 800})
		var target: Dictionary = run.get("new", {})
		v.add_child(UITheme.wrap(Game.L("기존 M17 ₩%d · M18 ₩%d   /   신규 M17 %s", "Source M17 ₩%d · M18 ₩%d   /   Destination M17 %s") % [old.M17, old.M18, str(target.get("M17", "—"))], 14))
		if not target.is_empty():
			v.add_child(UITheme.wrap(Game.L("신규 환불 −₩120 · 차액 ₩%d", "New refund −₩120 · difference ₩%d") % (old.M17 - target.M17), 13))
		if m.is_done("drill"):
			v.add_child(UITheme.label(Game.L("기존 경로 복구 · 대조 완료", "Source restored · reconciled"), 14, UITheme.OK))
		else:
			v.add_child(UITheme.label(Game.L("쓰기 중지", "Writes frozen") if run.get("frozen", false) else Game.L("쓰기 가능", "Writes open"), 13))
			controls = [["copy", "M17만 이관", "Move M17 only"], ["restore", "대조 후 기존 경로 복구", "Reconcile and restore source"],
				["freeze", "신규 쓰기 중지", "Freeze new writes"], ["delta", "기존 원장에 환불 반영", "Apply refund to source"], ["overwrite", "전체 덮어쓰기", "Overwrite all rows"]]
	for action in controls:
		var b := UITheme.button(Game.L(action[1], action[2]))
		b.name = "Mosaic_" + action[0]
		b.pressed.connect(m.operate.bind(action[0]))
		v.add_child(b)
	if m.data().has("feedback"):
		v.add_child(UITheme.wrap(Game.tx(m.data().feedback), 13, UITheme.ACCENT))

