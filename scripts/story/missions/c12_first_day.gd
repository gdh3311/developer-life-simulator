extends "res://scripts/story/mission.gd"
## Chapter 12 — the next person's first day. No new incident: tidying up and the ending.
## One parameterised mission per step (c12_01..c12_06), like Chapters 10 and 11. State lives in flags.c12.
##   M01 the Monday after      — the final state per seller (must match atlas_outcome) and the retries left.
##   M02 the last compat code  — delete the LEGACY-17 lookup branch; hidden CI keeps the Chapter 4
##                               characterization test and archived refunds. Sellers still on the old
##                               system get a keep plan.
##   M03 practice without me   — in the console in Docs, Jiwoo follows only my runbook and stops at the
##                               first missing line; I fix that line and run it again. How many lines are
##                               missing comes from handoff_quality.
##   M04 the fourth-year talk  — the career offers, each with its conditions shown openly.
##   M05 the one who fixes the name — Bom's README typo PR: day one's first PR, from the reviewer's side.
##   M06 that's it for today   — give a desk item to a colleague, then the ending.

const TITLES := [
	["다음 월요일", "The Monday after"],
	["마지막 호환 코드", "The last compatibility code"],
	["나 없이 하는 연습", "Practice without me"],
	["네 번째 해의 면담", "The fourth-year talk"],
	["이름을 고치는 사람", "The one who fixes the name"],
	["오늘은 여기까지", "That's it for today"],
]
const SOURCE := "src/refunds/lookup.ts"
const README_BRANCH := "bom/fix-readme-typo"
## The runbook lines the next owner needs, in the order they are used.
const RUNBOOK := [
	["where", "대시보드 위치와 접속 방법", "Where the dashboard is and how to sign in"],
	["stop", "멈출 기준 숫자", "The numbers that mean stop"],
	["contact", "연락 순서 (개편 후 이름)", "The contact order (names after the reorg)"],
	["retry", "재처리 명령과 확인 방법", "The reprocess command and how to check it"],
	["close", "끝났다고 적는 곳", "Where to write that it's done"],
]
## Lines missing from the runbook by handoff_quality. The contact order is always stale after the reorg.
const MISSING := {"rehearsed": ["contact"], "documented": ["contact", "retry"]}
const PATHS := ["technical", "lead", "move", "rest", "small"]
var step: int
var rejected := {}


func _init(number: int) -> void:
	step = number
	id = "c12_0%d" % step
	chapter = 12
	day = 34 if step <= 3 else 35
	issue = "ATL-12%d" % step
	title = t(TITLES[step - 1][0], TITLES[step - 1][1])
	match step:
		2:
			_obj("sync", "pork", "main으로 전환 후 pull", "Switch to main and pull")
			_obj("branch", "pork", "작업 브랜치 만들기", "Create a working branch")
			_obj("tests", "ide", SOURCE + "에서 LEGACY-17 분기 지우고 npm test", "Remove the LEGACY-17 branch in " + SOURCE + " and run npm test", SOURCE)
			_obj("pr", "codehub", "커밋·push 후 PR 열기", "Commit, push and open a PR")
			_obj("ci", "codehub", "특성 테스트가 포함된 CI 확인", "Check CI, characterization tests included")
			_obj("merged", "codehub", "리뷰와 병합", "Review and merge")
		3:
			_obj("rehearse", "docs", "콘솔에서 지우가 운영 문서만으로 끝까지 가게 하기", "Get Jiwoo through the runbook alone in the console")
		5:
			_obj("respond", "codehub", "이봄의 첫 PR 리뷰하기", "Review Bom's first PR")
			_obj("merged", "codehub", "승인하고 병합하기", "Approve and merge it")
		_:
			_obj("publish", "docs", title.ko + " · Docs 제출", title.en + " · Submit in Docs")


