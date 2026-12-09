extends "res://scripts/story/mission.gd"
## C09 M01 — "The new org chart." The product team is split between the Orders & Payments Platform
## and Seller Tools. The ownership board (Dashboard) shows each piece of work we carried with its
## team, where its alerts go, and who can press its approve button after the reorg. The player marks
## the cards nobody owns any more: a dissolved team, an archived alert channel, a vacant approver.
## Two cards look odd but are fine (the notice cache moved to Seller Tools; a document needs no paging).

const Org := preload("res://scripts/story/org_chart.gd")


func _init() -> void:
	id = "c09_01"
	chapter = 9
	day = 25
	issue = "NXR-091"
	title = t("바뀐 조직도", "The new org chart")
	objectives = [
		{"id": "gaps", "app": "dashboard", "target": "org", "text": t("소유권 보드에서 담당 공백 찾아 보내기", "Find and send the ownership gaps from the ownership board")},
	]
	hints = [
		t("팀 이름만 보지 말고 알림이 가는 채널과 승인자를 같이 보세요. 보관된 채널, 공석인 승인자는 아무도 받지 못해요.",
			"Don't stop at the team name: check where alerts go and who approves. An archived channel or a vacant approver reaches no one."),
	]


func begin() -> void:
	Game.set_time(maxi(Game.minutes(), 9 * 60 + 15))
	Game.add_issue(issue, title, "ownership", Game.L("나", "me"), "progress")
	Org.state()
	if once("_intro"):
		say("alex", t("조직 개편 공지 나갔어요. 커머스 경험팀은 오늘부로 주문·결제 플랫폼팀과 판매자 도구팀으로 나뉘어요. 우리는 플랫폼팀이에요.",
			"The reorg announcement is out. As of today, Commerce Experience splits into the Orders & Payments Platform and Seller Tools. We're Platform."))
		await wait(1.0)
		if not is_current():
			return
		say("alex", t("이름표는 다 바꿨는데, 알림이랑 승인 버튼이 어디로 가는지는 아무도 안 봤어요. 담당이 비어 있는 걸 찾아 주세요.",
			"The name tags all changed, but nobody checked where the alerts and approve buttons point now. Find what nobody owns."),
			{"link": {"app": "dashboard", "target": "org", "label": t("소유권 보드 열기", "Open the ownership board")}})


func resume() -> void:
	if Org.state().has("gaps"):
		finish()


## The board's "send" button. Returns notes; empty = accepted.
func submit_gaps(marks: Array) -> Array:
	if not is_current() or Org.state().has("gaps"):
		return []
	var notes: Array = []
	for c in Org.CARDS:
		var marked: bool = c["id"] in marks
		if c["gap"] and not marked:
			notes.append(Org.MISSED[c["id"]])
		elif not c["gap"] and marked:
			notes.append(Org.WRONG[c["id"]])
	data()["tries"] = int(data().get("tries", 0)) + 1
	if not notes.is_empty():
		Game.emit_event("form_rejected", {"form": "org_gaps", "notes": notes.size()})
		return notes
	var s := Org.state()
	s["gaps"] = Org.true_gaps()
	s["approver"] = "me"
	Game.save_soon()
	Game.emit_event("org_gaps_sent", {"count": (s["gaps"] as Array).size()})
	complete("gaps")
	Game.relate("alex", {"work": 2})
	say("alex", t("공백 네 개 받았어요. 일단 전부 우리 팀으로 왔고, 배포 승인 버튼은 오늘부터 당신 이름이에요.",
		"Got the four gaps. They all land on our team for now, and the deploy approve button is in your name from today."))
	if int(data()["tries"]) == 1:
		say("mina", t("정산 리포트 알림이 보관 채널로 가는 건 저도 몰랐어요. 다음 주 월요일에 실패했으면 아무도 몰랐겠네요.",
			"I didn't know the settlement report alerts went to an archived channel. If it had failed next Monday, nobody would have known."))
	finish()
	return []
