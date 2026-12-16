extends "res://scripts/story/mission.gd"
## C09 M08 — "The new name tags." The new team's first operating cycle, checked on the ownership
## board: is what we stopped really stopped, and can the new owner actually approve? Two checks
## always find something (the approve button still needs the old lead group; something the table
## cut still behaves as before) and need a fix. Then next quarter's plan in Docs: new requests stay
## inside the table's hours, and the board is checked again each month. A quiet stretch follows, and
## the joint contract proposal arrives. If the player chose to move in M07, the employer changes now.
## Chapter 9's last task.

const Org := preload("res://scripts/story/org_chart.gd")
const Leaving := preload("res://scripts/story/missions/c09_05_last_day.gd")
const DanielNext := preload("res://scripts/story/missions/c09_04_daniel_next.gd")


## The person who left keeps answering in a personal chat (shown again on the chapter 9 ending).
static func leaver_message() -> Dictionary:
	if Leaving.leaving() == "sophie":
		return t("부산 사무실 창문으로 바다가 보여요! 거기 월요일 알림은 조용해요?", "I can see the sea from the Busan office window! Are Mondays quiet there now?")
	if DanielNext.path() == "rest":
		return t("산에 다녀왔어요. 휴대폰이 하루 종일 안 울렸어요. 리뷰 대기열은 짧아졌어요?", "Back from the mountains. My phone didn't ring all day. Did the review queue get shorter?")
	return t("인프라팀 첫 장애 대응 했어요. 알림이 담당자에게만 오니까 좋네요.", "Handled my first incident on the infra team. Alerts that reach only the owner are nice.")


func _init() -> void:
	id = "c09_08"
	chapter = 9
	day = 27
	issue = "NXR-098"
	title = t("달라진 이름표", "The new name tags")
	objectives = [
		{"id": "cycle", "app": "dashboard", "target": "org", "text": t("소유권 보드에서 첫 운영 주기 점검하기", "Check the first operating cycle on the ownership board")},
		{"id": "plan", "app": "docs", "text": t("Docs에 다음 분기 계획 적기", "Write next quarter's plan in Docs")},
	]
	hints = [
		t("이름표가 바뀐 것과 그 사람이 실제로 버튼을 누를 수 있는 것은 달라요. 하나씩 눌러서 확인해 보세요.",
			"A new name tag isn't the same as being able to press the button. Check each one."),
	]
	forms_def = {"next_quarter": {
		"title": t("플랫폼팀 다음 분기", "Platform team: next quarter"),
		"intro": t("첫 운영 주기에서 두 가지가 이름표만 바뀌어 있었어요. 다음 분기 약속을 정해요.",
			"In the first cycle, two things had only changed their name tag. Set next quarter's promises."),
		"submit": t("분기 계획 올리기", "Publish the quarter plan"),
		"slots": [
			{"id": "requests", "label": t("새 요청", "New requests"), "options": [
				{"id": "table", "text": t("표의 시간 안에서 받고, 넘치면 무엇을 뺄지 같이 정한다", "Take them within the table's hours; if it overflows, decide together what comes out")},
				{"id": "accept_all", "text": t("위에서 오는 요청은 일단 다 받는다", "Accept whatever comes from above, for now")},
			]},
			{"id": "review", "label": t("다시 점검", "Checking again"), "options": [
				{"id": "monthly", "text": t("매달 첫 주에 이 보드로 다시 점검", "Recheck on this board the first week of each month")},
				{"id": "when_broken", "text": t("문제가 생기면 그때", "When something breaks")},
			]},
		],
	}}


func begin() -> void:
	Game.set_time(maxi(Game.minutes(), 13 * 60))
	Game.add_issue(issue, title, "ownership", Game.L("나", "me"), "progress")
	Org.cycle()
	if once("_intro"):
		say("alex", t("새 팀 첫 운영 주기가 끝났어요. 이름표는 다 바뀌었는데, 실제로도 바뀌었는지 같이 봐요.",
			"The new team's first operating cycle is done. The name tags all changed; let's see if anything actually did."),
			{"link": {"app": "dashboard", "target": "org", "label": t("소유권 보드 열기", "Open the ownership board")}})


## The board's check button.
func run_check(check: String) -> void:
	if not is_current() or not check in Org.CHECKS:
		return
	var c := Org.cycle()
	if check in c["checked"]:
		return
	c["checked"].append(check)
	Game.advance(10)
	Game.save_soon()
	Game.emit_event("org_cycle_checked", {"check": check, "problem": Org.problem(check)})
	_maybe_complete()


## The board's fix button for a check that found a problem.
func fix(check: String) -> void:
	if not is_current() or not Org.problem(check):
		return
	var c := Org.cycle()
	if not check in c["checked"] or check in c["fixed"]:
		return
	c["fixed"].append(check)
	Game.advance(15)
	Game.save_soon()
	if check == "approval":
		Game.relate("nakyung", {"work": 1})
		say("nakyung", t("보호 규칙을 '플랫폼팀 배포 승인자'로 바꿨어요. 이제 버튼이 눌려요.", "I changed the protection rule to 'Platform deploy approvers'. The button works now."))
	else:
		say("mina", t("확인했어요. 이제 표에 적은 대로 움직여요.", "Confirmed. It now behaves the way the table says."))
	Game.emit_event("org_cycle_fixed", {"check": check})
	_maybe_complete()


func _maybe_complete() -> void:
	if Org.cycle_done() and not is_done("cycle"):
		complete("cycle")
		say("alex", t("이름표만 바뀐 게 두 개였네요. 다음 분기 계획에 이걸 반영해요.", "Two things had only changed their name tag. Let's put that into next quarter's plan."),
			{"link": {"app": "docs", "label": t("분기 계획 열기", "Open the quarter plan")}})


func judge_form(_form_id: String, picks: Dictionary) -> Array:
	var notes: Array = []
	if not is_done("cycle"):
		return [t("Alex: 보드에서 첫 운영 주기부터 확인해 주세요.", "Alex: Check the first operating cycle on the board first.")]
	if FormRules.picked(picks, "requests") == ["accept_all"]:
		notes.append(t("Alex: 그러면 3주 뒤에 표를 또 만들어야 해요.", "Alex: Then we'll be rebuilding the table in three weeks."))
	if FormRules.picked(picks, "review") == ["when_broken"]:
		notes.append(t("Mina: 오늘 찾은 두 개는 아무것도 깨지지 않은 상태에서 찾았어요.", "Mina: The two we found today, we found while nothing was broken."))
	return notes


func on_form_accepted(_form_id: String, _picks: Dictionary) -> void:
	Game.state["flags"]["c09_quarter"] = {"requests": "table", "review": "monthly"}
	complete("plan")
	Story.evidence.raise("shared_ownership", "assigned", id)
	Game.relate("alex", {"work": 2, "agree": 2})
	Game.set_time(maxi(Game.minutes(), 17 * 60 + 30))
	say("alex", t("한동안 조용하겠네요. 아, 그리고 하나. 모자이크 마켓이 두 회사와 공동 계약을 제안해 왔어요. 다음 달 이야기예요.",
		"It'll be quiet for a while. Oh, one more thing: Mosaic Market proposed a joint contract with two companies. That's next month."))
	say(Leaving.leaving(), leaver_message())
	var move: Dictionary = Game.state["flags"].get("c09_move", {})
	if move.get("decision", "") == "move":
		Game.state["flags"]["employer"] = String(move["to"])
	finish()


func resume() -> void:
	if form_done("next_quarter"):
		finish()
		return
	_maybe_complete()
