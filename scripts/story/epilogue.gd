extends RefCounted
## Ending composer (roadmap 3.6). Reads what the player actually did and assembles the ending:
## one career scene (of 7) + one service afterword (of 3) + 4–6 colleague lines + one life line +
## the last look at the desk. Inputs: employer, career_focus, atlas_outcome, the evidence record,
## storyline results, team trust and the life record (condition, money, slacking).
## Until chapters 7–12 exist this is reached from the chapter 6 ending and marked `provisional`;
## the same composer will close chapter 12. Pure: compose() reads state and writes nothing.

const Evidence := preload("res://scripts/story/evidence.gd")
const DeskItems := preload("res://scripts/room/desk_items.gd")

static func t(ko: String, en: String) -> Dictionary:
	return {"ko": ko, "en": en}


## Career scenes, first matching rule wins (order matters).
const CAREERS := ["mentor", "lead_here", "lead_elsewhere", "technical_here", "technical_elsewhere", "own_path", "steady"]
const CAREER_TEXT := {
	"mentor": {"title": {"ko": "다음 사람을 키우는 자리", "en": "Raising the next one"},
		"body": {"ko": "지우가 혼자 끝낸 PR이 팀 위키의 예시가 됐다. 새로 온 사람의 첫 PR 리뷰는 이제 당신 몫이다. 고쳐 주는 대신 어디를 볼지 적는다.",
			"en": "Jiwoo's solo PR became the Wiki's example. New hires' first reviews are yours now. You write where to look instead of fixing it."}},
	"lead_here": {"title": {"ko": "NEXORA에서 팀을 맡다", "en": "Leading a team at NEXORA"},
		"body": {"ko": "커머스팀의 다음 분기 계획표 맨 위에 당신 이름이 있다. 코드는 덜 쓰고, 누가 무엇을 맡을지 더 오래 고민한다.",
			"en": "Your name sits at the top of the commerce team's next-quarter plan. You write less code and think longer about who owns what."}},
	"lead_elsewhere": {"title": {"ko": "Brightloop에서 팀을 맡다", "en": "Leading a team at Brightloop"},
		"body": {"ko": "인수팀은 이제 당신이 정한 대조 절차로 판매자를 받는다. Raon은 여전히 \"범위부터\"라고 말하고, 당신은 그 말을 회의록 첫 줄에 적는다.",
			"en": "The receiving team onboards sellers with the reconciliation you set up. Raon still says \"scope first\", and you put it on the first line of the notes."}},
	"technical_here": {"title": {"ko": "NEXORA에서 깊이 파는 사람", "en": "The deep specialist at NEXORA"},
		"body": {"ko": "결제와 주문 사이의 경계는 이제 당신이 가장 잘 안다. 장애가 나면 사람들이 먼저 당신의 운영 문서를 연다.",
			"en": "You know the line between payments and orders better than anyone. When something breaks, people open your runbook first."}},
	"technical_elsewhere": {"title": {"ko": "Brightloop에서 깊이 파는 사람", "en": "The deep specialist at Brightloop"},
		"body": {"ko": "두 회사의 주문 기록을 모두 읽을 수 있는 사람은 많지 않다. 이관이 필요한 팀은 당신에게 먼저 묻는다.",
			"en": "Few people can read both companies' order records. Teams planning a transfer ask you first."}},
	"own_path": {"title": {"ko": "퇴근 뒤의 책상", "en": "The desk after hours"},
		"body": {"ko": "낮에는 회사 일을 하고, 밤에는 직접 만든 작은 서비스를 돌본다. 사용자는 아직 적지만 모두 이름을 안다.",
			"en": "Company work by day, your own small service by night. Few users yet, but you know each of them by name."}},
	"steady": {"title": {"ko": "아직 정하지 않은 채로", "en": "Not decided yet"},
		"body": {"ko": "리드가 될지, 한 분야를 깊이 팔지 아직 정하지 않았다. 대신 오늘 맡은 일은 끝까지 맡는다. 그것만으로도 팀은 당신을 찾는다.",
			"en": "Lead or specialist, you haven't decided. You do finish what you take on, and that is why the team keeps asking for you."}},
}

