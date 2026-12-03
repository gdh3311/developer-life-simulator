extends "res://scripts/story/mission.gd"
## C07 M07 — "Hard feedback." Jiwoo is writing the team's review guide and wants your answer on her
## shipping-fee PR as its worked example, but she admits she still doesn't see why it was wrong.
## Rewrite it so anyone could follow it: where (file and line), why (the policy), how to check
## (a concrete case and the edge). A rewrite with all three teaches the lesson (npc_pr lessons), so
## her next PR on the same kind of rounding arrives right, and mentoring_evidence reaches explained.

const RULES := ["where", "why", "check"]


func _init() -> void:
	id = "c07_07"
	chapter = 7
	day = 21
	issue = "NXR-077"
	title = t("어려운 피드백", "Hard feedback")
	objectives = [
		{"id": "rewrite", "app": "docs", "text": t("Docs에서 지우의 배송비 PR 피드백을 예시가 있는 댓글로 다시 쓰기", "Rewrite the feedback on Jiwoo's shipping PR in Docs, with an example")},
	]
	hints = [
		t("좋은 리뷰 댓글에는 세 가지가 있어요: 어디(파일과 줄), 왜(정책이나 이유), 어떻게 확인하나(구체적인 값).", "A good review comment has three parts: where (file and line), why (the policy or reason), how to check (a concrete value)."),
	]
	forms_def = {
		"rewrite": {
			"title": t("리뷰 가이드 예시: 배송비 PR", "Review guide example: the shipping PR"),
			"intro": t("지우가 팀 리뷰 가이드에 넣을 예시예요. 처음 읽는 사람도 혼자 고칠 수 있게, 칸마다 한 문장을 고릅니다.",
				"Jiwoo's example for the team review guide. Pick one sentence per part so a first-time reader could fix it alone."),
			"submit": t("가이드에 넣기", "Add to the guide"),
			"slots": [
				{"id": "where", "label": t("어디", "Where"), "options": [
					{"id": "line", "text": t("src/shipping/fee.ts 4번째 줄, Math.round(weightKg - 2)", "src/shipping/fee.ts line 4, Math.round(weightKg - 2)")},
					{"id": "area", "text": t("배송비 계산하는 부분", "The part that computes the fee")},
				]},
				{"id": "why", "label": t("왜", "Why"), "options": [
					{"id": "policy", "text": t("위키 정책은 '모자란 무게도 1kg'이라 반올림이 아니라 올림이어야 해요", "The Wiki policy counts a partial kg as a whole one, so it must round up, not round")},
					{"id": "taste", "text": t("이 계산은 보통 ceil로 써요", "We usually write this with ceil")},
					{"id": "wrong", "text": t("이 줄이 틀렸어요", "This line is wrong")},
				]},
				{"id": "check", "label": t("확인 방법", "How to check"), "options": [
					{"id": "case", "text": t("2.3kg이면 추가 1kg(500원), 2kg 이하면 0원인지 테스트로 확인해 보세요", "Test that 2.3 kg adds 1 kg (500 won) and 2 kg or less adds 0")},
					{"id": "ping", "text": t("고치면 알려 주세요", "Let me know when it's fixed")},
				]},
			],
		},
	}


func begin() -> void:
	Game.set_time(maxi(Game.minutes(), 10 * 60))
	Game.add_issue(issue, title, "mentoring", Game.L("나", "me"), "progress")
	match String(Game.state["flags"].get("c07_first_pr", "")):
		"takeover", "pair_answer":
			say("jiwoo", t("리뷰 가이드를 쓰고 있는데요, 제 배송비 PR을 예시로 넣고 싶어요. 사실... 고쳐진 건 봤는데 왜 틀렸는지는 아직 잘 모르겠어요. 처음 보는 사람도 알 수 있게 다시 적어 주실 수 있나요?",
				"I'm writing a review guide and want my shipping PR as the example. Honestly... I saw it get fixed, but I still don't really get why it was wrong. Could you write it again so a first-timer would understand?"))
		_:
			say("jiwoo", t("리뷰 가이드를 쓰고 있는데요, 제 배송비 PR에 주신 피드백을 예시로 넣고 싶어요. 다음에 들어올 사람도 혼자 고칠 수 있게 한 번만 다듬어 주실래요?",
				"I'm writing a review guide and want your feedback on my shipping PR as the example. Could you polish it once so the next new person could fix it alone?"))


func judge_form(_form_id: String, picks: Dictionary) -> Array:
	var notes: Array = []
	if FormRules.picked(picks, "where") != ["line"]:
		notes.append(t("지우: 어느 줄인지 몰라서 파일을 처음부터 읽었어요. 줄을 짚어 주시면 바로 찾을 수 있어요.", "Jiwoo: I couldn't tell which line, so I read the whole file. Point at the line and I'll find it right away."))
	if FormRules.picked(picks, "why") != ["policy"]:
		notes.append(t("Daniel: '틀렸다'나 '보통 그렇게 쓴다'만으론 다음에 같은 걸 못 알아봐요. 근거가 되는 정책을 적어 줘요.", "Daniel: 'It's wrong' or 'we usually do it' won't help her spot it next time. Cite the policy behind it."))
	if FormRules.picked(picks, "check") != ["case"]:
		notes.append(t("지우: 고쳤는지 제가 어떻게 확인하죠? 넣어 볼 값이 있으면 좋겠어요.", "Jiwoo: How do I check I fixed it? A value to try would help."))
	data()["attempts"] = int(data().get("attempts", 0)) + 1
	return notes


func on_form_accepted(_form_id: String, _picks: Dictionary) -> void:
	var attempts := int(data().get("attempts", 1))
	Game.state["flags"]["c07_feedback"] = {"attempts": attempts}
	Story.npc_prs.learn("jiwoo", "partial_units")
	Story.evidence.raise("mentoring_evidence", "explained", id)
	Game.relate("jiwoo", {"close": 3 if attempts == 1 else 2, "tech": 2})
	complete("rewrite")
	say("jiwoo", t("아, 2.3kg를 넣어 보면 바로 보이네요! 상자 수도 똑같은 문제일 것 같아요. 가이드 맨 위에 넣을게요.",
		"Oh, trying 2.3 kg makes it obvious! Box counts are probably the same problem. I'm putting this at the top of the guide."))
	doc_comment("rewrite", "daniel", t("이 예시 좋네요. 신입 온보딩 문서에서도 링크할게요.", "Good example. I'll link it from the onboarding doc too."))
	finish()
