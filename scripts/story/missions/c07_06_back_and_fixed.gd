extends "res://scripts/story/mission.gd"
## C07 M06 — "Back, and it's fixed." While you were out, Jiwoo and Mina fixed the whole-order refund
## (it rounded half a won up) and merged it. The per-line partial refund just below still rounds.
## Read the PR, name the missing follow-up and decide what happens to their fix. Reverting it all
## gets Mina's objection; handing the follow-up to Jiwoo with a test keeps ownership shared.

const BRANCH := "jiwoo/refund-floor"


func _init() -> void:
	id = "c07_06"
	chapter = 7
	day = 20
	issue = "NXR-076"
	title = t("돌아왔더니 해결됐다", "Back, and it's fixed")
	objectives = [
		{"id": "read", "app": "codehub", "text": t("CodeHub에서 지우와 Mina가 병합한 환불 PR 읽기", "Read the refund PR Jiwoo and Mina merged, in CodeHub")},
		{"id": "follow", "app": "docs", "text": t("Docs에서 빠진 후속과 처리 방법 정하기", "Decide the missing follow-up and what to do, in Docs")},
	]
	hints = [
		t("PR이 고친 함수 바로 아래 함수도 같은 방식으로 금액을 계산하나요?", "Does the function right below the fixed one compute amounts the same way?"),
	]
	forms_def = {
		"followup": {
			"title": t("환불 수정 후속", "Refund fix follow-up"),
			"intro": t("지우와 Mina가 병합한 환불 수정 PR을 읽고, 빠진 것과 처리 방법을 정합니다.", "Read the refund fix Jiwoo and Mina merged, then decide what's missing and what to do."),
			"submit": t("팀에 공유", "Share with the team"),
			"slots": [
				{"id": "missing", "label": t("빠진 후속", "Missing follow-up"), "options": [
					{"id": "line", "text": t("부분 환불(refundLine)도 아직 반올림한다", "The partial refund (refundLine) still rounds")},
					{"id": "naming", "text": t("변수 이름이 정책 용어와 다르다", "Variable names differ from the policy terms")},
					{"id": "nothing", "text": t("빠진 것이 없다", "Nothing is missing")},
				]},
				{"id": "action", "label": t("처리", "Action"), "options": [
					{"id": "followup", "text": t("수정은 두고, 후속 PR을 지우에게 맡긴다 (테스트 먼저)", "Keep the fix; hand Jiwoo a follow-up PR (test first)")},
					{"id": "myself", "text": t("수정은 두고, 후속은 내가 바로 고친다", "Keep the fix; I fix the follow-up myself")},
					{"id": "revert", "text": t("내가 없을 때 병합된 것이니 전부 되돌리고 다시 한다", "It merged while I was away; revert it all and redo it")},
				]},
			],
		},
	}


func begin() -> void:
	Game.set_time(maxi(Game.minutes(), 16 * 60 + 10))
	Game.add_issue(issue, title, "review", Game.L("나", "me"), "progress")
	if not data().get("_prepared", false):
		await _merge_while_away()
		if not is_current():
			return
		data()["_prepared"] = true
	say("jiwoo", t("다녀오셨어요? 유리 님이 할인 주문 환불이 1원 더 나간다고 해서, Mina 님이랑 같이 고쳐서 병합했어요! PR 한번 봐 주세요.",
		"Welcome back! Yuri said discounted refunds were paying out 1 won too much, so Mina and I fixed it and merged it! Please take a look at the PR."))


## The fix lands while the player is out: Jiwoo's branch, Mina approves under the new rule, merged.
func _merge_while_away() -> void:
	await Workspace.bot_commit("daniel", "main", {"src/orders/refund.ts": Workspace.content("c07/refund_before.ts")}, "feat(orders): refund amounts")
	await Workspace.bot_commit("jiwoo", BRANCH, {
		"src/orders/refund.ts": Workspace.content("c07/refund_after.ts"),
		"tests/refund.test.ts": Workspace.content("c07/refund.test.ts"),
	}, "fix(refund): never refund more than was paid")
	var pr: Dictionary = await CodeHub.npc_pr("jiwoo", BRANCH, "fix(refund): never refund more than was paid",
		t("할인 주문 전액 환불이 0.5원을 반올림해서 1원 더 나갔어요. floor로 바꾸고 테스트를 넣었어요. Mina 님 승인받았어요!",
			"Discounted full refunds rounded half a won up and paid out 1 won too much. Switched to floor and added a test. Mina approved!"), id, "mina")
	data()["pr"] = int(pr.get("id", 0))
	pr["flags"]["needs_my_comment"] = false
	var deadline := Time.get_ticks_msec() + 60000
	while pr["ci"]["state"] not in ["pass", "fail"] and Time.get_ticks_msec() < deadline:
		await wait(0.3)
	CodeHub.review(int(pr["id"]), "mina", "approved", t("정책대로 버림이 맞아요. 테스트도 확인했어요.", "Floor matches the policy. Checked the test too."))
	pr["flags"]["hold_merge"] = false
	await CodeHub.merge(int(pr["id"]), "mina")


## Jiwoo's PR is approved by Mina under the approvals rule, not by the mission's default reviewer.
func review(_p: Dictionary) -> void:
	pass


func on_event(kind: String, d: Dictionary) -> void:
	match kind:
		"app_opened":
			if String(d.get("app", "")) == "codehub" and data().get("_prepared", false):
				complete("read")


func judge_form(_form_id: String, picks: Dictionary) -> Array:
	var notes: Array = []
	if FormRules.picked(picks, "action") == ["revert"]:
		notes.append(t("Mina: 고객 환불이 다시 1원 더 나가게 돼요. 고친 건 맞아요. 빠진 것만 이어서 하면 돼요.",
			"Mina: That would make refunds pay 1 won too much again. The fix is right; just continue with what's missing."))
	if FormRules.picked(picks, "missing") == ["nothing"]:
		notes.append(t("Daniel: 고친 함수 바로 아래를 한 번 더 보세요. 같은 계산이 하나 더 있어요.", "Daniel: Look right below the fixed function once more. The same calculation appears again."))
	return notes


func on_form_accepted(_form_id: String, picks: Dictionary) -> void:
	complete("read")
	complete("follow")
	var action: String = FormRules.picked(picks, "action")[0]
	var missing: String = FormRules.picked(picks, "missing")[0]
	Game.state["flags"]["c07_followup"] = {"action": action, "missing": missing}
	if missing == "line":
		Game.relate("mina", {"tech": 3})
	match action:
		"followup":
			Story.evidence.raise("shared_ownership", "assigned", id)
			Game.relate("jiwoo", {"work": 3, "close": 2})
			say("jiwoo", t("refundLine도 같은 문제였네요! 테스트부터 쓰고 PR 올릴게요.", "refundLine had the same problem! I'll write the test first and open a PR."))
		"myself":
			Story.evidence.raise("shared_ownership", "concentrated", id)
			say("jiwoo", t("앗, 직접 고치셨군요. 다음엔 저도 해 볼 수 있을까요?", "Oh, you fixed it yourself. Could I try the next one?"))
	doc_comment("followup", "mina", t("QA: 부분 환불 경계값(1개 중 1개, 3개 중 1개)을 회귀 목록에 넣었어요.", "QA: added partial-refund edges (1 of 1, 1 of 3) to the regression list."))
	finish()
