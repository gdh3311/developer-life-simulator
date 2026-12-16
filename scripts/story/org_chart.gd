extends RefCounted
## Chapter 9's reorganization: the work our old team carried, where its alerts and approvals point
## after the reorg, and how many hours a week each piece costs. State lives in flags.c09_org:
## { marks: [card ids marked as gaps], gaps: [accepted gap list], approver, plan: {card: {owner, level}},
##   corrected: bool (the chapter 8 converter hours were fixed with measured review time) }.

static func t(ko: String, en: String) -> Dictionary:
	return {"ko": ko, "en": en}


const DISSOLVED := {"ko": "커머스 경험팀 (해체)", "en": "Commerce Experience (dissolved)"}
const PLATFORM := {"ko": "주문·결제 플랫폼팀", "en": "Orders & Payments Platform"}

## gap: the truth for M01. hours: weekly cost per level for M02 (absent level = not offered).
const CARDS := [
	{"id": "dup_orders", "origin": {"ko": "2장", "en": "Ch. 2"},
		"title": {"ko": "중복 주문 방지 (멱등 키)", "en": "Duplicate order guard (idempotency keys)"},
		"team": PLATFORM, "alerts": {"ko": "#platform-oncall", "en": "#platform-oncall"}, "approver": {"ko": "나", "en": "Me"},
		"gap": false, "hours": {"keep": 3, "shrink": 2}},
	{"id": "preorder_sms", "origin": {"ko": "3장", "en": "Ch. 3"},
		"title": {"ko": "예약 상품 입고 알림 문자", "en": "Pre-order restock text messages"},
		"team": DISSOLVED, "alerts": {"ko": "#commerce-exp (보관됨)", "en": "#commerce-exp (archived)"}, "approver": {"ko": "커머스 경험팀 리드 (공석)", "en": "Commerce Experience lead (vacant)"},
		"gap": true, "hours": {"keep": 4, "shrink": 1, "stop": 0}},
	{"id": "price_cache", "origin": {"ko": "5장", "en": "Ch. 5"},
		"title": {"ko": "가격 캐시", "en": "Price cache"},
		"team": PLATFORM, "alerts": {"ko": "#platform-oncall", "en": "#platform-oncall"}, "approver": {"ko": "나", "en": "Me"},
		"gap": false, "hours": {"keep": 4, "shrink": 2}},
	{"id": "notice_cache", "origin": {"ko": "8장", "en": "Ch. 8"},
		"title": {"ko": "판매자 공지 캐시", "en": "Seller notice cache"},
		"team": {"ko": "판매자 도구팀", "en": "Seller Tools"}, "alerts": {"ko": "#seller-tools", "en": "#seller-tools"}, "approver": {"ko": "오나경", "en": "Nakyung Oh"},
		"gap": false},
	{"id": "legacy_export", "origin": {"ko": "8장", "en": "Ch. 8"},
		"title": {"ko": "레거시 내보내기 변환기", "en": "Legacy export converters"},
		"team": {"ko": "자동화 시범팀 (종료)", "en": "Automation pilot (ended)"}, "alerts": {"ko": "#ai-pilot (보관됨)", "en": "#ai-pilot (archived)"}, "approver": {"ko": "—", "en": "—"},
		"gap": true, "hours": {"keep": 5, "shrink": 2, "stop": 0}},
	{"id": "refund_report", "origin": {"ko": "4장", "en": "Ch. 4"},
		"title": {"ko": "주간 환불 정산 리포트", "en": "Weekly refund settlement report"},
		"team": PLATFORM, "alerts": {"ko": "#commerce-exp (보관됨)", "en": "#commerce-exp (archived)"}, "approver": {"ko": "Mina", "en": "Mina"},
		"gap": true, "hours": {"keep": 3, "shrink": 1, "stop": 0}},
	{"id": "deploy_approval", "origin": {"ko": "1장", "en": "Ch. 1"},
		"title": {"ko": "운영 배포 승인", "en": "Production deploy approval"},
		"team": PLATFORM, "alerts": {"ko": "#platform-oncall", "en": "#platform-oncall"}, "approver": {"ko": "커머스 경험팀 리드 (공석)", "en": "Commerce Experience lead (vacant)"},
		"gap": true},
	{"id": "tool_policy", "origin": {"ko": "8장", "en": "Ch. 8"},
		"title": {"ko": "AI 도구 정책 문서", "en": "AI tool policy document"},
		"team": PLATFORM, "alerts": {"ko": "— (문서라 호출 없음)", "en": "— (a document; no paging)"}, "approver": {"ko": "나 · 판매자 데이터는 오나경", "en": "Me · seller data: Nakyung"},
		"gap": false, "hours": {"keep": 1}},
]
## M01 feedback per card: a missed gap / a card wrongly marked.
const MISSED := {
	"preorder_sms": {"ko": "Alex: 입고 알림 문자는 팀이 해체됐어요. 실패 알림도 보관된 채널로 가요.", "en": "Alex: The restock texts belonged to a dissolved team. Their alerts go to an archived channel."},
	"legacy_export": {"ko": "Alex: 시범팀은 끝났지만 변환기는 아직 이관에 쓰여요. 알림 받는 곳이 없어요.", "en": "Alex: The pilot ended, but the converters still run the migration. No one gets their alerts."},
	"refund_report": {"ko": "Alex: 정산 리포트는 담당 팀은 맞는데, 실패 알림이 보관된 채널로 가요. 아무도 못 봐요.", "en": "Alex: The settlement report has the right team, but its failure alerts go to an archived channel. Nobody sees them."},
	"deploy_approval": {"ko": "Alex: 배포 승인 버튼을 누를 수 있는 자리가 공석이에요. 금요일 배포가 멈춰요.", "en": "Alex: The person who can press the deploy approval button is a vacant seat. Friday's deploy would stall."},
}
const WRONG := {
	"notice_cache": {"ko": "나경: 공지 캐시는 판매자 도구팀으로 옮겼고 승인은 제가 해요. 공백이 아니에요.", "en": "Nakyung: The notice cache moved to Seller Tools and I approve it. That's not a gap."},
	"tool_policy": {"ko": "Alex: 정책 문서는 호출할 알림이 없어도 돼요. 담당과 승인자가 있어요.", "en": "Alex: A policy document doesn't need paging. It has an owner and an approver."},
	"dup_orders": {"ko": "Alex: 중복 주문 방지는 플랫폼 당번 채널로 가고 승인자도 있어요.", "en": "Alex: The duplicate order guard pages platform on-call and has an approver."},
	"price_cache": {"ko": "Alex: 가격 캐시는 플랫폼 당번 채널로 가고 승인자도 있어요.", "en": "Alex: The price cache pages platform on-call and has an approver."},
}
const PEOPLE := ["me", "mina", "jiwoo"]
const LEVELS := ["keep", "shrink", "stop"]
## What the chapter 8 dashboard said the converters cost (writing time only).
const REPORTED_LEGACY_KEEP := 1


