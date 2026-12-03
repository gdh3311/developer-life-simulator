extends "res://scripts/story/mission.gd"
## C07 M04 — "The day you only pick two." Three cards, room for two this sprint: Alex's order memo
## feature, the payment module cleanup that would help Jiwoo, and Hana's night-alert noise.
## The card left out is remembered (flags.c07_dropped) and comes back in a later chapter.

const CARDS := {
	"feature": "alex",
	"refactor": "jiwoo",
	"ops": "hana",
}


func _init() -> void:
	id = "c07_04"
	chapter = 7
	day = 20
	issue = "NXR-074"
	title = t("두 개만 고르는 날", "The day you only pick two")
	objectives = [
		{"id": "pick", "app": "docs", "text": t("Docs에서 이번 스프린트 카드 두 개 고르기", "Pick this sprint's two cards in Docs")},
	]
	hints = [
		t("세 개 다 하겠다고 하면 셋 다 반쯤 끝나요. 고르지 않은 카드는 사라지지 않고 나중에 돌아와요.", "Promise all three and all three end up half done. The card you leave isn't gone; it comes back later."),
	]
	forms_def = {
		"cards": {
			"title": t("이번 스프린트에 할 일", "This sprint"),
			"intro": t("팀이 이번 주에 쓸 수 있는 시간은 카드 두 장만큼이에요. 고르지 않은 카드는 백로그에 이유와 함께 남깁니다.",
				"The team has time for two cards this week. The one you leave goes to the backlog with a reason."),
			"submit": t("스프린트 확정", "Lock the sprint"),
			"slots": [
				{"id": "cards", "label": t("고를 카드 (두 장)", "Cards (pick two)"), "multi": true, "max": 2, "options": [
					{"id": "feature", "text": t("주문 메모 기능 — Alex: 판매자 다섯 곳이 요청", "Order memo feature — Alex: five sellers asked for it")},
					{"id": "refactor", "text": t("결제 모듈 정리 — 지우가 읽기 쉬운 코드로", "Payment module cleanup — code Jiwoo can read")},
					{"id": "ops", "text": t("야간 알림 줄이기 — Hana: 지난달 새벽 호출 11번", "Fewer night alerts — Hana: 11 pages last month")},
				]},
				{"id": "reason", "label": t("고르지 않은 카드에 남길 이유", "Reason left on the card you skip"), "options": [
					{"id": "when", "text": t("언제 다시 볼지 날짜를 적는다", "Write when we'll look at it again")},
					{"id": "none", "text": t("이유는 따로 적지 않는다", "No reason")},
				]},
			],
		},
	}


func begin() -> void:
	Game.set_time(9 * 60 + 30)
	Game.add_issue(issue, title, "planning", Game.L("나", "me"), "progress")
	say("alex", t("이번 주 카드가 세 장인데 시간은 두 장만큼이에요. 이번엔 당신이 골라 줘요. 이유도 같이요.",
		"Three cards this week, time for two. You pick this time, with your reasons."))


func judge_form(_form_id: String, picks: Dictionary) -> Array:
	var notes: Array = []
	if FormRules.picked(picks, "cards").size() != 2:
		notes.append(t("Alex: 딱 두 장이에요. 세 장을 고르면 셋 다 반쯤 끝나요.", "Alex: Exactly two. Pick three and all three end up half done."))
	if FormRules.picked(picks, "reason") == ["none"]:
		notes.append(t("Hana: 이유 없이 빠진 카드는 다시 안 돌아와요. 언제 볼지만이라도 적어 줘요.", "Hana: A card dropped without a reason never comes back. At least write when we'll look again."))
	return notes


func on_form_accepted(_form_id: String, picks: Dictionary) -> void:
	var chosen: Array = FormRules.picked(picks, "cards")
	var dropped := ""
	for card in CARDS:
		if not chosen.has(card):
			dropped = card
	Game.state["flags"]["c07_cards"] = chosen.duplicate()
	Game.state["flags"]["c07_dropped"] = dropped
	complete("pick")
	for card in chosen:
		var who: String = CARDS[card]
		if Game.state["rel"].has(who):
			Game.relate(who, {"agree": 3})
	var owner: String = CARDS.get(dropped, "")
	match dropped:
		"feature":
			say("alex", t("메모 기능은 다음 분기로 넘길게요. 판매자들한테는 제가 날짜를 말해 둘게요.", "The memo feature moves to next quarter. I'll give the sellers a date."))
		"refactor":
			say("jiwoo", t("결제 모듈은 제가 주석부터 달아 볼게요. 정리는 나중에 같이 해요!", "I'll start by adding comments to the payment module. Let's clean it up together later!"))
		"ops":
			say("hana", t("알겠어요. 대신 새벽 알림이 또 쌓이면 그 카드가 먼저예요. 날짜 적어 둘게요.", "Okay. If the night pages pile up again, that card goes first. I'll note the date."))
	if owner != "" and Game.state["rel"].has(owner):
		Game.relate(owner, {"agree": -1})
	finish()
