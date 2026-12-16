extends "res://scripts/story/mission.gd"
## Chapter 11 — the Friday cutover. One parameterised mission per step (c11_01..c11_08), like Chapter 10.
## Most of it happens in the cutover console inside Docs (scripts/apps/cutover_console.gd), and what was
## prepared in Chapter 10 decides how much is automatic: risks marked `automatic` in flags.c10_mosaic
## show their numbers at once; the rest have to be checked by hand, and an overstated report adds a check.
## M03 runs the player's own reconcile() (src/mosaic/atlas.ts) in hidden CI. M05 records atlas_outcome
## (complete / phased / restored); every outcome gets the same closing scenes. State lives in flags.c11.

const TITLES := [
	["전환해도 되는 금요일", "A Friday we can cut over"],
	["첫 번째 판매자", "The first seller"],
	["늦게 도착한 옛 주문", "The old order that arrived late"],
	["모두가 다른 창을 본다", "Everyone is looking at a different window"],
	["계속할지 돌아갈지", "Keep going or go back"],
	["맡겨야 끝나는 일", "Work that only ends if you hand it over"],
	["다음 교대자에게", "To the next shift"],
	["끝났다고 말할 때", "Saying it's over"],
]
const MODULE := "atlas"
const SOURCE := "src/mosaic/atlas.ts"
## Stop criteria from the signed runbook: [risk key, metric ko, metric en, value when it goes wrong].
const METRICS := [
	["ledger_evidence", "원장 차액", "Ledger difference", "₩120"],
	["idempotency_evidence", "중복 반영", "Duplicate events", "2"],
	["log_contract", "보관 만료 자료", "Expired rows kept", "4"],
]
## The lowest grade at which a hand check comes back clean.
const CLEAN_FROM := {"ledger_evidence": "sampled", "idempotency_evidence": "sequential", "log_contract": "minimal"}
const SCOPES := {"independent": ["full", "sample"], "explained": ["sample", "pair"], "takeover": ["pair"]}
var step: int
var peer := ""
var rejected := {}


func _init(number: int) -> void:
	step = number
	id = "c11_0%d" % step
	chapter = 11
	day = 31 if step <= 3 else (32 if step <= 6 else 33)
	issue = "ATL-11%d" % step
	title = t(TITLES[step - 1][0], TITLES[step - 1][1])
	match step:
		2:
			_obj("cutover", "docs", "전환 콘솔에서 첫 판매자 옮기기", "Move the first seller in the cutover console")
		3:
			_obj("sync", "pork", "main으로 전환 후 pull", "Switch to main and pull")
			_obj("branch", "pork", "작업 브랜치 만들기", "Create a working branch")
			_obj("tests", "ide", SOURCE + " 수정 후 npm test", "Edit " + SOURCE + " and run npm test", SOURCE)
			_obj("pr", "codehub", "커밋·push 후 PR 열기", "Commit, push and open a PR")
			_obj("ci", "codehub", "실제 재생 CI 확인", "Check the live replay CI")
			_obj("merged", "codehub", "파트너 검토와 병합", "Partner review and merge")
		4:
			_obj("align", "docs", "콘솔에서 세 창을 같은 기준 시각으로 맞추기", "Align the three windows to one reference time")
		5:
			_obj("decide", "docs", "콘솔에서 중단 기준과 비교해 결정하기", "Compare against the stop criteria and decide")
	if step not in [2, 3, 5]:
		_obj("publish", "docs", title.ko + " · Docs 제출", title.en + " · Submit in Docs")


func _obj(key: String, app: String, ko: String, en: String, target := "") -> void:
	var obj := {"id": key, "app": app, "text": t(ko, en)}
	if target != "":
		obj.target = target
	objectives.append(obj)


static func state() -> Dictionary:
	if not Game.state["flags"].has("c11"):
		Game.state["flags"]["c11"] = {}
	return Game.state["flags"]["c11"]


static func contract() -> Dictionary:
	return Game.state["flags"].get("c10_mosaic", {})


static func lead() -> bool:
	return Story.evidence.grade("career_focus") == "lead"


## Whether chapter 10 left this risk checked automatically.
static func automatic(key: String) -> bool:
	return bool(contract().get("risks", {}).get(key, {}).get("automatic", false))


