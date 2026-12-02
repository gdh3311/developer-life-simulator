extends "res://scripts/story/mission.gd"
## C07 M02 — "Because it was quick to fix." Jiwoo's first backend PR (the shipping fee) through the
## NPC PR system (scripts/services/npc_pr.gd). Fix it yourself, comment, or pair: each ends the PR
## differently and records mentoring_evidence (takeover / explained). The team reacts to the way.

const SPEC := "jw_shipping"


func _init() -> void:
	id = "c07_02"
	chapter = 7
	day = 19
	issue = "NXR-072"
	title = t("금방 고칠 수 있어서", "Because it was quick to fix")
	objectives = [
		{"id": "respond", "text": t("지우의 첫 PR에 답하기 (직접 고치기 · 댓글 · 함께 고치기)", "Answer Jiwoo's first PR (fix it, comment, or pair)"), "app": "codehub"},
		{"id": "resolved", "text": t("지우의 PR이 병합될 때까지 보기", "See Jiwoo's PR through to the merge")},
	]
	hints = [
		t("위키 '배송비' 정책을 보세요. 2.3kg은 몇 kg으로 계산하나요? Math.round는 그걸 지키나요?", "See the Wiki 'Shipping fees' policy. What does 2.3 kg count as? Does Math.round do that?"),
		t("댓글로 답할 때는 줄을 고르고, 이유와 확인 방법을 함께 적어 주세요.", "When you comment, pick the line and write the reason and how to check it."),
	]


func begin() -> void:
	Game.set_time(maxi(Game.minutes(), 13 * 60 + 30))
	Game.add_issue(issue, title, "review", Game.L("나", "me"), "progress")
	var rec: Dictionary = Story.npc_prs.record(SPEC)
	if rec.is_empty():
		say("jiwoo", t("첫 백엔드 PR 올렸어요! 무게별 배송비예요. 테스트도 두 개 넣었어요. 봐 주실 수 있나요? 🙏",
			"I opened my first backend PR! It's the weight-based shipping fee, with two tests. Could you take a look? 🙏"))
		var pr: Dictionary = await Story.npc_prs.open(SPEC, id)
		if not is_current():
			return
		data()["pr"] = int(pr.get("id", 0))
	elif String(rec.get("status", "")) == "merged":
		_resolved(rec)


func on_event(kind: String, d: Dictionary) -> void:
	match kind:
		"player_review", "choice":
			var pr := int(d.get("pr", data().get("pr", 0)))
			if kind == "choice" and not String(d.get("key", "")).begins_with("npcpr:"):
				return
			if pr == int(data().get("pr", 0)) or kind == "choice":
				complete("respond")
		"git_pushed":
			var rec: Dictionary = Story.npc_prs.record(SPEC)
			if String(d.get("branch", "")) == String(Story.npc_prs.spec(SPEC).get("branch", "")) and not rec.is_empty():
				complete("respond")
		"npc_pr_resolved":
			if String(d.get("spec", "")) == SPEC:
				_resolved(Story.npc_prs.record(SPEC))


## Jiwoo's PR is reviewed and merged by the NPC PR flow, not by the mission's default reviewer.
func review(_p: Dictionary) -> void:
	pass


## The PR is merged: say what each way of answering did for Jiwoo.
func _resolved(rec: Dictionary) -> void:
	complete("respond")
	complete("resolved")
	if not once("_reacted"):
		finish()
		return
	var mode := String(rec.get("mode", ""))
	Game.state["flags"]["c07_first_pr"] = mode
	match mode:
		"takeover":
			say("daniel", t("빨리 끝났네요. 그런데 지우는 다음에 같은 걸 어떻게 알아챌까요?", "That was quick. But how will Jiwoo spot the same thing next time?"))
		"comment":
			say("jiwoo", t("짚어 주신 줄 보고 정책을 다시 읽었어요. 모자란 무게도 1kg이었네요!", "I re-read the policy from the line you pointed at. A partial kilo counts as a whole one!"))
		"pair":
			say("jiwoo", t("같이 보니까 왜 올림인지 알겠어요. 다음엔 경계값부터 테스트할게요.", "Going through it together, I get why it rounds up. Next time I'll test the edges first."))
		"pair_answer":
			say("jiwoo", t("알려 주신 대로 바꿨어요! ...근데 왜 ceil인지는 아직 잘 모르겠어요.", "I changed it the way you said! ...though I'm still not sure why it's ceil."))
		_:
			say("jiwoo", t("병합됐어요! 고맙습니다.", "It's merged! Thank you."))
	finish()
