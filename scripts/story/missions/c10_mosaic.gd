extends "res://scripts/story/mission.gd"
## Mosaic Market. Keep transcripts and drill state in the mission, the agreed contract in flags.

const TITLES := [
	["같은 계약의 양쪽", "Two sides of one contract"],
	["원인가 센트인가", "Won or cents?"],
	["어제 환불된 오늘 주문", "Today's order, refunded yesterday"],
	["소유하지 않는 데이터", "Data we don't own"],
	["중간에 멈추는 연습", "Stopping halfway"],
	["누구의 새벽인가", "Whose early morning?"],
	["계약서보다 작은 약속", "A smaller promise"],
	["이름을 함께 적는다", "Signing together"],
]
const MODULES := {2: "money", 3: "replay", 4: "exchange"}
const GRADES := {"idempotency_evidence": "concurrent", "log_contract": "verified", "ledger_evidence": "reconciled"}
const RISKS := {
	"idempotency_evidence": ["중복 재생", "Duplicate replay", "raon", "첫 판매자 전 · 중복 0건", "Before seller one · zero duplicates"],
	"log_contract": ["보관 만료", "Retention", "nakyung", "교환 전 · 만료 자료 0건", "Before exchange · zero expired rows"],
	"ledger_evidence": ["원장 차이", "Ledger drift", "mina", "정산 전 · 차액 0", "Before settlement · zero difference"],
}
var step: int
var source := ""
var peer := ""
var bright := false
var role := ""
var rejected := {}


func _init(number: int) -> void:
	step = number
	id = "c10_0%d" % step
	chapter = 10
	day = 28 if step <= 3 else (29 if step <= 6 else 30)
	issue = "MOS-10%d" % step
	title = t(TITLES[step-1][0], TITLES[step-1][1])
	if MODULES.has(step):
		source = "src/mosaic/%s.ts" % MODULES[step]
		_obj("sync", "pork", "main으로 전환 후 pull", "Switch to main and pull")
		_obj("branch", "pork", "작업 브랜치 만들기", "Create a working branch")
		_obj("tests", "ide", source + " 수정 후 npm test", "Edit " + source + " and run npm test", source)
		_obj("pr", "codehub", "커밋·push 후 PR 열기", "Commit, push and open a PR")
		_obj("ci", "codehub", "공동 계약 CI 확인", "Check the contract CI")
		_obj("merged", "codehub", "파트너 검토와 병합", "Partner review and merge")
	if step == 3:
		_obj("timeline", "docs", "Docs 재생 콘솔에서 두 시각 대조", "Compare clocks in the Docs replay console")
	if step == 5:
		_obj("drill", "docs", "Docs 모의 콘솔에서 부분 이관과 원복", "Run a partial transfer and rollback in Docs")
	if step == 7:
		_obj("dm", "chat", "옛 동료에게 예외 절차 묻기", "Ask a former colleague about the exception")
	if step not in [2, 3, 4]:
		_obj("publish", "docs", title.ko + " · Docs 제출", title.en + " · Submit in Docs")


func _obj(key: String, app: String, ko: String, en: String, target := "") -> void:
	var obj := {"id": key, "app": app, "text": t(ko, en)}
	if target != "":
		obj.target = target
	objectives.append(obj)


