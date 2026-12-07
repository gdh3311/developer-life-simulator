extends RefCounted
## Fictional, redacted records from the incident opened on Day 22.

const RECORDS := [
	{"id": "view", "time": "15:27", "ref": "R-071", "bucket": "confirmed",
		"label": {"ko": "지원팀 화면 확인", "en": "Support verified a page"},
		"body": {"ko": "해오름 상품 화면에 달빛상점 공지가 표시된 것을 지원팀이 화면으로 확인했다.", "en": "Support verified that a Sunrise product page displayed a Moonlight notice."}},
	{"id": "retry", "time": "15:27", "ref": "R-071", "bucket": "confirmed",
		"label": {"ko": "같은 요청의 두 번째 기록", "en": "Second record for the same request"},
		"body": {"ko": "지원 티켓과 화면 수집에 같은 요청 번호가 남았다. 첫 번째 화면을 뒷받침하는 기록이다.", "en": "The support ticket and page capture have the same request ID. This corroborates the first page."}},
	{"id": "lookup", "time": "15:31", "ref": "R-082", "bucket": "possible",
		"label": {"ko": "캐시 조회는 완료", "en": "Cache lookup completed"},
		"body": {"ko": "다른 판매자의 공지가 캐시 조회 결과에 있었다. 응답이 손님 화면에 표시됐는지는 기록에 없다.", "en": "A cache lookup returned another seller's notice. There is no record of it appearing on a shopper's screen."}},
	{"id": "gap", "time": "15:34–15:39", "ref": "—", "bucket": "unknown",
		"label": {"ko": "기록 수집 중단", "en": "Collection gap"},
		"body": {"ko": "수집기가 재시작되면서 이 구간의 요청 기록이 남지 않았다. 어떤 화면이 표시됐는지 대조할 수 없다.", "en": "The collector restarted and recorded no requests in this interval. There is no record to compare with a displayed page."}},
]
const CONFIG := "config/notice_rollout.json"
const STARTER := "{\n  \"enabledSellers\": [],\n  \"observer\": \"\",\n  \"rollbackOn\": \"\"\n}\n"
const WINDOW := "10:00"


static func state() -> Dictionary:
	var flags: Dictionary = Game.state["flags"]
	if not flags.has("c08_notice"):
		flags["c08_notice"] = {}
	return flags["c08_notice"]


static func confirmed_requests() -> int:
	var seen := {}
	for record in RECORDS:
		if record["bucket"] == "confirmed":
			seen[record["ref"]] = true
	return seen.size()