func _obj(key: String, app: String, ko: String, en: String, target := "") -> void:
	var obj := {"id": key, "app": app, "text": t(ko, en)}
	if target != "":
		obj.target = target
	objectives.append(obj)


static func state() -> Dictionary:
	if not Game.state["flags"].has("c12"):
		Game.state["flags"]["c12"] = {}
	return Game.state["flags"]["c12"]


static func outcome() -> String:
	var o: String = Story.evidence.grade("atlas_outcome") if Story.evidence != null else ""
	return o if o != "" else "complete"


## Sellers still on the old system need the archived lookup kept until their window.
static func keep_needed() -> bool:
	return outcome() != "complete"


static func path_ok(path: String) -> bool:
	var ev = Story.evidence
	match path:
		"technical":
			return ev.grade("career_focus") == "technical" or ev.at_least("ledger_evidence", "reconciled") or ev.at_least("idempotency_evidence", "concurrent")
		"lead":
			return ev.at_least("shared_ownership", "verified") and ev.at_least("handoff_quality", "documented")
		"small":
			return Story.career != null and Story.career.unlocked("game_dev")
	return true


static func path_condition(path: String) -> Dictionary:
	match path:
		"technical":
			return t("조건: 원장 대조가 '대조 완료'이거나 멱등성이 '동시 요청'까지, 또는 기술 담당", "Needs: a reconciled ledger, concurrent idempotency, or the specialist role")
		"lead":
			return t("조건: 공동 소유가 '검증됨', 인계가 '문서화' 이상", "Needs: verified shared ownership and a documented handover or better")
		"small":
			return t("조건: 퇴근 뒤 직접 만들어 공개한 게임이나 서비스", "Needs: a game or service you built and shipped after hours")
	return t("조건 없음", "No conditions")


