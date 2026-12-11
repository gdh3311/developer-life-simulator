extends "res://scripts/story/mission.gd"
## C09 M06 — "Monday for the people who stayed." Alerts used to go to one phone, every time. The
## player rewrites route(): page the owner from the owner table (fallback: the team on-call channel)
## and don't page the same alert again within 10 minutes of the last page. Hidden CI catches a quiet
## window measured from the last alert (a continuing incident never pages again). Merging raises
## shared_ownership to assigned; if the player's own tests fail on the old router (probe_tests), to
## verified. Day 26's last task.

const SOURCE := "src/ops/alert_router.ts"
const TEST := "tests/alert_router.test.ts"
const Leaving := preload("res://scripts/story/missions/c09_05_last_day.gd")


func _init() -> void:
	id = "c09_06"
	chapter = 9
	day = 26
	issue = "NXR-096"
	title = t("남은 사람의 월요일", "Monday for the people who stayed")
	objectives = [
		{"id": "sync", "app": "pork", "text": t("main에서 알림 라우터 받기", "Pull the alert router from main")},
		{"id": "branch", "app": "pork", "text": t("작업 브랜치 만들기", "Create a working branch")},
		{"id": "tests", "app": "ide", "target": SOURCE, "text": t("담당자 기준 라우팅과 중복 호출 줄이기, npm test", "Route by owner, cut repeat pages, run npm test")},
		{"id": "pr", "app": "codehub", "text": t("PR 보내기", "Open a PR")},
		{"id": "ci", "app": "codehub", "text": t("계속되는 장애까지 CI로 확인", "Verify ongoing incidents in CI")},
		{"id": "merged", "app": "codehub", "text": t("검토와 병합", "Review and merge")},
	]
	hints = [
		t("Wiki '알림 라우팅'의 예시를 보세요. 0, 4, 8, 12분 알림은 0분과 12분에 불러요. 기준은 마지막 '호출'이에요.",
			"Read the example in the Wiki's 'Alert routing': alerts at 0, 4, 8 and 12 minutes page at 0 and 12. Measure from the last page."),
		t("내가 쓴 테스트가 예전 라우터에서 실패하는지 보면, 그 테스트가 진짜 무언가를 지키는지 알 수 있어요.",
			"If your own test fails on the old router, you know it actually guards something."),
	]


func _init_reviewer() -> void:
	default_reviewer = "mina" if Leaving.leaving() == "daniel" else "daniel"


func begin() -> void:
	_init_reviewer()
	Game.set_time(maxi(Game.minutes(), 15 * 60 + 30))
	Game.add_issue(issue, title, "operations", Game.L("나", "me"), "progress")
	if not data().get("_prepared", false):
		var ready := await Workspace.bot_commit("mina", "main", {
			SOURCE: Workspace.content("c09/alert_router.ts"),
			TEST: Workspace.content("c09/alert_router.test.ts"),
		}, "chore(ops): move alert routing into one module")
		if not is_current():
			return
		if not ready:
			say("mina", t("알림 라우터를 main에 올리지 못했어요. 저장소를 다시 연 뒤 이 업무를 재개해 주세요.", "I couldn't put the alert router on main. Reopen the workspace to retry this task."))
			return
		data()["_prepared"] = true
	if once("_intro"):
		var gone := Game.npc_name(Leaving.leaving())
		say("mina", t("월요일 아침인데 알림이 아직 %s 휴대폰으로 가요. 지난 월요일엔 같은 휴대폰이 41번 울렸대요." % gone,
			"It's Monday morning and alerts still go to %s's phone. Last Monday that phone rang 41 times." % gone))
		await wait(1.0)
		if not is_current():
			return
		var plan: Dictionary = preload("res://scripts/story/org_chart.gd").state().get("plan", {})
		var mine := plan.keys().filter(func(k: String) -> bool: return plan[k].get("owner", "") == "jiwoo")
		if not mine.is_empty():
			say("jiwoo", t("제가 맡은 쪽 알림은 저한테 오게 해 주세요. 놓치고 싶지 않아요.", "Please route the alerts for my piece to me. I don't want to miss them."))
		say("alex", t("표에 적은 담당자에게 가게 하고, 같은 알림으로 사람을 계속 깨우지 않게 해 줘요.",
			"Send them to the owners in our table, and stop waking people repeatedly for the same alert."),
			{"link": {"app": "wiki", "target": "routing", "label": t("알림 라우팅 규칙 보기", "Read the alert routing rules")}})


func hidden_tests() -> Dictionary:
	return load_tests("c09_06")


func review(p: Dictionary) -> void:
	_init_reviewer()
	CodeHub.review(p["id"], default_reviewer, "approved", t("담당자에게 가고, 같은 알림은 10분 간격으로만 불러요. 계속되는 장애도 다시 깨우네요. 병합합니다.",
		"It pages owners, repeats only every 10 minutes, and still wakes someone for an ongoing incident. Merging."))


func on_event(kind: String, detail: Dictionary) -> void:
	if kind == "pr_merged" and int(detail.get("pr", 0)) == int(data().get("pr", 0)):
		_wrap_up()


func resume() -> void:
	_init_reviewer()
	if not data().get("_prepared", false):
		await begin()
		if not is_current():
			return
	super.resume()


func _wrap_up() -> void:
	if not once("_wrapped"):
		return
	complete("merged")
	Story.evidence.raise("shared_ownership", "assigned", id)
	var probe := await probe_tests({SOURCE: Workspace.content("c09/alert_router.ts")}, ["alert_router.test.ts"])
	if not is_current():
		return
	var guarded: bool = probe.get("ran", false) and not probe.get("ok", true)
	Game.state["flags"]["c09_router"] = {"guarded": guarded}
	if guarded:
		Story.evidence.raise("shared_ownership", "verified", id)
		say("mina", t("당신 테스트를 예전 라우터에 돌려 봤더니 실패하네요. 이 규칙은 테스트가 지키고 있어요.",
			"I ran your tests against the old router and they fail. The tests guard this rule now."))
	Game.relate("mina", {"work": 2})
	Game.set_time(maxi(Game.minutes(), 17 * 60 + 40))
	say("alex", t("오늘 오후 알림: 담당자별로 6번, 한 사람에게 몰린 건 없어요.", "This afternoon's alerts: 6 pages split across owners, none piled on one person."))
	finish()