## A hand check finds a problem when the evidence behind it never reached CLEAN_FROM.
static func breach(key: String) -> bool:
	if automatic(key):
		return false
	var grades: Array = Story.Evidence.KEYS[key]["grades"]
	return grades.find(Story.evidence.grade(key)) < grades.find(CLEAN_FROM[key])


static func outcome() -> String:
	return String(state().get("outcome", ""))


func _build() -> void:
	var bright := Game.employer_name() == "Brightloop"
	peer = "mina" if bright else "raon"
	default_reviewer = peer
	forms_def.clear()
	rejected.clear()
	hints = []
	match step:
		1:
			_form(t("모자이크 마켓 일정: 이번 주 금요일은 봄 행사 마지막 날, 다음 주 금요일은 정산 다음 날입니다. 연기도 정상적인 선택이에요.",
				"Mosaic Market's calendar: this Friday is the last day of the spring sale; next Friday is the day after settlement. Postponing is a normal choice too."))
			_slot("window", "전환 창", "Cutover window", [
				["sale", "이번 주 금요일 · 행사 마지막 날 저녁", "This Friday · the evening of the sale's last day"],
				["after", "다음 주 금요일 · 정산 다음 날 오전", "Next Friday · the morning after settlement"],
				["later", "다음 달로 연기 · 정산 두 번 더 보고", "Postpone a month · watch two more settlements"]], "sale")
			_slot("first", "첫 판매자", "First seller", [
				["small", "M17 한 곳 · 주문이 적고 연락이 되는 곳", "M17 only · few orders and a reachable owner"],
				["biggest", "주문이 가장 많은 곳부터", "The busiest seller first"]], "biggest")
			hints = [t("행사 중에는 정산 기준이 흔들려요. 작은 판매자 한 곳부터 시작해요.", "Settlement is unstable during a sale. Start with one small seller.")]
		4:
			_form(t("지원팀 10:05 문의 14건 · 운영 09:55 이관 62% · 개발 10:10 오류 0, 재시도 3. 같은 시각의 숫자로 상황 기록 하나를 써요.",
				"Support 10:05: 14 tickets · Ops 09:55: 62% moved · Dev 10:10: 0 errors, 3 retries. Write one status record from numbers taken at the same time."))
			_slot("basis", "기준 시각", "Reference time", [
				["each", "각 팀이 본 시각 그대로", "Each team's own time"],
				["common", "10:00 KST로 맞춘 숫자", "Numbers aligned to 10:00 KST"]], "each")
			_slot("record", "공유 방식", "How it's shared", [
				["one", "상황 기록 하나를 세 팀과 판매자가 같이 본다", "One status record for all three teams and the sellers"],
				["three", "팀별로 따로 보고", "A separate update per team"]], "three")
			if lead():
				_slot("focus", "리드 · 배분", "Lead · assignment", [
					["desk", "판매자 문의는 지원 당번, 재시도는 개발 당번이 맡는다", "Seller questions to the support desk, retries to the dev on duty"],
					["me", "모든 문의를 내가 받는다", "Every question comes to me"]], "me")
			else:
				_slot("focus", "기술 담당 · 대조 도구", "Specialist · reconciliation", [
					["diff", "같은 시각 스냅샷끼리 대조하는 스크립트", "A script that compares snapshots taken at the same time"],
					["eye", "화면을 나란히 놓고 눈으로", "Put the screens side by side and eyeball them"]], "eye")
			hints = [t("시각이 다른 숫자를 나란히 놓으면 이관률이 거꾸로 보여요. 먼저 콘솔에서 맞추세요.", "Numbers from different times make progress look backwards. Align them in the console first.")]
		6:
			var grade: String = Story.evidence.grade("mentoring_evidence")
			_form(t("남은 판매자의 독립 확인. 지우가 혼자 해 본 범위: %s" % Game.tx(Story.evidence.label("mentoring_evidence")),
				"An independent check of the remaining sellers. What Jiwoo has done alone: %s" % Game.tx(Story.evidence.label("mentoring_evidence"))))
			_slot("who", "확인 담당", "Who checks", [
				["jiwoo", "지우", "Jiwoo"],
				["me", "내가 직접, 밤을 새서라도", "Me, even if it takes all night"]], "me")
			_slot("scope", "범위", "Scope", [
				["full", "남은 판매자 전체를 혼자 확인", "All remaining sellers, alone"],
				["sample", "표본 다섯 곳 · 확인 방법 문서와 함께", "Five sampled sellers · with the written method"],
				["pair", "나와 같이 두 곳", "Two sellers, together with me"]], "")
			rejected["grade"] = grade
			hints = [t("맡길 범위는 지우가 혼자 해 본 만큼이에요.", "The scope you hand over is as far as Jiwoo has gone alone.")]
		7:
			_form(t("다음 교대자는 %s입니다. 문서만 보고 이어받을 수 있어야 해요." % Game.npc_name(peer), "The next shift is %s. They should be able to take over from this document alone." % Game.npc_name(peer)))
			_slot("state", "현재 상태", "Current state", [
				["complete", "모든 판매자 새 시스템", "All sellers on the new system"],
				["phased", "M17만 새 시스템, 나머지는 기존", "M17 on the new system, the rest on the old"],
				["restored", "전부 기존 시스템으로 복귀, 대조 완료", "Everyone back on the old system, reconciled"]], "")
			_slot("stop", "멈출 기준", "When to stop", [
				["criteria", "원장 차액·중복·만료 자료 기준과 연락 순서", "Ledger, duplicate and expiry criteria with a contact order"],
				["call", "이상하면 나에게 전화", "Call me if anything looks wrong"]], "call")
			_slot("open", "남은 일", "Open items", [
				["listed", "남은 확인과 담당자 목록", "Remaining checks and their owners"],
				["none", "없음", "None"]], "none")
			hints = [t("교대자는 당신에게 전화하지 않고도 멈출 수 있어야 해요.", "The next shift must be able to stop without calling you.")]
		8:
			_form(t("판매자에게 보내는 마지막 공지. 끝났다고 말하는 건 남은 영향을 지운다는 뜻이 아니에요.",
				"The last notice to sellers. Saying it's over doesn't mean erasing what's left."))
			_slot("declare", "선언", "Declaration", [
				["complete", "전환 완료", "Cutover complete"],
				["phased", "M17 전환 완료, 나머지는 다음 창에서", "M17 cut over; the rest in the next window"],
				["restored", "기존 시스템으로 복귀, 다음 창을 다시 잡는다", "Back on the old system; a new window to follow"]], "")
			_slot("impact", "고객 영향", "Customer impact", [
				["none", "고객 영향 없음", "No customer impact"],
				["listed", "M17 주문 쓰기 40분 지연 · 영향 주문 목록 공개", "M17 order writes delayed 40 min · affected orders published"]], "none")
			hints = [t("쓰기를 멈췄던 40분은 판매자에게 실제로 있었던 일이에요.", "The 40 minutes of frozen writes really happened to the seller.")]


