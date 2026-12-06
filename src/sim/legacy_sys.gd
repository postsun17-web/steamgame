class_name LegacySys
extends RefCounted
## Each saved city owns its chain of chapters. Nothing here reads Profile.
## Only the history and a chapter's entry conditions travel to another city.

const ACTIONS := ["a0", "a1", "a2"]


static func begin(w: World, carry: Dictionary) -> void:
	if w.mode != "campaign" or not CampaignDB.has(w.mission):
		return
	if carry.get("target", "") == w.mission and carry.get("nation", "") == SettingDB.nation_of(w.setting_id):
		w.legacy = carry.duplicate(true)
	else:
		w.legacy = {
			"run": Crypto.new().generate_random_bytes(8).hex_encode(),
			"nation": SettingDB.nation_of(w.setting_id), "active": "",
			"history": [], "records": {}, "target": w.mission,
		}
	w.legacy["options"] = []
	w.legacy["reviewed"] = 0
	w.legacy["baseline"] = 0
	w.legacy["story"] = w.legacy.get("story", {}).duplicate(true)
	w.legacy["entry_story"] = w.legacy.story.duplicate(true)
	match w.legacy.active:
		"renown": w.favor = minf(w.favor + 8.0, 100.0)
		"a0": w.give_stock("rice", 80)
		"a1": w.tools += 12
		"a2": w.give_stock("wood", 25)
		_: return
	w.log_chronicle("legacy.inherited", [title(w, w.legacy.active)])


static func title(w: World, kind: String) -> String:
	if kind == "renown":
		return "legacy.renown"
	return "legacy.%s.%s" % [SettingDB.nation_of(w.setting_id), kind]


static func task(w: World, kind: String) -> String:
	if kind == "renown":
		return "legacy.any"
	return "civic.%s%s" % [SettingDB.nation_of(w.setting_id), kind.right(1)]


static func progress(w: World) -> int:
	var kind: String = w.legacy.get("active", "")
	var key := "done" if kind == "renown" else kind
	return maxi(0, int(w.civic.get(key, 0)) - int(w.legacy.get("baseline", 0)))


static func matches(w: World, action: int) -> bool:
	var kind: String = w.legacy.get("active", "")
	return w.mission_state == "" and (kind == "renown" or kind == "a%d" % action)


## The annual review alone settles favour. The first delivery instead opens
## an expedited route for the rest of this review period.
static func on_delivery(w: World, action: int) -> void:
	if not matches(w, action) or progress(w) != 1:
		return
	var args := [title(w, w.legacy.active), task(w, w.legacy.active)]
	w.post("good", "growth.pledged", args)
	w.log_chronicle("growth.pledged", args)


static func monthly(w: World) -> void:
	var kind: String = w.legacy.get("active", "")
	if kind == "" or w.mission_state != "" or w.months <= 0:
		return
	var years := w.months / Balance.MONTHS_PER_YEAR
	if years <= int(w.legacy.get("reviewed", 0)):
		return
	var count := progress(w)
	w.legacy.reviewed = years
	w.legacy.baseline = int(w.legacy.baseline) + count
	var kept := count > 0
	w.favor = clampf(w.favor + (3 if kept else -3), 0.0, 100.0)
	var key := "legacy.kept" if kept else "legacy.missed"
	w.log_chronicle(key, [title(w, kind)])
	w.post("good" if kept else "warn", key, [title(w, kind)])
	if w.legacy.get("story", {}).is_empty():
		w.legacy["story"] = {"kept": kept}


## Leave simultaneous questions and mission results alone. An unanswered pledge
## follows the player to the next chapter of this era, just like the legacy.
static func ask_pending(w: World) -> void:
	if w.legacy.is_empty() or w.mission_state != "" or not w.decision.is_empty():
		return
	var story: Dictionary = w.legacy.get("story", {})
	if story.has("kept") and not story.has("answer"):
		EventSys.ask(w, {"kind": "legacy"})


static func _story_id(w: World) -> String:
	return "legacy.story.%s.%s" % [SettingDB.nation_of(w.setting_id), "kept" if w.legacy.story.kept else "missed"]


