extends RefCounted
## Execution days stay stable for old saves; chapter and narrative date are presentation metadata.

const DATA := {
	1: {"title": {"ko": "첫 출근", "en": "First days"}, "period": {"ko": "첫 번째 달", "en": "Month one"}, "first_day": 1, "last_day": 4, "planned": 10, "complete": true},
	2: {"title": {"ko": "내 이름이 적힌 업무", "en": "A task with my name on it"}, "period": {"ko": "두 번째 달", "en": "Month two"}, "first_day": 5, "last_day": 7, "planned": 8, "complete": true},
	3: {"title": {"ko": "처음부터 끝까지", "en": "From start to finish"}, "period": {"ko": "네 번째 달", "en": "Month four"}, "first_day": 8, "last_day": 10, "planned": 8, "complete": true},
	4: {"title": {"ko": "오래된 결정", "en": "An old decision"}, "period": {"ko": "일곱 번째 달", "en": "Month seven"}, "first_day": 11, "last_day": 13, "planned": 8, "complete": true},
	5: {"title": {"ko": "사람들이 몰려오는 날", "en": "The day everyone shows up"}, "period": {"ko": "열 번째 달", "en": "Month ten"}, "first_day": 14, "last_day": 16, "planned": 8, "complete": true},
	6: {"title": {"ko": "같은 업계 다른 책상", "en": "Same industry, different desk"}, "period": {"ko": "열한 번째 달", "en": "Month eleven"}, "first_day": 17, "last_day": 18, "planned": 6, "complete": true},
	7: {"title": {"ko": "누군가의 첫 PR", "en": "Someone's first PR"}, "period": {"ko": "열여섯 번째 달", "en": "Month sixteen"}, "first_day": 19, "last_day": 21, "planned": 8, "complete": true},
	8: {"title": {"ko": "초록색으로 가득한 대시보드", "en": "A dashboard full of green"}, "period": {"ko": "열여덟 번째 달", "en": "Month eighteen"}, "first_day": 22, "last_day": 24, "planned": 8, "complete": true},
	9: {"title": {"ko": "이름이 바뀐 팀", "en": "The team with a new name"}, "period": {"ko": "스물다섯 번째 달", "en": "Month twenty-five"}, "first_day": 25, "last_day": 27, "planned": 8, "complete": true},
	10: {"title": {"ko": "두 회사가 쓰는 기록", "en": "A record shared by two companies"}, "period": {"ko": "서른한 번째 달", "en": "Month thirty-one"}, "first_day": 28, "last_day": 30, "planned": 8, "complete": true},
	11: {"title": {"ko": "금요일 전환", "en": "The Friday cutover"}, "period": {"ko": "서른일곱 번째 달", "en": "Month thirty-seven"}, "first_day": 31, "last_day": 33, "planned": 8, "complete": true},
	12: {"title": {"ko": "다음 사람의 첫날", "en": "The next person's first day"}, "period": {"ko": "마흔세 번째 달", "en": "Month forty-three"}, "first_day": 34, "last_day": 35, "planned": 6, "complete": true},
}


static func for_day(day: int) -> int:
	if day >= 34:
		return 12
	if day >= 31:
		return 11
	if day >= 28:
		return 10
	if day >= 25:
		return 9
	if day >= 22:
		return 8
	if day >= 19:
		return 7
	if day >= 17:
		return 6
	if day >= 14:
		return 5
	if day >= 11:
		return 4
	if day >= 8:
		return 3
	return 2 if day >= 5 else 1


static func weekday(day: int) -> int:
	return (day - int(DATA[for_day(day)]["first_day"])) % 7
