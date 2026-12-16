extends "res://scripts/story/mission.gd"
## Day 1, afternoon — Tutorial: bring main up to date and clean up the merged branch.


func _init() -> void:
	id = "d1_03"
	day = 1
	tutorial = true
	title = t("병합 후 정리", "Clean up after a merge")
	objectives = [
		{"id": "sync", "app": "pork", "alternative": "terminal",
			"text": t("로컬 main 최신화", "Update your local main"),
			"guide": t("Pork Git에서 main을 선택하고 전환한 다음 Pull을 누르세요. 터미널에서는 아래 두 명령을 실행할 수 있어요.\n  git switch main\n  git pull",
				"In Pork Git, select main, switch to it, then click Pull. Or run these commands in Terminal:\n  git switch main\n  git pull")},
		{"id": "cleanup", "app": "pork", "alternative": "terminal",
			"text": t("병합된 작업 브랜치 지우기", "Delete the merged branch"),
			"guide": t("Pork Git 목록에서 첫 PR에 사용한 브랜치를 고르고 '브랜치 삭제'를 누르세요. 터미널에서는 git branch -d 뒤에 브랜치 이름을 붙이세요.",
				"Select the branch you used for your first PR in Pork Git and click Delete branch. In Terminal, run git branch -d followed by its name.")},
	]


func begin() -> void:
	Story.side.fire_if_pending("d1_lunch")
	while Game.pending_choice("d1_lunch"):
		await wait(0.5)
		if not is_current():
			return
	Game.set_time(13 * 60 + 30)
	await wait(1.0)
	if not is_current():
		return
	say("daniel", t("점심 잘 먹었어요? 오후엔 정리부터 하죠. Pork Git에서 main으로 전환하고 Pull을 누른 뒤, 첫 PR에 쓴 브랜치를 지워요.",
		"Good lunch? Let's tidy up first. Switch to main in Pork Git, click Pull, then delete the branch you used for your first PR."),
		{"link": {"app": "pork", "label": t("Pork Git 열기", "Open Pork Git")}})
	await _check_cleanup()


func resume() -> void:
	if all_done():
		super.resume()
	else:
		_check_cleanup()


func on_event(kind: String, d: Dictionary) -> void:
	if kind == "command_finished" and int(d.get("code", -1)) == 0:
		var argv: Array = d["argv"]
		if is_git(argv, "branch") or is_git(argv, "pull") or is_git(argv, "switch") or is_git(argv, "checkout"):
			_check_cleanup()


func _check_cleanup() -> void:
	if Game.pending_choice("d1_lunch"):
		return
	if not is_done("sync"):
		var synced := await Workspace.local_main_synced()
		if not is_current() or not synced:
			return
		complete("sync")
	if not is_done("cleanup"):
		var first_pr := story.mission("d1_02").pr() as Dictionary
		var branches := await Workspace.local_branches()
		if not is_current():
			return
		if not branches.has(first_pr.get("branch", "docs/fix-typo")):
			complete("cleanup")
	if all_done() and not data().get("finished", false):
		data()["finished"] = true
		Game.relate("daniel", {"work": 2})
		await wait(1.0)
		if not is_current():
			return
		say("alex", t("첫 PR 수고했어요. 내일은 달빛상점 문의부터 볼 거예요. 주문 내역에 뜨는 자기 이름이 이상하다는 제보가 들어왔어요. 퇴근 화면에서 어떤 화면인지 미리 볼 수 있어요.",
			"Nice work on your first PR. Tomorrow we'll look at a Moonlight report. A shopper saw a strange name on their orders page. You can preview it from the clock-out summary."))
		finish()