func _build() -> void:
	forms_def.clear()
	rejected.clear()
	hints = []
	match step:
		1:
			var line: Dictionary = {"complete": t("모든 판매자가 ATLAS에 있습니다. 남은 재처리 1건.", "Every seller is on ATLAS. 1 retry left."),
				"phased": t("M17은 ATLAS, 나머지 판매자는 기존 시스템입니다. 남은 재처리 3건.", "M17 is on ATLAS; the other sellers are on the old system. 3 retries left."),
				"restored": t("모든 판매자가 기존 시스템입니다. 대조는 끝났고 남은 재처리 3건.", "Every seller is on the old system. Reconciled; 3 retries left.")}[outcome()]
			_form(t("전환 다음 월요일 아침의 대시보드. " + line.ko, "The dashboard on the Monday after the cutover. " + line.en))
			_slot("state", "판매자별 최종 상태", "Final state per seller", [
				["complete", "모든 판매자 ATLAS", "All sellers on ATLAS"],
				["phased", "M17만 ATLAS, 나머지 기존", "M17 on ATLAS, the rest on the old system"],
				["restored", "전부 기존 시스템", "Everyone on the old system"]], "")
			_slot("retry", "남은 재처리", "Retries left", [
				["listed", "건마다 담당과 기한을 적고 오늘 오전에 처리", "An owner and a deadline for each, done this morning"],
				["auto", "자동 재시도에 맡기고 닫기", "Leave them to automatic retries and close it"]], "auto")
			hints = [t("자동 재시도는 지난주에도 돌았어요. 남은 건 사람이 보고 닫아야 해요.", "Automatic retries ran all last week. What's left needs someone to look and close it.")]
		2:
			# The keep plan exists only while some sellers are still on the old system (read at run time).
			objectives = objectives.filter(func(o: Dictionary) -> bool: return o.id != "publish")
			if keep_needed():
				_obj("publish", "docs", "남은 판매자 유지 계획 · Docs 제출", "Keep plan for the remaining sellers · Submit in Docs")
				_form(t("ATLAS 조회에서는 LEGACY-17 분기를 지웠습니다. 아직 기존 시스템에 있는 판매자는 어떻게 하나요?",
					"The LEGACY-17 branch is gone from the ATLAS lookup. What about the sellers still on the old system?"))
				_slot("keep", "유지 계획", "Keep plan", [
					["archive", "기존 시스템의 옛 조회는 다음 전환 창까지 두고, 과거 환불은 보관 경로로 계산", "Keep the old system's lookup until their window; archived refunds use the archive path"],
					["drop", "기존 시스템에서도 같은 날 지운다", "Delete it from the old system the same day"]], "drop")
				hints = [t("아직 옮기지 않은 판매자는 옛 주문 번호로 환불을 조회해요.", "Sellers who haven't moved still look refunds up by old order IDs.")]
			else:
				hints = [t("orderId가 비어 있으면 null이에요. '0'은 비어 있지 않아요. 과거 환불 계산(refund.ts)은 그대로 둬요.",
					"An empty orderId means null. '0' isn't empty. Leave the archived refund calculation (refund.ts) alone.")]
		4:
			var lines_ko: Array = []
			var lines_en: Array = []
			for p in PATHS:
				var c := path_condition(p)
				var mark := "✓" if path_ok(p) else "✗"
				lines_ko.append("%s %s" % [mark, c.ko])
				lines_en.append("%s %s" % [mark, c.en])
			_form(t("Alex와 네 번째 해 면담. 제안마다 조건을 그대로 보여 줍니다.\n" + "\n".join(lines_ko),
				"The fourth-year talk with Alex. Each offer shows its conditions as they are.\n" + "\n".join(lines_en)))
			_slot("path", "다음 1년", "The next year", [
				["technical", "기술 전문 · 결제와 주문 경계를 맡는다", "Specialist · own the line between payments and orders"],
				["lead", "팀 리드 · 다음 분기 계획표를 맡는다", "Team lead · own next quarter's plan"],
				["move", "이동 · Jamie가 전한 다른 회사 제안", "Move · the offer Jamie passed on"],
				["rest", "휴식 · 한 달 쉬고 돌아온다", "Rest · a month off, then back"],
				["small", "작은 제품 · 퇴근 뒤 만든 것을 키운다", "A small product · grow what you built after hours"]], "")
			_slot("when", "시작", "Starting", [
				["handover", "지금 맡은 일을 넘긴 뒤 다음 분기부터", "Next quarter, after handing over what I own"],
				["now", "다음 주부터 바로", "Right away, next week"]], "now")
			hints = [t("어느 길이든 지금 맡은 일을 누군가 받아야 시작할 수 있어요.", "Whichever path, someone has to take what you own before it starts.")]
		6:
			_form(t("마지막 날 오후. 책상 위 물건 하나를 동료에게 남기고 갑니다.", "The last afternoon. You leave one thing from your desk with a colleague."))
			_slot("gift", "남길 물건", "What to leave", gift_options(), "")
			_slot("to", "받을 사람", "Who gets it", [
				["jiwoo", "지우", "Jiwoo"],
				["bom", "이봄 · 이번 주에 온 신입", "Bom · the new hire this week"],
				["sophie", "Sophie", "Sophie"]], "")
			hints = [t("정답은 없어요. 누가 이걸 쓸지 생각해 보세요.", "There's no right answer. Think about who would use it.")]


## What is on the desk (equipped and placed items) plus a handwritten note, which is always there.
static func gift_options() -> Array:
	var DeskItems := preload("res://scripts/room/desk_items.gd")
	var out: Array = []
	var seen := {}
	for slot in ["keyboard", "mug", "plant"]:
		var it: Dictionary = DeskItems.equipped(slot)
		if not it.is_empty() and not seen.has(it.id):
			seen[it.id] = true
			out.append([String(it.id), String(it.name.ko), String(it.name.en)])
	for p in DeskItems.placed():
		var it: Dictionary = DeskItems.item(String(p.id))
		if not it.is_empty() and not seen.has(it.id):
			seen[it.id] = true
			out.append([String(it.id), String(it.name.ko), String(it.name.en)])
	out = out.slice(0, 5)
	out.append(["note", "손으로 쓴 메모 한 장", "A handwritten note"])
	return out