const SERVICES := ["stable", "restored", "fragile"]
const SERVICE_TEXT := {
	"stable": {"ko": "Commerce Cloud는 그 뒤로 같은 주문을 두 번 만들지 않았다. 대조 보고서는 매주 0건으로 끝난다.",
		"en": "Commerce Cloud never made the same order twice again. The weekly reconciliation report ends at zero."},
	"restored": {"ko": "한 번은 다시 무너졌다. 하지만 되돌리는 절차가 있었고, 판매자들은 다음 날 아침 평소처럼 주문을 받았다.",
		"en": "It broke once more. There was a way back, and sellers took orders as usual the next morning."},
	"fragile": {"ko": "중복 주문은 가끔 다시 나온다. 누군가 고객 문의를 받을 때마다, 당신이 남긴 재현 절차가 위키에서 다시 열린다.",
		"en": "Duplicate orders still turn up now and then. Each time a customer writes in, someone reopens the reproduction steps you left in the Wiki."},
}

## Teammates who can appear, in order of who the player is likely to know best.
const TEAM := ["daniel", "mina", "alex", "sophie", "jiwoo", "raon", "hana", "yuri", "taeseok"]


func compose() -> Dictionary:
	var ev = Story.evidence
	var flags: Dictionary = Game.state["flags"]
	var employer := "brightloop" if String(flags.get("employer", "nexora")) == "brightloop" else "nexora"
	var focus: String = ev.grade("career_focus") if ev.grade("career_focus") != "" else "undecided"
	var career := career_scene(employer, focus)
	var service := service_scene()
	return {
		"provisional": Game.chapter() < 12,
		"chapter": Game.chapter(),
		"employer": employer,
		"focus": focus,
		"career": career,
		"career_text": CAREER_TEXT[career],
		"service": service,
		"service_text": SERVICE_TEXT[service],
		"colleagues": colleague_lines(),
		"life": life_line(),
		"desk": desk_line(),
		"record": record_lines(),
	}


func career_scene(employer: String, focus: String) -> String:
	var ev = Story.evidence
	# Chapter 12's fourth-year talk names the path outright; it wins over what the record suggests.
	var path := String(Game.state["flags"].get("c12", {}).get("path", ""))
	var away := employer == "brightloop"
	match path:
		"lead":
			return "lead_elsewhere" if away else "lead_here"
		"technical":
			if ev.grade("mentoring_evidence") == "independent":
				return "mentor"
			return "technical_elsewhere" if away else "technical_here"
		"move":
			# Moving on: the role you grew into, at the other company.
			if focus == "lead":
				return "lead_here" if away else "lead_elsewhere"
			return "technical_here" if away else "technical_elsewhere"
		"small":
			return "own_path"
		"rest":
			return "steady"
	if ev.grade("mentoring_evidence") == "independent" and focus != "lead":
		return "mentor"
	if focus == "lead":
		return "lead_elsewhere" if employer == "brightloop" else "lead_here"
	if focus == "technical":
		return "technical_elsewhere" if employer == "brightloop" else "technical_here"
	# A game made in the arcade studio after hours is the side-project path.
	if Story.career != null and Story.career.unlocked("game_dev"):
		return "own_path"
	return "steady"


func service_scene() -> String:
	var ev = Story.evidence
	if ev.grade("atlas_outcome") == "restored":
		return "restored"
	if ev.grade("atlas_outcome") in ["complete", "phased"] and ev.at_least("idempotency_evidence", "concurrent"):
		return "stable"
	if ev.at_least("idempotency_evidence", "concurrent") and ev.at_least("ledger_evidence", "reconciled"):
		return "stable"
	if ev.grade("ledger_evidence") != "" or ev.grade("recovery_plan") == "supported":
		return "restored"
	return "fragile"


## 4–6 lines, one per teammate the player actually worked with (has a trust score), best known first.
func colleague_lines() -> Array:
	var rel: Dictionary = Game.state["rel"]
	var known: Array = TEAM.filter(func(id: String) -> bool: return rel.has(id))
	known.sort_custom(func(a: String, b: String) -> bool: return _closeness(a) > _closeness(b))
	var lines: Array = []
	for id in known.slice(0, 6):
		lines.append({"npc": id, "text": _colleague(id)})
	return lines


func _closeness(id: String) -> int:
	return Game.rel(id, "close") + Game.rel(id, "tech") + Game.rel(id, "work")


