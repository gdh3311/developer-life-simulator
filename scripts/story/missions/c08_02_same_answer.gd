extends "res://scripts/story/mission.gd"
## C08 M02 — "Tests that give the same answer." The order-time converter and its tests both read the
## legacy time as UTC, so both are green while migrated night orders land on the previous day.
## Write an independent contract test from the Wiki policy. The judge runs your own tests (not the
## AI's) against the AI's code in a scratch copy: they must fail there and pass on your fix.
## Hidden CI checks the conversion and that a separate contract test exists.

const FILE := "src/legacy/order_time.ts"
const AI_TEST := "legacy_order_time.test.ts"


func _init() -> void:
	id = "c08_02"
	chapter = 8
	day = 22
	issue = "NXR-082"
	title = t("같은 대답을 하는 테스트", "Tests that give the same answer")
	objectives = [
		{"id": "sync", "text": t("main 최신화로 병합된 변환기 받기", "Update main to get the merged converters")},
		{"id": "contract", "text": t("정책 문서로 계약 테스트를 써서 AI 코드에서 실패하는지 확인", "Write a contract test from the policy and see it fail on the AI's code")},
		{"id": "fix", "text": t("변환기를 고치고 모든 테스트 통과", "Fix the converter and pass every test")},
		{"id": "pr", "text": t("수정 PR 만들기", "Open the fix PR")},
		{"id": "ci", "text": t("추가 CI 검증 통과", "Pass the additional CI checks")},
		{"id": "merged", "text": t("Daniel의 검토와 병합", "Daniel reviews and merges")},
	]
	hints = [
		t("Wiki '레거시 내보내기 형식'의 예시를 그대로 테스트로 옮겨 보세요. '2024-03-01 00:30'은 UTC로 언제인가요?", "Turn the Wiki 'Legacy export format' example into a test as is. What is '2024-03-01 00:30' in UTC?"),
		t("새 테스트 파일을 tests/ 아래에 따로 만드세요. AI가 쓴 legacy_order_time.test.ts는 판정에서 빠져요. 고친 뒤에는 그 파일의 틀린 가정도 바로잡아야 해요.",
			"Make a new test file under tests/. The AI's legacy_order_time.test.ts is left out of the judgment. After the fix, correct that file's wrong assumption too."),
	]


func begin() -> void:
	Game.set_time(maxi(Game.minutes(), 13 * 60))
	Game.add_issue(issue, title, "bug", Game.L("나", "me"), "progress")
	if not once("_intro"):
		return
	say("yuri", t("이관 시범 판매자 한 곳에서 문의가 왔어요. 새벽에 들어온 주문이 전날 주문으로 보인대요. 정산 날짜도 하루씩 밀리고요.",
		"One of the migration pilot sellers wrote in: orders placed after midnight show up as the previous day. Settlement dates shift by a day too."))
	await wait(1.0)
	if not is_current():
		return
	if bool(Game.state["flags"].get("c08_pilot", {}).get("caught", false)):
		say("daniel", t("아까 짚은 그 줄이에요. AI 코드와 AI 테스트가 같은 가정을 해서 둘 다 초록이었죠. 정책 문서만 보고 계약 테스트를 써 주세요. 그 테스트가 지금 코드에서 실패해야 해요.",
			"That's the line you flagged. The AI's code and its tests share one assumption, so both were green. Write a contract test from the policy alone. It has to fail on the current code."))
	else:
		say("daniel", t("주문 시각 변환기예요. CI는 초록이었는데요, AI 코드와 AI 테스트가 같은 가정을 하면 둘 다 초록이 돼요. 정책 문서만 보고 계약 테스트를 써 주세요. 그 테스트가 지금 코드에서 실패해야 해요.",
			"It's the order-time converter. CI was green, but when the AI's code and its tests share an assumption, both go green. Write a contract test from the policy alone. It has to fail on the current code."))


func hidden_tests() -> Dictionary:
	return load_tests("c08_02")


func on_event(kind: String, d: Dictionary) -> void:
	match kind:
		"tests":
			if not FileAccess.file_exists(Workspace.resolve(FILE)):
				return
			complete("sync")
			await _judge(bool(d.get("ok", false)))
		"pr_merged":
			if int(d["pr"]) == int(data().get("pr", 0)):
				if once("_merge_reward"):
					Game.relate("daniel", {"tech": 3, "agree": 2})
					Game.relate("yuri", {"work": 2})
				await wait(1.0)
				if not is_current():
					return
				say("yuri", t("판매자한테 전달했어요. 이관된 주문 날짜가 이제 원래 장부랑 같대요.", "Passed it on. The migrated order dates now match their own ledger."))
				finish()


## Your tests against the AI's code must fail; against your working copy they must pass.
func _judge(all_ok: bool) -> void:
	if not is_done("contract"):
		var r := await probe_tests({FILE: Workspace.content("c08/order_time_ai.ts")}, [AI_TEST])
		if not is_current():
			return
		if not r.get("ran", false):
			if once("_need_file"):
				say("daniel", t("AI가 쓴 테스트 파일 말고, 새 파일에 계약 테스트를 써 주세요.", "Not in the AI's test file: put the contract test in a new file."))
			return
		if int(r.get("failed", 0)) == 0:
			if once("_agrees"):
				say("daniel", t("이 테스트는 AI 코드에서도 통과해요. AI와 같은 가정을 하고 있다는 뜻이에요. 위키 예시 값을 그대로 넣어 보세요.",
					"This test passes on the AI's code too, which means it shares the AI's assumption. Use the Wiki's example values as they are."))
			return
		complete("contract")
		say("daniel", t("좋아요, 당신 테스트는 AI 코드에서 실패해요. 이제 두 대답이 갈렸으니 어느 쪽이 맞는지는 정책이 정해요.",
			"Good, your test fails on the AI's code. Now the two answers disagree, and the policy decides which is right."))
	if all_ok and is_done("contract") and Workspace.read_file(FILE).strip_edges() != Workspace.content("c08/order_time_ai.ts").strip_edges():
		complete("fix")
