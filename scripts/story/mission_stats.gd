extends RefCounted
## One sample per mission, stored alongside its objectives. Freeze deltas at completion
## so later rewards and time between missions never change earlier results.


static func _clock() -> int:
	return Game.day() * 1440 + Game.minutes()


static func begin(id: String, partial := false) -> void:
	var mission: Dictionary = Game.state["story"][id]
	if mission.has("metrics"):
		return
	var xp := {}
	for skill in Story.career.SKILLS:
		xp[skill] = Story.career.xp(skill)
	mission["metrics"] = {
		"start": _clock(), "xp_start": xp, "ci_start": Game.stat("ci_fail"),
		"last_run": Game.stat("test_runs"), "local": 0, "partial": partial,
	}
	if partial:
		Game.save_soon()


static func local_result(id: String, data: Dictionary) -> void:
	var sample: Dictionary = Game.state["story"][id].get("metrics", {})
	# Workspace increments the run number before broadcasting the result.
	var run := Game.stat("test_runs")
	if sample.is_empty() or run <= int(sample["last_run"]):
		return
	sample["last_run"] = run
	if data.get("ok") == false:
		sample["local"] += 1


static func _current(sample: Dictionary) -> Dictionary:
	var xp := {}
	for skill in Story.career.SKILLS:
		xp[skill] = maxi(0, Story.career.xp(skill) - int(sample["xp_start"][skill]))
	# CodeHub re-emits CI events on restore but only increments ci_fail for new runs.
	return {
		"minutes": maxi(0, _clock() - int(sample["start"])),
		"ci": maxi(0, Game.stat("ci_fail") - int(sample["ci_start"])),
		"local": int(sample["local"]), "xp": xp, "partial": sample["partial"],
	}


static func finish(id: String) -> void:
	var mission: Dictionary = Game.state["story"][id]
	var sample: Dictionary = mission.get("metrics", {})
	if sample.has("start"):
		var result := _current(sample)
		result["day"] = Game.day()
		mission["metrics"] = result


static func summary() -> Dictionary:
	var totals := {"minutes": 0, "local": 0, "ci": 0, "xp": {}}
	var by_day := {}
	var active := {}
	var untracked := 0
	for m in Story.missions():
		var mission: Dictionary = Game.state["story"].get(m.id, {})
		var sample: Dictionary = mission.get("metrics", {})
		var row: Dictionary
		if mission.get("status") == "done":
			if not sample.has("day"):
				untracked += 1
				continue
			row = sample.duplicate()
			var day := int(sample["day"])
			if not by_day.has(day):
				by_day[day] = []
			by_day[day].append(row)
		elif mission.get("status") == "active" and sample.has("start"):
			row = _current(sample)
			active = row
		else:
			continue
		row["id"] = m.id
		for key in ["minutes", "local", "ci"]:
			totals[key] += int(row[key])
		for skill in row["xp"]:
			totals.xp[skill] = int(totals.xp.get(skill, 0)) + int(row.xp[skill])
	# Registry order defines play order within a day, but chapters can register out of sequence.
	var days := by_day.keys()
	days.sort()
	var history := []
	for day in days:
		history.append_array(by_day[day])
	history.reverse()
	return {"active": active, "history": history, "totals": totals, "untracked": untracked}
