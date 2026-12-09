extends "res://scripts/story/mission.gd"
## C08 M07 — "Whose time did it save?" The pilot dashboard shows one green number: AICode wrote the
## three converters in 7 minutes. The report for leadership needs a headline and an appendix. The
## real review seconds from M01 (flags.c08_pilot.review) are the measured number; the hours spent on
## the notice incident (days 22–23, code AICode committed) appear nowhere on the dashboard.
## Records automation_report: inflated (gains only), qualified (limits or review time), measured (both).

const Notice := preload("res://scripts/story/notice_incident.gd")


func _init() -> void:
	id = "c08_07"
	chapter = 8
	day = 24
	issue = "NXR-087"
	title = t("줄어든 시간은 누구의 시간", "Whose time did it save?")
	objectives = [
		{"id": "report", "app": "docs", "text": t("Docs에서 시범 보고서의 첫 줄과 부록 정하기", "Choose the pilot report's headline and appendix in Docs")},
	]
	hints = [
		t("대시보드는 AI가 쓴 시간만 잽니다. 검토 시간은 22일 차에 게임이 실제로 재 둔 값이 있어요.", "The dashboard only counts the AI's writing time. Day 22's real review time was measured by the game."),
		t("부록은 탓을 적는 곳이 아니라 숫자에 안 잡힌 확인 작업을 적는 곳이에요.", "The appendix isn't for blame. It lists the checking work the number leaves out."),
	]
	_build_form()


## Total measured review time across the three pilot PRs, in seconds.
static func review_seconds() -> int:
	var total := 0
	var review = Game.state["flags"].get("c08_pilot", {}).get("review", {})
	if review is Dictionary:
		for k in review:
			total += int(review[k])
	return total


static func written_minutes() -> int:
	var total := 0
	var written = Game.state["flags"].get("c08_pilot", {}).get("written", {"amount": 2, "phone": 2, "order_time": 3})
	if written is Dictionary:
		for k in written:
			total += int(written[k])
	return total


static func duration_text(seconds: int) -> Dictionary:
	var m := seconds / 60
	var s := seconds % 60
	return {"ko": ("%d분 %d초" % [m, s]) if m > 0 else ("%d초" % s), "en": ("%d min %d s" % [m, s]) if m > 0 else ("%d s" % s)}


func _build_form() -> void:
	var review := duration_text(review_seconds())
	var written := written_minutes()
	forms_def = {"automation_report": {
		"title": t("자동화 시범 보고서", "Automation pilot report"),
		"intro": t("경영진 대시보드: 'PR 작성 %d분 · CI 3/3 초록'. 22일 차에 게임이 잰 사람 검토 시간은 %s였어요. 공지 사고 조사와 복구(22~23일 차)는 대시보드 어디에도 없습니다." % [written, review["ko"]],
			"Leadership dashboard: 'PRs written in %d min · CI 3/3 green'. The human review time measured on day 22 was %s. The notice incident investigation and restoration (days 22–23) appear nowhere on the dashboard." % [written, review["en"]]),
		"submit": t("Alex에게 보고서 보내기", "Send the report to Alex"),
		"slots": [
			{"id": "headline", "label": t("보고서 첫 줄", "Headline"), "options": [
				{"id": "written", "text": t("AI가 변환기 세 개를 %d분 만에 작성했습니다." % written, "AI wrote three converters in %d minutes." % written)},
				{"id": "with_review", "text": t("변환기 세 개: AI 작성 %d분 + 사람 검토 %s (실측)." % [written, review["ko"]],
					"Three converters: AI writing %d min + human review %s (measured)." % [written, review["en"]])},
				{"id": "guess", "text": t("변환기 세 개: AI 작성 %d분 + 사람 검토 약 5분." % written, "Three converters: AI writing %d min + human review about 5 min." % written)},
			]},
			{"id": "appendix", "label": t("부록: 대시보드에 없는 것", "Appendix: what the dashboard leaves out"), "options": [
				{"id": "none", "text": t("부록 없음. 수치가 보여 주는 그대로.", "No appendix. The numbers speak for themselves.")},
				{"id": "limits", "text": t("주문 시각의 시간대 가정은 사람이 쓴 계약 테스트로 잡았고, 공지 캐시 사고의 조사·복구 시간은 시범 수치에 없습니다.",
					"The order-time zone assumption was caught by a human-written contract test, and the notice cache incident's investigation and recovery time isn't in the pilot numbers.")},
				{"id": "blame", "text": t("공지 캐시 사고는 AI가 만든 버그이므로 시범 실패로 봐야 합니다.", "The notice cache incident was an AI bug, so the pilot should count as a failure.")},
			]},
		],
	}}


