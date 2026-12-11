extends "res://scripts/story/mission.gd"
## C09 M05 — "The last working day." Someone leaves: Daniel when he takes a break or moves teams,
## otherwise Sophie, who moves closer to family. That isn't a relationship score; nobody can keep
## everyone. Docs: how the records move (rehearsed by Mina, or a document only), when access ends,
## and what happens to the personal deploy token (taking it over is not an option). Then a real PR to
## config/access.json: the person leaving holds no role, every role still has someone, and the token
## moves to the service account and is reissued (hidden CI). Raises handoff_quality.

const DanielNext := preload("res://scripts/story/missions/c09_04_daniel_next.gd")
const ACCESS := "config/access.json"
const OFFBOARDING := "config/offboarding.json"
const ISSUED := "2026-03-02"


func _init() -> void:
	id = "c09_05"
	chapter = 9
	day = 26
	issue = "NXR-095"
	default_reviewer = "nakyung"
	title = t("마지막 근무일", "The last working day")
	objectives = [
		{"id": "plan", "app": "docs", "text": t("Docs에서 인수인계 체크리스트 정하기", "Set the handoff checklist in Docs")},
		{"id": "sync", "app": "pork", "text": t("main에서 권한 설정 받기", "Pull the access config from main")},
		{"id": "branch", "app": "pork", "text": t("작업 브랜치 만들기", "Create a working branch")},
		{"id": "tests", "app": "ide", "target": ACCESS, "text": t("권한 설정을 고치고 npm test 실행", "Update the access config and run npm test")},
		{"id": "pr", "app": "codehub", "text": t("권한 설정 PR 보내기", "Open the access config PR")},
		{"id": "ci", "app": "codehub", "text": t("남은 권한과 토큰을 CI로 확인", "Verify remaining access and the token in CI")},
		{"id": "merged", "app": "codehub", "text": t("나경 검토와 병합", "Nakyung reviews and merges")},
	]
	hints = [
		t("Wiki '떠나는 사람의 마지막 날'을 보세요. 권한은 사람에게서 사람으로 넘기지 않아요.", "Read the Wiki's 'Someone's last day'. Access never passes from person to person."),
	]
	forms_def = {"offboarding": {
		"title": t("마지막 근무일 체크리스트", "Last working day checklist"),
		"intro": t("떠나는 사람이 혼자 들고 있던 것: 운영 기록, 저장소 관리자 권한, 배포 승인, 당번, 개인 배포 토큰.",
			"What the person leaving held alone: operations records, repo admin, deploy approval, on-call, and a personal deploy token."),
		"submit": t("체크리스트 확정", "Confirm the checklist"),
		"slots": [
			{"id": "records", "label": t("운영 기록", "Operations records"), "options": [
				{"id": "rehearse", "text": t("위키로 옮기고 Mina가 문서만 보고 한 번 따라 해 본다", "Move them to the wiki and have Mina follow them once from the doc alone")},
				{"id": "doc", "text": t("위키 문서로 옮겨 둔다", "Move them to a wiki doc")},
				{"id": "dm", "text": t("필요하면 개인 메시지로 물어본다", "Ask by direct message when needed")},
			]},
			{"id": "access", "label": t("권한 회수", "Ending access"), "options": [
				{"id": "today", "text": t("마지막 날 18:00에 회수", "Remove at 18:00 on the last day")},
				{"id": "month", "text": t("혹시 모르니 한 달 더 남겨 둔다", "Keep it a month just in case")},
			]},
			{"id": "token", "label": t("개인 배포 토큰", "Personal deploy token"), "options": [
				{"id": "rotate", "text": t("서비스 계정으로 옮기고 새로 발급", "Move to the service account and reissue")},
				{"id": "later", "text": t("문제가 생기면 그때 바꾼다", "Change it when something breaks")},
			]},
		],
	}}


static func leaving() -> String:
	return "daniel" if DanielNext.path() in ["rest", "move"] else "sophie"


static func starter() -> String:
	var who := leaving()
	return JSON.stringify({"deployApprovers": ["player", who], "oncall": {"payments": "daniel", "platform": "mina", "storefront": "sophie"},
		"repoAdmins": [who, "alex"], "deployToken": {"owner": who, "issuedAt": ISSUED}}, "  ") + "\n"


func begin() -> void:
	Game.set_time(maxi(Game.minutes(), 13 * 60 + 30))
	Game.add_issue(issue, title, "people", Game.L("나", "me"), "progress")
	if not data().get("_prepared", false):
		var ready := await Workspace.bot_commit("alex", "main", {
			ACCESS: starter(),
			OFFBOARDING: JSON.stringify({"leaving": leaving(), "issuedAt": ISSUED}, "  ") + "\n",
			"tests/access.test.ts": Workspace.content("c09/access.test.ts"),
		}, "chore(access): record who holds which role before the last day")
		if not is_current():
			return
		if not ready:
			say("alex", t("권한 설정을 main에 올리지 못했어요. 저장소를 다시 연 뒤 이 업무를 재개해 주세요.", "I couldn't put the access config on main. Reopen the workspace to retry this task."))
			return
		data()["_prepared"] = true
	if once("_intro"):
		if leaving() == "daniel":
			say("alex", t("2주가 금방 갔네요. 오늘이 Daniel 마지막 근무일이에요. 권한 정리는 오늘 끝내야 해요.",
				"Two weeks went fast. Today is Daniel's last working day. The access cleanup has to finish today."))
		else:
			say("sophie", t("저 이번 달까지만 다녀요. 가족이 있는 부산으로 가요. 다들 좋았는데, 이건 제 쪽 사정이에요.",
				"This month is my last. I'm moving to Busan to be near family. It's been great here; this is about my side of life."))
			await wait(1.0)
			if not is_current():
				return
			say("alex", t("Sophie가 혼자 들고 있던 권한이 꽤 많아요. 오늘 정리해 둬요.", "Sophie held a lot of access alone. Let's clean it up today."))
		say("nakyung", t("떠나는 사람의 토큰을 다른 사람이 받아 가는 일은 없어요. 서비스 계정으로 옮기고 새로 발급해요.",
			"Nobody inherits a departing person's token. It moves to the service account and gets reissued."),
			{"link": {"app": "wiki", "target": "offboarding", "label": t("마지막 날 규칙 보기", "Read the last-day rules")}})