func _form(intro: Dictionary) -> void:
	forms_def[id] = {"title": title, "intro": intro, "slots": [], "submit": t("Docs에 올리기", "Post to Docs")}


func _slot(key: String, ko: String, en: String, options: Array, bad: String) -> void:
	var slot := {"id": key, "label": t(ko, en), "options": []}
	for option in options:
		slot.options.append({"id": option[0], "text": t(option[1], option[2])})
	forms_def[id].slots.append(slot)
	rejected[key] = bad


func begin() -> void:
	_build()
	Game.set_time(maxi(Game.minutes(), [540, 660, 900, 540, 690, 900][step - 1]))
	Game.add_issue(issue, title, "platform", Game.L("나", "me"), "progress")
	story.objectives_changed.emit()
	if step == 2 and not data().get("prepared", false):
		if not await _prepare_main():
			return
	if step == 3 and not data().has("missing"):
		data().missing = (MISSING.get(Story.evidence.grade("handoff_quality"), ["stop", "contact", "retry"]) as Array).duplicate()
	if not once("_intro"):
		return
	match step:
		1:
			say("alex", t("전환 다음 월요일이에요. 새 장애는 없어요. 판매자별로 지금 어디에 있는지만 정리해 주세요.",
				"It's the Monday after the cutover. No new incident. Just write down where each seller is now."))
		2:
			say("daniel", t("LEGACY-17 호환 분기, 이제 지울 때예요. 4장에서 만든 특성 테스트가 과거 환불을 지켜 줄 거예요.",
				"Time to delete the LEGACY-17 compatibility branch. The characterization tests from back then will protect archived refunds."))
		3:
			say("jiwoo", t("다음 분기부터 ATLAS 운영은 제가 맡아요. 운영 문서만 보고 한 번 해 볼게요. 막히면 거기서 멈출게요.",
				"I'm taking over ATLAS operations next quarter. I'll run it once from your runbook alone and stop wherever it doesn't say."),
				{"link": {"app": "docs", "label": t("연습 콘솔 열기", "Open the rehearsal console")}})
		4:
			say("alex", t("네 번째 해 면담이에요. 제안은 다섯 개고, 조건이 안 맞는 건 안 맞는다고 그대로 적어 뒀어요.",
				"It's your fourth-year talk. Five offers, and where the conditions don't fit, I wrote that down as it is."))
		5:
			await _open_readme_pr()
		6:
			say("sophie", t("마지막 날이네요. 책상 정리하다가 남기고 갈 거 있으면 골라 봐요.", "Last day, huh. If there's anything on your desk you want to leave behind, pick it."))


func _prepare_main() -> bool:
	var files := {SOURCE: Workspace.content("c12/lookup.ts"), "tests/lookup.test.ts": Workspace.content("c12/lookup.test.ts")}
	# The hidden CI reads the Chapter 4 refund module and its characterization tests; older saves may lack them.
	for pair in [["src/refunds/refund.ts", "c04/refund.ts"], ["tests/refund_characterization.test.ts", "c04/refund_characterization_solution.ts"]]:
		var has := await Workspace._git_in(Workspace.origin, ["cat-file", "-e", "main:" + pair[0]])
		if not is_current():
			return false
		if has.code != 0:
			files[pair[0]] = Workspace.content(pair[1])
	var existing := await Workspace._git_in(Workspace.origin, ["cat-file", "-e", "main:" + SOURCE])
	if not is_current():
		return false
	var ready: bool = existing.code == 0
	if not ready:
		ready = await Workspace.bot_commit("raon", "main", files, "feat(refunds): live lookup still has the LEGACY-17 fallback")
	if not is_current():
		return false
	if not ready:
		say("daniel", t("main 준비 실패. 저장 후 다시 열어 주세요.", "Could not prepare main. Save and reopen to retry."))
		return false
	data().prepared = true
	return true


