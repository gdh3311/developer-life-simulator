extends "res://scripts/story/mission.gd"
## C08 M08 — "The tools we keep." After the pilot, the team writes the AI tool policy by area:
## converters and repetitive code, tests the AI writes, and seller data / cache keys. Allowing AI
## tests to merge on their own (M02: code and tests shared one wrong assumption) or AI changes to
## tenancy code without review (M03–M06) is sent back; so is stopping everything. Records the policy
## in flags.c08_tools. Chapter 8's last task.


func _init() -> void:
	id = "c08_08"
	chapter = 8
	day = 24
	issue = "NXR-088"
	title = t("계속 쓸 도구", "The tools we keep")
	objectives = [
		{"id": "policy", "app": "docs", "text": t("Docs에서 영역별 AI 도구 정책 정하기", "Set the AI tool policy for each area in Docs")},
	]
	hints = [
		t("22일 차부터 있었던 일을 떠올려 보세요. AI 코드와 AI 테스트가 같은 가정을 했던 곳, 판매자 데이터가 섞였던 곳.", "Think back to day 22 onward: where the AI's code and tests shared an assumption, and where seller data got mixed."),
	]
	var choices := func(allow: Dictionary, limit: Dictionary, stop: Dictionary) -> Array:
		return [{"id": "allow", "text": allow}, {"id": "limit", "text": limit}, {"id": "stop", "text": stop}]
	forms_def = {"tool_policy": {
		"title": t("AI 도구 사용 정책 (팀)", "AI tool policy (team)"),
		"intro": t("시범 결과를 보고 영역마다 정해요. '허용'은 시범 규칙 그대로(CI 초록 + 사람 의견 1건), '제한'은 조건을 붙여서, '중단'은 그 영역에서 쓰지 않습니다.",
			"Decide per area after the pilot. 'Allow' keeps the pilot rule (green CI + one human comment), 'limit' adds a condition, 'stop' means not using it there."),
		"submit": t("팀 정책으로 올리기", "Publish as team policy"),
		"slots": [
			{"id": "converters", "label": t("변환기·반복 코드", "Converters and repetitive code"), "options": choices.call(
				t("허용: 시범 규칙 그대로", "Allow: keep the pilot rule"),
				t("제한: 문서 기준 계약 테스트가 있을 때만", "Limit: only with a contract test from the docs"),
				t("중단", "Stop"))},
			{"id": "tests", "label": t("AI가 쓴 테스트", "Tests the AI writes"), "options": choices.call(
				t("허용: AI 테스트만으로 병합 가능", "Allow: AI tests alone can merge"),
				t("제한: 사람이 쓴 계약 테스트와 함께일 때만", "Limit: only alongside a human-written contract test"),
				t("중단", "Stop"))},
			{"id": "tenancy", "label": t("판매자 데이터·캐시 키", "Seller data and cache keys"), "options": choices.call(
				t("허용: 시범 규칙 그대로", "Allow: keep the pilot rule"),
				t("제한: 보안 검토(나경)와 재현 테스트가 있어야 병합", "Limit: merge only with a security review (Nakyung) and a repro test"),
				t("중단", "Stop"))},
		],
	}}


func begin() -> void:
	Game.set_time(maxi(Game.minutes(), 14 * 60))
	Game.add_issue(issue, title, "pilot", Game.L("나", "me"), "progress")
	if once("_intro"):
		say("daniel", t("보고서가 나갔으니 이제 우리 팀 규칙을 정해요. 다음 달부터 다른 팀도 이 문서를 보고 시작한대요.",
			"The report's out, so let's set our team's rules. Other teams start from this document next month."),
			{"link": {"app": "docs", "label": t("도구 정책 열기", "Open the tool policy")}})
		say("nakyung", t("판매자 데이터 쪽은 제가 같이 봐요. 이번 공지 사고 같은 건 한 번이면 충분해요.",
			"I'll look at the seller data area with you. One notice incident like this is enough."))


func judge_form(_form_id: String, picks: Dictionary) -> Array:
	var notes: Array = []
	var p := {}
	for slot in ["converters", "tests", "tenancy"]:
		p[slot] = String((FormRules.picked(picks, slot) + [""])[0])
	if p["tests"] == "allow":
		notes.append(t("Daniel: 22일 차에 AI 코드와 AI 테스트가 같은 UTC 가정을 하고 둘 다 초록이었어요. AI 테스트만으로는 병합하지 않아요.",
			"Daniel: On day 22 the AI's code and the AI's tests made the same UTC assumption and were both green. AI tests alone don't merge."))
	if p["tenancy"] == "allow":
		notes.append(t("나경: 판매자 데이터는 시범 규칙으로 부족해요. 공지 캐시도 CI 초록에 리뷰 의견까지 있었어요.",
			"Nakyung: The pilot rule isn't enough for seller data. The notice cache had green CI and a review comment too."))
	if p["converters"] == "stop" and p["tests"] == "stop" and p["tenancy"] == "stop":
		notes.append(t("Alex: 변환기 작성 시간은 실제로 줄었어요. 전부 멈추면 시범에서 배운 걸 버리는 거예요.",
			"Alex: The converters really did take less time. Stopping everything throws away what the pilot taught us."))
	return notes


func resume() -> void:
	if form_done("tool_policy"):
		finish()


func on_form_accepted(_form_id: String, picks: Dictionary) -> void:
	var policy := {}
	for slot in ["converters", "tests", "tenancy"]:
		policy[slot] = String(FormRules.picked(picks, slot)[0])
	Game.state["flags"]["c08_tools"] = policy
	complete("policy")
	doc_comment("tool_policy", "nakyung", t("판매자 데이터 항목에 제 이름 넣어 둘게요. 검토 요청은 '확실/아마/모름'으로 나눠서 주세요.",
		"I'll put my name on the seller data line. Send review requests split into sure / maybe / unknown."))
	Game.relate("nakyung", {"work": 3, "agree": 2})
	say("daniel", t("올렸어요. 다른 팀이 처음 물어볼 건 '왜 테스트는 제한이냐'일 거예요. 답은 22일 차 PR에 다 있죠.",
		"Published. The first question other teams will ask is 'why are tests limited?'. The answer is all in day 22's PRs."))
	Game.set_time(maxi(Game.minutes(), 17 * 60 + 30))
	var report: Dictionary = Game.state["flags"].get("c08_report", {})
	if report.get("grade", "") == "inflated":
		say("alex", t("경영진 대시보드는 여전히 초록이에요. 옆에 붙일 설명은 아직 없어요.",
			"The leadership dashboard is still green. There's nothing next to it yet to explain it."))
	else:
		say("alex", t("경영진 대시보드 초록 배지 옆에 링크가 하나 생겼어요. '이 숫자가 설명하지 않는 것'. 당신 보고서예요.",
			"There's a link next to the green badge on the leadership dashboard now: 'What this number doesn't explain'. It's your report."))
	finish()
