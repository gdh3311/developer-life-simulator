extends "res://scripts/story/mission.gd"

const Notice := preload("res://scripts/story/notice_incident.gd")


func _init() -> void:
	id = "c08_06"
	chapter = 8
	day = 23
	issue = "SEC-018"
	title = t("고객에게 설명하는 문장", "What we tell customers")
	objectives = [{"id": "draft", "app": "docs", "text": t("Yuri가 보낼 공지 문장을 검토하고 승인 받기", "Prepare the notice for Yuri to approve")}]
	forms_def = {"customer_notice": {
		"title": t("판매자에게 보낼 공지 초안", "Draft notice to sellers"),
		"intro": t("어제 상품 페이지를 운영했던 판매자에게 보낼 메시지예요. 숫자와 조치는 앞서 승인된 조사표와 관찰 결과까지만 적으세요.",
			"This update is for sellers whose products were live yesterday. Use the approved findings and the rollout observation."),
		"submit": t("Yuri에게 공지 검토 요청", "Send to Yuri for approval"),
		"slots": [
			{"id": "facts", "label": t("확인된 내용", "What we know"), "options": [
				{"id": "scoped", "text": t("다른 판매자의 상품 공지가 표시된 요청 한 건을 확인했습니다. 기록이 없는 구간은 영향 범위를 확인하는 중입니다.",
					"We confirmed one request where a page showed another seller's notice. We are still investigating the scope of the gap in our records.")},
				{"id": "certain", "text": t("영향은 한 건뿐이며 다른 화면에는 문제가 없었습니다.", "Exactly one request was affected. All other pages were fine.")},
				{"id": "omit", "text": t("일시적인 화면 문제가 있었습니다.", "There was a temporary display issue.")},
			]},
			{"id": "action", "label": t("현재 조치", "What we're doing"), "options": [
				{"id": "limited", "text": t("공지 표시를 잠시 중단하고 수정한 뒤 해오름에서만 다시 시작했습니다. 다른 판매자의 공지는 검증 후 재개할 예정입니다.",
					"We paused notices, applied a fix, and restored them at Sunrise only. Other sellers' notices will return after verification.")},
				{"id": "all", "text": t("모든 판매자에게 정상적으로 공지가 표시됩니다.", "Notices are back for every seller.")},
				{"id": "jargon", "text": t("캐시 키 직렬화를 변경했고 테스트는 전부 초록입니다.", "We changed cache key serialization and all tests are green.")},
			]},
			{"id": "next", "label": t("다음 안내", "Next update"), "options": [
				{"id": "time", "text": t("내일 %s까지 추가 확인 결과를 이 메일로 안내드리겠습니다." % Notice.WINDOW, "We'll reply to this email by %s tomorrow with what we've confirmed." % Notice.WINDOW)},
				{"id": "soon", "text": t("결과가 나오면 안내드리겠습니다.", "We'll update you once we know more.")},
			]},
		],
	}}


func begin() -> void:
	Game.set_time(maxi(Game.minutes(), 15 * 60 + 20))
	Game.add_issue(issue, title, "support", "Yuri", "progress")
	say("yuri", t("판매자들이 공지가 왜 안 보이는지 묻고 있어요. 앞서 확인한 사실, 지금 어디까지 재개했는지, 다시 알려드릴 시각을 적어요. 승인되면 제가 보내는 걸로 기록할게요.",
		"Sellers are asking why their notice disappeared. State what we confirmed, where notices are back, and when we'll update them. I'll record the approved draft as sent."),
		{"link": {"app": "docs", "label": t("공지 초안 열기", "Open the draft")}})


func judge_form(_form_id: String, picks: Dictionary) -> Array:
	var notes: Array = []
	if FormRules.picked(picks, "facts") != ["scoped"]:
		notes.append(t("Yuri: 확인된 한 건과 아직 모르는 전체 범위를 함께 적어요. 고객에게 어떤 화면이었는지 알려야 합니다.",
			"Yuri: State the confirmed request and the unknown total together. The seller needs to know what was displayed."))
	if FormRules.picked(picks, "action") != ["limited"]:
		notes.append(t("Yuri: 판매자가 지금 어디에서 공지를 볼 수 있는지 적어요. 확인한 곳은 해오름뿐이에요.",
			"Yuri: Say where sellers can see notices now. We've only verified Sunrise."))
	if FormRules.picked(picks, "next") != ["time"]:
		notes.append(t("Yuri: 새 결과가 없어도 약속한 시각에 현재 상황을 알려야 해요. 다음 안내 시각을 적어요.",
			"Yuri: We'll send a status update at the promised time even if nothing changes. Give them a time."))
	if not Notice.state().has("scope") or not Notice.state().has("observation"):
		notes.append(t("아직 승인된 조사표나 첫 관찰 기록이 없습니다.", "The approved scope or first observation is missing."))
	return notes


func resume() -> void:
	if form_done("customer_notice"):
		finish()


func on_form_accepted(_form_id: String, picks: Dictionary) -> void:
	Notice.state()["notice"] = {"picks": picks.duplicate(true), "next_update": Notice.WINDOW}
	complete("draft")
	doc_comment("customer_notice", "yuri", t("승인. 다음 안내는 내일 10시까지, 고객 성공팀에서 보냅니다.",
		"Approved. Customer Success will send the next update by 10:00 tomorrow."))
	Game.relate("yuri", {"work": 4, "agree": 2})
	say("yuri", t("승인했어요. 해오름 담당자가 '그럼 다른 곳은 아직 기다리면 되는 거죠?' 하고 답했어요. 내일 10시에는 제가 먼저 소식 전할게요.",
		"Approved. Sunrise replied, 'So the other shops should wait for now, right?' I'll send the next update by ten tomorrow."))
	say("alex", t("내일 아침에 시범 대시보드를 같이 볼까요? 오늘 조사하고 검토한 시간은 보고서의 어디에 들어있는지, 저도 한번 보고 싶어요.",
		"Can we look at the pilot dashboard tomorrow morning? I want to see where today's investigating and reviewing landed in the report."))
	finish()
