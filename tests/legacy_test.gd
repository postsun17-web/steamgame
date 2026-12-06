extends SceneTree
## Isolated transition fixtures. The campaign playtest covers earning the wins.
## Use -- write and then -- read to test a complete engine restart between phases.

var failures := 0
var checks := 0
var completed := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("LEGACY: ", label)


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	Settings.autosave_months = 0
	SaveStore.DIR = "user://naru_test_legacy/"
	Profile.PATH = "user://naru_test_legacy/profile.cfg"
	_profile_recovery()
	var args := OS.get_cmdline_user_args()
	for nation in SettingDB.NATIONS:
		if not args.has("read"):
			_write(nation)
		if not args.has("write"):
			_read(nation)
	if not args.has("write"):
		check(completed == 9, "all nine transitions")
		root.get_node("Sfx").get("events").clear()
		root.get_node("Music").set_process(false)
		await _ui(args.has("shots"))
	print("LEGACY: %d transitions read, %d checks, %d failures" % [completed, checks, failures])
	quit(1 if failures else 0)


func _profile_recovery() -> void:
	SaveStore.ensure_dir()
	var previous_path := Profile.PATH
	Profile.PATH = SaveStore.DIR + "profile_probe_%d.cfg" % OS.get_process_id()
	var path := ProjectSettings.globalize_path(Profile.PATH)
	var backup := path + ".previous"
	Profile.load_file()
	check(Profile.record_win("korea_silla_1", 30), "write profile")
	check(Profile.earn("town") and not Profile.save_failed, "persist honour")
	var before := FileAccess.get_file_as_bytes(path)
	# Block only the staging path. This works even when permission checks are disabled.
	check(DirAccess.make_dir_absolute(path + ".tmp") == OK, "block profile staging")
	check(not Profile.record_win("korea_silla_1", 14) and Profile.save_failed, "report profile failure")
	check(before == FileAccess.get_file_as_bytes(path), "failure preserves committed profile")
	check(Profile.missions["korea_silla_1"] == 14, "pending best time retained")
	check(DirAccess.remove_absolute(path + ".tmp") == OK, "unblock profile staging")
	check(Profile.save_file() and not Profile.save_failed, "retry pending profile")
	check(DirAccess.rename_absolute(path, backup) == OK, "interrupt profile replacement")
	Profile.load_file()
	check(FileAccess.file_exists(path) and not FileAccess.file_exists(backup), "recover previous profile")
	check(Profile.missions.get("korea_silla_1") == 14 and Profile.has_achievement("town"), "recover best time and honour")
	check(DirAccess.remove_absolute(path) == OK, "remove isolated profile probe")
	Profile.PATH = previous_path
	Profile.load_file()


func _city(id: String, carried: Dictionary = {}) -> World:
	var opts := CampaignDB.start_opts(id, id)
	opts["legacy"] = carried
	return Scenario.new_game(opts)


func _write(nation: String) -> void:
	var carry := {}
	for era in SettingDB.ERAS:
		var setting: String = SettingDB.find(nation, era).id
		var chapters := CampaignDB.of_setting(setting)
		for i in chapters.size():
			var id: String = chapters[i].id
			var w := _city(id, carry)
			check(w.legacy.active == ("" if era == 0 else "a%d" % (era - 1)), "same-era continuity " + id)
			w.civic["a%d" % (i % 3)] = 2
			w.civic["done"] = 2
			w.months = 24 + i
			w.mission_state = "won"
			LegacySys.finish(w)
			var snapshot := w.legacy.duplicate(true)
			w.civic["a0"] = 12345
			w.months += 12
			LegacySys.finish(w)
			check(snapshot == w.legacy, "frozen results " + id)
			if i + 1 < chapters.size():
				carry = LegacySys.advance(w)
				continue
			check(w.legacy.history.size() == era + 1, "history " + id)
			check(w.legacy.history.back().chapters == chapters.size(), "roll up chapters " + id)
			if era == 3:
				check(w.legacy.options.is_empty() and LegacySys.advance(w).is_empty(), "final era has no successor")
				check(SaveStore.save_world(setting + "_end", w, "End"), "write final")
				continue
			check(w.legacy.options.size() == 4, "extra accomplishments unlock options " + id)
			check(SaveStore.save_world(setting + "_before", w, "Before"), "write before " + setting)
			check(LegacySys.advance(w, "bogus").is_empty(), "reject unknown choice")
			carry = LegacySys.advance(w, "a%d" % era)
			var next := _city(CampaignDB.following(id), carry)
			check(SaveStore.save_world(setting + "_after", next, "After"), "write after " + setting)


