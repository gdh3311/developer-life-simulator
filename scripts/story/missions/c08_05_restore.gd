extends "res://scripts/story/mission.gd"

const Notice := preload("res://scripts/story/notice_incident.gd")
const FOLLOWUP := "SEC-017"


func _init() -> void:
	id = "c08_05"
	chapter = 8
	day = 23
	issue = "SEC-016"
	default_reviewer = "nakyung"
	title = t("오늘 고칠 것 내일 고칠 것", "What to fix today, what to fix tomorrow")
	objectives = [
		{"id": "plan", "app": "docs", "text": t("Docs에서 재개 범위와 관찰 담당 정하기", "Agree on the rollout scope and observer in Docs")},
		{"id": "sync", "app": "pork", "text": t("main에서 공지 재개 설정과 테스트 받기", "Pull the notice rollout config and tests from main")},
		{"id": "branch", "app": "pork", "text": t("작업 브랜치 만들기", "Create a working branch")},
		{"id": "tests", "app": "ide", "target": Notice.CONFIG, "text": t("공지 재개 설정을 고치고 Terminal에서 npm test 실행", "Update the rollout config and run npm test in Terminal")},
		{"id": "pr", "app": "codehub", "text": t("공지 재개 설정만 PR로 보내기", "Open a PR with the notice rollout config")},
		{"id": "ci", "app": "codehub", "text": t("기존 동작과 첫 적용 범위를 CI로 확인", "Verify existing behavior and rollout limits in CI")},
		{"id": "merged", "app": "codehub", "text": t("나경 검토와 병합", "Nakyung reviews and merges")},
		{"id": "observe", "app": "monitor", "target": "notice", "text": t("Monitor에서 첫 적용 결과 확인하기", "Review the first rollout results in Monitor")},
	]
	forms_def = {"rollout": {
		"title": t("공지 재개 계획", "Notice restoration plan"),
		"intro": t("해오름에서 지원팀과 화면을 대조할 수 있어요. 원인이 해결됐더라도 다른 판매자는 아직 단계에 넣지 않습니다.",
			"Support can check the page at Sunrise. Other sellers stay outside this stage while verification continues."),
		"submit": t("범위와 담당 확정", "Confirm scope and owner"),
		"slots": [
			{"id": "scope", "label": t("지금 할 일", "What to do now"), "options": [
				{"id": "sunrise", "text": t("해오름부터 공지를 다시 표시하고 결과를 관찰", "Restore notices at Sunrise and monitor the result")},
				{"id": "all", "text": t("공지와 가격 캐시를 한꺼번에 통합하고 전체 판매자에게 재개", "Unify notice and price caches, then restore them for all sellers")},
			]},
			{"id": "followup", "label": t("다음에 할 일", "What to do later"), "options": [
				{"id": "ticket", "text": t("판매자별 재개 검증과 공통 캐시 계약을 별도 이슈에 기록", "File separate work for seller verification and a shared cache contract")},
				{"id": "omit", "text": t("기록 없이 이번 업무를 닫기", "Close without a follow-up")},
			]},
			{"id": "owner", "label": t("화면 확인 담당", "Page verification owner"), "options": [
				{"id": "hana", "text": t("Hana · 운영 알림과 첫 응답 확인", "Hana · Check operations alerts and the first responses")},
				{"id": "mina", "text": t("Mina · 지원팀 화면과 첫 응답 대조", "Mina · Compare the support capture and first responses")},
			]},
		],
	}}
	hints = [
		t("Docs의 재개 계획과 Wiki '판매자 데이터 분리' 마지막 절을 보세요. 수정 파일은 config/notice_rollout.json입니다.",
			"Read the Docs rollout plan and the final section of the Wiki's Seller data separation. Edit config/notice_rollout.json."),
	]


func begin() -> void:
	Game.set_time(maxi(Game.minutes(), 11 * 60 + 20))
	Game.add_issue(issue, title, "operations", Game.L("나", "me"), "progress")
	if not data().get("_prepared", false):
		var ready := await Workspace.bot_commit("nakyung", "main", {
			Notice.CONFIG: Notice.STARTER,
			"tests/notice_rollout.test.ts": Workspace.content("c08/notice_rollout.test.ts"),
		}, "chore(sellers): prepare staged notice restoration")
		if not is_current():
			return
		if not ready:
			say("nakyung", t("재개 설정을 main에 준비하지 못했어요. 저장소를 다시 연 뒤 이 업무를 재개해 주세요.", "I couldn't prepare the rollout config on main. Reopen the workspace to retry this task."))
			return
		data()["_prepared"] = true
	say("alex", t("이번에 가격 쪽 캐시까지 합치면 나중에 편하지 않을까요? 해오름 공지를 먼저 열자는 나경 의견도 있어요. 어떤 순서로 갈지 Docs에 남겨 주세요.",
		"Would combining the price cache now save us a second change? Nakyung wants to restore Sunrise first. Record the order you want in Docs."))
	if Story.evidence.grade("career_focus") == "lead":
		say("nakyung", t("첫 응답은 Hana나 Mina에게 맡기세요. 설정의 observer에도 같은 담당을 적으면, Monitor에서 그 사람 이름으로 보고를 받을 수 있어요.",
			"Assign the first responses to Hana or Mina. Use the same observer in the config and their report will appear in Monitor."),
			{"link": {"app": "wiki", "target": "tenancy", "label": t("재개 설정 규칙 보기", "Read the restoration rules")}})
	else:
		say("nakyung", t("어제 고친 키는 그대로 둬요. 이번 PR은 해오름에만 공지를 열고, 다시 문구가 어긋나면 재개를 멈출 조건을 담습니다.",
			"Keep yesterday's key fix intact. This PR restores notices at Sunrise and sets when to stop if a notice doesn't match again."),
			{"link": {"app": "wiki", "target": "tenancy", "label": t("재개 설정 규칙 보기", "Read the restoration rules")}})