func _colleague(id: String) -> Dictionary:
	var name := Game.npc_name(id)
	var trust := (Game.rel(id, "tech") + Game.rel(id, "work")) / 2
	if trust >= 60:
		return {"ko": "%s 님은 아직도 어려운 일이 오면 당신에게 먼저 메시지를 보낸다." % name,
			"en": "%s still messages you first when something hard comes in." % name}
	if trust >= 35:
		return {"ko": "%s 님과는 가끔 점심을 먹는다. 일 이야기는 절반쯤만 한다." % name,
			"en": "You and %s still have lunch now and then, and only half of it is about work." % name}
	return {"ko": "%s 님과는 같은 채널에 있지만, 대화는 리뷰 댓글로만 남아 있다." % name,
		"en": "You and %s share a channel, but the conversation lives only in review comments." % name}


func life_line() -> Dictionary:
	if String(Game.state["flags"].get("c12", {}).get("path", "")) == "rest":
		return t("한 달을 쉬었다. 알림을 끄고, 미뤄 둔 사람들을 만났다. 돌아온 첫날 책상은 그대로였다.",
			"You took the month. Notifications off, the people you'd put off, finally. On the first day back, the desk was just as you left it.")
	if Game.stat("caught_slacking") >= 3:
		return t("일하는 척하는 법보다 쉬는 법을 먼저 배웠다. 요즘은 쉴 때 그냥 쉰다고 말한다.",
			"You learned to rest before you learned to look busy. These days you just say you're taking a break.")
	if Game.condition() < 50:
		return t("한동안 퇴근이 늦었다. 지금은 일정표에 퇴근 시간을 먼저 적어 둔다.",
			"For a while you left late every night. Now the end of the day goes on the calendar first.")
	if Game.money() >= 500000:
		return t("첫 월급으로 산 키보드는 아직 책상 위에 있다. 통장에는 다음 이사를 위한 돈이 조금 모였다.",
			"The keyboard from your first paycheck is still on the desk, and there's a little saved for the next move.")
	return t("아침 아홉 시에 모니터를 켜는 일이 이제는 익숙하다. 커피는 여전히 한 잔이다.",
		"Turning the monitor on at nine is routine now. Still one coffee.")


## The last look at the desk: what is on it, in words (a rendered image comes with chapter 12).
func desk_line() -> Dictionary:
	var given := String(Game.state["flags"].get("c12", {}).get("gift", {}).get("item", ""))
	var names_ko: Array = []
	var names_en: Array = []
	for slot in ["keyboard", "mug", "plant"]:
		var it := DeskItems.equipped(slot)
		if not it.is_empty() and String(it.get("id", "")) != given:
			names_ko.append(String(it["name"]["ko"]))
			names_en.append(String(it["name"]["en"]))
	for p in DeskItems.placed():
		var it := DeskItems.item(String(p["id"]))
		if not it.is_empty() and String(p["id"]) != given:
			names_ko.append(String(it["name"]["ko"]))
			names_en.append(String(it["name"]["en"]))
	var line := {"ko": "마지막으로 본 책상: " + ", ".join(names_ko) + ".", "en": "The desk, one last look: " + ", ".join(names_en) + "."}
	var gift: Dictionary = Game.state["flags"].get("c12", {}).get("gift", {})
	if not gift.is_empty():
		var it := DeskItems.item(String(gift.get("item", "")))
		var what: Dictionary = it["name"] if not it.is_empty() else t("손으로 쓴 메모", "A handwritten note")
		var who := Game.npc_name(String(gift.get("to", "")))
		line.ko += " %s은(는) 이제 %s 님의 책상에 있다." % [String(what["ko"]), who]
		line.en += " %s now sits on %s's desk." % [String(what["en"]), who]
	return line


## The evidence record as short "name: grade" lines, for the closing screen.
func record_lines() -> Array:
	var ev = Story.evidence
	var out: Array = []
	for key in Evidence.ORDER:
		if ev.grade(key) == "":
			continue
		var info: Dictionary = Evidence.KEYS[key]
		out.append({"ko": "%s · %s" % [info["name"]["ko"], ev.label(key)["ko"]], "en": "%s · %s" % [info["name"]["en"], ev.label(key)["en"]]})
	return out
