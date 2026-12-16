extends "res://scripts/story/mission.gd"
## C09 M07 — "The call that came again." The second, limited move window: a short connecting scene,
## not a new onboarding. At NEXORA, Jamie (Brightloop) calls again (warmer if the chapter 5 offer
## was put on hold); at Brightloop, Alex asks about coming back. Either answer is fine. Staying
## re-agrees next quarter's role in one line. Moving needs a handoff of what the player now holds
## (deploy approval, payment reviews), the same rules as day 26's last day. The employer changes when
## the chapter ends (flags.c09_move.to); chapter 10 meets the joint contract from that side.

const MOVE := "c09_move"


func _init() -> void:
	id = "c09_07"
	chapter = 9
	day = 27
	issue = "NXR-097"
	title = t("다시 온 연락", "The call that came again")
	objectives = [
		{"id": "answer", "app": "chat", "text": t("다시 온 연락에 답하기", "Answer the call that came again")},
		{"id": "terms", "app": "docs", "text": t("Docs에서 남거나 옮기는 조건 정리하기", "Settle the terms of staying or moving in Docs")},
	]


static func current() -> String:
	return String(Game.state["flags"].get("employer", "nexora"))


static func other() -> String:
	return "nexora" if current() == "brightloop" else "brightloop"


static func company(id: String) -> String:
	return "Brightloop" if id == "brightloop" else "NEXORA"


func begin() -> void:
	Game.set_time(maxi(Game.minutes(), 9 * 60 + 40))
	Game.add_issue(issue, title, "career", Game.L("나", "me"), "progress")
	if is_done("answer"):
		_open_form()
		return
	if Game.pending_choice(MOVE):
		return
	var from := "recruiter" if current() == "nexora" else "alex"
	var held := String(Game.state["flags"].get("c05_offer", "")) == "hold"
	if from == "recruiter":
		say("recruiter", t("보류하셨던 이야기, 다시 해도 될까요? 이번엔 공동 계약 쪽 Brightloop 담당 자리예요." if held
			else "오랜만이에요. Brightloop에서 공동 계약 담당 자리가 새로 열렸어요. 한번 이야기해 볼래요?",
			"Can we pick up the conversation you put on hold? This time it's the Brightloop lead for a joint contract." if held
			else "It's been a while. Brightloop just opened a lead seat for a joint contract. Want to talk?"))
	else:
		say("alex", t("소식 들었어요? NEXORA에 공동 계약 담당 자리가 생겼어요. 돌아올 생각 있으면 제가 연결할게요.",
			"Did you hear? NEXORA has a new seat leading a joint contract. If you'd come back, I'll connect you."))
	await wait(1.0)
	if not is_current():
		return
	choice(from, t("어느 쪽이든 괜찮아요. 지금 하는 일과 진행 중인 프로젝트를 보고 정해요.", "Either way is fine. Decide by the work you do now and what's in flight."), MOVE, [
		["stay", t("%s에 남는다. 다음 분기 역할을 다시 합의한다" % company(current()), "Stay at %s and re-agree next quarter's role" % company(current()))],
		["move", t("%s로 옮긴다. 지금 맡은 것을 넘기고 간다" % company(other()), "Move to %s, handing over what I hold now" % company(other()))],
	])


func on_event(kind: String, d: Dictionary) -> void:
	if kind != "choice" or String(d.get("key", "")) != MOVE or is_done("answer"):
		return
	var moving := String(d.get("option", "")) == "move"
	Game.state["flags"]["c09_move"] = {"decision": "move" if moving else "stay", "from": current(), "to": other() if moving else current()}
	complete("answer")
	if moving:
		say("alex", t("아쉽지만 좋은 자리네요. 공동 계약이면 우리 반대편에서 다시 만나겠어요.", "I'll miss you, but it's a good seat. With a joint contract we'll meet again from the other side."))
	else:
		say("alex", t("남아 줘서 고마워요. 다음 분기 역할은 Docs에 한 줄로 같이 적어요.", "Thanks for staying. Let's write next quarter's role in one line in Docs."))
	_open_form()


