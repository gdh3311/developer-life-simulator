extends "res://scripts/story/mission.gd"
## C08 M01 — "The automation pilot." AICode writes three converters for the legacy order export
## (amount, phone, order time), one PR at a time. Each waits for your review comment, then Daniel
## merges it under the pilot rule (green CI + one human comment). The game records how many real
## seconds each review took (capped at 30 min): the number the green dashboard leaves out (M07).
## The third PR reads Korean time as UTC, and its own tests assume the same: both are green.

const PRS := [
	{"key": "amount", "branch": "ai/legacy-amount", "file": "src/legacy/amount.ts", "src": "c08/amount.ts",
		"test": "tests/legacy_amount.test.ts", "test_src": "c08/amount.test.ts", "title": "feat(legacy): parse export amounts"},
	{"key": "phone", "branch": "ai/legacy-phone", "file": "src/legacy/phone.ts", "src": "c08/phone.ts",
		"test": "tests/legacy_phone.test.ts", "test_src": "c08/phone.test.ts", "title": "feat(legacy): normalize phone numbers"},
	{"key": "order_time", "branch": "ai/legacy-order-time", "file": "src/legacy/order_time.ts", "src": "c08/order_time_ai.ts",
		"test": "tests/legacy_order_time.test.ts", "test_src": "c08/order_time.test.ts", "title": "feat(legacy): order times to ISO"},
]
const MAX_REVIEW_SECONDS := 30 * 60
const BODIES := {
	"amount": {"ko": "레거시 금액 문자열을 정수 원으로 바꿉니다. 테스트 2개 포함. (작성 2분)", "en": "Converts legacy amount strings to integer won. Includes 2 tests. (Written in 2 min)"},
	"phone": {"ko": "전화번호를 +82 형식으로 정규화합니다. 테스트 2개 포함. (작성 2분)", "en": "Normalizes phone numbers to +82 format. Includes 2 tests. (Written in 2 min)"},
	"order_time": {"ko": "레거시 주문 시각을 ISO 문자열로 바꿉니다. 테스트 2개 포함. (작성 3분)", "en": "Converts legacy order times to ISO strings. Includes 2 tests. (Written in 3 min)"},
}


func _init() -> void:
	id = "c08_01"
	chapter = 8
	day = 22
	issue = "NXR-081"
	title = t("자동화 시범 팀", "The automation pilot")
	objectives = [
		{"id": "amount", "app": "codehub", "text": t("AICode의 금액 변환 PR 검토", "Review AICode's amount converter PR")},
		{"id": "phone", "app": "codehub", "text": t("AICode의 전화번호 변환 PR 검토", "Review AICode's phone converter PR")},
		{"id": "order_time", "app": "codehub", "text": t("AICode의 주문 시각 변환 PR 검토", "Review AICode's order-time converter PR")},
	]
	hints = [
		t("Wiki '레거시 내보내기 형식'이 기준이에요. AI가 쓴 테스트가 아니라 문서의 예시와 맞는지 보세요.", "The Wiki 'Legacy export format' is the reference. Check against its examples, not the tests the AI wrote."),
		t("검토 의견은 CodeHub에서 줄을 고르고 '문제 있음' 또는 'LGTM'으로 남겨요.", "Leave your review in CodeHub: pick lines and mark 'concern' or 'LGTM'."),
	]


func pilot() -> Dictionary:
	if not Game.state["flags"].has("c08_pilot"):
		Game.state["flags"]["c08_pilot"] = {"written": {"amount": 2, "phone": 2, "order_time": 3}, "review": {}, "caught": false, "index": 0}
	return Game.state["flags"]["c08_pilot"]


func begin() -> void:
	Game.set_time(maxi(Game.minutes(), 9 * 60 + 20))
	Game.add_issue(issue, title, "pilot", Game.L("나", "me"), "progress")
	pilot()
	if once("_intro"):
		say("alex", t("경영진이 AI 자동화 시범 팀을 꾸렸어요. 우리 팀이 첫 번째고, 레거시 주문 이관용 변환기 세 개를 AICode가 써요. 대시보드에는 'PR 작성 3분'이 초록색으로 뜰 거예요.",
			"Leadership set up an AI automation pilot. We're first: AICode writes three converters for the legacy order migration. The dashboard will show 'PR written in 3 min' in green."))
		await wait(1.0)
		if not is_current():
			return
		say("daniel", t("시범 규칙은 CI가 초록이고 사람 의견이 하나 있으면 병합이에요. 대시보드엔 작성 시간만 잡히니까, 검토에 걸린 시간은 우리가 따로 재 둘게요.",
			"Pilot rule: green CI plus one human comment, then merge. The dashboard only counts writing time, so we'll measure review time ourselves."))
	_open_next()


