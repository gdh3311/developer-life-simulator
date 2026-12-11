extends "res://scripts/story/mission.gd"
## C09 M03 — "The feature with no off switch." Chapter 3's pre-order restock texts always send: there
## is no way to turn them off. Docs: who really uses it (the core seller), the plan (keep it for that
## seller and end after a notice period, or switch it off today), the notice length and the
## alternative. Then a real PR: shouldSend() gets on / limited / off and the notice period, and
## config/restock_sms.json limits it to the core seller. Hidden CI catches a version that forgets the
## notice period; Daniel checks the config matches Docs. With chapter 3's beta record (Mosaic), the
## core users are named right in the form.

const CONFIG := "config/restock_sms.json"
const SOURCE := "src/preorder/restock_sms.ts"
const TEST := "tests/restock_sms.test.ts"
const ALLOWED := [CONFIG, SOURCE]


func _init() -> void:
	id = "c09_03"
	chapter = 9
	day = 25
	issue = "NXR-093"
	title = t("종료 버튼이 없는 기능", "The feature with no off switch")
	objectives = [
		{"id": "plan", "app": "docs", "text": t("Docs에서 입고 알림 문자 종료 계획 정하기", "Plan the restock text sunset in Docs")},
		{"id": "sync", "app": "pork", "text": t("main에서 입고 알림 코드와 설정 받기", "Pull the restock text code and config from main")},
		{"id": "branch", "app": "pork", "text": t("작업 브랜치 만들기", "Create a working branch")},
		{"id": "tests", "app": "ide", "target": SOURCE, "text": t("끄는 설정을 코드에 넣고 npm test 실행", "Add the off switch to the code and run npm test")},
		{"id": "pr", "app": "codehub", "text": t("PR 보내기", "Open a PR")},
		{"id": "ci", "app": "codehub", "text": t("공지 기간까지 CI로 확인", "Verify the notice period in CI")},
		{"id": "merged", "app": "codehub", "text": t("Daniel 검토와 병합", "Daniel reviews and merges")},
	]
	hints = [
		t("Wiki '기능 단계 종료'의 mode 세 가지와 noticeDays 예시를 보세요. 29일째까지 보내고 30일째부터 멈춰요.",
			"Read the three modes and the noticeDays example in the Wiki's 'Sunsetting a feature': send through day 29, stop on day 30."),
		t("설정 파일의 판매자 목록과 공지 기간은 Docs에서 정한 것과 같아야 해요.", "The seller list and notice period in the config must match what you set in Docs."),
	]
	forms_def = {"sunset": _form()}


static func beta_record() -> bool:
	return "mosaic" in (Game.state["flags"].get("c03_beta", []) as Array)


func _form() -> Dictionary:
	var mosaic := t("모자이크 마켓 · 월 310건", "Mosaic Market · 310 a month")
	if beta_record():
		mosaic = t("모자이크 마켓 · 월 310건 · 예약 판매 베타 기록: 해외(UTC+7) 판매자 41곳이 마감 알림 대신 이 문자로 입고를 확인",
			"Mosaic Market · 310 a month · Pre-order beta record: 41 overseas (UTC+7) sellers rely on these texts for restocks")
	var intro := t("입고 알림 문자는 월 324건, 판매자 세 곳이 씁니다. 예약 판매 한 주기는 최대 4주예요. 끄는 설정이 아직 없어요.",
		"The restock texts send 324 a month across three sellers. A pre-order cycle runs up to 4 weeks. There is no off switch yet.")
	if beta_record():
		intro = t("입고 알림 문자는 월 324건, 판매자 세 곳이 씁니다. 예약 판매 베타 기록에 모자이크 해외 판매자들이 남아 있어요. 예약 판매 한 주기는 최대 4주예요.",
			"The restock texts send 324 a month across three sellers. The pre-order beta record names Mosaic's overseas sellers. A pre-order cycle runs up to 4 weeks.")
	return {
		"title": t("입고 알림 문자 종료 계획", "Restock text sunset plan"),
		"intro": intro,
		"submit": t("종료 계획 확정", "Confirm the sunset plan"),
		"slots": [
			{"id": "plan", "label": t("계획", "Plan"), "options": [
				{"id": "limited_end", "text": t("핵심 판매자에게만 남기고 공지 기간 뒤 종료", "Keep it for core sellers only, end after a notice period")},
				{"id": "off_now", "text": t("오늘 모두에게 끄기", "Turn it off for everyone today")},
			]},
			{"id": "sellers", "label": t("공지 기간 동안 남길 판매자", "Sellers kept during the notice period"), "multi": true, "max": 3, "options": [
				{"id": "mosaic", "text": mosaic},
				{"id": "moonlight", "text": t("달빛상점 · 월 12건 · 입고 알림 메일도 사용 중", "Moonlight · 12 a month · already uses restock email")},
				{"id": "sunrise", "text": t("해오름 · 월 2건", "Sunrise · 2 a month")},
			]},
			{"id": "notice", "label": t("공지 기간", "Notice period"), "options": [
				{"id": "d14", "text": t("14일", "14 days")},
				{"id": "d30", "text": t("30일", "30 days")},
			]},
			{"id": "alternative", "label": t("대체 경로", "Alternative"), "options": [
				{"id": "email", "text": t("공지하는 날 입고 알림 메일을 연다", "Open restock email the day of the notice")},
				{"id": "none", "text": t("대체 없이 종료", "End without an alternative")},
			]},
		],
	}


