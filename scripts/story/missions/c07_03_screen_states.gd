extends "res://scripts/story/mission.gd"
## C07 M03 — "A design I didn't make." Sophie's order screen shows three states: pending, confirmed,
## unknown. The mapping from API statuses fails anything it doesn't recognize, which tells a
## customer their payment failed when nobody knows that. Hidden CI: unknown is never a failure.

func _init() -> void:
	id = "c07_03"
	chapter = 7
	day = 19
	issue = "NXR-073"
	title = t("내가 하지 않은 설계", "A design I didn't make")
	objectives = [
		{"id": "sync", "text": t("main 최신화로 화면 상태 매핑 받기", "Update main to get the screen-state mapping")},
		{"id": "mapfix", "text": t("Sophie의 세 가지 상태에 맞게 고치고 테스트 통과", "Fit Sophie's three states and pass the tests")},
		{"id": "pr", "text": t("수정 PR 만들기", "Open the fix PR")},
		{"id": "ci", "text": t("추가 CI 검증 통과", "Pass the additional CI checks")},
		{"id": "merged", "text": t("Daniel의 검토와 병합", "Daniel reviews and merges")},
	]
	hints = [
		t("파일 맨 위 주석이 Sophie의 설계예요. 화면은 세 가지만 보여 줘요. 'failed'는 그중에 없어요.", "The comment at the top is Sophie's design. The screen shows three states, and 'failed' isn't one of them."),
		t("모르는 상태는 확인 중으로 계속 기다리게 하지도, 실패로 보이게 하지도 않아요. 그 경우를 위한 상태가 있어요.", "An unrecognized status neither keeps waiting forever nor shows a failure. There's a state for exactly that."),
	]
	ai_task = {
		"label": t("화면 상태 매핑", "Screen-state mapping"),
		"files": {"src/orders/screen_state.ts": "c07/screen_state_ai.ts"},
		"bases": {"src/orders/screen_state.ts": "c07/screen_state.ts"},
		"summary": t("배송 시작을 주문 완료로 넣고 'failed'를 없앴습니다. 알 수 없는 상태는 결제 대기로 보았습니다.",
			"Added shipped as placed and removed 'failed'. Unrecognized statuses are treated as still pending."),
	}


func begin() -> void:
	Game.set_time(maxi(Game.minutes(), 15 * 60))
	Game.add_issue(issue, title, "bug", Game.L("나", "me"), "progress")
	if not data().get("_prepared", false):
		await Workspace.bot_commit("sophie", "main", {
			"src/orders/screen_state.ts": Workspace.content("c07/screen_state.ts"),
			"tests/screen_state.test.ts": Workspace.content("c07/screen_state.test.ts"),
		}, "feat(orders): screen state for the order confirmation page")
		if not is_current():
			return
		data()["_prepared"] = true
	say("sophie", t("주문 확인 화면을 세 가지 상태로 다시 그렸어요: 확인 중, 주문 완료, 확인이 늦어짐. 그런데 API 상태를 화면 상태로 바꾸는 함수가 제 설계랑 안 맞아요. 백엔드 쪽이라 봐 주실 수 있을까요?",
		"I redrew the order confirmation screen with three states: checking, placed, and taking longer. But the function mapping API statuses to screen states doesn't match my design. It's on the backend side. Could you take a look?"))
	await wait(1.0)
	if not is_current():
		return
	say("sophie", t("특히 결제 대행사가 처음 보는 상태를 보내면 지금은 '결제 실패'가 떠요. 실패한 게 아닐 수도 있는데요.",
		"Especially when the payment provider sends a status we've never seen, it currently shows 'payment failed'. It might not have failed at all."))


func hidden_tests() -> Dictionary:
	return load_tests("c07_03")


func on_event(kind: String, d: Dictionary) -> void:
	match kind:
		"tests":
			if d.get("ok", false) and FileAccess.file_exists(Workspace.resolve("tests/screen_state.test.ts")):
				complete("mapfix")
		"ai_used":
			data()["ai_used"] = true
		"ci":
			if int(d["pr"]) == int(data().get("pr", 0)) and not d["ok"] and once("_sophie_ci"):
				CodeHub.comment(int(d["pr"]), "sophie", t("모르는 상태에서 화면이 계속 '확인 중'이면 고객은 새로고침만 하게 돼요. 그래서 세 번째 상태를 만든 거예요.",
					"If the screen stays on 'checking' for a status we don't know, customers just keep refreshing. That's why there's a third state."))
		"pr_merged":
			if int(d["pr"]) == int(data().get("pr", 0)):
				if once("_merge_reward"):
					Game.relate("sophie", {"tech": 4, "close": 3, "agree": 3})
				await wait(1.0)
				if not is_current():
					return
				say("sophie", t("이제 처음 보는 상태가 와도 '확인이 늦어지고 있어요, 다시 확인'이 떠요. 제 설계대로예요!",
					"Now an unfamiliar status shows 'Taking longer than usual, check again'. Exactly as designed!"))
				finish()