static func describe(w: World) -> Dictionary:
	var kind: String = w.legacy.active
	var prefix := _story_id(w)
	var cost := 0 if w.legacy.story.kept else 90
	var choices := []
	for index in 2:
		var required := cost if index == 0 else 0
		var effect: Dictionary
		if w.legacy.story.kept:
			effect = {"money": 150} if index == 0 else {"mood": 5}
		else:
			effect = {"favor": 3} if index == 0 else {"mood": -2}
		choices.append({"label": [prefix + str(index), []], "cost": required, "need": {},
			"outcomes": [{"p": 1, "fx": effect}],
			"ok": EventSys.affordable(w, required, {})})
	return {"title": [title(w, kind), []], "text": [prefix, [task(w, kind)]], "choices": choices}


static func choose(w: World, index: int) -> Dictionary:
	var story: Dictionary = w.legacy.story
	if story.has("answer"):
		return {}
	var choices: Array = describe(w).choices
	var i := 0 if index == 0 and choices[0].ok else 1
	var fx: Dictionary = choices[i].outcomes[0].fx
	if int(choices[i].cost) > 0:
		fx["money"] = -int(choices[i].cost)
	var outcome := _story_id(w) + str(i) + ".result"
	story["answer"] = i
	EventSys.apply_fx(w, fx)
	w.log_chronicle(outcome)
	return {"text": [outcome, []], "fx": fx}


## Mutable play after a win must not rewrite this chapter or its eligible choices.
static func finish(w: World) -> void:
	if w.mode != "campaign" or not CampaignDB.has(w.mission) or w.legacy.has("result"):
		return
	if w.legacy.is_empty():
		begin(w, {})
	var values := []
	for g: Array in MissionSys.goals(w):
		values.append(MissionSys.value(w, g))
	w.legacy["result"] = {"months": w.months, "values": values}
	if w.mission_state == "won":
		var empty := 0
		var idle := 0
		for h: Building in w.buildings.values():
			if not h.def.is_house() or h.pop <= 0: continue
			if h.stored_food() == 0: empty += 1
			if EconomySys.worker_count(h) == 0: idle += 1
		w.legacy.result.city_check = [empty, idle, int(w.sentiment)]
	if w.mission_state != "won":
		return
	var row := {"months": w.months, "trade": w.trade_total, "done": int(w.civic.get("done", 0))}
	for action in ACTIONS:
		row[action] = int(w.civic.get(action, 0))
	w.legacy.records[w.mission] = row
	if CampaignDB.next_of(w.mission) != "":
		return
	var totals := {"setting": w.setting_id, "chapters": w.legacy.records.size(), "choice": ""}
	for field in ["months", "trade", "done", "a0", "a1", "a2"]:
		var sum := 0
		for chapter: Dictionary in w.legacy.records.values():
			sum += int(chapter.get(field, 0))
		totals[field] = sum
	w.legacy.history.append(totals)
	if CampaignDB.following(w.mission) == "":
		return
	w.legacy.options.append("renown")
	for action in ACTIONS:
		if int(totals[action]) > 0:
			w.legacy.options.append(action)


static func _carry(w: World, target: String) -> Dictionary:
	var data := {"target": target}
	for field in ["run", "nation", "active", "history", "records"]:
		data[field] = w.legacy[field]
	return data.duplicate(true)


static func retry(w: World) -> Dictionary:
	if w.legacy.is_empty():
		return {}
	var data := _carry(w, w.mission)
	data["story"] = w.legacy.get("entry_story", {}).duplicate(true)
	return data


static func advance(w: World, choice: String = "") -> Dictionary:
	if w.mission_state != "won":
		return {}
	var target := CampaignDB.following(w.mission)
	if target == "":
		return {}
	finish(w)
	var data := _carry(w, target)
	if CampaignDB.next_of(w.mission) != "":
		data["story"] = w.legacy.get("story", {}).duplicate(true)
		return data if choice == "" else {}
	if not w.legacy.options.has(choice):
		return {}
	data.active = choice
	data.history.back()["choice"] = choice
	data.records = {}
	return data