func _form(intro: Dictionary) -> void:
	forms_def[id] = {"title": title, "intro": intro, "slots": [], "submit": t("공동 문서에 올리기", "Post to the shared doc")}


func _slot(key: String, ko: String, en: String, options: Array, bad: String) -> void:
	var slot := {"id": key, "label": t(ko, en), "options": []}
	for option in options:
		slot.options.append({"id": option[0], "text": t(option[1], option[2])})
	forms_def[id].slots.append(slot)
	rejected[key] = bad


func begin() -> void:
	_build()
	Game.set_time(maxi(Game.minutes(), [540, 660, 840, 540, 690, 900, 540, 780][step - 1]))
	Game.add_issue(issue, title, "platform", Game.L("나", "me"), "progress")
	story.objectives_changed.emit()
	if step == 3 and not data().get("prepared", false):
		if not await _prepare_main():
			return
	if not once("_intro"):
		return
	match step:
		1:
			say("alex", t("ATLAS 전환 주간이에요. 금요일을 고르는 것부터 같이 해요. 미루는 것도 답이에요.", "It's ATLAS cutover week. Let's start by picking the Friday. Postponing counts as an answer too."))
			if not contract().is_empty() and (contract().get("extra_checks", []) as Array).size() > 0:
				say("mina", t("지난달 준비 검토에서 '전부 자동'이라고 적은 항목 %d개는 콘솔에서 따로 확인해야 해요." % (contract().extra_checks as Array).size(),
					"The %d items last month's review called 'all automatic' will need a separate check in the console." % (contract().extra_checks as Array).size()))
		2:
			say(peer, t("첫 판매자 차례예요. 쓰기 정지 → 이관 → 대조 → 경로 전환 순서예요.", "First seller. Freeze writes → move → reconcile → switch the route."),
				{"link": {"app": "docs", "label": t("전환 콘솔 열기", "Open the cutover console")}})
		3:
			say("raon", t("LEGACY-17로 결제 재시도가 두 달 늦게 들어왔어요. 2장 요청 키, 4장 대조, 10장 재생기를 같이 써야 해요.",
				"A payment retry came in two months late as LEGACY-17. We need the request key, the reconciliation and the Chapter 10 replay together."))
		4:
			say("alex", t("세 팀이 각자 다른 숫자를 말하고 있어요. 같은 시각으로 맞춘 기록 하나가 필요해요.", "Three teams are quoting three different numbers. We need one record taken at the same time."),
				{"link": {"app": "docs", "label": t("콘솔 열기", "Open the console")}})
		5:
			say("mina", t("서명한 중단 기준과 지금 숫자를 비교해 주세요. 계속, 축소, 되돌림 모두 정상 경로예요.", "Compare the numbers against the stop criteria we signed. Continue, scale back and roll back are all normal paths."))
		6:
			say("jiwoo", t("남은 판매자 확인, 제가 해 볼 수 있어요. 어디까지 맡기실지 정해 주세요.", "I can check the remaining sellers. Tell me how much you're handing me."))
		7:
			say("alex", t("오늘 밤 교대가 있어요. 당신 없이도 이어갈 수 있게 써 주세요.", "There's a handover tonight. Write it so they can carry on without you."))
		8:
			say("seojin", t("그래서, 끝난 건가요? 우리 판매자들에게 뭐라고 말하면 될까요?", "So, is it over? What should I tell our sellers?"))