func hidden_tests() -> Dictionary:
	var checks := load_tests("c08_05")
	checks.merge(load_tests("c08_03"))
	return checks


func judge_form(_form_id: String, picks: Dictionary) -> Array:
	var notes: Array = []
	if FormRules.picked(picks, "scope") != ["sunrise"]:
		notes.append(t("나경: 화면을 확인할 수 있는 곳은 해오름입니다. 캐시 통합과 나머지 판매자 확대에는 각각 검증이 필요해요.",
			"Nakyung: Sunrise is where we can check the page. A cache rewrite and expansion to other sellers each need verification."))
	if FormRules.picked(picks, "followup") != ["ticket"]:
		notes.append(t("Alex: 다른 판매자와 공통 계약을 다시 볼 이슈를 남겨 주세요.", "Alex: Leave an issue to verify remaining sellers and define the shared contract."))
	return notes


func on_form_accepted(_form_id: String, picks: Dictionary) -> void:
	Notice.state()["observer"] = FormRules.picked(picks, "owner")[0]
	Game.add_issue(FOLLOWUP, t("공지 재개 확대 전 판매자별 대조와 캐시 계약 정리", "Verify each seller and agree on the cache contract before expansion"), "follow-up", "Daniel")
	complete("plan")
	var p := pr()
	if p.get("state") == "open" and p.get("ci", {}).get("state") == "pass":
		review(p)


func review(p: Dictionary) -> void:
	if not is_done("plan"):
		if once("_needs_plan"):
			CodeHub.comment(int(p["id"]), "nakyung", t("CI는 초록이에요. Docs에서 관찰 담당과 후속 이슈를 확정하면 이 PR을 계속 검토할게요.",
				"CI is green. Confirm the observer and follow-up in Docs and I'll pick up this review."))
		return
	var head := String(p.get("head", ""))
	var base := await Workspace.remote_sha("main")
	var changed := await Workspace._git_in(Workspace.origin, ["diff", "--name-only", base + "..." + head])
	var file := await Workspace._git_in(Workspace.origin, ["show", head + ":" + Notice.CONFIG])
	if not is_current() or p["state"] != "open" or p.get("head") != head or p["ci"]["state"] != "pass":
		return
	if changed["code"] != 0 or file["code"] != 0:
		CodeHub.review(p["id"], "nakyung", "changes", t("PR의 설정과 변경 범위를 확인하지 못했어요. 설정 파일을 올리고 다시 push해 주세요.", "I couldn't verify the config and change scope in this PR. Include the config and push again."))
	elif String(changed["out"]).strip_edges() != Notice.CONFIG:
		CodeHub.review(p["id"], "nakyung", "changes", t("이 PR에는 공지 재개 설정 한 파일만 있어야 해요. 캐시 코드까지 바꾸는 일은 후속 이슈에서 검증해요.", "Keep this PR to the rollout config. Verify cache changes in the follow-up issue."))
	else:
		var config = JSON.parse_string(String(file["out"]))
		if not config is Dictionary or config.get("observer", "") != Notice.state().get("observer"):
			CodeHub.review(p["id"], "nakyung", "changes", t("설정의 observer가 Docs에서 정한 담당과 달라요. 같은 사람으로 맞추고 다시 push해 주세요.", "The observer in the config differs from the owner in Docs. Match them and push again."))
		else:
			CodeHub.review(p["id"], "nakyung", "approved", t("해오름 한 곳, 담당 일치, 공지가 어긋나면 중단. 병합합니다. 첫 적용 표본은 Monitor에서 확인해 주세요.",
				"Sunrise only, observer matched, stop on a notice mismatch. Merging. Check the first sample in Monitor."))


func on_event(kind: String, detail: Dictionary) -> void:
	if kind == "pr_merged" and int(detail.get("pr", 0)) == int(data().get("pr", 0)):
		if not Notice.state().get("applied", false):
			Notice.state()["applied"] = true
			Game.emit_event("notice_rollout_applied", {})
			say("nakyung", t("해오름에만 공지를 열었어요. Monitor에서 관찰 결과를 받아 주세요.", "Notices are back at Sunrise only. Check the observation in Monitor."),
				{"link": {"app": "monitor", "target": "notice", "label": t("첫 적용 관찰 열기", "Open the rollout observation")}})
			Game.save_soon()
	elif kind == "notice_observed" and Notice.state().has("observation"):
		_finish_observation()


func resume() -> void:
	if not data().get("_prepared", false):
		await begin()
		if not is_current():
			return
	if Notice.state().has("observation"):
		_finish_observation()
	else:
		super.resume()


func _finish_observation() -> void:
	complete("observe")
	finish()
