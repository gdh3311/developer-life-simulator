extends "res://scripts/story/mission.gd"
## C08 M03 — "Another seller's words." A seller saw another seller's holiday notice above their own
## product: the notice cache (written in the pilot, modelled on chapter 5's price cache) keys by the
## product slug alone, and slugs repeat across sellers. Reproduce it with a test that fails on the
## shipped code, then fix the key. Hidden CI also rejects a naive `seller:slug` key (an ID with ':'
## collides) and checks that a reproduction test that mixes sellers exists. Nakyung (security) joins.

const FILE := "src/sellers/notice_cache.ts"
const OWN_TEST := "notice_cache.test.ts"


func _init() -> void:
	id = "c08_03"
	chapter = 8
	day = 22
	issue = "SEC-014"
	title = t("다른 판매자의 문구", "Another seller's words")
	objectives = [
		{"id": "sync", "text": t("main 최신화로 공지 캐시 받기", "Update main to get the notice cache")},
		{"id": "repro", "text": t("다른 판매자의 공지가 보이는 재현 테스트 쓰기 (지금 코드에서 실패)", "Write a reproduction test where another seller's notice shows (fails on the current code)")},
		{"id": "fix", "text": t("캐시 키를 고치고 모든 테스트 통과", "Fix the cache key and pass every test")},
		{"id": "pr", "text": t("수정 PR 만들기", "Open the fix PR")},
		{"id": "ci", "text": t("추가 CI 검증 통과", "Pass the additional CI checks")},
		{"id": "merged", "text": t("오나경의 검토와 병합", "Nakyung reviews and merges")},
	]
	hints = [
		t("Wiki '판매자 데이터 분리'를 보세요. 캐시 키에 무엇이 빠졌나요? 두 판매자가 같은 상품 주소(tea-set)를 쓰면 어떻게 되나요?", "See the Wiki 'Seller data separation'. What's missing from the cache key? What happens when two sellers use the same slug (tea-set)?"),
		t("키를 'seller:slug'로 이어 붙이면 판매자 ID에 ':'가 들어갈 때 다시 겹쳐요. 정책 3번을 보세요.", "Joining the key as 'seller:slug' collides again when a seller ID contains ':'. See rule 3 of the policy."),
	]


func begin() -> void:
	Game.set_time(maxi(Game.minutes(), 15 * 60 + 20))
	Game.add_issue(issue, title, "security", Game.L("나", "me"), "progress")
	if not Game.state["rel"].has("nakyung"):
		Game.state["rel"]["nakyung"] = {"tech": 25, "work": 20, "close": 10, "agree": 25}
	if not data().get("_prepared", false):
		await Workspace.bot_commit("ai", "main", {
			"src/sellers/notice_cache.ts": Workspace.content("c08/notice_cache.ts"),
			"tests/notice_cache.test.ts": Workspace.content("c08/notice_cache.test.ts"),
		}, "feat(sellers): cache seller notices for product pages")
		if not is_current():
			return
		data()["_prepared"] = true
	if not once("_intro"):
		return
	say("nakyung", t("안녕하세요, 보안팀 오나경입니다. 신고가 하나 들어왔어요. '해오름' 판매자 상품 위에 '달빛상점'의 휴가 공지가 떴대요. 공지 캐시는 시범 기간에 AICode가 쓴 코드고요.",
		"Hi, I'm Nakyung Oh from security. We got a report: Moonlight's holiday notice showed up above a product of another seller, Sunrise. The notice cache was written by AICode during the pilot."))
	await wait(1.0)
	if not is_current():
		return
	var focus: String = Story.evidence.grade("career_focus")
	if focus == "lead":
		say("nakyung", t("리드시면 사람을 붙이셔도 되지만, 이건 키 설계라 재현은 직접 봐 주셨으면 해요. 순서는 재현, 최소 수정, 노출 범위예요. 범위는 내일 로그로 같이 봐요.",
			"As a lead you could hand this off, but it's a key design issue, so I'd like you to reproduce it yourself. Order: reproduce, minimal fix, scope of exposure. We'll look at scope in the logs tomorrow."))
	else:
		say("nakyung", t("순서는 재현, 최소 수정, 노출 범위예요. 재현 테스트부터 부탁해요. 지금 코드에서 실패해야 재현이에요. 범위는 내일 로그로 같이 봐요.",
			"Order: reproduce, minimal fix, scope of exposure. Start with a reproduction test. It only counts if it fails on the current code. We'll look at scope in the logs tomorrow."))


func hidden_tests() -> Dictionary:
	return load_tests("c08_03")


func review(p: Dictionary) -> void:
	CodeHub.review(p["id"], "nakyung", "approved", t("재현 테스트가 지금 코드에서 실패하고, 키가 판매자 단위로 나뉘었네요. ':' 충돌도 막혔고요. 승인합니다.",
		"The reproduction fails on the old code, and the key is split per seller. The ':' collision is closed too. Approved."))


func on_event(kind: String, d: Dictionary) -> void:
	match kind:
		"tests":
			if not FileAccess.file_exists(Workspace.resolve(FILE)):
				return
			complete("sync")
			await _judge(bool(d.get("ok", false)))
		"ci":
			if int(d["pr"]) == int(data().get("pr", 0)) and not d["ok"] and once("_nakyung_ci"):
				var failures: Array = pr()["ci"]["failures"]
				if failures.any(func(f: Dictionary) -> bool: return String(f["name"]).contains(":")):
					CodeHub.comment(int(d["pr"]), "nakyung", t("판매자 ID가 'a:b'이고 상품이 'c'인 경우와, 'a'와 'b:c'인 경우가 같은 키가 돼요. 실제 ID에 ':'가 들어간 판매자가 있어요.",
						"Seller 'a:b' with product 'c' and seller 'a' with 'b:c' end up with the same key. Some real seller IDs contain ':'."))
		"pr_merged":
			if int(d["pr"]) == int(data().get("pr", 0)):
				if once("_merge_reward"):
					Game.relate("nakyung", {"tech": 5, "agree": 3})
				await wait(1.0)
				if not is_current():
					return
				say("nakyung", t("배포 확인했어요. 이제 남은 건 '어디까지 보였나'예요. 내일 로그를 같이 재생해 봐요. 숫자는 확인된 것만 써요.",
					"Deployed. What's left is 'how far did it show?'. Let's replay the logs together tomorrow. We only write numbers we've confirmed."))
				finish()


func _judge(all_ok: bool) -> void:
	if not is_done("repro"):
		var r := await probe_tests({FILE: Workspace.content("c08/notice_cache.ts")}, [OWN_TEST])
		if not is_current():
			return
		if not r.get("ran", false):
			return
		if int(r.get("failed", 0)) == 0:
			if once("_no_repro"):
				say("nakyung", t("이 테스트는 지금 코드에서도 통과해요. 두 판매자가 같은 상품 주소로 공지를 읽게 해 보세요.",
					"This test passes on the current code too. Have two sellers read notices with the same slug."))
			return
		complete("repro")
		say("nakyung", t("재현됐어요. 이 테스트가 이제 사고 기록의 첫 줄이에요.", "Reproduced. That test is now the first line of the incident record."))
	if all_ok and is_done("repro") and Workspace.read_file(FILE).strip_edges() != Workspace.content("c08/notice_cache.ts").strip_edges():
		complete("fix")