func _build() -> void:
	# Employer can change at the very end of chapter 9, after mission construction.
	bright = Game.employer_name() == "Brightloop"
	peer = "sophie" if bright else "raon"
	default_reviewer = "mina" if bright else "raon"
	role = Story.evidence.grade("career_focus")
	if step == 7:
		objectives[0].target = "dm:" + peer
	forms_def.clear()
	rejected.clear()
	match step:
		1:
			_contract()
		2:
			hints = [t("USD에서 0.1 + 0.2는 정확히 0.3이 아니에요. 문자열을 먼저 나눠 센트로 더하세요.", "0.1 + 0.2 drifts. Split each string before adding cents."),
				t("부호를 떼고 소수부를 padEnd(2, '0')로 채운 뒤 다시 부호를 붙여요. 원과 엔은 그대로예요.", "Strip the sign, pad the fraction with padEnd(2, '0'), then restore the sign. Won and yen need no scaling.")]
		3:
			hints = [t("3장처럼 Date.parse로 UTC를 비교해요. receivedAt 최댓값은 중복 제거 전에 구하세요.", "Use Date.parse as in Chapter 3. Take the maximum receivedAt before deduplication."),
				t("빈 입력은 pending, count 0, lastReceived 0. 고유 이벤트 수를 세고 paid → refunded만 허용해요.", "Empty means pending, count 0, lastReceived 0. Count unique events. Refund only after payment and never reopen.")]
		4:
			hints = [t("지원 7일, 정산 30일. 경계에서 null을 반환하고 목적별 새 객체를 만드세요.", "Support lasts 7 days, settlement 30. Return null at expiry and construct a fresh object for each purpose.")]
		5:
			_form(t("원복 훈련 · 정산 송금 뒤에는 자동 원복 불가", "Rollback drill · bank payout cannot be reversed automatically"))
			_slot("gate", "돌이킬 수 없는 경계", "Irreversible boundary", [
				["after", "송금 후 대조", "Compare after payout"],
				["before", "송금 전 차액 0과 양사 승인", "Zero difference and both approvals before payout"]], "after")
			hints = [t("한 곳만 옮기고 쓰기를 멈추세요. 원본의 다른 판매자는 건드리지 말고 새 환불만 반영한 뒤 대조하세요.", "Move one seller, freeze writes, apply only the new refund to the source, then reconcile. Leave other sellers intact.")]
		6:
			_shifts()
		7:
			_manual()
		8:
			_readiness()


func _form(intro: Dictionary) -> void:
	forms_def[id] = {"title": title, "intro": intro, "slots": [], "submit": t("양사 검토 요청", "Request joint review")}


func _slot(key: String, ko: String, en: String, options: Array, bad: String) -> void:
	var slot := {"id": key, "label": t(ko, en), "options": []}
	for option in options:
		slot.options.append({"id": option[0], "text": t(option[1], option[2])})
	forms_def[id].slots.append(slot)
	rejected[key] = bad


func _contract() -> void:
	if bright:
		_form(t("Brightloop · 수신 플랫폼 담당. NEXORA 협의록에서 기존 판매자의 별칭, 정산 기준, 고객 확인 방법을 찾아 반영하세요.",
			"Brightloop · receiving platform. NEXORA minutes require legacy aliases, ledger agreement and visible progress for sellers."))
		_slot("key", "기존 주문", "Old orders", [["new", "새 ID만", "New IDs only"], ["alias", "LEGACY-17 별칭 유지", "Retain LEGACY-17 alias"]], "new")
		_slot("check", "정산", "Settlement", [["zero", "원장 차액 0", "Zero ledger difference"], ["count", "건수만 비교", "Counts only"]], "count")
		_slot("scope", "고객 확인", "Seller confirmation", [["internal", "운영팀만 조회", "Ops only"], ["visible", "판매자별 진행 표시", "Show each seller their progress"]], "internal")
	else:
		_form(t("NEXORA · 기존 기록과 고객 안내 담당. Brightloop 협의록은 통화 단위, 중복 방지, 목적별 최소 항목을 요구합니다.",
			"NEXORA · existing records and seller guidance. Brightloop minutes require currency units, duplicate protection and minimal fields by purpose."))
		_slot("key", "금액", "Amount", [["decimal", "소수만 전달", "Bare decimal"], ["minor", "통화와 최소 단위", "Currency and minor units"]], "decimal")
		_slot("check", "재전송", "Retries", [["event", "eventId로 구분", "Deduplicate by eventId"], ["arrival", "도착마다 반영", "Apply every arrival"]], "arrival")
		_slot("scope", "지원 자료", "Support data", [["all", "원본 전체", "Entire row"], ["minimal", "주문 ID와 상태", "Order ID and status"]], "all")
	hints = [forms_def[id].intro]


func _shifts() -> void:
	_form(t("서울 UTC+9 · 판매자 UTC−7. 서울 09시는 판매자 전날 17시입니다. 양측 인계와 휴식 시간을 확보하세요.",
		"Seoul UTC+9 · seller UTC−7. Seoul 09:00 is 17:00 the previous day for the seller. Cover both desks and protect rest."))
	_slot("window", "작업창과 당번", "Window and coverage", [
		["limited", "09–10시 · Mina와 Raon, 한 곳만", "09–10 Seoul · Mina and Raon, one seller"],
		["solo", "새벽 3시부터 혼자 밤샘", "Work alone from 03:00 through the next day"],
		["paid", "01–03시 · 유급 교대, Raon → Mina", "01–03 Seoul · paid rotation, Raon to Mina"],
		["split", "이틀간 09시 · 판매자별 Mina → Raon", "09 Seoul on two days · seller batches, Mina to Raon"]], "solo")
	_slot("handoff", "교대 기록", "Handoff", [["verbal", "말로만 전달", "Verbal only"], ["log", "진행률과 중단 시각을 공동 기록", "Share progress and stop time"]], "verbal")
	hints = [t("제한 전환, 유급 교대, 고객별 분할 모두 가능해요. 교대 기록도 남기세요.", "A limited window, paid shifts and seller batches all work. Leave a handoff record.")]