func resume() -> void:
	_build()
	if step == 2 and not data().get("prepared", false):
		await begin()
		if not is_current():
			return
	if step == 5 and int(data().get("pr", 0)) == 0:
		await begin()
		if not is_current():
			return
	super.resume()


func hidden_tests() -> Dictionary:
	return load_tests(id) if step == 2 else {}


# --- M05 · Bom's README PR ------------------------------------------------------------------------

func _open_readme_pr() -> void:
	if int(data().get("pr", 0)) != 0:
		return
	var rel: Dictionary = Game.state["rel"]
	if not rel.has("bom"):
		rel["bom"] = {"tech": 20, "work": 20, "close": 20, "agree": 35}
	var shown := await Workspace._git_in(Workspace.origin, ["show", "main:README.md"])
	if not is_current():
		return
	var readme := String(shown.get("out", ""))
	if not "Commerse" in readme:
		readme = readme.strip_edges() + "\n\n" + t("## 새 입사자 안내\n\nNEXORA Commerse Cloud 저장소를 처음 열었다면 docs/runbook.md부터 읽으세요.\n",
			"## For new hires\n\nIf this is your first time in the NEXORA Commerse Cloud repository, start with docs/runbook.md.\n")[String(Game.state.get("repo_lang", "ko"))]
		if not await Workspace.bot_commit("alex", "main", {"README.md": readme}, "docs: onboarding notes copied from the ATLAS runbook"):
			return
		if not is_current():
			return
	if not await Workspace.bot_commit("bom", README_BRANCH, {"README.md": readme.replace("Commerse", "Commerce")}, "docs: fix typo in README"):
		return
	if not is_current():
		return
	say("bom", t("안녕하세요, 이번 주에 온 이봄입니다! README를 읽다가 제품명 오타를 봐서 첫 PR을 올렸어요. 리뷰 부탁드려요.",
		"Hi, I'm Bom, I started this week! I spotted a typo in the product name while reading the README, so I opened my first PR. Could you review it?"))
	var pr: Dictionary = await CodeHub.npc_pr("bom", README_BRANCH, "docs: fix typo in README",
		t("README의 제품명 오타(Commerse → Commerce)를 고쳤고, diff로 바뀐 줄을 확인했습니다.", "Corrected the README's product name (Commerse → Commerce) and checked the changed line in the diff."), id, CodeHub.ME)
	if not is_current() or pr.is_empty():
		return
	pr["flags"]["first_pr"] = true
	data().pr = int(pr.id)
	Game.save_soon()


## Bom's PR is the player's to approve and merge; the default reviewer must not step in.
func review(p: Dictionary) -> void:
	if step != 5:
		super.review(p)


func on_event(kind: String, d: Dictionary) -> void:
	match step:
		2:
			if kind == "pr_merged" and int(d.get("pr", 0)) == int(data().get("pr", -1)):
				state()["retired"] = pr().head
				say("daniel", t("LEGACY-17 분기가 사라졌는데 특성 테스트는 그대로 초록이에요. 4년 묵은 숙제 하나 끝.",
					"The LEGACY-17 branch is gone and the characterization tests are still green. One four-year-old chore, done."))
				_maybe_finish()
		5:
			if kind == "player_review" and int(d.get("pr", 0)) == int(data().get("pr", -1)):
				await _answer_bom(String(d.get("verdict", "")))
			elif kind == "pr_merged" and int(d.get("pr", 0)) == int(data().get("pr", -1)):
				await _bom_merged()


