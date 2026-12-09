extends "res://scripts/story/mission.gd"
## C09 M02 — "The table that says we can't do it all." The new org wants to keep every promise. On
## the ownership board, the player gives each card an owner (me / Mina / Jiwoo) and a level (keep /
## shrink / stop) within each person's weekly hours; keeping everything never fits. Stopping the
## restock texts without notice, or the settlement report or core order work, is sent back.
## If the chapter 8 report counted writing time only, the converters look like 1h a week and the plan
## seems to fit: Daniel returns it until the player corrects the number with measured review time,
## which raises automation_report to qualified. Records flags.c09_org.plan.

const Org := preload("res://scripts/story/org_chart.gd")
const Pilot := preload("res://scripts/story/missions/c08_07_whose_time.gd")


func _init() -> void:
	id = "c09_02"
	chapter = 9
	day = 25
	issue = "NXR-092"
	title = t("다 할 수 없다는 표", "The table that says we can't do it all")
	objectives = [
		{"id": "plan", "app": "dashboard", "target": "org", "text": t("소유권 보드에서 담당과 유지·축소·종료 정하기", "Set owners and keep / shrink / stop on the ownership board")},
	]
	hints = [
		t("사람마다 주당 시간이 정해져 있어요. 전부 유지하면 넘쳐요. 무엇을 줄일지, 누가 맡을지 같이 정해야 해요.",
			"Everyone has fixed weekly hours. Keeping everything overflows. Decide what shrinks and who takes what, together."),
		t("숫자가 너무 잘 맞으면 그 숫자가 어디서 왔는지 보세요.", "If the numbers fit too neatly, check where they came from."),
	]


func begin() -> void:
	Game.set_time(maxi(Game.minutes(), 11 * 60))
	Game.add_issue(issue, title, "ownership", Game.L("나", "me"), "progress")
	Org.plan()
	if once("_intro"):
		say("alex", t("새 조직 첫 회의에서 위에서는 '하던 건 다 계속'이래요. 근데 사람은 그대로고 공백 네 개가 우리한테 왔어요. 할 수 있는 만큼으로 표를 만들어 주세요.",
			"At the new org's first meeting, leadership said 'keep doing everything.' Same people, plus four gaps on us. Make a table of what we can actually carry."),
			{"link": {"app": "dashboard", "target": "org", "label": t("소유권 보드 열기", "Open the ownership board")}})
		var jiwoo := Org.capacity("jiwoo")
		if jiwoo <= 2:
			say("mina", t("지우는 이번이 첫 운영 업무예요. 아직은 작은 것 하나 정도가 맞아요.", "This is Jiwoo's first operations work. One small piece is about right for now."))
		else:
			say("jiwoo", t("운영 업무 하나 맡아 보고 싶어요. 혼자 해 보는 건 처음이지만요.", "I'd like to take an operations piece. It's my first time doing one on my own."))
		if Org.uses_reported_hours():
			say("daniel", t("변환기 칸 숫자 봤어요? 1시간. 지난달 보고서에서 그대로 가져온 거예요.",
				"Did you see the converters line? One hour. It came straight from last month's report."))


func resume() -> void:
	if Org.state().has("plan_sent"):
		finish()


## The converters' number came from a report that left out review time: replace it with what day 22
## measured. This is the chance to correct the chapter 8 report.
func correct_converter_hours() -> bool:
	if not is_current() or not Org.uses_reported_hours():
		return false
	Org.state()["corrected"] = true
	Story.evidence.raise("automation_report", "qualified", id)
	var report: Dictionary = Game.state["flags"].get("c08_report", {})
	report["corrected"] = true
	Game.state["flags"]["c08_report"] = report
	Game.save_soon()
	Game.emit_event("org_hours_corrected", {})
	say("daniel", t("%s. 22일 차에 우리가 잰 검토 시간이에요. 주로 따지면 변환기는 5시간짜리 일이에요. 보고서 옆에 정정 한 줄도 붙여 둘게요."
		% Pilot.duration_text(Pilot.review_seconds()),
		"%s. That's the review time we measured on day 22. Weekly, the converters are a 5-hour job. I'll add a correction line next to the report."
		% Pilot.duration_text(Pilot.review_seconds())))
	return true


## The board's "send" button.
func submit_plan(p: Dictionary) -> Array:
	if not is_current() or Org.state().has("plan_sent"):
		return []
	var notes: Array = []
	for c in Org.plan_cards():
		var entry: Dictionary = p.get(c["id"], {})
		if not String(entry.get("owner", "")) in Org.PEOPLE or not (c["hours"] as Dictionary).has(String(entry.get("level", ""))):
			notes.append(t("'%s' 칸이 비어 있어요." % c["title"]["ko"], "The '%s' row is incomplete." % c["title"]["en"]))
	if not notes.is_empty():
		return notes
	if Org.uses_reported_hours():
		notes.append(t("Daniel: 변환기 1시간은 대시보드의 작성 시간이에요. 검토 시간을 넣으면 이 표는 안 맞아요. 카드에서 숫자부터 고쳐 주세요.",
			"Daniel: The converters' 1 hour is the dashboard's writing time. With review time, this table doesn't fit. Fix the number on the card first."))
	for person in Org.over_capacity(p):
		notes.append(t("%s의 시간이 넘쳐요 (%d / %d시간)." % [Game.npc_name(person), Org.load_of(p, person), Org.capacity(person)],
			"%s is over capacity (%d / %d h)." % [Game.npc_name(person), Org.load_of(p, person), Org.capacity(person)]))
	if p["preorder_sms"]["level"] == "stop":
		notes.append(t("Mina: 오늘 끄면 이 문자로만 입고를 아는 판매자는 공지도 못 받아요. 줄여서 단계적으로 닫아요.",
			"Mina: Turning it off today leaves sellers who rely on it without even a notice. Shrink it and close it in stages."))
	if p["refund_report"]["level"] == "stop":
		notes.append(t("Alex: 정산팀이 매주 이 리포트로 마감해요. 줄일 수는 있어도 끌 수는 없어요.",
			"Alex: Finance closes every week with this report. We can shrink it, not stop it."))
	data()["tries"] = int(data().get("tries", 0)) + 1
	if not notes.is_empty():
		Game.emit_event("form_rejected", {"form": "org_plan", "notes": notes.size()})
		return notes
	var s := Org.state()
	s["plan"] = p.duplicate(true)
	s["plan_sent"] = true
	Game.save_soon()
	Game.emit_event("org_plan_sent", {})
	complete("plan")
	var cut: Array = Org.plan_cards().filter(func(c: Dictionary) -> bool: return p[c["id"]]["level"] != "keep").map(func(c: Dictionary) -> String: return Game.tx(c["title"]))
	say("alex", t("이 표로 올릴게요. 줄이거나 멈추는 것: %s. 위에서 다시 물어보면 이 표를 보여 주면 돼요." % ", ".join(cut),
		"I'll take this table up. Shrinking or stopping: %s. If they ask again, we show them this." % ", ".join(cut)))
	var jiwoo_cards: Array = Org.plan_cards().filter(func(c: Dictionary) -> bool: return p[c["id"]]["owner"] == "jiwoo")
	if not jiwoo_cards.is_empty():
		Game.relate("jiwoo", {"work": 3, "close": 2})
		say("jiwoo", t("'%s' 제가 맡을게요. 막히면 바로 물어볼게요." % Game.tx(jiwoo_cards[0]["title"]),
			"I'll take '%s'. I'll ask right away if I get stuck." % Game.tx(jiwoo_cards[0]["title"])))
	Game.relate("alex", {"work": 2, "agree": 1})
	finish()
	return []