static func state() -> Dictionary:
	var flags: Dictionary = Game.state["flags"]
	if not flags.has("c09_org"):
		flags["c09_org"] = {"marks": [], "plan": {}}
	return flags["c09_org"]


static func card(id: String) -> Dictionary:
	for c in CARDS:
		if c["id"] == id:
			return c
	return {}


static func plan_cards() -> Array:
	return CARDS.filter(func(c: Dictionary) -> bool: return c.has("hours"))


static func true_gaps() -> Array:
	return CARDS.filter(func(c: Dictionary) -> bool: return c["gap"]).map(func(c: Dictionary) -> String: return c["id"])


## The chapter 8 report left out review time: until it is corrected, the converters look cheap.
static func uses_reported_hours() -> bool:
	return String(Game.state["flags"].get("c08_report", {}).get("grade", "")) == "inflated" and not state().get("corrected", false)


static func hours(id: String, level: String) -> int:
	var h: Dictionary = card(id).get("hours", {})
	if id == "legacy_export" and level == "keep" and uses_reported_hours():
		return REPORTED_LEGACY_KEEP
	return int(h.get(level, 0))


## Hours a week each teammate can give to this work (at most 18 against 20 to keep everything). Jiwoo's first solo operations work depends on
## how chapter 7's mentoring went: taken over → a small slice, explained → more, independent → most.
static func capacity(person: String) -> int:
	match person:
		"me":
			return 7
		"mina":
			return 6
		"jiwoo":
			match Story.evidence.grade("mentoring_evidence"):
				"independent":
					return 5
				"explained":
					return 4
			return 2
	return 0


