extends "res://scripts/story/mission.gd"
## C07 M01 — Jiwoo's first day. She followed docs/setup.md and got stuck three times: Node 18
## (the tests need 22+), `npm run test:all` (the script is `npm test`) and "commit on main" (work on
## a branch). She also skipped step 5, the pre-commit hook, and says it wasn't needed. Fixing the
## three lines raises handoff_quality; how the hook step is handled is remembered for later.

const HOOK_KEY := "c07_hook"


func _init() -> void:
	id = "c07_01"
	chapter = 7
	day = 19
	issue = "NXR-071"
	title = t("지우의 계정", "Jiwoo's account")
	objectives = [
		{"id": "sync", "text": t("main 최신화로 setup.md 받기", "Update main to get setup.md")},
		{"id": "docfix", "text": t("지우가 막힌 세 줄을 고쳐 커밋하기", "Fix the three lines Jiwoo got stuck on and commit")},
		{"id": "pr", "text": t("문서 PR 만들기", "Open the docs PR")},
		{"id": "merged", "text": t("Daniel의 검토와 병합", "Daniel reviews and merges")},
	]
	hints = [
		t("package.json의 test 스크립트를 보세요. 어떤 명령이고, 어떤 Node 옵션을 쓰나요?", "Look at the test script in package.json. Which command is it, and which Node flag does it use?"),
		t("위키 '협업 규칙'과 6번 줄을 비교해 보세요.", "Compare line 6 with the Wiki's collaboration rules."),
	]


## Which of the three broken lines are fixed in the working copy of docs/setup.md.
static func fixes(text: String) -> Dictionary:
	var lower := text.to_lower()
	var node_ok := not lower.contains("node.js 18") and RegEx.create_from_string("node(\\.js)?\\s*(2[2-9]|[3-9][0-9])").search(lower) != null
	var test_ok := not lower.contains("test:all") and lower.contains("npm test")
	var branch_ok := (lower.contains("git switch -c") or lower.contains("git checkout -b")) \
		and not lower.contains("main에서 바로") and not lower.contains("directly on main")
	return {"node": node_ok, "tests": test_ok, "branch": branch_ok}


func begin() -> void:
	Game.set_time(9 * 60 + 10)
	Game.add_issue(issue, title, "docs", Game.L("나", "me"), "progress")
	if not Game.state["rel"].has("jiwoo"):
		Game.state["rel"]["jiwoo"] = {"tech": 15, "work": 20, "close": 15, "agree": 30}
	if not data().get("_prepared", false):
		await Workspace.bot_commit("daniel", "main", {"docs/setup.md": Workspace.content("c07/setup.md")},
			"docs: setup guide for new hires")
		if not is_current():
			return
		data()["_prepared"] = true
	say("daniel", t("다섯 달 사이 팀이 조금 커졌어요. 오늘 박지우 님이 백엔드로 합류했고, 당신이 온보딩 담당이에요. 첫 주는 지우가 막히는 곳이 곧 우리 문서의 구멍이에요.",
		"The team grew a bit in five months. Jiwoo Park joined backend today, and you're her onboarding buddy. This week, wherever she gets stuck is a hole in our docs."))
	await wait(1.0)
	if not is_current():
		return
	say("jiwoo", t("안녕하세요! docs/setup.md 따라 하다가 세 군데서 막혔어요. Node 버전, 테스트 명령, 마지막에 커밋하는 방법이요. 제가 뭘 잘못한 걸까요?",
		"Hi! I followed docs/setup.md and got stuck in three places: the Node version, the test command, and how to commit at the end. Did I do something wrong?"))
	if not data().has("hook"):
		await wait(1.0)
		if not is_current():
			return
		choice("jiwoo", t("그리고 5번 훅 설정은 안 했는데도 다 되던데요? 그 줄은 빼도 될 것 같아요.",
			"Also, I skipped step 5, the hook, and everything still worked. Maybe we can drop that line?"), HOOK_KEY, [
			["explain", t("빼지 말고 이유를 같이 적어 두자. 커밋 전에 테스트를 돌려서 빨간 커밋을 막아 줘요.", "Keep it and write down why: it runs the tests before each commit so red commits don't land.")],
			["keep", t("일단 그대로 둬요.", "Leave it as it is for now.")],
			["drop", t("맞아요, 안 써도 되면 빼죠.", "Right, if it's not needed, drop it.")],
		])


func on_event(kind: String, d: Dictionary) -> void:
	match kind:
		"choice":
			if String(d.get("key", "")) == HOOK_KEY:
				data()["hook"] = String(d["option"])
				Game.state["flags"]["c07_hook"] = String(d["option"])
				match String(d["option"]):
					"explain":
						Game.relate("jiwoo", {"tech": 3, "close": 2})
						say("jiwoo", t("아, 그래서 있는 거구나. 그럼 제가 그 이유를 5번 줄에 적어 볼게요!", "Oh, that's why it's there. I'll add the reason to line 5!"))
					"drop":
						Game.relate("jiwoo", {"close": 2})
						say("jiwoo", t("넵! 그 줄은 지울게요.", "Got it! I'll remove that line."))
					_:
						say("jiwoo", t("알겠어요, 그대로 둘게요.", "Okay, I'll leave it."))
		"git_committed":
			_check_fixes()
		"git_pushed":
			_check_fixes()
		"pr_merged":
			if int(d["pr"]) == int(data().get("pr", 0)):
				_finish_merged()


func _check_fixes() -> void:
	var f := fixes(Workspace.read_file("docs/setup.md"))
	data()["fixes"] = f
	if f["node"] and f["tests"] and f["branch"]:
		complete("docfix")


## Daniel approves only once the three stuck lines are fixed, and says which are left otherwise.
func review(p: Dictionary) -> void:
	var f: Dictionary = data().get("fixes", fixes(Workspace.read_file("docs/setup.md")))
	var left: Array = []
	if not f["node"]:
		left.append(t("Node 버전(테스트가 --experimental-strip-types를 써요)", "the Node version (the tests use --experimental-strip-types)"))
	if not f["tests"]:
		left.append(t("테스트 명령(package.json을 보세요)", "the test command (see package.json)"))
	if not f["branch"]:
		left.append(t("커밋 방법(작업 브랜치)", "how to commit (a work branch)"))
	if left.is_empty():
		CodeHub.review(p["id"], default_reviewer, "approved", t("지우가 막힌 세 줄이 다 고쳐졌네요. 다음 사람은 덜 막히겠어요.", "All three lines Jiwoo got stuck on are fixed. The next person will get stuck less."))
	else:
		var ko := ", ".join(left.map(func(x: Dictionary) -> String: return x["ko"]))
		var en := ", ".join(left.map(func(x: Dictionary) -> String: return x["en"]))
		CodeHub.review(p["id"], default_reviewer, "changes", t("아직 남았어요: " + ko, "Still left: " + en))


func _finish_merged() -> void:
	if once("_merged"):
		Story.evidence.raise("handoff_quality", "documented", id)
		Game.relate("jiwoo", {"work": 3, "close": 2})
		say("jiwoo", t("다시 처음부터 따라 해 봤는데 한 번도 안 막혔어요. 고맙습니다!", "I ran through it again from the top and didn't get stuck once. Thank you!"))
	finish()