func _read(nation: String) -> void:
	for era in SettingDB.ERAS:
		var setting: String = SettingDB.find(nation, era).id
		if era == 3:
			var end := SaveStore.load_world(setting + "_end")
			check(end != null and end.legacy.history.size() == 4, "read four-era chronicle")
			continue
		var a := SaveStore.load_world(setting + "_before")
		var b := SaveStore.load_world(setting + "_after")
		if a == null or b == null:
			check(false, "missing transition pair " + setting)
			continue
		_story(b)
		check(a.legacy.options.size() == 4 and a.legacy.history.back().choice == "", "before selection " + setting)
		check(b.legacy.history.back().choice == "a%d" % era, "after selection " + setting)
		var direct := _city(b.mission)
		check(direct.legacy.active == "" and direct.legacy.history.is_empty(), "direct start")
		check(a.legacy.run == b.legacy.run and b.legacy.run != direct.legacy.run, "isolated runs")
		check(b.money == direct.money and b.buildings.size() == direct.buildings.size(), "new town and treasury")
		var retry := _city(b.mission, LegacySys.retry(b))
		for town in [b, retry]:
			check(town.stock("rice") == direct.stock("rice") + (80 if era == 0 else 0), "rice once")
			check(town.tools == direct.tools + (12 if era == 1 else 0), "tools once")
			check(town.stock("wood") == direct.stock("wood") + (25 if era == 2 else 0), "timber once")
		b.months = 12
		b.civic[b.legacy.active] = 1
		LegacySys.monthly(b)
		LegacySys.monthly(b)
		check(b.favor == direct.favor + 3, "annual obligation credited once")
		b.months = 24
		LegacySys.monthly(b)
		check(b.favor == direct.favor, "no credit twice for one delivery")
		var old := direct.to_dict()
		old.erase("legacy")
		var migrated := World.from_dict(old)
		check(migrated.legacy.get("active", "") == "", "pre-inheritance save")
		var last := _city(a.mission)
		last.mission_state = "won"
		LegacySys.finish(last)
		check(last.legacy.options.has("renown"), "completion alone qualifies")
		var basic := _city(b.mission, LegacySys.advance(last, "renown"))
		check(basic.favor == direct.favor + 8 and basic.legacy.history.size() == 1, "reputation path")
		check(CivicSys.order(basic, 0), "accept pledge order " + setting)
		for day in 31:
			CivicSys.daily(basic)
		check(LegacySys.progress(basic) == 1, "real order qualifies " + setting)
		basic.months = 12
		LegacySys.monthly(basic)
		check(basic.favor == direct.favor + 11, "credit actual pledge " + setting)
		check(LegacySys.advance(a, "renown").history.back().choice == "renown" and b.legacy.history.back().choice != "renown", "branch selection is isolated")
		completed += 1