func _manual() -> void:
	_form(t("공동 운영 설명서 · 옛 주문이 늦게 온 경우", "Shared runbook · a late legacy order"))
	_slot("lookup", "주문 찾기", "Locate the order", [["latest", "최신 ID만 조회", "Look up only the newest ID"], ["alias", "LEGACY-17로 원주문 확인", "Resolve LEGACY-17 to the original"]], "latest")
	_slot("authority", "재개 권한", "Authority to resume", [["both", "양사 승인 후 재개", "Resume with both approvals"], ["friend", "개인 메시지로 재개", "Resume on a DM"]], "friend")
	hints = [t("개인 채팅에서 별칭을 확인하고 재개 권한은 공식 절차로 남겨요.", "Confirm the alias in chat and document the formal approval path.")]


func _readiness() -> void:
	_form(t("준비 검토 · 근거가 약한 항목은 확인 필요로 남습니다. 서명은 전환 승인이 아닙니다.",
		"Readiness review · weak evidence stays marked for verification. Signing does not authorize cutover."))
	for key in RISKS:
		var r: Array = RISKS[key]
		var label: Dictionary = Story.evidence.label(key)
		var owner := Game.npc_name(r[2])
		_slot(key, r[0] + " · " + label.ko, r[1] + " · " + label.en, [
			["later", "전환 뒤 팀에서 확인", "Team to check after cutover"],
			[r[2], owner + " · " + r[3], owner + " · " + r[4]]], "later")
	if role == "lead":
		_slot("focus", "리드 · 판매자 대응", "Lead · seller contact", [
			["desk", "교대 담당이 진행률과 정산 표본을 공유", "Have each shift share progress and a settlement sample"],
			["solo", "내 개인 연락처로만 문의", "Route all questions to my personal number"]], "solo")
	else:
		_slot("focus", "기술 담당 · 판매자 확인", "Specialist · seller verification", [
			["total", "전체 합계만 게시", "Publish only the combined total"],
			["sample", "판매자별 진행률과 정산 표본 조회 제공", "Expose progress and a settlement sample per seller"]], "total")
	_slot("tools", "보완 범위", "Additional coverage", [
		["ledger", "원장 비교 도구", "Ledger comparison"],
		["all", "원장·재생·삭제 검사 도구 모두 준비 (+45분)", "Prepare ledger, replay and expiry checks (+45 min)"],
		["manual", "수동 점검표", "Manual checklist"]], "")
	_slot("claim", "보고", "Report", [["qualified", "근거가 있는 범위만 확인", "Confirm only supported checks"], ["green", "전부 자동 확인 완료", "Declare all checks automatic"]], "")
	hints = [t("위험마다 담당자, 기준, 시점이 필요해요. 확인되지 않은 항목을 완료로 보고하면 재검토가 남아요.", "Give each risk an owner, threshold and time. Unsupported claims require another review.")]