func begin() -> void:
	Game.set_time(maxi(Game.minutes(), 14 * 60))
	Game.add_issue(issue, title, "sunset", Game.L("나", "me"), "progress")
	forms_def = {"sunset": _form()}
	if not data().get("_prepared", false):
		var ready := await Workspace.bot_commit("daniel", "main", {
			SOURCE: Workspace.content("c09/restock_sms.ts"),
			CONFIG: Workspace.content("c09/restock_sms.json"),
			TEST: Workspace.content("c09/restock_sms.test.ts"),
		}, "chore(preorder): move restock texts under one module before the sunset")
		if not is_current():
			return
		if not ready:
			say("daniel", t("입고 알림 코드를 main에 준비하지 못했어요. 저장소를 다시 연 뒤 이 업무를 재개해 주세요.", "I couldn't prepare the restock code on main. Reopen the workspace to retry this task."))
			return
		data()["_prepared"] = true
	if once("_intro"):
		var plan: Dictionary = preload("res://scripts/story/org_chart.gd").state().get("plan", {})
		if String(plan.get("preorder_sms", {}).get("level", "")) == "keep":
			say("alex", t("표에선 입고 알림을 유지로 뒀는데, 사용량을 보니 거의 한 곳이에요. 유지하든 줄이든 끌 수 있는 방법은 있어야 해요.",
				"The table keeps the restock texts, but almost all usage is one seller. Keep or shrink, we need a way to turn it off."))
		else:
			say("alex", t("입고 알림 문자를 줄이기로 했죠. 문제는 이게 끄는 버튼이 없는 기능이라는 거예요. 예약 판매 처음 낼 때 급하게 붙였거든요.",
				"We decided to shrink the restock texts. Trouble is, it has no off switch. It was bolted on in a hurry when pre-orders first launched."))
		say("daniel", t("코드는 main에 한 파일로 모아 뒀어요. 누가 실제로 쓰는지 먼저 Docs에 정리하고, 설정으로 끌 수 있게 만들어요.",
			"I gathered the code into one file on main. First note in Docs who actually uses it, then make it switchable by config."),
			{"link": {"app": "wiki", "target": "sunset", "label": t("기능 단계 종료 규칙 보기", "Read the sunset rules")}})
		if beta_record():
			say("mina", t("모자이크 해외 판매자들, 베타 때부터 이 문자로 입고를 봤어요. 그분들이 핵심 사용자예요.",
				"Mosaic's overseas sellers have used these texts for restocks since the beta. They're the core users."))


func hidden_tests() -> Dictionary:
	return load_tests("c09_03")


func judge_form(_form_id: String, picks: Dictionary) -> Array:
	var notes: Array = []
	var plan := FormRules.picked(picks, "plan")
	if plan == ["off_now"]:
		notes.append(t("Mina: 오늘 끄면 모자이크 해외 판매자들은 다음 입고를 모르고 지나가요. 공지할 시간을 줘요.",
			"Mina: Turn it off today and Mosaic's overseas sellers miss the next restock. Give them time to hear about it."))
	var sellers := FormRules.picked(picks, "sellers")
	if not "mosaic" in sellers:
		notes.append(t("Alex: 사용량의 대부분은 모자이크 마켓이에요. 그곳을 빼면 종료 계획이 아니라 그냥 끄는 거예요.",
			"Alex: Most of the usage is Mosaic Market. Leave them out and it isn't a sunset, it's just switching it off."))
	elif sellers.size() > 1:
		notes.append(t("Daniel: 달빛상점은 메일을 이미 쓰고, 해오름은 월 2건이에요. 남길 곳은 하나면 돼요.",
			"Daniel: Moonlight already uses email and Sunrise sends 2 a month. One seller is enough to keep."))
	if FormRules.picked(picks, "notice") != ["d30"]:
		notes.append(t("Alex: 예약 판매 한 주기가 최대 4주예요. 14일이면 진행 중인 예약이 중간에 끊겨요.",
			"Alex: A pre-order cycle runs up to 4 weeks. Fourteen days cuts open pre-orders off midway."))
	if FormRules.picked(picks, "alternative") != ["email"]:
		notes.append(t("Mina: 대체 경로 없이 닫으면 공지는 '이제 모른다'는 말이 돼요.", "Mina: Closing with no alternative turns the notice into 'you won't know any more.'"))
	return notes