## Starting plan: everything still sits with me, except the report Mina approves.
static func default_plan() -> Dictionary:
	var plan := {}
	for c in plan_cards():
		plan[c["id"]] = {"owner": "mina" if c["id"] == "refund_report" else "me", "level": "keep"}
	return plan


static func plan() -> Dictionary:
	var s := state()
	if (s["plan"] as Dictionary).is_empty():
		s["plan"] = default_plan()
	return s["plan"]


static func load_of(p: Dictionary, person: String) -> int:
	var total := 0
	for id in p:
		if String(p[id]["owner"]) == person:
			total += hours(id, String(p[id]["level"]))
	return total


static func over_capacity(p: Dictionary) -> Array:
	return PEOPLE.filter(func(person: String) -> bool: return load_of(p, person) > capacity(person))


# --- Day 27 (M08): the first operating cycle ----------------------------------------------------
## Four checks on the board. Two always turn up a problem: the approve button still needs the old
## team's lead group, and something the table cut still behaves as before (a stopped job still runs,
## or a shrunk report's readers still expect the old cadence).
const CHECKS := ["restock", "approval", "cut", "alerts"]


static func cycle() -> Dictionary:
	var s := state()
	if not s.has("cycle"):
		s["cycle"] = {"checked": [], "fixed": []}
	return s["cycle"]


## The first card the table didn't keep, preferring one that was stopped.
static func cut_card() -> Dictionary:
	var p: Dictionary = state().get("plan", {})
	for level in ["stop", "shrink"]:
		for c in plan_cards():
			if String(p.get(c["id"], {}).get("level", "")) == level:
				return {"card": c, "level": level}
	return {}


static func problem(check: String) -> bool:
	return check == "approval" or (check == "cut" and not cut_card().is_empty())


static func check_result(check: String) -> Dictionary:
	match check:
		"restock":
			return t("입고 알림 문자: 모자이크에만 보내는 중 · 공지 30일 카운트다운", "Restock texts: Mosaic only · 30-day notice counting down")
		"approval":
			return t("배포 승인: 이름은 당신인데, CodeHub 보호 규칙이 아직 '커머스 경험팀 리드' 그룹을 요구해요. 승인 버튼이 회색이에요.",
				"Deploy approval: it's in your name, but the CodeHub protection rule still requires the 'Commerce Experience lead' group. The approve button is grey.")
		"cut":
			var cut := cut_card()
			if cut.is_empty():
				return t("줄인 일 없음", "Nothing was cut")
			if cut["level"] == "stop":
				return {"ko": "'%s'를 종료로 적었는데 야간 작업이 아직 돌아요." % cut["card"]["title"]["ko"], "en": "'%s' is marked stopped, but its nightly job still runs." % cut["card"]["title"]["en"]}
			return {"ko": "'%s'를 줄였는데 받는 쪽은 아직 예전 주기로 기다려요." % cut["card"]["title"]["ko"], "en": "'%s' was shrunk, but the people who use it still expect the old cadence." % cut["card"]["title"]["en"]}
		"alerts":
			return t("알림: 담당자별로 간다 · 월요일 오후 6건, 한 사람에게 몰린 건 없음", "Alerts: by owner · 6 pages Monday afternoon, none piled on one person")
	return {}


static func fix_label(check: String) -> Dictionary:
	if check == "approval":
		return t("나경에게 보호 규칙 변경 요청", "Ask Nakyung to update the protection rule")
	if cut_card().get("level", "") == "stop":
		return t("야간 작업 끄기", "Turn off the nightly job")
	return t("받는 쪽에 바뀐 주기 알리기", "Tell its readers about the new cadence")


static func cycle_done() -> bool:
	var c := cycle()
	for check in CHECKS:
		if not check in c["checked"] or (problem(check) and not check in c["fixed"]):
			return false
	return true
