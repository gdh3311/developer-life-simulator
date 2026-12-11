extends "res://scripts/story/mission.gd"
## C09 M04 — "Daniel's next seat." Daniel talks about what comes next. The path is Daniel's, set by what
## has piled up: if chapter 4 asked for faster reviews (daniel_tired) it's a planned break;
## with a close working relationship Daniel stays as the payments specialist, off the review queue;
## otherwise Daniel moves to another team. The player can't hold on: asking Daniel to stay just makes the
## talk heavier. Helping Daniel separate the bottleneck from the work he wants (or simply respecting
## the decision) opens the handoff form: who takes payment reviews and how Daniel's knowledge is kept.
## Records flags.c09_daniel {path, review}.

const TALK := "c09_daniel_talk"
const TALK_AGAIN := "c09_daniel_talk2"


func _init() -> void:
	id = "c09_04"
	chapter = 9
	day = 26
	issue = "NXR-094"
	title = t("Daniel의 다음 자리", "Daniel's next seat")
	objectives = [
		{"id": "talk", "app": "chat", "text": t("Daniel과 이야기하기", "Talk with Daniel")},
		{"id": "handoff", "app": "docs", "text": t("Docs에서 Daniel이 동의한 인수 범위 정하기", "Agree on what Daniel hands over in Docs")},
	]


## Decided by accumulated events, never by the player.
static func path() -> String:
	var flags: Dictionary = Game.state["flags"]
	if flags.has("c09_daniel"):
		return String(flags["c09_daniel"].get("path", ""))
	if flags.get("daniel_tired", false):
		return "rest"
	if int(Game.state["rel"].get("daniel", {}).get("close", 0)) >= 40:
		return "specialist"
	return "move"


static func close_enough() -> bool:
	return int(Game.state["rel"].get("daniel", {}).get("close", 0)) >= 25


func begin() -> void:
	Game.set_time(maxi(Game.minutes(), 9 * 60 + 30))
	Game.add_issue(issue, title, "people", Game.L("나", "me"), "progress")
	forms_def = {}
	if is_done("talk"):
		_open_form()
		return
	if Game.pending_choice(TALK) or Game.pending_choice(TALK_AGAIN):
		return
	if once("_intro"):
		say("daniel", t("어제 말한 거요. 커피 한 잔 할래요?", "About what I mentioned yesterday. Coffee?"))
		await wait(1.0)
		if not is_current():
			return
	_ask(TALK, true)


func _ask(key: String, with_hold: bool) -> void:
	var options := []
	if with_hold:
		options.append(["hold", t("가지 마세요. 우리 팀엔 Daniel이 필요해요.", "Don't go. This team needs you.")])
	options.append(["sort", t("뭐가 제일 지쳐요? 일 자체예요, 일이 Daniel에게만 몰리는 방식이에요?", "What wears you out most: the work itself, or how it all lands on you?")])
	options.append(["respect", t("어떤 결정이든 Daniel 몫이에요. 인수인계는 제가 같이 짤게요.", "Whatever you decide is yours. I'll plan the handoff with you.")])
	choice("daniel", t("요즘 리뷰 대기열이 거의 제 이름으로만 쌓여요. 다음 분기에 뭘 할지 정해야 할 것 같아요.",
		"Lately the review queue is almost all under my name. I think I need to decide what I do next quarter.") if key == TALK
		else t("...고마워요. 그래도 제가 정해야 하는 일이에요.", "...Thanks. Still, it's mine to decide."), key, options)


func on_event(kind: String, d: Dictionary) -> void:
	if kind != "choice" or not String(d.get("key", "")) in [TALK, TALK_AGAIN]:
		return
	match String(d.get("option", "")):
		"hold":
			Game.relate("daniel", {"close": -2})
			say("daniel", t("그 말이 제일 무거워요. 남아도 떠나도 누군가를 실망시키는 것 같아서요.",
				"That's the heaviest thing to hear. Staying or going, it feels like I let someone down."))
			_ask(TALK_AGAIN, false)
		"sort":
			Game.relate("daniel", {"close": 2, "agree": 2})
			_reveal(true)
		"respect":
			Game.relate("daniel", {"close": 1, "agree": 1})
			_reveal(false)