func _answer_bom(verdict: String) -> void:
	var p := pr()
	if p.is_empty() or p.state != "open":
		return
	complete("respond")
	if verdict != "lgtm":
		Game.relate("bom", {"agree": -2})
		CodeHub.comment(int(p.id), "bom", t("어느 부분일까요? README에서 바뀐 건 제품명 한 단어예요.", "Which part should I look at? The only change in the README is the one word in the product name."))
		p.flags.needs_my_comment = true
		CodeHub.pr_changed.emit(int(p.id))
		data().asked = int(data().get("asked", 0)) + 1
		return
	if not await _until(func() -> bool: return String(pr().get("ci", {}).get("state", "")) in ["pass", "fail"]):
		return
	# Day one, from the other side: the same words Daniel used.
	CodeHub.review(int(p.id), CodeHub.ME, "approved", t("오타 수정 확인했습니다. 첫 PR 축하해요.", "Typo fix confirmed. Congrats on your first PR."))
	p.flags.hold_merge = false
	var res: Dictionary = await CodeHub.merge(int(p.id), CodeHub.ME)
	if not is_current():
		return
	if not res.get("ok", false):
		p.flags.needs_my_comment = true
		CodeHub.pr_changed.emit(int(p.id))


func _until(predicate: Callable, seconds := 30.0) -> bool:
	var deadline := Time.get_ticks_msec() + int(seconds * 1000)
	while not predicate.call() and Time.get_ticks_msec() < deadline:
		await wait(0.2)
		if not is_current():
			return false
	return bool(predicate.call())


func _bom_merged() -> void:
	complete("respond")
	complete("merged")
	if not once("_merged"):
		finish()
		return
	state()["bom_pr"] = {"asked": int(data().get("asked", 0))}
	Game.relate("bom", {"close": 3, "work": 2})
	await wait(1.5)
	if not is_current():
		return
	say("sophie", t("이봄 씨 첫 PR 병합 축하해요!! 이제 진짜 우리 팀이네요 :)", "Congrats on your first merged PR, Bom!! You're officially on the team :)"))
	say("bom", t("떨려서 push를 세 번 망설였어요. 다들 처음엔 그랬나요?", "I hesitated three times before pushing. Was everyone like that at first?"))
	finish()


# --- M03 · the rehearsal console ------------------------------------------------------------------

func missing() -> Array:
	return data().get("missing", [])


func operate(action: String) -> bool:
	if not is_current() or step != 3 or is_done("rehearse"):
		return false
	var ok := false
	if action == "rehearse":
		ok = true
		Game.advance(15)
		var gaps := missing()
		if gaps.is_empty():
			data().erase("stopped")
			data().erase("feedback")
			state()["rehearsal"] = {"fixed": int(data().get("fixed", 0))}
			Story.evidence.raise("handoff_quality", "rehearsed", id)
			complete("rehearse")
			Game.relate("jiwoo", {"work": 2, "tech": 1})
			say("jiwoo", t("끝까지 갔어요. 한 번도 안 여쭤봤어요. 다음 분기는 제가 할게요.", "I made it to the end without asking you once. I've got next quarter."))
			finish()
		else:
			for line in RUNBOOK:
				if line[0] in gaps:
					data().stopped = line[0]
					data().feedback = t("지우가 멈췄어요: '%s'가 문서에 없어요." % line[1], "Jiwoo stopped: the runbook doesn't have '%s'." % line[2])
					break
	elif action.begins_with("fix_"):
		var key := action.substr(4)
		if key == String(data().get("stopped", "")):
			var gaps := missing()
			gaps.erase(key)
			data().missing = gaps
			data().erase("stopped")
			data().fixed = int(data().get("fixed", 0)) + 1
			data().feedback = t("그 줄을 채웠어요. 처음부터 다시 해 봐요.", "That line is filled in. Run it again from the start.")
			Game.advance(10)
			ok = true
		else:
			data().feedback = t("지우가 멈춘 줄부터 고쳐요. 멈추지 않은 곳은 아직 모르는 거예요.", "Fix the line Jiwoo stopped at. Anywhere it didn't stop, you don't know yet.")
	story.objectives_changed.emit()
	Game.save_soon()
	return ok