func _prepare_main() -> bool:
	var files := {SOURCE: Workspace.content("c11/atlas.ts"), "tests/atlas.test.ts": Workspace.content("c11/atlas.test.ts")}
	var has_replay := await Workspace._git_in(Workspace.origin, ["cat-file", "-e", "main:src/mosaic/replay.ts"])
	if not is_current():
		return false
	if has_replay.code != 0:
		files["src/mosaic/replay.ts"] = Workspace.content("c11/replay_reference.ts")
	var existing := await Workspace._git_in(Workspace.origin, ["cat-file", "-e", "main:" + SOURCE])
	if not is_current():
		return false
	var ready: bool = existing.code == 0
	if not ready:
		ready = await Workspace.bot_commit("raon", "main", files, "feat(atlas): draft late legacy reconciliation")
	if not is_current():
		return false
	if not ready:
		say("raon", t("main 준비 실패. 저장 후 다시 열어 주세요.", "Could not prepare main. Save and reopen to retry."))
		return false
	data().prepared = true
	return true


func resume() -> void:
	_build()
	if step == 3 and not data().get("prepared", false):
		await begin()
		if not is_current():
			return
	super.resume()


func hidden_tests() -> Dictionary:
	return load_tests(id) if step == 3 else {}


func on_event(kind: String, d: Dictionary) -> void:
	if step != 3 or kind != "pr_merged" or int(d.get("pr", 0)) != int(data().get("pr", -1)):
		return
	state()["atlas"] = pr().head
	say("raon", t("늦게 온 재시도가 한 건으로 합쳐지고 환불이 유지됐어요. 실제 재생에서도 같아요.", "The late retry folds into one event and the refund holds. Same in the live replay."))
	finish()


# --- console --------------------------------------------------------------------------------------

## What the console can show for each metric: "0", a problem value, or "?" until checked by hand.
func metric(key: String) -> String:
	var checked: Array = data().get("checked", [])
	if not automatic(key) and not key in checked:
		return "?"
	for m in METRICS:
		if m[0] == key:
			return m[3] if breach(key) else "0"
	return "?"