func _story(initial: World) -> void:
	for kept in [true, false]:
		var w := World.from_dict(initial.to_dict())
		w.months = 12
		w.civic[w.legacy.active] = int(kept)
		w.decision = {"kind": "report", "title": "old", "text": "old"}
		LegacySys.monthly(w)
		LegacySys.ask_pending(w)
		check(w.decision.kind == "report", "pending question stays in front")
		EventSys.choose(w, 0)
		LegacySys.ask_pending(w)
		check(w.decision.kind == "legacy", "first review asks a question")
		var persisted := World.from_dict(bytes_to_var(var_to_bytes(w.to_dict())))
		var d := EventSys.describe(persisted)
		check(d.choices.size() == 2 and EventSys.default_choice(persisted) == 1, "two replies and free default")
		var lang := root.get_node("Lang")
		check(lang.has(d.text[0]) and lang.has(d.title[0]) and lang.has(d.text[1][0]), "story translated")
		for index in 2:
			var copy := World.from_dict(persisted.to_dict())
			var out := EventSys.choose(copy, index)
			check(lang.has(d.choices[index].label[0]) and lang.has(out.text[0]), "translated answers")
			if index == 0:
				check(copy.money == w.money + (150 if kept else -90), "event money")
				check(copy.favor == w.favor + (0 if kept else 3), "compensation restores favour")
			else:
				check(copy.sentiment == w.sentiment + (5 if kept else -2), "community outcome")
			copy.months = 24
			LegacySys.monthly(copy)
			LegacySys.ask_pending(copy)
			check(copy.decision.is_empty(), "no second story this era")
			check(LegacySys.retry(copy).story.is_empty(), "retry restores story state at chapter entry")
			copy.mission_state = "won"
			LegacySys.finish(copy)
			var carry := LegacySys.advance(copy)
			check(carry.story.answer == index, "the next chapter keeps the ruling")
		if not kept:
			persisted.money = 0
			check(not EventSys.describe(persisted).choices[0].ok, "unaffordable compensation disabled")
			EventSys.choose(persisted, 0)
			check(persisted.money == 0 and persisted.legacy.story.answer == 1, "no debt from forced answer")


func _press(parent: Node, key: String) -> bool:
	var caption: String = root.get_node("Lang").t(key)
	for b: Button in parent.find_children("*", "Button", true, false):
		if b.text == caption and b.is_visible_in_tree() and not b.disabled:
			b.pressed.emit()
			return true
	check(false, "missing button " + key)
	return false


func _panel(ui: Control, name: String, shots: bool) -> void:
	for frame in 5:
		await process_frame
	var dialog: Variant = ui.get_child(-1)
	check(dialog.frame.size.x <= ui.size.x and dialog.frame.size.y <= ui.size.y, name + " fits")
	for label: Label in dialog.frame.find_children("*", "Label", true, false):
		check(not label.text.contains("legacy.gift.") and not label.text.begins_with("legacy.") and not label.text.contains("civic.") and not label.text.contains("{0}"), name + " translated")
	if shots and DisplayServer.get_name() != "headless":
		await create_timer(0.25).timeout
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.shots"))
		check(root.get_texture().get_image().save_png("res://.shots/legacy_" + name + ".png") == OK, "save image " + name)


func _ui(shots: bool) -> void:
	var main: Variant = load("res://src/main.gd").new()
	root.add_child(main)
	var lang := root.get_node("Lang")
	lang.set("locale", "ko")
	await _entry_path(main, shots)
	var nation_index := 0
	for locale in ["ko", "en", "ja", "zh_CN", "zh_TW"]:
		lang.set("locale", locale)
		main.call("_on_language")
		var nation: String = SettingDB.NATIONS[nation_index % 3]
		nation_index += 1
		var setting: String = SettingDB.find(nation, 0).id
		main.load_slot(setting + "_before")
		await _panel(main.ui, locale + "_won", shots)
		if not _press(main.ui, "legacy.choose"):
			break
		await _panel(main.ui, locale + "_options", shots)
		var pick := main.ui.find_child("Legacy_a1", true, false) as Button
		check(pick != null, "unlocked action button")
		if pick == null:
			break
		pick.pressed.emit()
		await _panel(main.ui, locale + "_brief", shots)
		check(main.game.world.legacy.active == "a1", "selected action")
		var newest := SaveStore.list()[0]
		var loaded := SaveStore.load_world(newest.slot)
		check(loaded.legacy.active == "a1" and loaded.mission == main.game.world.mission, "newest checkpoint")
		if newest.slot.begins_with("save_"):
			SaveStore.delete(newest.slot)
		_press(main.ui, "camp.brief.ok")
		var inherited: World = main.game.world
		inherited.months = 12
		inherited.civic["a1"] = nation_index % 2
		LegacySys.monthly(inherited)
		LegacySys.ask_pending(inherited)
		await _panel(main.ui, locale + "_story", shots)
		var answer: Button = main.ui.get_child(-1).body.find_children("*", "Button", false, false)[0]
		answer.pressed.emit()
		await _panel(main.ui, locale + "_outcome", shots)
		check(inherited.decision.is_empty() and inherited.legacy.story.answer == 0, "decision via UI")
		main.load_slot(str(SettingDB.find(nation, 3).id) + "_end")
		await _panel(main.ui, locale + "_final", shots)
	main.queue_free()
	await process_frame
	root.get_node("Music").stop()
	await create_timer(0.16).timeout