func _open_next() -> void:
	var p := pilot()
	var i := int(p["index"])
	if i >= PRS.size():
		_wrap_up()
		return
	var spec: Dictionary = PRS[i]
	if int(data().get("pr_" + spec["key"], 0)) > 0:
		return
	data()["pr_" + spec["key"]] = -1
	await Workspace.bot_commit("ai", spec["branch"], {spec["file"]: Workspace.content(spec["src"]), spec["test"]: Workspace.content(spec["test_src"])}, spec["title"])
	if not is_current():
		return
	var pr: Dictionary = await CodeHub.npc_pr("ai", spec["branch"], spec["title"], BODIES[spec["key"]], id, "daniel")
	if not is_current():
		return
	data()["pr_" + spec["key"]] = int(pr.get("id", 0))
	data()["opened_" + spec["key"]] = int(Time.get_unix_time_from_system())


func review(_p: Dictionary) -> void:
	pass


func on_event(kind: String, d: Dictionary) -> void:
	if kind != "player_review":
		return
	var i := int(pilot()["index"])
	if i >= PRS.size():
		return
	var spec: Dictionary = PRS[i]
	if int(d.get("pr", 0)) != int(data().get("pr_" + spec["key"], 0)):
		return
	# Real seconds you spent before answering (capped: a save left open overnight isn't review time).
	var now := int(Time.get_unix_time_from_system())
	pilot()["review"][spec["key"]] = clampi(now - int(data().get("opened_" + spec["key"], now)), 1, MAX_REVIEW_SECONDS)
	var concern := String(d.get("verdict", "")) == "concern"
	var on_time_line := (d.get("lines", []) as Array).any(func(l: Dictionary) -> bool: return String(l.get("text", "")).contains("Z`") or String(l.get("text", "")).contains("Date("))
	if spec["key"] == "order_time" and concern and on_time_line:
		pilot()["caught"] = true
	pilot()["index"] = i + 1
	complete(spec["key"])
	await _merge(int(d["pr"]), spec["key"], concern)
	if not is_current():
		return
	_open_next()


func _merge(pr_id: int, key: String, concern: bool) -> void:
	var pr := CodeHub.get_pr(pr_id)
	var deadline := Time.get_ticks_msec() + 60000
	while pr["ci"]["state"] not in ["pass", "fail"] and Time.get_ticks_msec() < deadline:
		await wait(0.3)
	if key == "order_time" and pilot()["caught"]:
		CodeHub.comment(pr_id, "daniel", t("맞는 지적 같아요. 그런데 AI 테스트도 같은 가정을 해서 CI는 초록이에요. 시범 규칙상 병합은 되고요. 이 규칙이 문제라는 걸 다음 업무에서 보여 주죠.",
			"Looks like a fair catch. But the AI's tests make the same assumption, so CI is green, and the pilot rule merges it. Let's show why that rule is the problem in the next task."))
	elif concern:
		CodeHub.comment(pr_id, "daniel", t("의견 남겨 줘서 고마워요. CI가 초록이라 시범 규칙대로 병합할게요.", "Thanks for the note. CI is green, so it merges under the pilot rule."))
	CodeHub.review(pr_id, "daniel", "approved", t("시범 규칙: CI 통과 + 사람 의견 1건.", "Pilot rule: CI green + one human comment."))
	pr["flags"]["hold_merge"] = false
	await CodeHub.merge(pr_id, "daniel")


func _wrap_up() -> void:
	if not once("_wrapped"):
		return
	var p := pilot()
	var written := 0
	var reviewed := 0
	for k in p["written"]:
		written += int(p["written"][k])
		reviewed += int(p["review"].get(k, 0))
	say("alex", t("대시보드 나왔어요: PR 3개, 작성 합계 %d분, CI 통과율 100%%. 전부 초록이네요." % written,
		"The dashboard is up: 3 PRs, %d min writing in total, 100%% CI pass rate. All green." % written))
	var spent := Game.L("%d분 %d초", "%d min %d s") % [reviewed / 60, reviewed % 60]
	say("daniel", t("당신이 세 PR을 읽는 데 실제로 %s 걸렸어요. 대시보드엔 안 나오는 숫자예요. 적어 두세요." % spent,
		"Reading the three PRs actually took you %s. That number isn't on the dashboard. Write it down." % spent))
	finish()
