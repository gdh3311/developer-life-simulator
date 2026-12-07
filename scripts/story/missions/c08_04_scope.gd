extends "res://scripts/story/mission.gd"

const Notice := preload("res://scripts/story/notice_incident.gd")


func _init() -> void:
	id = "c08_04"
	chapter = 8
	day = 23
	issue = "SEC-015"
	title = t("어디까지 보였나요", "How far did it show?")
	objectives = [
		{"id": "replay", "app": "monitor", "target": "notice", "text": t("Monitor에서 공지 사고 기록 네 줄 확인하기", "Review the four notice incident records in Monitor")},
		{"id": "classify", "app": "docs", "text": t("Docs에 확인된 범위와 빈 구간을 정리하기", "Record the confirmed exposure and gaps in Docs")},
	]
	var slots: Array = []
	for record in Notice.RECORDS:
		slots.append({"id": record["id"], "label": record["label"], "options": [
			{"id": "confirmed", "text": t("화면 노출 확인", "Confirmed on a page")},
			{"id": "possible", "text": t("노출 가능성", "Possible exposure")},
			{"id": "unknown", "text": t("기록이 없어 확인 불가", "Unknown due to missing records")},
		]})
	slots.append({"id": "count", "label": t("보고서에 남길 숫자", "Number to include in the report"), "options": [
		{"id": "one", "text": t("확인된 고유 요청 1건. 전체 규모는 미확정.", "One confirmed distinct request. Total scope is unknown.")},
		{"id": "two", "text": t("확인된 고유 요청 2건. 전체 규모도 2건.", "Two confirmed distinct requests and two total.")},
		{"id": "none", "text": t("전체 규모가 없으므로 확인된 사례도 0건.", "Zero confirmed cases because the total is unknown.")},
	]})
	forms_def = {"scope": {
		"title": t("공지 사고 영향 범위", "Notice incident scope"),
		"intro": t("Monitor의 보관 기록을 근거로 행마다 분류하세요. 여러 줄에서 같은 요청 번호가 나올 수 있습니다.",
			"Classify each row using the archived Monitor records. More than one row can refer to the same request ID."),
		"submit": t("나경에게 조사표 보내기", "Send findings to Nakyung"), "slots": slots,
	}}


func begin() -> void:
	Game.set_time(maxi(Game.minutes(), 9 * 60 + 10))
	Game.add_issue(issue, title, "investigation", Game.L("나", "me"), "progress")
	say("nakyung", t("키 수정은 나갔어요. 고객에게 어디까지 보였는지 답할 때까지 상품 공지는 잠시 숨겨 둡니다. 보관 기록에는 화면 확인, 캐시 조회, 그리고 수집이 끊긴 구간이 있어요.",
		"The key fix shipped. Product notices are paused while we work out what we can tell customers. The archive contains a verified page, a cache lookup, and a gap in collection."),
		{"link": {"app": "monitor", "target": "notice", "label": t("공지 사고 기록 열기", "Open the incident archive")}})
	if Story.evidence.at_least("log_contract", "minimal"):
		say("mina", t("전에 정한 로그 기준 덕분에 요청 번호와 결과만 맞춰 볼 수 있어요. 수집기가 꺼졌던 시간은 그 기준으로도 채울 수 없어요.",
			"Our earlier logging rules let us match request IDs to outcomes. Even those rules can't fill in the time the collector was down."))


func on_event(kind: String, _detail: Dictionary) -> void:
	if kind == "notice_replay" and int(Notice.state().get("seen", 0)) == Notice.RECORDS.size():
		complete("replay")


func resume() -> void:
	if int(Notice.state().get("seen", 0)) == Notice.RECORDS.size():
		complete("replay")
	if form_done("scope"):
		finish()


func judge_form(_form_id: String, picks: Dictionary) -> Array:
	if not is_done("replay"):
		return [t("나경: Monitor에서 기록을 끝까지 확인한 뒤 판단해 주세요.", "Nakyung: Finish reviewing the records in Monitor before classifying them.")]
	var notes: Array = []
	for record in Notice.RECORDS:
		if FormRules.picked(picks, record["id"]) == [record["bucket"]]:
			continue
		match record["id"]:
			"view", "retry":
				notes.append(t("지원팀의 화면 확인과 R-071을 함께 보세요. 같은 요청을 뒷받침하는 기록입니다.", "Read the verified page alongside R-071. Both records corroborate the same request."))
			"lookup":
				notes.append(t("캐시가 값을 돌려준 것과 화면에 표시된 것은 다른 증거예요.", "A cache returning a value and a page displaying it are different evidence."))
			"gap":
				notes.append(t("수집이 멈춘 동안은 화면이 정상이었는지조차 확인할 수 없어요.", "We can't tell what appeared on a page while collection was down."))
	if FormRules.picked(picks, "count") != ["one"]:
		notes.append(t("나경: 확인된 요청 번호는 R-071 하나예요. 전체 규모는 이 자료로 셀 수 없어요.", "Nakyung: There is one verified request ID, R-071. These records can't establish a total."))
	return notes


func on_form_accepted(_form_id: String, picks: Dictionary) -> void:
	Notice.state()["scope"] = {"confirmed": Notice.confirmed_requests(), "total_known": false, "classification": picks.duplicate(true)}
	complete("classify")
	doc_comment("scope", "nakyung", t("R-071 한 건과 전체 규모 미확정을 같이 적어 주세요.", "Keep the one confirmed R-071 record and the unknown total together."))
	Game.relate("nakyung", {"work": 3})
	say("nakyung", t("이 조사표면 유리에게 넘길 수 있어요. 이제 공지 기능은 검증한 곳부터 열죠.", "Yuri can use this report. Now restore notices only where we can verify them."))
	finish()
