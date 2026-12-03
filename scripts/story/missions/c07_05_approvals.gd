extends "res://scripts/story/mission.gd"
## C07 M05 — "Approval from someone who isn't there." Half a day off this afternoon, and Daniel is
## out too. Set the approval rule for payment code and a backup reviewer (committed as
## approvers.json), then hand three checks to teammates (scripts/story/delegation.gd). The afternoon
## passes; they report back. A handover where nobody got stuck raises handoff_quality to rehearsed.

const REQUEST := "c07_away"


func _init() -> void:
	id = "c07_05"
	chapter = 7
	day = 20
	issue = "NXR-075"
	title = t("없는 사람의 승인", "Approval from someone who isn't there")
	objectives = [
		{"id": "rules", "app": "docs", "text": t("Docs에서 결제 코드 승인 규칙과 대체 검토자 정하기", "Set the payment-code approval rule and a backup reviewer in Docs")},
		{"id": "handoff", "app": "docs", "text": t("자리 비우는 동안의 확인 세 가지 맡기기", "Hand off the three checks for while you're away")},
	]
	hints = [
		t("Daniel도 오후에 없어요. 대체 검토자는 그 시간에 실제로 있는 사람이어야 해요.", "Daniel is out this afternoon too. The backup reviewer has to be someone who's actually there."),
		t("맡기기 폼의 ⚠ 경고는 그대로 일어나요. 경고가 없는 사람에게 맡기면 막히지 않아요.", "The ⚠ warnings on the hand-off form are exactly what will happen. Hand pieces to people without warnings."),
	]
	forms_def = {
		"approvers": {
			"title": t("결제 코드 승인 규칙", "Payment code approvals"),
			"intro": t("오후에는 당신도 Daniel도 없어요. 그동안 결제 경로(src/payments, src/orders/refund.ts) PR을 누가 어떻게 승인하는지 정해 approvers.json에 남깁니다.",
				"Both you and Daniel are out this afternoon. Decide who approves payment-path PRs (src/payments, src/orders/refund.ts) and how, and record it in approvers.json."),
			"submit": t("approvers.json에 반영", "Write approvers.json"),
			"slots": [
				{"id": "rule", "label": t("승인 규칙", "Rule"), "options": [
					{"id": "two", "text": t("검토자 두 명 승인 + CI 통과", "Two approvals + green CI")},
					{"id": "one", "text": t("검토자 한 명 승인 + CI 통과", "One approval + green CI")},
					{"id": "anyone", "text": t("누구든 CI만 통과하면 병합", "Anyone may merge on green CI")},
				]},
				{"id": "backup", "label": t("대체 검토자", "Backup reviewer"), "options": [
					{"id": "mina", "text": t("Mina (QA, 오후 근무)", "Mina (QA, here this afternoon)")},
					{"id": "jiwoo", "text": t("지우 (입사 2일 차)", "Jiwoo (day two)")},
					{"id": "daniel", "text": t("Daniel", "Daniel")},
				]},
			],
		},
	}


func begin() -> void:
	Game.set_time(maxi(Game.minutes(), 11 * 60))
	Game.add_issue(issue, title, "ops", Game.L("나", "me"), "progress")
	say("daniel", t("오늘 오후 반차 쓰는 거 맞죠? 저도 오후에 외부 미팅이에요. 그동안 결제 쪽 PR이 오면 누가 승인할지 정해 두고 가요.",
		"You're taking the afternoon off, right? I'm out at a meeting too. Before you go, decide who approves payment PRs while we're both away."))


func judge_form(_form_id: String, picks: Dictionary) -> Array:
	var notes: Array = []
	if FormRules.picked(picks, "rule") == ["anyone"]:
		notes.append(t("Mina: 결제 코드를 아무나 병합하면 환불 금액이 바뀌어도 아무도 못 봐요. 최소 한 명은 읽어야 해요.", "Mina: If anyone can merge payment code, nobody sees it when refund amounts change. At least one person has to read it."))
	if FormRules.picked(picks, "backup") == ["daniel"]:
		notes.append(t("Daniel: 저도 오후에 없어요. 그 시간에 있는 사람이어야 해요.", "Daniel: I'm out this afternoon too. It has to be someone who's here."))
	return notes