func _open_form() -> void:
	if String(Game.state["flags"].get("c09_move", {}).get("decision", "")) == "move":
		forms_def = {"move_terms": {
			"title": t("옮기기 전에 넘길 것", "What to hand over before moving"),
			"intro": t("개편 뒤 배포 승인과 결제 코드 리뷰가 당신 이름이에요. 어제 정한 마지막 날 규칙이 당신에게도 같아요.",
				"Since the reorg, deploy approval and payment reviews are in your name. Yesterday's last-day rules apply to you too."),
			"submit": t("인수인계 확정", "Confirm the handoff"),
			"slots": [
				{"id": "approval", "label": t("배포 승인", "Deploy approval"), "options": [
					{"id": "mina", "text": t("Mina에게", "To Mina")},
					{"id": "jiwoo", "text": t("지우에게", "To Jiwoo")},
				]},
				{"id": "notice", "label": t("마지막 근무일", "Last working day"), "options": [
					{"id": "two_weeks", "text": t("2주 뒤, 그동안 리뷰를 같이 하며 넘긴다", "In two weeks, reviewing together until then")},
					{"id": "tomorrow", "text": t("내일", "Tomorrow")},
				]},
			],
		}}
	else:
		forms_def = {"stay_terms": {
			"title": t("다음 분기 역할 다시 합의", "Re-agreeing next quarter's role"),
			"intro": t("남는 것도 결정이에요. 무엇을 계속 맡을지 한 줄로 적어요.", "Staying is a decision too. Write in one line what you keep owning."),
			"submit": t("Alex와 합의", "Agree with Alex"),
			"slots": [
				{"id": "role", "label": t("다음 분기", "Next quarter"), "options": [
					{"id": "table", "text": t("표에 적은 일과 배포 승인, 결제 리뷰 · 주당 7시간 안에서", "The table's work plus deploy approval and payment reviews · within 7 hours a week")},
					{"id": "everything", "text": t("공백으로 왔던 일까지 전부 내가", "Everything, including all the former gaps, on me")},
				]},
			],
		}}


func judge_form(form_id: String, picks: Dictionary) -> Array:
	var notes: Array = []
	if form_id == "move_terms":
		if FormRules.picked(picks, "approval") == ["jiwoo"]:
			notes.append(t("Mina: 지우는 이번 주에 첫 운영 업무를 받았어요. 배포 승인은 아직 일러요.", "Mina: Jiwoo just got their first operations work this week. Deploy approval is too early."))
		if FormRules.picked(picks, "notice") == ["tomorrow"]:
			notes.append(t("Alex: 어제 우리가 Daniel에게 한 것처럼 해 줘요. 리뷰를 같이 하며 넘길 시간이 필요해요.",
				"Alex: Do it the way we did yesterday. We need time to hand over reviews together."))
	elif FormRules.picked(picks, "role") == ["everything"]:
		notes.append(t("Alex: 그러면 어제 만든 표가 의미가 없어져요. 다 할 수 없다고 적은 사람이 당신이에요.",
			"Alex: Then yesterday's table means nothing. You're the one who wrote that we can't do it all."))
	return notes


func on_form_accepted(form_id: String, picks: Dictionary) -> void:
	var move: Dictionary = Game.state["flags"]["c09_move"]
	if form_id == "move_terms":
		move["approval_to"] = String(FormRules.picked(picks, "approval")[0])
		Game.relate("mina", {"work": 2})
		say("mina", t("배포 승인 받을게요. 2주 동안 리뷰 옆자리에 앉아 있을게요.", "I'll take deploy approval. For two weeks I'll sit next to you on reviews."))
	else:
		Game.relate("alex", {"agree": 2})
		say("alex", t("합의했어요. 다음 분기도 표 안에서요.", "Agreed. Next quarter stays inside the table too."))
	complete("terms")
	finish()


func resume() -> void:
	if is_done("terms"):
		finish()
		return
	await begin()