func hidden_tests() -> Dictionary:
	return load_tests("c09_05")


func judge_form(_form_id: String, picks: Dictionary) -> Array:
	var notes: Array = []
	if FormRules.picked(picks, "records") == ["dm"]:
		notes.append(t("Mina: 개인 메시지는 그 사람이 답할 때만 기록이에요. 문서로 옮겨요.", "Mina: A direct message is only a record while that person answers. Move it to a doc."))
	if FormRules.picked(picks, "access") == ["month"]:
		notes.append(t("나경: 떠난 사람의 권한이 남아 있으면 그 계정이 다음 사고의 입구가 돼요.", "Nakyung: Access left with someone who's gone becomes the entrance for the next incident."))
	if FormRules.picked(picks, "token") == ["later"]:
		notes.append(t("나경: 그 토큰은 떠나는 사람 이름으로 발급됐어요. 오늘 바꿔요.", "Nakyung: That token was issued in the departing person's name. Change it today."))
	return notes


func on_form_accepted(_form_id: String, picks: Dictionary) -> void:
	var rehearsed := FormRules.picked(picks, "records") == ["rehearse"]
	Game.state["flags"]["c09_offboarding"] = {"leaving": leaving(), "rehearsed": rehearsed}
	Story.evidence.raise("handoff_quality", "rehearsed" if rehearsed else "documented", id)
	complete("plan")
	if rehearsed:
		Game.advance(30)
		say("mina", t("문서만 보고 스테이징 배포 한 번 해 봤어요. 한 줄 빠진 거 찾아서 고쳐 뒀어요.", "I ran one staging deploy from the doc alone. Found a missing line and fixed it."))
	var p := pr()
	if p.get("state") == "open" and p.get("ci", {}).get("state") == "pass":
		review(p)


func review(p: Dictionary) -> void:
	if not is_done("plan"):
		if once("_needs_plan"):
			CodeHub.comment(int(p["id"]), "nakyung", t("CI는 초록이에요. Docs 체크리스트를 확정하면 볼게요.", "CI is green. Confirm the Docs checklist and I'll review."))
		return
	var head := String(p.get("head", ""))
	var base := await Workspace.remote_sha("main")
	var changed := await Workspace._git_in(Workspace.origin, ["diff", "--name-only", base + "..." + head])
	var file := await Workspace._git_in(Workspace.origin, ["show", head + ":" + ACCESS])
	if not is_current() or p["state"] != "open" or p.get("head") != head or p["ci"]["state"] != "pass":
		return
	var access = JSON.parse_string(String(file.get("out", "")))
	if changed["code"] != 0 or file["code"] != 0:
		CodeHub.review(p["id"], "nakyung", "changes", t("변경 범위를 확인하지 못했어요. 다시 push해 주세요.", "I couldn't read the change scope. Push again."))
	elif String(changed["out"]).strip_edges() != ACCESS:
		CodeHub.review(p["id"], "nakyung", "changes", t("이 PR은 access.json 한 파일만 바꿔요.", "This PR changes only access.json."))
	elif not access is Dictionary or not "player" in (access.get("deployApprovers", []) as Array):
		CodeHub.review(p["id"], "nakyung", "changes", t("개편 때 배포 승인을 당신 이름으로 옮겼어요. 승인자 목록에 남겨 주세요.",
			"The reorg moved deploy approval to you. Keep yourself in the approver list."))
	else:
		CodeHub.review(p["id"], "nakyung", "approved", t("떠나는 사람 이름이 어디에도 없고, 토큰은 새로 발급됐어요. 병합합니다.",
			"The departing name is nowhere, and the token is reissued. Merging."))


func on_event(kind: String, detail: Dictionary) -> void:
	if kind == "pr_merged" and int(detail.get("pr", 0)) == int(data().get("pr", 0)):
		_wrap_up()


func resume() -> void:
	if not data().get("_prepared", false):
		await begin()
		if not is_current():
			return
	super.resume()


func _wrap_up() -> void:
	if not once("_wrapped"):
		return
	complete("merged")
	Game.relate("nakyung", {"work": 2})
	Game.set_time(maxi(Game.minutes(), 18 * 60))
	if leaving() == "daniel":
		say("daniel", t("18시 됐네요. 권한 빠진 거 확인했어요. 이제 이 채널은 개인 메시지로만 받을게요. 그래도 답은 해요.",
			"Six o'clock. I can see my access is gone. From now on this is just a personal chat. I'll still answer."))
	else:
		say("sophie", t("제 이름 빠진 거 봤어요! 부산 가서도 여기로 연락해요. 답할게요.", "I saw my name come off! Message me here from Busan too. I'll answer."))
	finish()