func on_form_accepted(_form_id: String, picks: Dictionary) -> void:
	var rule: String = FormRules.picked(picks, "rule")[0]
	var backup: String = FormRules.picked(picks, "backup")[0]
	Game.state["flags"]["c07_approvals"] = {"rule": rule, "backup": backup}
	complete("rules")
	var approvals := 2 if rule == "two" else 1
	var json := JSON.stringify({"paths": ["src/payments/", "src/orders/refund.ts"], "required_approvals": approvals,
		"reviewers": ["daniel", backup] if backup != "daniel" else ["daniel"], "requires_ci": true}, "  ") + "\n"
	await Workspace.bot_commit("daniel", "main", {"approvers.json": json}, "chore: payment approvals while we're out")
	if not is_current():
		return
	if backup == "jiwoo":
		say("jiwoo", t("제가요? 결제 코드는 아직 무서운데... 최선을 다해 볼게요!", "Me? Payment code still scares me... I'll do my best!"))
	else:
		say("mina", t("오후 결제 PR은 제가 볼게요. 승인 규칙대로요.", "I'll take the payment PRs this afternoon, by the rule."))
	Story.delegation.open({
		"id": REQUEST, "mission": id,
		"title": t("자리 비우는 동안 누가 할까요?", "Who takes these while you're away?"),
		"intro": t("오후 반차 동안 남은 확인 세 가지예요. 맡길 사람을 고르면 오후가 지나고 결과를 보고받습니다.",
			"Three checks left for the afternoon off. Pick who takes each; they'll report back after the afternoon."),
		"people": ["jiwoo", "mina", "sophie"], "away": ["daniel"], "self": true,
		"pieces": [
			{"id": "refund_review", "text": t("환불 수정 PR 검토", "Review the refund fix PR"), "kind": "tech", "size": 2, "hours": 2, "minutes": 180},
			{"id": "staging", "text": t("스테이징 배포 확인", "Check the staging deploy"), "kind": "work", "size": 1, "hours": 1, "minutes": 120},
			{"id": "seller_reply", "text": t("판매자 문의 답장", "Reply to a seller question"), "kind": "work", "size": 1, "hours": 1, "minutes": 150},
		],
	})


func on_event(kind: String, d: Dictionary) -> void:
	match kind:
		"delegation_assigned":
			if String(d.get("request", "")) == REQUEST and int(d.get("round", 1)) == 1:
				say("daniel", t("다녀와요. 오후는 맡긴 대로 굴러갈 거예요.", "Go. The afternoon will run the way you set it up."))
				await wait(0.8)
				if not is_current():
					return
				Game.set_time(maxi(Game.minutes(), 16 * 60))   # the afternoon off passes; reports come in
		"delegation_reported":
			if String(d.get("request", "")) == REQUEST and not d.get("ok", true):
				data()["stuck"] = int(data().get("stuck", 0)) + 1
		"delegation_done":
			if String(d.get("request", "")) == REQUEST:
				complete("handoff")
				var approvals: Dictionary = Game.state["flags"].get("c07_approvals", {})
				# Rehearsed = teammates really did it from what you left: nobody got stuck, at least two
				# pieces were handed off (not kept), and the rule wasn't "anyone".
				var clean: bool = int(data().get("stuck", 0)) == 0 and String(approvals.get("rule", "")) != "anyone" \
					and Story.delegation.delegated_ok(REQUEST).size() >= 2
				Game.state["flags"]["c07_handoff_clean"] = clean
				if clean:
					Story.evidence.raise("handoff_quality", "rehearsed", id)
				finish()