## Exercise the actual result signal, checkpoints and pause menu. Only the final
## chapter's non-civic goal values are set by this fixture.
func _entry_path(main: Variant, shots: bool) -> void:
	main.start_mission("korea_silla_5")
	_press(main.ui, "camp.brief.ok")
	var w: World = main.game.world
	for i in 5:
		check(CivicSys.order(w, 2), "schedule relay")
		for day in 4:
			CivicSys.daily(w)
	w.months = 33
	w.pop = 350
	w.trade_total = 15000
	w.requests_met = 1
	w.festivals = 2
	w.raids_repelled = 2
	MissionSys.monthly(w)
	await _panel(main.ui, "silla_victory", shots)
	var before := SaveStore.list()[0]
	var saved := SaveStore.load_world(before.slot)
	check(saved.mission == w.mission and saved.mission_state == "won", "end of era saves automatically")
	check(saved.legacy.options == ["renown", "a2"], "only earned proposals offered")
	if not _press(main.ui, "camp.keep"):
		return
	await process_frame
	w.trade_total = 0
	w.months = 42
	main.open_pause_menu()
	if not _press(main.ui, "legacy.review"):
		return
	await process_frame
	check(w.legacy.result.months == 33 and w.legacy.result["values"][1] == 15000, "review keeps the won result")
	if not _press(main.ui, "legacy.choose"):
		return
	await _panel(main.ui, "silla_choice", shots)
	main.ui.get_child(-1).close()
	await process_frame
	if not _press(main.ui, "legacy.choose"):
		return
	await process_frame
	var button := main.ui.find_child("Legacy_a2", true, false) as Button
	if button == null:
		check(false, "reopen after cancelling")
		return
	button.pressed.emit()
	await process_frame
	var after := SaveStore.list()[0]
	var next: World = main.game.world
	check(after.slot != before.slot and next.legacy.active == "a2", "keeps distinct checkpoints")
	if not _press(main.ui, "camp.brief.ok"):
		return
	await process_frame
	main.open_pause_menu()
	if not _press(main.ui, "legacy.history"):
		return
	await _panel(main.ui, "goryeo_history", shots)
	main.ui.get_child(-1).close()
	next.months = 240
	MissionSys.monthly(next)
	await process_frame
	if not _press(main.ui, "camp.retry"):
		return
	await process_frame
	var retry: World = main.game.world
	check(retry.mission == next.mission and retry.months == 0 and retry.legacy.active == "a2", "retry reopens with same legacy")
	check(retry.legacy.run == w.legacy.run and retry.stock("wood") == next.stock("wood"), "retry restored starting stock")
	main.load_slot(before.slot)
	check(main.game.world.legacy.options == ["renown", "a2"], "original choice checkpoint remains intact")
	for entry in [before, after]:
		if entry.slot.begins_with("save_"):
			SaveStore.delete(entry.slot)