func on_form_accepted(_form_id: String, _picks: Dictionary) -> void:
	Game.state["flags"]["c09_sunset"] = {"sellers": ["mosaic"], "notice_days": 30, "alternative": "email"}
	var org := preload("res://scripts/story/org_chart.gd")
	var plan: Dictionary = org.state().get("plan", {})
	if plan.has("preorder_sms"):
		plan["preorder_sms"]["level"] = "shrink"
	complete("plan")
	var p := pr()
	if p.get("state") == "open" and p.get("ci", {}).get("state") == "pass":
		review(p)


func review(p: Dictionary) -> void:
	if not is_done("plan"):
		if once("_needs_plan"):
			CodeHub.comment(int(p["id"]), "daniel", t("CI는 초록이에요. Docs에서 종료 계획을 확정하면 설정이 그 계획과 맞는지 볼게요.",
				"CI is green. Confirm the sunset plan in Docs and I'll check the config against it."))
		return
	var head := String(p.get("head", ""))
	var base := await Workspace.remote_sha("main")
	var changed := await Workspace._git_in(Workspace.origin, ["diff", "--name-only", base + "..." + head])
	var file := await Workspace._git_in(Workspace.origin, ["show", head + ":" + CONFIG])
	if not is_current() or p["state"] != "open" or p.get("head") != head or p["ci"]["state"] != "pass":
		return
	var outside: Array = []
	for f in String(changed.get("out", "")).strip_edges().split("\n", false):
		if not f in ALLOWED and not f.begins_with("tests/"):
			outside.append(f)
	var config = JSON.parse_string(String(file.get("out", "")))
	var agreed: Dictionary = Game.state["flags"].get("c09_sunset", {})
	if changed["code"] != 0 or file["code"] != 0:
		CodeHub.review(p["id"], "daniel", "changes", t("PR의 설정과 변경 범위를 확인하지 못했어요. 다시 push해 주세요.", "I couldn't read the config and change scope in this PR. Push again."))
	elif not outside.is_empty():
		CodeHub.review(p["id"], "daniel", "changes", t("이 PR은 입고 알림 코드, 설정, 테스트만 바꿔요. 빼 주세요: %s" % ", ".join(outside),
			"This PR changes only the restock code, config, and tests. Please drop: %s" % ", ".join(outside)))
	elif not config is Dictionary or int(config.get("noticeDays", 0)) != int(agreed.get("notice_days", 30)) or config.get("sellers", []) != agreed.get("sellers", ["mosaic"]):
		CodeHub.review(p["id"], "daniel", "changes", t("설정이 Docs에서 정한 계획(모자이크, 30일)과 달라요. 맞춰서 다시 push해 주세요.",
			"The config doesn't match the plan in Docs (Mosaic, 30 days). Match it and push again."))
	else:
		CodeHub.review(p["id"], "daniel", "approved", t("이제 끌 수 있는 기능이 됐네요. 모자이크만 30일, 그다음엔 꺼져요. 병합합니다.",
			"Now it's a feature we can turn off. Mosaic only, 30 days, then it's off. Merging."))


func on_event(kind: String, detail: Dictionary) -> void:
	if kind == "pr_merged" and int(detail.get("pr", 0)) == int(data().get("pr", 0)):
		_wrap_up()


func resume() -> void:
	forms_def = {"sunset": _form()}
	if not data().get("_prepared", false):
		await begin()
		if not is_current():
			return
	super.resume()


func _wrap_up() -> void:
	if not once("_wrapped"):
		return
	complete("merged")
	Game.relate("daniel", {"tech": 2, "work": 2})
	say("mina", t("모자이크 마켓에 종료 공지 보냈어요. 입고 알림 메일도 오늘 열었고, 30일 뒤에 문자가 멈춘다고 적었어요.",
		"The sunset notice went to Mosaic Market. Restock email opened today, and the notice says the texts stop in 30 days."))
	Game.set_time(maxi(Game.minutes(), 17 * 60 + 20))
	say("daniel", t("내일 잠깐 얘기할 수 있어요? 제 다음 자리 얘기예요. 급한 건 아니에요.",
		"Can we talk briefly tomorrow? About where I go next. Nothing urgent."))
	finish()