func any_breach() -> bool:
	for m in METRICS:
		if metric(m[0]) not in ["0", "?"]:
			return true
	return false


func unknown() -> bool:
	for m in METRICS:
		if metric(m[0]) == "?":
			return true
	return false


func operate(action: String) -> bool:
	if not is_current():
		return false
	var ok := false
	match step:
		2:
			ok = _first_seller(action)
		4:
			ok = _align(action)
		5:
			ok = _decide(action)
	story.objectives_changed.emit()
	Game.save_soon()
	return ok


func _first_seller(action: String) -> bool:
	if is_done("cutover"):
		return false
	var run: Dictionary = data().get("run", {"steps": [], "samples": 0})
	var order := ["freeze", "move", "verify", "open"]
	var next: String = order[run.steps.size()] if run.steps.size() < order.size() else ""
	if action == "sample" and next == "verify" and not automatic("ledger_evidence"):
		run.samples += 1
		Game.advance(20)
		data().feedback = t("표본 대조 %d/3 · 차액 0" % run.samples, "Sample %d/3 matched · difference 0" % run.samples)
		data().run = run
		return true
	if action != next:
		data().feedback = t("순서: 쓰기 정지 → M17 이관 → 대조 → 경로 전환", "Order: freeze writes → move M17 → reconcile → switch the route")
		data().run = run
		return false
	if action == "verify" and not automatic("ledger_evidence") and run.samples < 3:
		data().feedback = t("원장 대조가 자동이 아니에요. 표본 세 개를 먼저 맞춰 보세요.", "Ledger reconciliation isn't automatic. Match three samples first.")
		data().run = run
		return false
	run.steps.append(action)
	Game.advance(10)
	data().erase("feedback")
	if action == "move" and automatic("ledger_evidence"):
		data().feedback = t("원장 대조 자동 완료 · 차액 0 (지난달 준비한 도구)", "Ledger reconciled automatically · difference 0 (the tool you prepared last month)")
	data().run = run
	if action == "open":
		state()["first"] = {"seller": "M17", "auto": automatic("ledger_evidence"), "samples": run.samples}
		complete("cutover")
		say("seojin", t("M17 사장님이 새 화면에서 주문을 봤대요. 40분 동안 주문이 멈춰 있었던 건 알고 계세요.", "M17's owner can see orders on the new screen. They did notice orders were frozen for 40 minutes."))
		finish()
	return true


func _align(action: String) -> bool:
	if action != "align" or data().get("aligned", false):
		return false
	data().aligned = true
	Game.advance(10)
	complete("align")
	return true


func _decide(action: String) -> bool:
	if is_done("decide"):
		return false
	if action.begins_with("check_"):
		var key := action.substr(6)
		var checked: Array = data().get("checked", [])
		if automatic(key) or key in checked:
			return false
		checked.append(key)
		data().checked = checked
		var minutes := 20 + (20 if key in (contract().get("extra_checks", []) as Array) else 0)
		Game.advance(minutes)
		data().erase("feedback")
		return true
	if not action in ["complete", "phased", "restored"]:
		return false
	if unknown():
		data().feedback = t("확인 안 된 기준이 있어요. 숫자를 모르고는 결정할 수 없어요.", "Some criteria aren't checked yet. You can't decide without the numbers.")
		return false
	if action == "complete" and any_breach():
		data().feedback = t("Mina: 중단 기준을 넘었어요. 계속하면 서명한 기준이 의미가 없어져요.", "Mina: We're past a stop criterion. Continuing would make the criteria we signed meaningless.")
		return false
	state()["outcome"] = action
	state()["breach"] = any_breach()
	Story.evidence.raise("atlas_outcome", action, id)
	complete("decide")
	match action:
		"complete":
			say("mina", t("기준 안이에요. 나머지 판매자도 옮겨요.", "Within the criteria. Moving the remaining sellers."))
		"phased":
			say("mina", t("M17만 새 시스템에 두고 나머지는 다음 창에서요. 기준을 지켰어요.", "M17 stays on the new system; the rest go in the next window. We kept to the criteria."))
		"restored":
			say("mina", t("기존 경로로 돌아왔어요. 대조 끝났고 잃은 주문 없어요. 이것도 성공이에요.", "Back on the old route. Reconciled, no orders lost. That's a success too."))
	finish()
	return true