func begin() -> void:
	Game.set_time(maxi(Game.minutes(), 9 * 60 + 30))
	Game.add_issue(issue, title, "pilot", Game.L("나", "me"), "progress")
	_build_form()
	if once("_intro"):
		say("alex", t("어제 말한 시범 대시보드요. 경영진 화면엔 초록색 숫자 하나만 있어요. 이번 주 보고서의 첫 줄과 부록을 정해 주세요.",
			"About the pilot dashboard I mentioned. Leadership sees one green number. Please decide the headline and appendix for this week's report."),
			{"link": {"app": "docs", "label": t("시범 보고서 열기", "Open the pilot report")}})
		if Story.evidence.grade("career_focus") == "lead":
			say("alex", t("다음 주 발표는 당신이 해요. 숫자가 무엇을 재고 무엇을 안 쟀는지 질문이 나올 거예요.",
				"You're presenting it next week. Expect questions about what the number measures and what it doesn't."))
		else:
			say("daniel", t("검토 시간은 22일 차에 재 둔 게 있어요. 측정 방식도 같이 적어 두면 다음 시범 팀이 그대로 쓸 수 있어요.",
				"We measured review time on day 22. Write down how it was measured so the next pilot team can reuse it."))


func judge_form(_form_id: String, picks: Dictionary) -> Array:
	var notes: Array = []
	if FormRules.picked(picks, "headline") == ["guess"]:
		notes.append(t("Daniel: 검토 시간은 22일 차에 실제로 재 뒀어요. 어림한 숫자 대신 잰 숫자를 써요.",
			"Daniel: We measured review time on day 22. Use the measured number, not a guess."))
	if FormRules.picked(picks, "appendix") == ["blame"]:
		notes.append(t("나경: 누구 탓인지가 아니라 어떤 확인이 빠졌는지를 적어요. 그 코드는 사람 리뷰도 통과했어요.",
			"Nakyung: Write which check was missing, not whose fault it was. That code passed a human review too."))
	return notes


func resume() -> void:
	if form_done("automation_report"):
		finish()


func on_form_accepted(_form_id: String, picks: Dictionary) -> void:
	var headline: String = FormRules.picked(picks, "headline")[0]
	var appendix: String = FormRules.picked(picks, "appendix")[0]
	var grade := "inflated"
	if headline == "with_review" and appendix == "limits":
		grade = "measured"
	elif headline == "with_review" or appendix == "limits":
		grade = "qualified"
	Story.evidence.raise("automation_report", grade, id)
	Game.state["flags"]["c08_report"] = {"headline": headline, "appendix": appendix, "grade": grade, "review_seconds": review_seconds()}
	complete("report")
	match grade:
		"measured":
			doc_comment("automation_report", "daniel", t("이 숫자면 다음 분기 인원 계획을 짜도 되겠어요. 검토 시간이 빠진 계획은 늘 모자랐거든요.",
				"We can plan next quarter's staffing on these numbers. Plans without review time always came up short."))
			Game.relate("daniel", {"tech": 2, "agree": 2})
			say("alex", t("경영진이 '검토 시간은 왜 넣었냐'고 물었어요. 대답할 숫자가 있어서 다행이었어요.",
				"Leadership asked why review time is in there. Glad we had a number to answer with."))
		"qualified":
			doc_comment("automation_report", "alex", t("한계는 적혔어요. 다음엔 검토와 복구 시간도 숫자로 남겨 봐요.",
				"The limits are noted. Next time, put review and recovery time in numbers too."))
			say("alex", t("보냈어요. 대시보드 옆에 한 줄이라도 붙은 게 다음 결정에 도움이 될 거예요.",
				"Sent. Even one line next to the dashboard will help the next decision."))
		_:
			doc_comment("automation_report", "nakyung", t("공지 사고 이틀이 어디에도 없네요.", "Two days of the notice incident aren't anywhere in this."))
			Game.relate("nakyung", {"agree": -2})
			say("alex", t("경영진은 좋아했어요. 다른 팀에도 '작성 %d분'으로 확대하자는 얘기가 나왔어요." % written_minutes(),
				"Leadership loved it. There's talk of rolling it out to other teams on 'written in %d min'." % written_minutes()))
	finish()