# --- forms ----------------------------------------------------------------------------------------

func judge_form(_form_id: String, picks: Dictionary) -> Array:
	var notes: Array = []
	for slot in forms_def[id].slots:
		var picked: Array = FormRules.picked(picks, slot.id)
		if picked.is_empty():
			notes.append(t(slot.label.ko + "을 골라 주세요.", "Pick " + slot.label.en + "."))
			continue
		if picked == [rejected.get(slot.id, "")]:
			notes.append(t(slot.label.ko + " · " + hints[0].ko, slot.label.en + " · " + hints[0].en))
	if not notes.is_empty():
		return notes
	match step:
		1:
			if FormRules.picked(picks, "state") != [outcome()]:
				notes.append(t("Alex: 대시보드 숫자와 다르게 적혀 있어요.", "Alex: That doesn't match the dashboard."))
		2:
			if not is_done("merged"):
				notes.append(t("먼저 LEGACY-17 분기를 지운 PR을 병합하세요.", "Merge the PR that removes the LEGACY-17 branch first."))
		4:
			var path: String = FormRules.picked(picks, "path")[0]
			if not path_ok(path):
				var c := path_condition(path)
				notes.append(t("Alex: 아직 조건이 안 맞아요. " + c.ko, "Alex: The conditions aren't there yet. " + c.en))
	return notes


func on_form_accepted(_form_id: String, picks: Dictionary) -> void:
	var chosen := {}
	for slot in forms_def[id].slots:
		chosen[slot.id] = FormRules.picked(picks, slot.id)[0]
	match step:
		1:
			state()["monday"] = chosen
			say("alex", t("남은 재처리에 이름이 붙었어요. 점심 전에 다 닫혔네요.", "Every retry has a name on it now. All closed before lunch."))
		2:
			state()["keep"] = chosen.keep
			say("raon", t("기존 시스템 판매자는 다음 창까지 옛 조회로 둘게요. 날짜는 공동 문서에 적었어요.", "The sellers on the old system keep the old lookup until their window. The date is in the shared doc."))
		4:
			state()["path"] = chosen.path
			var lines := {
				"technical": t("좋아요. 결제와 주문 사이는 이제 공식적으로 당신 담당이에요.", "Good. The line between payments and orders is officially yours now."),
				"lead": t("다음 분기 계획표 맨 위에 이름 적을게요. 첫 주는 듣기만 해도 돼요.", "I'll put your name at the top of next quarter's plan. You can just listen the first week."),
				"move": t("아쉽지만 좋은 선택이에요. 인계가 끝나면 Jamie에게 연락할게요.", "I'll miss you, but it's a good choice. I'll tell Jamie once the handover is done."),
				"rest": t("한 달 쉬어요. 돌아올 자리는 그대로 있어요.", "Take the month. Your seat will be here when you're back."),
				"small": t("퇴근 뒤 만든 거, 사용자 이름까지 다 안다면서요. 키워 봐요.", "You know every user of that thing by name, right? Grow it."),
			}
			say("alex", lines[chosen.path])
		6:
			state()["gift"] = {"item": chosen.gift, "to": chosen.to}
			var name := Game.npc_name(chosen.to)
			Game.relate(chosen.to, {"close": 3})
			say(chosen.to, t("이거 저 주시는 거예요? 제 책상에 잘 둘게요.", "This is for me? I'll keep it on my desk."))
			say("alex", t("수고했어요. 오늘은 여기까지. 모니터 끄고 가요.", "Good work. That's it for today. Turn the monitor off on your way out."))
			Game.state["flags"]["c12_gift_to"] = name
	complete("publish")
	_maybe_finish()


func _maybe_finish() -> void:
	if all_done():
		finish()