func begin() -> void:
	_build()
	Game.set_time(maxi(Game.minutes(), [540, 615, 810, 540, 765, 930, 540, 810][step-1]))
	Game.add_issue(issue, title, "platform", Game.L("나", "me"), "progress")
	story.objectives_changed.emit()
	if MODULES.has(step) and not data().get("prepared", false):
		var module: String = MODULES[step]
		var files := {}
		files[source] = Workspace.content("c10/" + module + ".ts")
		files["tests/" + module + ".test.ts"] = Workspace.content("c10/" + module + ".test.ts")
		# A save can land between the bot push and the prepared flag.
		var existing := await Workspace._git_in(Workspace.origin, ["cat-file", "-e", "main:" + source])
		if not is_current():
			return
		var ready: bool = existing.code == 0
		if not ready:
			ready = await Workspace.bot_commit(default_reviewer, "main", files, "feat(mosaic): draft " + module + " contract")
		if not is_current():
			return
		if not ready:
			say(default_reviewer, t("main 준비 실패. 저장 후 다시 열어 주세요.", "Could not prepare main. Save and reopen to retry."))
			return
		data().prepared = true
	if not once("_intro"):
		return
	match step:
		1:
			say("seojin", t("판매자 대표로 왔어요. 어디까지 된 건지 우리가 볼 수 있게 해 주세요. 정산 표본과 문의 창구도 필요해요.", "I'm representing the sellers. Please let us see how far you've got. We need a settlement sample and a contact too."))
			say(default_reviewer, forms_def[id].intro)
		2:
			if Story.status("c04_04") == "done":
				say("mina", t("환불 반올림 기록을 다시 봤어요. 음수도 최소 단위로 합산해야 해요.", "I checked the refund rounding record. Even negative lines need minor units."))
			say(default_reviewer, t("Money에 통화와 정수 금액을 넣어 주세요. 0.1 + 0.2도 확인해요.", "Give Money a currency and integer amount. Check 0.1 + 0.2 too."))
		3:
			say(default_reviewer, t("재생기는 결제 전 환불을 무시해야 해요. 병합 뒤 Docs에서 수신 순서와 사건 순서를 비교해요.", "Ignore refunds before payment. After merge, compare receipt and event order in Docs."))
		4:
			if Story.evidence.grade("log_contract") == "verified":
				say("nakyung", t("8장 조사 때처럼 추적에는 원본이 필요 없어요. 이메일과 메모는 빼세요.", "As in the Chapter 8 investigation, tracing needs no raw records. Omit email and notes."))
			say("nakyung", hints[0])
		5:
			say("mina", hints[0])
		6:
			say("raon", forms_def[id].intro)
		7:
			# External partners have no teammate trust row. Their history is the shared pilot.
			if int(Game.state.rel.get(peer, {}).get("close", 0)) >= 30 or (peer == "raon" and Game.state.flags.has("c06_pilot_window")):
				say(peer, t("예전에 같이 보던 그 별칭 기억나요? LEGACY-17이에요.", "Remember the alias we checked together? LEGACY-17."))
			choice(peer, t("늦게 온 옛 주문 하나가 있어요. 어디부터 볼까요?", "An old order just arrived late. Where should we start?"), "mosaic_exception", [
				["lookup", t("원주문을 어떻게 찾죠?", "How do we find the original?")],
				["skip", t("우리끼리 재개해도 될까요?", "Can the two of us resume?")]])
		8:
			say("mina", t("리드로서 담당과 인계 시점을 확인해 주세요.", "As lead, verify owners and handoff times.") if role == "lead" else t("기술 담당으로서 자동 판정 범위를 확인해 주세요.", "As specialist, verify the scope of automatic checks."))
			say("raon", hints[0])


func resume() -> void:
	_build()
	if MODULES.has(step) and not data().get("prepared", false):
		await begin()
		if not is_current():
			return
	super.resume()


func hidden_tests() -> Dictionary:
	return load_tests(id) if MODULES.has(step) else {}


func on_event(kind: String, d: Dictionary) -> void:
	if step == 7 and kind == "choice" and d.get("key") == "mosaic_exception" and not is_done("dm"):
		if d.get("option") == "skip":
			say(peer, t("개인 대화로 재개할 수는 없어요.", "A private conversation can't authorize a restart."))
		say(peer, t("LEGACY-17로 원주문을 찾고 양사 승인 뒤에 재개해요. 다음 당번도 보게 Docs에 적어 주세요.",
			"Resolve LEGACY-17 to the original, then get both approvals to resume. Put that in Docs for the next shift."))
		complete("dm")
	if kind != "pr_merged" or not MODULES.has(step) or int(d.get("pr", 0)) != int(data().get("pr", -1)):
		return
	var contract: Dictionary = Game.state.flags.c10_mosaic
	contract[MODULES[step]] = pr().head
	if step == 3:
		Story.evidence.raise("idempotency_evidence", "sequential", id)
		story.objectives_changed.emit()
		return
	if step == 4:
		Story.evidence.raise("log_contract", "minimal", id)
		contract.expiry_days = {"support": 7, "settlement": 30}
		say("nakyung", t("모의 삭제 확인. 7일과 30일 경계에서 남은 행이 없어요.", "Deletion verified. No rows survived the 7 and 30 day boundaries."))
	finish()