# --- forms ----------------------------------------------------------------------------------------

func judge_form(_form_id: String, picks: Dictionary) -> Array:
	var notes: Array = []
	if step == 4 and not data().get("aligned", false):
		return [t("콘솔에서 세 창을 먼저 같은 시각으로 맞추세요.", "Align the three windows in the console first.")]
	for slot in forms_def[id].slots:
		var picked: Array = FormRules.picked(picks, slot.id)
		if picked.is_empty():
			notes.append(t(slot.label.ko + "을 골라 주세요.", "Pick " + slot.label.en + "."))
			continue
		if picked == [rejected.get(slot.id, "")]:
			notes.append(t(slot.label.ko + " · " + hints[0].ko, slot.label.en + " · " + hints[0].en))
	if not notes.is_empty():
		return notes
	match step:
		6:
			var scope: String = FormRules.picked(picks, "scope")[0]
			if not scope in SCOPES.get(rejected["grade"], ["pair"]):
				notes.append(t("Mina: 지우가 아직 그 범위를 혼자 해 본 적이 없어요.", "Mina: Jiwoo hasn't done that much alone yet.") if scope != "pair"
					else t("Mina: 지우는 이미 혼자 할 수 있어요. 같이 하면 당신 시간만 써요.", "Mina: Jiwoo can already do this alone. Doing it together only spends your time."))
		7, 8:
			var key := "state" if step == 7 else "declare"
			if FormRules.picked(picks, key) != [outcome()]:
				notes.append(t("%s: 콘솔의 결정과 다르게 적혀 있어요." % Game.npc_name(peer), "%s: That doesn't match the decision in the console." % Game.npc_name(peer)))
	return notes


func on_form_accepted(_form_id: String, picks: Dictionary) -> void:
	var chosen := {}
	for slot in forms_def[id].slots:
		chosen[slot.id] = FormRules.picked(picks, slot.id)[0]
	var first_try := int(data().get("form_tries_" + id, 0)) <= 1
	match step:
		1:
			state()["window"] = chosen.window
			if chosen.window == "later":
				say("alex", t("한 달 미뤘어요. 정산 두 번을 더 보고 다시 금요일을 잡았어요.", "Postponed a month. Two more settlements, then a new Friday."))
				Game.advance(30)
			else:
				say("alex", t("다음 주 금요일 오전, 정산 다음 날로 잡았어요.", "Next Friday morning, the day after settlement."))
		4:
			state()["status"] = chosen
			Game.relate("alex", {"work": 2})
			say("seojin", t("판매자 화면에 같은 숫자가 보여요. 처음으로 다들 같은 이야기를 하네요.", "The sellers see the same numbers. For the first time everyone's saying the same thing."))
		6:
			state()["delegate"] = chosen.scope
			if chosen.scope != "pair":
				Story.evidence.raise("mentoring_evidence", "independent", id)
			Story.evidence.raise("shared_ownership", "verified", id)
			say("jiwoo", t("확인 끝났어요. 방법 문서대로 했고, 한 곳은 숫자가 달라서 Raon에게 넘겼어요.", "Done. I followed the written method, and one seller didn't match so I passed it to Raon.")
				if chosen.scope != "pair" else t("같이 보니까 다음엔 혼자 할 수 있을 것 같아요.", "Doing it together, I think I can do it alone next time."))
		7:
			state()["handoff"] = chosen
			Story.evidence.raise("handoff_quality", "rehearsed" if first_try else "documented", id)
			say(peer, t("인계받았습니다. 멈출 기준과 연락 순서가 있어서 전화 안 드려도 되겠어요.", "Handover received. With the stop criteria and the contact order, I won't need to call you."))
		8:
			state()["declared"] = chosen.declare
			say("seojin", t("영향 받은 주문 목록까지 있으니 판매자들에게 그대로 전할게요. 고마워요.", "With the list of affected orders too, I'll pass it straight to the sellers. Thank you."))
			say("alex", t("수고했어요. 오늘은 여기까지. 서비스 그래프는 퇴근 후에도 움직일 거예요.", "Good work. That's it for today. The service graph will keep moving after you leave."))
	complete("publish")
	finish()

