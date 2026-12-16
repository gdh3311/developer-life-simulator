extends RefCounted
## Event card data. Fields (see scripts/story/events.gd):
##   cat: daily | office | crisis | life | industry      format: chat | call | desk_visit | popup
##   from: NPC id · channel (chat) · title/text {ko,en} · window [from, to] minutes · weight
##   chapters [min, max] · days [fixed days] (curated) · once · cooldown (days) · chain_only
##   cond: rank_min, condition_max, owned, not_owned, flag, not_flag, arc_active
##   decline: choice used when a call is declined
##   choices: [{ id, label, rel {npc: {key: delta}}, cond, money, mins, flag [k, v], own, reply [npc, text],
##              chain [card, days_later, minutes] }]


static func t(ko: String, en: String) -> Dictionary:
	return {"ko": ko, "en": en}


static var ALL := {
	# --- daily -------------------------------------------------------------------------
	"lunch_vote": {
		"cat": "daily", "format": "chat", "from": "mina", "channel": "general", "window": [11 * 60 + 20, 11 * 60 + 50],
		"weight": 2.0, "once": false, "cooldown": 2,
		"text": t("점심 투표! 국밥 vs 샐러드 vs 편의점. 5분 안에 안 정하면 국밥이에요.", "Lunch vote! Soup vs salad vs convenience store. No answer in 5 minutes means soup."),
		"choices": [
			{"id": "join", "label": t("국밥 콜. 같이 가요!", "Soup it is. I'm in!"), "rel": {"mina": {"close": 2}, "sophie": {"close": 1}}, "cond": 8, "mins": 10},
			{"id": "desk", "label": t("오늘은 자리에서 먹을게요.", "I'll eat at my desk today."), "cond": -2},
		],
	},
	"coffee_broken": {
		"cat": "daily", "format": "desk_visit", "from": "mina", "window": [9 * 60 + 30, 11 * 60],
		"cond": {"not_owned": "coffee_machine"},
		"text": t("탕비실 커피 머신이 또 멈췄어요... 혹시 이런 거 잘 고쳐요? 에러 코드가 E-17이래요.", "The kitchen coffee machine stopped again... are you good with these? It says error E-17."),
		"choices": [
			{"id": "fix", "label": t("같이 가 봐요. 물통부터 확인해 보죠.", "Let's take a look. Check the water tank first."), "rel": {"mina": {"close": 3}}, "cond": 6, "mins": 10,
				"reply": ["mina", t("물통이었네요ㅋㅋ 오늘의 영웅이에요.", "It was the tank lol. Hero of the day.")]},
			{"id": "pass", "label": t("지금은 손을 못 떼요. 시설팀에 말해 볼게요.", "Can't step away right now. I'll ping facilities.")},
		],
	},
	"keyboard_noise": {
		"cat": "daily", "format": "chat", "from": "sophie", "window": [10 * 60, 15 * 60], "cond": {"owned": "keyboard_rgb"},
		"text": t("저기... 새 키보드 소리가 좀 커서요ㅠ 회의 때 마이크에 들어가요.", "Um... your new keyboard is a bit loud ㅠ It gets picked up by the mic in meetings."),
		"choices": [
			{"id": "keycaps", "label": t("저소음 스위치로 바꿀게요. 말해 줘서 고마워요.", "I'll switch to silent switches. Thanks for telling me."), "money": -15000, "rel": {"sophie": {"close": 2, "agree": 1}}},
			{"id": "ignore", "label": t("이게 타건감이 좋아서요...", "But the typing feel is so good..."), "rel": {"sophie": {"close": -2}}},
		],
	},
	"emoji_war": {
		"cat": "daily", "format": "chat", "from": "sophie", "channel": "general", "window": [13 * 60 + 30, 16 * 60],
		"text": t("#general에서 '배포 완료' 이모지 투표 중이에요. 🚀 vs 🫡 vs 🍞(?)", "#general is voting on the 'deployed' emoji. 🚀 vs 🫡 vs 🍞(?)"),
		"choices": [
			{"id": "bread", "label": t("🍞. 갓 구운 배포.", "🍞. Freshly baked deploys."), "rel": {"sophie": {"close": 2}, "mina": {"close": 1}}},
			{"id": "skip", "label": t("(조용히 🚀 누르고 일로 돌아간다)", "(quietly vote 🚀 and get back to work)")},
		],
	},
	# --- office ------------------------------------------------------------------------
	"security_training": {
		"cat": "office", "format": "popup", "from": "system", "window": [9 * 60 + 40, 11 * 60], "once": false, "cooldown": 7,
		"title": t("보안 교육 미이수", "Security training overdue"),
		"text": t("분기 보안 교육(30분)을 아직 듣지 않았습니다. 이번 주 안에 이수해 주세요.", "You haven't completed this quarter's security training (30 min). Please finish it this week."),
		"choices": [
			{"id": "now", "label": t("지금 듣기 (30분)", "Take it now (30 min)"), "mins": 30, "flag": ["security_training", true], "cond": -3},
			{"id": "later", "label": t("나중에", "Later"), "chain": ["security_reminder", 1, 10 * 60]},
		],
	},
	"security_reminder": {
		"cat": "office", "format": "popup", "from": "system", "chain_only": true, "once": false,
		"title": t("보안 교육 미이수 · 2일째", "Security training overdue · day 2"),
		"text": t("내일까지 이수하지 않으면 팀장에게 알림이 갑니다.", "If it isn't done by tomorrow, your lead will be notified."),
		"choices": [
			{"id": "now", "label": t("지금 듣기 (30분)", "Take it now (30 min)"), "mins": 30, "flag": ["security_training", true]},
			{"id": "later", "label": t("또 미루기", "Put it off again"), "rel": {"alex": {"work": -2}}},
		],
	},
	"townhall": {
		"cat": "office", "format": "popup", "from": "system", "days": [8], "window": [10 * 60 + 5, 10 * 60 + 5],
		"title": t("전사 타운홀", "Company town hall"),
		"text": t("CEO: \"이번 분기 신규 계약이 두 배가 됐습니다. 예약 판매가 그 데모의 중심이에요.\" 질문 시간입니다.", "CEO: \"New contracts doubled this quarter. Pre-orders are the centerpiece of the demo.\" Q&A time."),
		"choices": [
			{"id": "ask", "label": t("손 들고 묻기: 계약이 늘면 지원 인력도 늘어나나요?", "Raise a hand: will support staff grow with the contracts?"), "rel": {"alex": {"agree": 2}, "mina": {"close": 1}}, "mins": 20,
				"reply": ["alex", t("타운홀 질문 좋았어요. 다들 궁금했는데 아무도 안 물어봤거든요.", "Great town hall question. Everyone wondered and nobody asked.")]},
			{"id": "listen", "label": t("조용히 듣기", "Just listen"), "mins": 20},
		],
	},
	"sophie_visit": {
		"cat": "office", "format": "desk_visit", "from": "sophie", "window": [14 * 60, 16 * 60 + 30], "once": false, "cooldown": 3,
		"text": t("잠깐 시간 돼요? 테스트가 제 컴퓨터에서만 통과해요... 5분이면 될 것 같은데.", "Got a minute? My tests only pass on my machine... probably five minutes."),
		"choices": [
			{"id": "help", "label": t("같이 봐요. 시간대 설정 먼저 확인해 보죠.", "Let's look. Check the time-zone setting first."), "rel": {"sophie": {"tech": 2, "close": 2}}, "mins": 15,
				"reply": ["sophie", t("진짜 시간대였어요...! 고마워요!!", "It really was the time zone...! Thank you!!")]},
			{"id": "later", "label": t("4시에 같이 봐요. 그 전에 뭘 해 봤는지 적어 와요.", "Let's look at 4. Write down what you tried before then."), "rel": {"sophie": {"agree": 1}}},
			{"id": "busy", "label": t("지금은 어려워요.", "Not right now."), "rel": {"sophie": {"close": -2}}},
		],
	},
	# --- crisis (on-call chain) ---------------------------------------------------------
	"oncall_page": {
		"cat": "crisis", "format": "call", "from": "daniel", "window": [9 * 60 + 20, 10 * 60 + 30], "weight": 0.8,
		"cond": {"rank_min": 1}, "decline": "miss",
		"text": t("결제 대행사 응답이 갑자기 느려졌어요. 주문 실패가 조금씩 올라가요. 지금 같이 볼 수 있어요?", "The payment provider suddenly got slow and order failures are creeping up. Can you look with me now?"),
		"choices": [
			{"id": "rollback", "label": t("어제 배포부터 되돌리고 원인을 봐요.", "Roll back yesterday's deploy first, then investigate."), "rel": {"daniel": {"tech": 3, "agree": 2}}, "mins": 20,
				"chain": ["oncall_retro", 1, 9 * 60 + 40]},
			{"id": "solo", "label": t("제가 혼자 볼게요. 다른 분들은 하던 거 하세요.", "I'll handle it alone. Everyone else carry on."), "mins": 45, "cond": -8, "rel": {"daniel": {"tech": 1}},
				"chain": ["oncall_retro", 1, 9 * 60 + 40]},
			{"id": "miss", "label": t("(전화를 받지 못했다)", "(missed the call)"), "rel": {"daniel": {"work": -3}}, "chain": ["oncall_retro", 1, 9 * 60 + 40]},
		],
	},
	"oncall_retro": {
		"cat": "crisis", "format": "chat", "from": "daniel", "chain_only": true,
		"text": t("어제 호출 건, 짧게 회고 남길까요? 무슨 일이 있었는지, 다음엔 뭘 다르게 할지만요.", "About yesterday's page: shall we write a short retro? Just what happened and what we'd do differently."),
		"choices": [
			{"id": "honest", "label": t("제가 놓친 것까지 그대로 적을게요.", "I'll write it as it was, including what I missed."), "rel": {"daniel": {"agree": 3}}, "flag": ["incident_notes", true],
				"chain": ["oncall_coffee", 0, 15 * 60]},
			{"id": "brief", "label": t("별일 아니었으니 한 줄만 쓸게요.", "It was minor; one line is enough."), "rel": {"daniel": {"agree": -2}}},
		],
	},
	"oncall_coffee": {
		"cat": "crisis", "format": "desk_visit", "from": "alex", "chain_only": true,
		"text": t("회고 읽었어요. 숨기지 않고 써 줘서 고마워요. 커피 사 왔어요.", "I read the retro. Thanks for not hiding anything. I brought coffee."),
		"choices": [
			{"id": "thanks", "label": t("감사합니다. 덕분에 살았네요.", "Thank you. I needed that."), "cond": 8, "rel": {"alex": {"close": 3}}},
			{"id": "focus", "label": t("고마워요. 마저 하고 마실게요.", "Thanks. I'll drink it after I finish this."), "rel": {"alex": {"close": 1}}},
		],
	},
	# --- life --------------------------------------------------------------------------
	"family_call": {
		"cat": "life", "format": "call", "from": "family", "window": [16 * 60 + 30, 17 * 60 + 30], "weight": 1.2, "decline": "later",
		"text": t("밥은 먹고 다니니? 요즘 회사는 어때. 주말에 올 수 있어?", "Are you eating properly? How's work these days? Can you come by this weekend?"),
		"choices": [
			{"id": "talk", "label": t("응, 잘 지내. 주말에 갈게.", "I'm good. I'll come this weekend."), "cond": 8, "mins": 10},
			{"id": "later", "label": t("지금 회사라서, 이따 전화할게!", "I'm at work, I'll call you back!"), "cond": -2},
		],
	},
	"rent_notice": {
		"cat": "life", "format": "popup", "from": "system", "chapters": [3, 99], "window": [12 * 60, 13 * 60],
		"title": t("임대차 갱신 안내", "Lease renewal notice"),
		"text": t("다음 달부터 월세가 5만원 오릅니다. 회신 부탁드립니다. — 집주인", "Rent goes up by 50,000 KRW from next month. Please reply. — Landlord"),
		"choices": [
			{"id": "accept", "label": t("그대로 받아들인다", "Accept it"), "money": -50000},
			{"id": "negotiate", "label": t("2년 계약을 조건으로 협상한다", "Negotiate in exchange for a two-year lease"), "money": -20000, "cond": -3, "flag": ["rent_negotiated", true]},
			{"id": "move", "label": t("회사 근처로 이사를 알아본다", "Start looking for a place near the office"), "flag": ["move_plan", true]},
		],
	},
	"cold": {
		"cat": "life", "format": "popup", "from": "system", "window": [9 * 60 + 10, 15 * 60], "once": false, "cooldown": 3,
		"cond": {"condition_max": 30},
		"title": t("몸이 무겁다", "Feeling run down"),
		"text": t("목이 칼칼하고 머리가 무겁다. 요 며칠 너무 달렸다.", "Scratchy throat, heavy head. You've been pushing too hard these past few days."),
		"choices": [
			{"id": "rest", "label": t("오늘은 무리하지 않는다 (속도를 늦춘다)", "Take it easy today"), "cond": 15, "rel": {"alex": {"close": 1}}},
			{"id": "push", "label": t("약 먹고 버틴다", "Take a pill and push through"), "cond": -5},
		],
	},
	# --- industry ------------------------------------------------------------------------
	"competitor_news": {
		"cat": "industry", "format": "popup", "from": "system", "window": [10 * 60, 15 * 60],
		"title": t("DevDaily 속보", "DevDaily breaking"),
		"text": t("경쟁사 커머스 플랫폼, 재시도 폭주로 주문 중복 장애… 판매자 수천 곳 영향", "Rival commerce platform hit by retry storm, duplicate orders… thousands of sellers affected"),
		"choices": [
			{"id": "propose", "label": t("우리 시스템도 같은 상황을 점검하자고 제안한다", "Propose checking our system for the same scenario"), "rel": {"daniel": {"tech": 2}}, "flag": ["competitor_check", true],
				"reply": ["daniel", t("좋은 제안이에요. 우리 재시도 계약 테스트를 그 시나리오로 한 번 더 돌려 봐요.", "Good call. Let's run our retry contract tests against that scenario once more.")]},
			{"id": "read", "label": t("읽고 넘어간다", "Read it and move on")},
		],
	},
	# --- volume batch 1: choices that come back the next day --------------------------------
	"sophie_review": {
		"cat": "office", "format": "chat", "from": "sophie", "window": [10 * 60 + 30, 15 * 60], "chapters": [2, 99],
		"text": t("제 PR에 리뷰 좀 해 줄 수 있어요? 첫 백엔드 PR이라 떨려요. 급한 건 아니에요.", "Could you review my PR? It's my first backend one and I'm nervous. No rush."),
		"choices": [
			{"id": "careful", "label": t("천천히 읽고 질문 위주로 코멘트한다", "Read it properly and comment with questions"), "mins": 25, "rel": {"sophie": {"tech": 2, "close": 2}},
				"chain": ["sophie_pair", 1, 14 * 60]},
			{"id": "quick", "label": t("훑어보고 바로 승인한다", "Skim it and approve"), "mins": 5, "chain": ["sophie_hotfix", 1, 10 * 60]},
		],
	},
	"sophie_pair": {
		"cat": "office", "format": "desk_visit", "from": "sophie", "chain_only": true,
		"text": t("어제 질문들 덕분에 엣지 케이스 두 개를 찾았어요. 오늘 30분만 페어로 같이 봐 줄래요?", "Your questions yesterday found two edge cases. Could we pair for 30 minutes today?"),
		"choices": [
			{"id": "pair", "label": t("좋아요, 같이 봐요", "Sure, let's pair"), "mins": 30, "rel": {"sophie": {"tech": 2, "close": 3}}, "flag": ["sophie_paired", true]},
			{"id": "later", "label": t("오늘은 어렵고 메모로 남겨 줄게요", "Not today; I'll leave notes"), "rel": {"sophie": {"close": 1}}},
		],
	},
	"sophie_hotfix": {
		"cat": "office", "format": "chat", "from": "sophie", "chain_only": true,
		"text": t("어제 그 PR... 빈 장바구니에서 에러가 났대요ㅠ 핫픽스 올렸어요. 다음엔 제가 테스트를 더 적을게요.", "That PR yesterday... it errored on empty carts ㅠ I pushed a hotfix. I'll write more tests next time."),
		"choices": [
			{"id": "own", "label": t("승인한 저도 놓쳤어요. 같이 테스트 추가해요", "I approved it, so I missed it too. Let's add the test together"), "mins": 15, "rel": {"sophie": {"close": 3}, "daniel": {"agree": 1}}},
			{"id": "shrug", "label": t("그럴 수 있죠", "It happens")},
		],
	},
	"friday_deploy": {
		"cat": "office", "format": "chat", "from": "alex", "window": [16 * 60 + 30, 17 * 60 + 20], "chapters": [2, 99],
		"text": t("문구 하나만 바꾸는 배포인데 지금 내보내도 될까요? 고객이 내일 아침 전에 보고 싶대요.", "It's a one-line copy change. Can we ship it now? The customer wants to see it before tomorrow morning."),
		"choices": [
			{"id": "now", "label": t("작으니까 지금 배포해요", "It's small, ship it now"), "mins": 15, "rel": {"alex": {"agree": 2}}, "chain": ["weekend_ping", 1, 9 * 60 + 30]},
			{"id": "morning", "label": t("내일 아침 다 같이 보고 있을 때 내보내요", "Ship tomorrow morning while we're all watching"), "rel": {"alex": {"agree": -1}, "daniel": {"work": 2}},
				"chain": ["monday_calm", 1, 10 * 60]},
		],
	},
	"weekend_ping": {
		"cat": "crisis", "format": "chat", "from": "daniel", "chain_only": true,
		"text": t("어제 배포한 문구, 영어 화면에서 줄바꿈이 깨져서 버튼이 안 보였대요. 밤에 제가 되돌려 놨어요.", "Yesterday's copy change broke line wrapping on the English screen and hid a button. I rolled it back last night."),
		"choices": [
			{"id": "retro", "label": t("고마워요. 영어 화면 확인을 배포 체크리스트에 넣을게요", "Thanks. I'll add an English-screen check to the deploy checklist"), "rel": {"daniel": {"work": 2}}, "flag": ["deploy_checklist", true]},
			{"id": "sorry", "label": t("죄송해요, 다음엔 조심할게요", "Sorry, I'll be careful next time"), "rel": {"daniel": {"work": -1}}},
		],
	},
	"monday_calm": {
		"cat": "office", "format": "chat", "from": "alex", "chain_only": true,
		"text": t("아침 배포 잘 나갔어요. 고객도 확인하고 좋대요. 어제는 제가 좀 조급했네요.", "This morning's deploy went fine and the customer liked it. I was a bit impatient yesterday."),
		"choices": [{"id": "ok", "label": t("다음에도 같이 봐요", "Let's keep doing it this way"), "rel": {"alex": {"agree": 2}}}],
	},
	"flaky_test": {
		"cat": "crisis", "format": "chat", "from": "mina", "window": [10 * 60, 15 * 60], "chapters": [2, 99],
		"text": t("main에서 테스트 하나가 가끔 실패해요. 다시 돌리면 통과하고요. 시간 의존 테스트 같아요.", "One test on main fails now and then and passes on rerun. Looks time-dependent."),
		"choices": [
			{"id": "dig", "label": t("가상 시계로 고정해 볼게요", "I'll pin it with a fake clock"), "mins": 30, "rel": {"mina": {"tech": 3}}, "flag": ["flaky_fixed", true]},
			{"id": "rerun", "label": t("일단 다시 돌려 두죠", "Just rerun it for now"), "chain": ["flaky_again", 1, 11 * 60]},
		],
	},
	"flaky_again": {
		"cat": "crisis", "format": "chat", "from": "mina", "chain_only": true,
		"text": t("그 테스트가 오늘은 Sophie PR에서 터져서, Sophie가 한 시간 동안 자기 코드를 의심했어요.", "That test blew up in Sophie's PR today, and she spent an hour doubting her own code."),
		"choices": [
			{"id": "fix", "label": t("지금 고칠게요. 가상 시계로요", "I'll fix it now, with a fake clock"), "mins": 30, "rel": {"mina": {"tech": 2}, "sophie": {"close": 2}}, "flag": ["flaky_fixed", true]},
			{"id": "skip", "label": t("건너뛰기 표시를 해 둘게요", "I'll mark it as skipped"), "rel": {"mina": {"agree": -2}}},
		],
	},
	"phishing_mail": {
		"cat": "office", "format": "popup", "from": "system", "window": [9 * 60 + 20, 16 * 60], "chapters": [2, 99],
		"title": t("메일: [CodeHub] 비밀번호를 재설정하세요", "Mail: [CodeHub] Reset your password"),
		"text": t("보낸 사람 codehub-security@c0dehub-mail.net · '24시간 안에 재설정하지 않으면 저장소 접근이 막힙니다.'", "From codehub-security@c0dehub-mail.net · 'Reset within 24 hours or lose repository access.'"),
		"choices": [
			{"id": "report", "label": t("Taeseok에게 피싱으로 신고한다", "Report it to Taeseok as phishing"), "flag": ["phish_reported", true],
				"reply": ["taeseok", t("신고 고마워요. 도메인에 숫자 0이 들어 있죠? 오늘 세 명이 같은 메일을 받았어요. 전사 공지 낼게요.", "Thanks for reporting. See the zero in the domain? Three people got it today. I'll send a company notice.")]},
			{"id": "open", "label": t("링크를 열어 본다", "Open the link"), "chain": ["phish_followup", 1, 9 * 60 + 15]},
		],
	},
	"phish_followup": {
		"cat": "office", "format": "chat", "from": "taeseok", "chain_only": true,
		"text": t("어제 그 피싱 링크를 연 기록이 있어요. 비밀번호는 안 넣으셨죠? 혹시 몰라 세션을 끊고 토큰을 다시 발급했어요.", "Our logs show you opened yesterday's phishing link. You didn't enter a password, right? Just in case, I cut your sessions and reissued your token."),
		"choices": [
			{"id": "thanks", "label": t("안 넣었어요. 고마워요, 주소를 더 꼼꼼히 볼게요", "I didn't. Thanks, I'll read addresses more carefully"), "flag": ["phish_lesson", true]},
		],
	},
	"meetup_talk": {
		"cat": "industry", "format": "chat", "from": "daniel", "window": [12 * 60 + 30, 16 * 60], "chapters": [3, 99],
		"text": t("판교 백엔드 밋업에서 10분 발표자를 찾는대요. 중복 주문 이야기 해 보는 거 어때요? 회사 정보만 빼면 돼요.", "The Pangyo backend meetup needs a 10-minute speaker. How about the duplicate-order story? Just leave out company details."),
		"choices": [
			{"id": "yes", "label": t("해 볼게요", "I'll do it"), "rel": {"daniel": {"close": 2}}, "flag": ["meetup_talk", true], "chain": ["meetup_night", 2, 17 * 60 + 30]},
			{"id": "no", "label": t("이번엔 듣기만 할게요", "I'll just listen this time")},
		],
	},
	"meetup_night": {
		"cat": "industry", "format": "popup", "from": "system", "chain_only": true,
		"title": t("밋업 발표 날", "Meetup talk night"),
		"text": t("떨렸지만 끝났다. 질문이 다섯 개나 나왔고, 한 명은 '우리도 똑같이 겪었다'며 명함을 줬다.", "You were nervous, but it's done. Five questions, and someone handed you a card saying 'we went through exactly that.'"),
		"choices": [
			{"id": "share", "label": t("발표 자료를 팀 Wiki에 올린다", "Post the slides on the team Wiki"), "rel": {"alex": {"close": 1}, "daniel": {"agree": 2}}, "cond": -4},
			{"id": "rest", "label": t("집에 가서 바로 잔다", "Go home and sleep"), "cond": 4},
		],
	},
	"os_update": {
		"cat": "daily", "format": "popup", "from": "system", "window": [9 * 60 + 15, 11 * 60 + 30], "once": false, "cooldown": 6,
		"title": t("업데이트 준비 완료", "Updates ready"),
		"text": t("보안 업데이트를 설치하려면 다시 시작해야 합니다. (약 20분)", "A restart is needed to install security updates. (about 20 minutes)"),
		"choices": [
			{"id": "now", "label": t("지금 설치 (커피 타러 간다)", "Install now (go make coffee)"), "mins": 20, "cond": 3},
			{"id": "later", "label": t("내일 다시 알림", "Remind me tomorrow"), "chain": ["os_forced", 1, 9 * 60 + 5]},
		],
	},
	"os_forced": {
		"cat": "daily", "format": "popup", "from": "system", "chain_only": true, "once": false,
		"title": t("업데이트를 미룰 수 없습니다", "Updates can't wait any longer"),
		"text": t("보안 정책에 따라 지금 다시 시작합니다. 열려 있던 터미널 세션이 닫혔다.", "Restarting now per security policy. Your open terminal sessions were closed."),
		"choices": [{"id": "ok", "label": t("…네", "…okay"), "mins": 30, "cond": -3}],
	},
	# --- chapter 11 optional story events (days 31-33) ---------------------------------
	"c11_pre_cutover_lunch": {
		"cat": "daily", "format": "chat", "from": "mina", "channel": "general",
		"chapters": [11, 11], "days": [31], "window": [11 * 60 + 25, 12 * 60 + 5],
		"text": t("전환 체크리스트는 잠깐 접어 두고 점심 먹으러 갈래요? 근처 국밥집에 자리 있대요. 첫 10분은 일 얘기 금지예요.",
			"Close the cutover checklist for an hour and grab lunch? The soup place nearby has a table. No work talk for the first ten minutes."),
		"brightloop": {
			"from": "raon",
			"text": t("전환 창 열기 전에 점심은 제때 먹죠. 1층 식당에 자리가 남았어요. 체크리스트 얘기는 식후에 이어 가고요.",
				"Let's eat on time before the cutover window opens. There's a table open downstairs. We can pick up the checklist after lunch."),
		},
		"choices": [
			{"id": "join", "label": t("좋아요, 오늘은 다 같이 먹고 와요", "Sounds good, let's eat together"),
				"cond": 10, "mins": 15, "rel": {"mina": {"close": 2}, "alex": {"close": 1}}, "flag": ["c11_ev_lunch", "together"],
				"reply": ["mina", t("밥 먹고 나니까 긴장이 조금 풀리네요. 오후엔 정해진 순서대로만 가요.", "That took the edge off. This afternoon we just follow the list.")],
				"reply_brightloop": ["raon", t("제때 먹고 나니 집중이 낫네요. 오후엔 합의한 순서대로 진행하죠.", "Eating on time helps focus. This afternoon we follow the agreed sequence.")]},
			{"id": "quick", "label": t("간단히 먹고 15분만 먼저 돌아와서 대조 표본을 볼게요", "I'll eat quick and get back 15 minutes early to check the sample"),
				"cond": 4, "mins": 10, "rel": {"mina": {"work": 2}}, "flag": ["c11_ev_lunch", "quick"]},
			{"id": "solo", "label": t("오늘은 혼자 잠깐 걸으면서 머리 좀 식히고 올게요", "I'll take a quiet walk on my own to clear my head"),
				"cond": 12, "mins": 15, "rel": {"mina": {"agree": 1}}, "flag": ["c11_ev_lunch", "walk"]},
		],
	},
	"c11_unsent_checkin": {
		"cat": "office", "format": "popup", "from": "system",
		"chapters": [11, 11], "days": [31], "window": [15 * 60 + 40, 16 * 60 + 30],
		"title": t("확인만 하려다 멈춘 메시지", "The message you almost sent"),
		"text": t("채팅 입력창에 '지금 어디까지 됐어요? 확인만요'라고 적어 두고 전송 직전에 멈췄다. 정해진 공유 시각까지는 아직 25분이 남았다.",
			"You typed 'How far along is it? Just checking' in chat and stopped before pressing Enter. The agreed check-in is still 25 minutes away."),
		"brightloop": {
			"text": t("공동 채널 입력창에 '인수 대조 어디까지 됐어요? 확인만요'라고 적어 두고 멈췄다. 양사 공유 시각까지는 아직 25분이 남았다.",
				"You typed 'How far is the receiving check? Just checking' in the shared channel and stopped. The joint check-in is still 25 minutes away."),
		},
		"choices": [
			{"id": "delete", "label": t("입력한 말을 지우고 약속한 공유 시각까지 기다린다", "Delete the draft and wait for the agreed check-in time"),
				"cond": 6, "rel": {"mina": {"agree": 2}, "daniel": {"work": 1}}, "flag": ["c11_ev_stopped_msg", "waited"],
				"reply": ["jiwoo", t("약속한 시각 맞춰서 표본 대조 결과 올렸어요! 중간에 끊기지 않아서 한 번에 정리했어요.",
					"Posted the sample check right on the check-in mark! Finishing without interruptions kept it clean.")]},
			{"id": "note", "label": t("지금 묻는 대신 다음 공유 때 확인할 항목 하나만 메모에 남긴다", "Jot down one question for the next check-in instead of pinging now"),
				"cond": 3, "mins": 5, "rel": {"alex": {"work": 2}}, "flag": ["c11_ev_stopped_msg", "noted"]},
			{"id": "send", "label": t("그래도 불안해서 짧게 확인 메시지를 보낸다", "Still uneasy—send the quick check-in anyway"),
				"cond": -4, "rel": {"mina": {"agree": -1}}, "flag": ["c11_ev_stopped_msg", "sent"],
				"reply": ["hana", t("확인했어요. 다만 중간 확인이 겹치면 대조 로그 정리할 시간이 줄어요. 다음엔 정시에 묶어서 올릴게요.",
					"Got it. Extra mid-check pings eat into reconciliation time though—I'll bundle the next update on the hour.")]},
		],
	},
	"c11_shift_snacks": {
		"cat": "daily", "format": "desk_visit", "from": "hana",
		"chapters": [11, 11], "days": [32], "window": [14 * 60 + 20, 15 * 60 + 30],
		"text": t("다음 교대 들어가기 전에 잠깐 들렀어요. 인계 문서에 중단 기준까지 적혀 있어서 숨이 좀 트이네요. 야간 교대 때 제일 버티기 좋은 간식이 뭐예요?",
			"Stopped by before my shift starts. Seeing the rollback thresholds written into the handoff doc already helps. What snack actually gets you through a late shift?"),
		"brightloop": {
			"text": t("공동 전환 다음 교대 들어가기 전에 잠깐 들렀어요. Brightloop 쪽 체크리스트랑 인계 표가 맞물려 있어서 든든하네요. 야간 교대 때 제일 버티기 좋은 간식이 뭐예요?",
				"Stopped by before the next joint cutover shift. Having the Brightloop checklist line up with the handoff table helps a lot. What snack actually gets you through a late shift?"),
		},
		"choices": [
			{"id": "buy", "label": t("1층에서 따뜻한 차랑 견과류 사다 교대 자리에 놓아둘게요 (12,000원)", "Grab hot tea and mixed nuts downstairs for the shift desk (12,000 KRW)"),
				"money": -12000, "cond": 6, "mins": 10, "rel": {"mina": {"close": 2}, "sophie": {"close": 1}}, "flag": ["c11_ev_shift_snack", "bought"],
				"reply": ["hana", t("메모랑 같이 잘 받았어요. 덕분에 교대 시작할 때 기분이 훨씬 낫네요.", "Got them along with the note. Makes starting the shift feel a lot better.")]},
			{"id": "pantry", "label": t("탕비실 에너지바랑 드립백 챙겨서 인계 메모 옆에 둘게요", "Put pantry energy bars and drip coffee next to the handoff note"),
				"cond": 4, "mins": 5, "rel": {"alex": {"close": 1}, "mina": {"work": 1}}, "flag": ["c11_ev_shift_snack", "pantry"],
				"reply": ["hana", t("물 끓이는 시간까지 계산한 구성이네요. 고마워요.", "Already planned around boiling water. Thanks.")]},
			{"id": "note", "label": t("간식은 취향이 다르니 인계 첫 줄에 먼저 볼 대시보드 셋만 굵게 적어 둘게요", "Snacks are personal—I'll bold the first three dashboards to check at the top of the handoff"),
				"cond": 2, "mins": 5, "rel": {"daniel": {"work": 2}}, "flag": ["c11_ev_shift_snack", "note"],
				"reply": ["hana", t("솔직히 그게 제일 반가운 간식이에요. 바로 찾아볼 수 있겠네요.", "Honestly that's the best snack you could leave. Saves ten minutes right at handover.")]},
		],
	},
	"c11_quiet_morning": {
		"cat": "life", "format": "popup", "from": "system",
		"chapters": [11, 11], "days": [33], "window": [9 * 60 + 15, 9 * 60 + 45],
		"title": t("알림이 없는 아침", "A morning without alerts"),
		"text": t("오전 아홉 시, 휴대폰과 모니터를 열었는데 밤사이 호출이 한 건도 없다. 운영 채널에는 다음 교대자가 남긴 '야간 대조 0건, 정상 유지' 한 줄만 떠 있다.",
			"Nine in the morning. You check your phone and monitor—not a single overnight page. Only one line sits in the ops channel: 'Overnight reconciliation 0 diffs, steady.'"),
		"brightloop": {
			"text": t("오전 아홉 시, Brightloop 대시보드와 알림함을 열었는데 밤사이 호출이 한 건도 없다. 공동 운영 채널에는 '야간 인수 대조 0건, 정상 유지' 한 줄만 남아 있다.",
				"Nine in the morning. You open the Brightloop dashboard and inbox—not a single overnight page. One line sits in the shared ops channel: 'Overnight receiving check 0 diffs, steady.'"),
		},
		"choices": [
			{"id": "breathe", "label": t("커피 한 잔 내리고 아무 일도 일어나지 않은 아침을 그대로 받아들인다", "Pour a coffee and let a quiet morning just be quiet"),
				"cond": 14, "rel": {"alex": {"close": 1}, "mina": {"close": 1}}, "flag": ["c11_ev_quiet_morning", "rested"]},
			{"id": "verify", "label": t("알림 경로가 꺼진 건 아닌지 헬스체크 한 번만 확인한다", "Check alert pipeline health once, just to be sure it isn't muted"),
				"cond": 6, "mins": 5, "rel": {"daniel": {"tech": 2}}, "flag": ["c11_ev_quiet_morning", "verified"],
				"reply": ["hana", t("알림 경로 정상 맞아요. 저도 새벽에 테스트 핑 한 번 쳐 봤거든요.", "Alert routing really is healthy. I sent a test ping at 3 AM just to be sure too.")]},
			{"id": "thank", "label": t("야간 교대 기록에 고맙다는 짧은 답장을 남긴다", "Leave a short thank-you note on the overnight shift log"),
				"cond": 10, "rel": {"mina": {"close": 2}, "sophie": {"close": 1}}, "flag": ["c11_ev_quiet_morning", "thanked"],
				"reply": ["hana", t("인계가 깔끔해서 조용히 지나갔어요. 이제 낮 교대 부탁해요.", "Clean handoff kept it quiet. Daytime shift is all yours.")]},
		],
	},
	# --- chapter 12 optional story events (days 34-35) ---------------------------------
	"c12_first_commit": {
		"cat": "life", "format": "popup", "from": "system",
		"chapters": [12, 12], "days": [34], "window": [9 * 60 + 40, 10 * 60 + 25],
		"title": t("첫 커밋 다시 보기", "Looking back at your first commit"),
		"text": t("이력을 정리하다가 맨 아래쪽 커밋에서 손이 멈췄다. 첫 출근 날 올린 README의 'Commerse' 오타 수정. 그때는 git push 한 줄에도 한참 망설였는데, 그 위로 4년의 기록이 쌓여 있다.",
			"While cleaning up history, you stop at the bottom of the log: your first-day fix for the 'Commerse' typo in README. Back then you hesitated over a single git push; four years of history sit above it now."),
		"brightloop": {
			"text": t("공동 저장소 이력을 정리하다가 오래된 첫 커밋이 눈에 띄었다. NEXORA 첫 출근 날 올린 README의 'Commerse' 오타 수정. 회사와 책상은 달라졌지만, 그 한 줄이 지금의 Brightloop 작업까지 이어져 있다.",
				"While tidying the shared repository history, an old commit catches your eye: your first-day 'Commerse' README fix at NEXORA. The office and desk changed, yet that one line led all the way to your work at Brightloop."),
		},
		"choices": [
			{"id": "onboarding", "label": t("첫 PR 링크를 신입 온보딩 예시 메모에 조용히 붙여 둔다", "Quietly add the first PR link to the onboarding examples note"),
				"cond": 6, "rel": {"sophie": {"close": 2}, "daniel": {"agree": 1}}, "flag": ["c12_ev_first_commit", "onboarding_note"],
				"reply": ["jiwoo", t("온보딩 문서 밑에 첫 PR 예시 봤어요! 처음부터 큰 걸 고치지 않아도 된다는 게 안심이 돼요.",
					"Saw the first-PR example at the bottom of the onboarding doc! It's reassuring to know nobody starts with something huge.")]},
			{"id": "smile", "label": t("오타 하나 고치며 떨던 날을 떠올리고 미소 지은 뒤 창을 닫는다", "Smile at how nervous a one-word fix used to feel, and close the log"),
				"cond": 10, "rel": {"daniel": {"close": 1}}, "flag": ["c12_ev_first_commit", "smiled"]},
			{"id": "send_daniel", "label": t("그 시절을 아는 Daniel에게 스크린샷 한 장을 보낸다", "Send a screenshot of the commit to Daniel, who remembers that week"),
				"cond": 8, "rel": {"daniel": {"close": 3}}, "flag": ["c12_ev_first_commit", "sent_daniel"],
				"reply": ["daniel", t("기억나요. 그날 설명 칸을 성실하게 채워 줬었죠. 좋은 습관은 오래 남네요.",
					"I remember. You wrote a thorough PR description even for one typo. Good habits stick.")]},
		],
	},
	"c12_old_promise": {
		"cat": "office", "format": "chat", "from": "seojin",
		"chapters": [12, 12], "days": [34], "window": [14 * 60, 14 * 60 + 55],
		"text": t("오래전에 '나중에는 판매자가 직접 정산 진행을 볼 수 있게 해 보겠다'고 하셨던 거 기억하세요? 오늘 마감 때 대시보드 한 번 보고 여섯 시에 불 끄고 나왔어요. 그때 약속에 이제야 답장드려요.",
			"Remember years ago when you promised sellers would one day see settlement progress themselves? Today I checked the dashboard once and turned off the lights at six. Replying to that old promise at last."),
		"brightloop": {
			"text": t("예전 NEXORA 시절에 '판매자가 직접 정산 진행을 볼 수 있게 해 보겠다'고 하셨던 거 기억하세요? Brightloop 쪽으로 옮기신 뒤에도 모자이크 공동 화면에 그게 그대로 들어왔더라고요. 오늘 여섯 시에 마감하고 나왔어요.",
				"Remember back at NEXORA when you promised sellers would see settlement progress themselves? Even after you moved to Brightloop, it made it into the shared Mosaic screen. I closed up at six today."),
		},
		"choices": [
			{"id": "share_team", "label": t("팀 전체가 같이 만든 결과예요. 공용 채널에도 공유해도 될까요?", "The whole team earned this reply. Mind if I share it in the team channel?"),
				"cond": 10, "rel": {"alex": {"close": 2}, "mina": {"close": 2}, "sophie": {"close": 1}}, "flag": ["c12_ev_old_promise", "shared"],
				"reply": ["seojin", t("물론이죠. 예전에 수작업 장부 같이 봐 주셨던 분들께도 안부 전해 주세요.",
					"Of course. Say hello to everyone who looked through my paper ledger back then too.")]},
			{"id": "support_note", "label": t("기억해 주셔서 감사해요. 정산 화면에 불편한 점이 있으면 언제든 공식 창구로 남겨 주세요.", "Thank you for remembering. Anytime the progress view feels unclear, drop a note in the support channel."),
				"cond": 6, "rel": {"alex": {"work": 2}, "mina": {"work": 1}}, "flag": ["c12_ev_old_promise", "documented"],
				"reply": ["seojin", t("이제는 문의 창구도 어디 있는지 다 알아요. 고생 많으셨어요.",
					"I know right where the support channel is now. Thanks for all the work.")]},
			{"id": "quiet_thanks", "label": t("여섯 시에 퇴근하셨다니 다행이에요. 그 한 줄이면 충분합니다.", "Glad you got to close up at six. That one line is plenty."),
				"cond": 12, "rel": {"sophie": {"close": 2}}, "flag": ["c12_ev_old_promise", "personal"]},
		],
	},
	"c12_desk_share": {
		"cat": "daily", "format": "desk_visit", "from": "jiwoo",
		"chapters": [12, 12], "days": [35], "window": [10 * 60, 10 * 60 + 45],
		"text": t("책상 정리하고 계셨어요? 서랍 위에 올려 둔 단축키 메모랑 오래된 테스트 노트, 넘길 만한 게 있으면 제가 받아 가도 돼요? 처음 들어왔을 때부터 궁금했거든요.",
			"Tidying up your desk? If you're passing on that shortcut note and old test notebook on the drawer, could I take one? I've wondered about them since my first week."),
		"brightloop": {
			"text": t("책상 정리하고 계셨어요? NEXORA 시절부터 들고 오셨다던 단축키 메모랑 장애 체크리스트 노트, 넘길 만한 게 있으면 저한테 하나 주실 수 있어요?",
				"Tidying up your desk? That shortcut note you brought over from NEXORA and your incident checklist notebook—if you're passing anything on, could I have one?"),
		},
		"choices": [
			{"id": "shortcut_note", "label": t("단축키 메모는 지우 씨 모니터에 붙여 둬요. 저도 첫날에 물려받은 거예요.", "Stick the shortcut note on your monitor. Someone passed it to me on my first day too."),
				"cond": 8, "rel": {"sophie": {"close": 2}, "mina": {"close": 1}}, "flag": ["c12_ev_desk_share", "shortcut_note"],
				"reply": ["jiwoo", t("바로 붙여 놨어요! 나중에 또 새 사람 들어오면 저도 그대로 넘겨줄게요.",
					"Put it right on my bezel! When the next new hire joins, I'll pass it along too.")]},
			{"id": "notebook", "label": t("장애 체크리스트 노트를 줄게요. 빈 페이지가 반 넘게 남았으니 지우 씨 기록으로 채워 봐요.", "Take the checklist notebook. More than half the pages are blank—fill the rest with your own notes."),
				"cond": 6, "rel": {"daniel": {"tech": 2}, "mina": {"work": 1}}, "flag": ["c12_ev_desk_share", "notebook"],
				"reply": ["jiwoo", t("감사해요. 첫 페이지에 '확인한 사실과 추측 나누기' 적혀 있는 것부터 따라 해 볼게요.",
					"Thanks. I'll start with the line on page one: 'separate verified facts from guesses.'")]},
			{"id": "keep", "label": t("노트는 위키 링크로 공유하고, 오래 쓴 소품들은 이번에도 제 가방에 챙겨 갈게요.", "I'll share the notes on the Wiki and keep the worn desk pieces in my bag this time too."),
				"cond": 6, "rel": {"sophie": {"agree": 1}, "alex": {"close": 1}}, "flag": ["c12_ev_desk_share", "kept"],
				"reply": ["jiwoo", t("위키 링크 북마크해 뒀어요. 오래 쓴 물건은 원래 주인 책상에 있어야죠.",
					"Bookmarked the Wiki link. Well-used desk things belong with their owner anyway.")]},
		],
	},
	"c12_next_month": {
		"cat": "life", "format": "chat", "from": "sophie",
		"chapters": [12, 12], "days": [35], "window": [14 * 60 + 15, 15 * 60 + 5],
		"text": t("큰 전환도 마무리됐잖아요. 다음 달 달력에 일 말고 개인 일정 하나는 먼저 적어 뒀어요? 저도 이번엔 미루던 거 하나 잡으려고요.",
			"The big cutover is finally behind us. Did you put at least one personal plan on next month's calendar before work fills it? I'm finally booking something I kept putting off."),
		"brightloop": {
			"text": t("모자이크 전환 끝난 거 들었어요. Brightloop 쪽 정리 끝나면 다음 달 달력에 일 말고 개인 일정 하나는 먼저 잡아 뒀어요?",
				"Heard the Mosaic cutover wrapped up. Once things settle at Brightloop, did you put at least one personal plan on next month's calendar first?"),
		},
		"choices": [
			{"id": "rest_days", "label": t("사흘쯤 연차 붙여서 알림 끄고 쉬는 날을 먼저 비워 둘게요", "Block three days off with notifications muted before anything else fills the month"),
				"cond": 12, "rel": {"sophie": {"close": 2}}, "flag": ["c12_ev_next_month", "rest_days"],
				"reply": ["sophie", t("제일 잘한 결정이에요. 이번엔 진짜 일 얘기 없이 다녀와요.",
					"Best call. Go without checking a single thread this time.")]},
			{"id": "catch_up", "label": t("예전에 미뤘던 사람들이랑 저녁 약속 두 개부터 잡아 둘게요", "Book the two dinners I kept postponing with people I worked with"),
				"cond": 10, "rel": {"sophie": {"close": 2}, "alex": {"close": 1}, "mina": {"close": 1}}, "flag": ["c12_ev_next_month", "catch_up"],
				"reply": ["sophie", t("그 목록에 저도 끼워 줘요. 첫날 국밥집에서 다시 만나도 좋고요.",
					"Count me in on that list. Even the first-day soup place works.")]},
			{"id": "weekly_rhythm", "label": t("거창한 계획 대신 매주 수요일 저녁을 비워 두는 규칙부터 넣어 둘게요", "Nothing big—just keep Wednesday evenings clear every week from now on"),
				"cond": 10, "rel": {"daniel": {"agree": 1}, "sophie": {"agree": 1}}, "flag": ["c12_ev_next_month", "weekly_rhythm"],
				"reply": ["sophie", t("길게 가는 건 그런 작은 약속이더라고요. 저도 수요일은 비워 볼게요.",
					"Small routines are the ones that actually stick. I might block Wednesdays too.")]},
		],
	},
}
