extends "res://scripts/story/mission.gd"
## C07 M08 — "The name of the next role." A one-on-one with Daniel and Alex: lead the small refund
## project (Jiwoo and Hana on the schedule) or take the deep technical work (the settlement engine).
## Records career_focus (lead / technical), which shapes chapters 8–12. While you're in the meeting,
## Jiwoo finishes something on her own from the docs: the chapter's last scene.


func _init() -> void:
	id = "c07_08"
	chapter = 7
	day = 21
	issue = "NXR-078"
	title = t("다음 역할의 이름", "The name of the next role")
	objectives = [
		{"id": "talk", "app": "chat", "text": t("Daniel, Alex와 1:1 면담", "One-on-one with Daniel and Alex")},
		{"id": "after", "text": t("면담 뒤 메시지 확인", "Check messages after the meeting")},
	]
	hints = [
		t("어느 쪽도 틀린 답은 아니에요. 뒤 챕터의 일이 기술 검토 중심이냐, 사람과 일정 조정 중심이냐가 달라져요.", "Neither is wrong. Later chapters lean on technical review or on coordinating people and schedules."),
	]


func begin() -> void:
	Game.set_time(maxi(Game.minutes(), 15 * 60))
	Game.add_issue(issue, title, "career", Game.L("나", "me"), "progress")
	if Game.pending_choice("c07_role") or is_done("talk"):
		return
	say("alex", t("반년 동안 지우 온보딩, 승인 규칙, 휴가 인계까지 맡았잖아요. 다음 분기에 이름을 붙이려고 해요.",
		"Over six months you onboarded Jiwoo, set the approval rules, and handed off your leave. Next quarter we want to give that a name."))
	await wait(1.5)
	if not is_current():
		return
	choice("daniel", t("두 자리가 있어요. 환불 개선 프로젝트를 이끄는 리드, 아니면 정산 엔진을 깊게 파는 기술 담당. 어느 쪽이 좋겠어요?",
		"There are two seats: lead the refund improvement project, or own the settlement engine as the deep technical person. Which one?"),
		"c07_role", [
			["lead", t("작은 프로젝트 리드: 지우와 Hana의 일정, 범위, 리뷰 순서를 맡는다", "Small project lead: own Jiwoo and Hana's schedule, scope and review order")],
			["technical", t("깊은 기술 업무: 정산 엔진 설계와 어려운 리뷰를 맡는다", "Deep technical work: own the settlement engine design and the hard reviews")]])


func on_event(kind: String, d: Dictionary) -> void:
	if kind != "choice" or String(d.get("key", "")) != "c07_role":
		return
	var focus := String(d.get("option", ""))
	Story.evidence.raise("career_focus", focus, id)
	Game.state["flags"]["c07_role"] = focus
	complete("talk")
	match focus:
		"lead":
			Game.relate("alex", {"agree": 3, "work": 2})
			say("alex", t("좋아요. 첫 주는 일정표보다 각자 어디서 막히는지부터 들어 봐요.", "Good. The first week, listen to where each person gets stuck before you touch the schedule."))
			say("daniel", t("코드 리뷰는 계속 같이 봐요. 리드라고 코드에서 손 떼는 건 아니니까요.", "Keep reviewing code with me. Leading doesn't mean letting go of the code."))
		"technical":
			Game.relate("daniel", {"tech": 3, "agree": 2})
			say("daniel", t("정산 엔진 설계 문서부터 같이 봐요. 어려운 리뷰는 이제 당신 이름으로 갑니다.", "Let's start with the settlement engine design doc. The hard reviews go under your name now."))
			say("alex", t("일정은 제가 잡을게요. 대신 기술 판단이 필요하면 바로 부를게요.", "I'll handle the schedule. When it needs a technical call, I'll come to you."))
	await wait(2.5)
	if not is_current():
		return
	Game.set_time(maxi(Game.minutes(), 17 * 60 + 40))
	say("jiwoo", t("면담 중이셔서 안 불렀는데요, 스테이징 배포 혼자 했어요! setup.md랑 승인 규칙 문서 보고 했어요. 덕분에요 🙂",
		"You were in the meeting so I didn't ping you, but I did the staging deploy myself! I followed setup.md and the approvals doc. Thanks to you 🙂"))
	complete("after")
	finish()