func judge_form(_form_id: String, picks: Dictionary) -> Array:
	var notes := []
	if step == 5 and not is_done("drill"):
		notes.append(t("콘솔에서 원복과 대조를 마치세요.", "Complete rollback and reconciliation first."))
	if step == 7 and not is_done("dm"):
		notes.append(t("개인 채팅에서 예외를 확인하세요.", "Ask about the exception in chat first."))
	for slot in forms_def[id].slots:
		if FormRules.picked(picks, slot.id) == [rejected[slot.id]]:
			notes.append(t(slot.label.ko + " · " + hints[0].ko, slot.label.en + " · " + hints[0].en))
	return notes


func on_form_accepted(_form_id: String, picks: Dictionary) -> void:
	var chosen := {}
	for slot in forms_def[id].slots:
		chosen[slot.id] = FormRules.picked(picks, slot.id)[0]
	if step == 1:
		Game.state.flags.c10_mosaic = {"employer": Game.employer_name(), "role": "receiver" if bright else "source",
			"focus": role, "acceptance": chosen, "seller_progress_required": true}
	var contract: Dictionary = Game.state.flags.c10_mosaic
	match step:
		5:
			contract.rollback = data().run.duplicate(true)
			contract.rollback.gate = chosen.gate
			Story.evidence.raise("ledger_evidence", "sampled", id)
		6:
			contract.shift = chosen
		7:
			contract.runbook = chosen
			contract.runbook.contact = peer
			Game.relate(peer, {"work": 2})
		8:
			_sign(contract, chosen)
	complete("publish")
	finish()


func _sign(contract: Dictionary, chosen: Dictionary) -> void:
	contract.tools = chosen.tools
	contract.claim = chosen.claim
	contract.seller_check = chosen.focus
	contract.risks = {}
	contract.extra_checks = []
	contract.signatures = {"NEXORA": "mina", "Brightloop": "raon"}
	if chosen.tools == "all":
		Game.advance(45)
	for key in RISKS:
		var grade: String = Story.evidence.grade(key)
		var covered: bool = chosen.tools == "all" or (chosen.tools == "ledger" and key == "ledger_evidence")
		var automatic: bool = covered and grade == GRADES[key]
		contract.risks[key] = {"owner": chosen[key], "criterion": RISKS[key][3], "criterion_en": RISKS[key][4],
			"grade": grade, "automatic": automatic, "needs_check": not automatic}
		if chosen.claim == "green" and not automatic:
			contract.extra_checks.append(key)
	for reviewer in ["mina", "raon"]:
		doc_comment(id, reviewer, t("공동 운영 문서 서명 · 미확인 항목은 전환 전에 다시 봅니다.", "Signed the shared runbook. Review outstanding items before cutover."))
	say("seojin", t("이제 우리 주문이 어디까지 왔는지 볼 수 있겠네요.", "Now we'll be able to see how far our orders have come."))


func operate(action: String) -> bool:
	if not is_current():
		return false
	if step == 3 and is_done("merged"):
		if action == "event":
			Game.state.flags.c10_mosaic.timeline = "refunded"
			complete("timeline")
			finish()
			return true
		data().feedback = t("도착 순서는 paid로 끝나지만 환불은 결제 10분 뒤 발생했어요.", "Arrival order ends paid, but the refund happened ten minutes after payment.")
		story.objectives_changed.emit()
		return false
	if step != 5 or is_done("drill"):
		return false
	var run: Dictionary = data().get("run", {"old": {"M17": 500, "M18": 800}, "new": {}, "frozen": false, "route": "old", "history": []})
	var ok := true
	match action:
		"copy":
			if run.new.is_empty():
				run.new.M17 = run.old.M17
				run.route = "new"
				run.new.M17 -= 120
			else:
				ok = false
		"freeze":
			if run.route == "new" and not run.frozen:
				run.frozen = true
			else:
				ok = false
		"delta":
			if run.frozen and run.old.M17 != run.new.M17:
				run.old.M17 -= 120
			else:
				ok = false
		"restore":
			if run.frozen and run.old.M17 == run.new.M17 and run.old.M18 == 800:
				run.route = "old"
			else:
				ok = false
		_:
			ok = false
	if ok:
		run.history.append(action)
		data().erase("feedback")
	else:
		data().feedback = t("중단. 한 판매자만 복사 → 쓰기 정지 → 새 환불 한 번 반영 → 대조 후 원복하세요.", "Stopped. Copy one seller, freeze writes, apply the new refund once, then reconcile and restore.")
	data().run = run
	if ok and action == "restore":
		complete("drill")
	else:
		story.objectives_changed.emit()
	Game.save_soon()
	return ok