func _reveal(sorted: bool) -> void:
	if is_done("talk"):
		return
	var p := path()
	Game.state["flags"]["c09_daniel"] = {"path": p}
	complete("talk")
	if sorted and close_enough():
		say("daniel", t("일은 좋아요. 지치는 건 모든 결정이 제 리뷰를 기다리는 거예요.", "I like the work. What wears me out is every decision waiting on my review."))
	match p:
		"rest":
			say("daniel", t("석 달 쉬기로 했어요. 리뷰를 더 빨리 하자고 했던 그때부터 한 번도 제대로 쉰 적이 없더라고요. 계획된 휴식이에요.",
				"I'm taking three months off. Ever since we agreed I'd review faster, I've never really stopped. It's a planned break.") if close_enough()
				else t("석 달 쉬기로 했어요. 자세한 건 나중에요.", "I'm taking three months off. More another time."))
		"specialist":
			say("daniel", t("결제 쪽 전문 역할로 남아요. 정산 엔진이랑 어려운 장애만 보고, 일반 리뷰 대기열에서는 빠지기로 했어요.",
				"I'm staying as the payments specialist: the settlement engine and the hard incidents only. I'm leaving the general review queue."))
		"move":
			say("daniel", t("인프라팀으로 옮겨요. 거기서 하고 싶던 일이 있었어요." if close_enough() else "인프라팀으로 옮겨요.",
				"I'm moving to the infrastructure team. There's work there I've wanted to do." if close_enough() else "I'm moving to the infrastructure team."))
	_open_form()
	say("daniel", t("제 일 중에 누가 뭘 받을지, Docs에 같이 적어요.", "Let's write down in Docs who takes which of my work."),
		{"link": {"app": "docs", "label": t("인수 범위 열기", "Open the handoff scope")}})


func _open_form() -> void:
	forms_def = {"daniel_handoff": {
		"title": t("Daniel의 일 나누기", "Splitting Daniel's work"),
		"intro": t("Daniel이 직접 동의한 범위만 적어요. 결제 코드 리뷰와 환불 반올림 규칙, 정산 대조의 배경이 Daniel에게만 있어요.",
			"Write only what Daniel agrees to. Payment code reviews and the background of the refund rounding rules and reconciliation live only with Daniel."),
		"submit": t("Daniel에게 확인받기", "Confirm with Daniel"),
		"slots": [
			{"id": "review", "label": t("결제 코드 리뷰", "Payment code reviews"), "options": [
				{"id": "player", "text": t("내가 맡는다", "I take them")},
				{"id": "jiwoo", "text": t("지우가 맡는다", "Jiwoo takes them")},
				{"id": "daniel", "text": t("지금처럼 Daniel이 계속 본다", "Daniel keeps them as now")},
			]},
			{"id": "knowledge", "label": t("Daniel만 아는 배경", "What only Daniel knows"), "options": [
				{"id": "wiki", "text": t("Daniel과 두 시간 동안 위키에 정리한다", "Write it into the wiki with Daniel for two hours")},
				{"id": "ask_later", "text": t("필요할 때 Daniel에게 물어본다", "Ask Daniel when we need it")},
			]},
		],
	}}


func judge_form(_form_id: String, picks: Dictionary) -> Array:
	var notes: Array = []
	match String(FormRules.picked(picks, "review")[0]):
		"jiwoo":
			notes.append(t("Mina: 지우는 이번 주에 첫 운영 업무를 받았어요. 결제 리뷰까지는 아직 무거워요.",
				"Mina: Jiwoo just took their first operations work this week. Payment reviews are too much yet."))
		"daniel":
			notes.append(t("Daniel: 리뷰 대기열에서 빠지는 게 제가 정한 거예요.", "Daniel: Leaving the review queue is the thing I decided."))
	if FormRules.picked(picks, "knowledge") == ["ask_later"]:
		match path():
			"rest":
				notes.append(t("Daniel: 쉬는 동안은 연락을 안 받을 거예요. 지금 적어 둬요.", "Daniel: I won't take calls while I'm off. Let's write it down now."))
			"move":
				notes.append(t("Daniel: 인프라팀 일정이 먼저일 거예요. 지금 적어 둬요.", "Daniel: The infra team's schedule will come first. Let's write it down now."))
			_:
				notes.append(t("Daniel: 물어보면 답은 하겠지만, 그럼 또 제가 병목이에요.", "Daniel: I'd answer, but then I'm the bottleneck again."))
	return notes


func on_form_accepted(_form_id: String, _picks: Dictionary) -> void:
	Game.state["flags"]["c09_daniel"]["review"] = "player"
	complete("handoff")
	Game.advance(120)
	Game.relate("daniel", {"work": 3, "agree": 2})
	doc_comment("daniel_handoff", "daniel", t("환불 반올림 배경과 정산 대조 순서, 위키 '환불 계산'에 같이 붙였어요.",
		"The refund rounding background and the reconciliation order are on the wiki 'Refund calculation' page now."))
	if path() == "specialist":
		say("daniel", t("이제 제 이름이 리뷰 대기열에서 빠져요. 어려운 결제 장애는 그래도 불러 줘요.", "My name comes off the review queue now. Still call me for the hard payment incidents."))
	else:
		say("daniel", t("마지막 날 권한 정리는 Alex가 일정을 잡을 거예요. 고마워요, 진짜로.", "Alex will schedule the access cleanup for my last day. Thank you. Really."))
	finish()


func resume() -> void:
	if is_done("handoff"):
		finish()
		return
	await begin()
