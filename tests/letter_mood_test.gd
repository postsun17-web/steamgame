extends SceneTree
## Exercises the real choice buttons, including a ruling which removes its sitter.
## No profiles, saves, or project files are written.

var failures := 0
var checks := 0


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("LETTER: ", message)


func _run() -> void:
	var screens: Variant = load("res://src/ui/screens.gd")
	var ui: Variant = load("res://src/ui/ui_root.gd").new()
	root.add_child(ui)
	root.get_node("Sfx").get("events").clear()
	root.get_node("Music").set_process(false)
	var w := Scenario.new_game(CampaignDB.start_opts("korea_silla_1", "Port"))
	var issues: Array[Dictionary] = []
	w.sentiment = 65
	_check(Portrait.report_mood(w,issues)=="neutral","steady city")
	w.sentiment = 85
	_check(Portrait.report_mood(w,issues)=="pleased","prosperity")
	issues.append({"action":"labor","urgent":true})
	_check(Portrait.report_mood(w,issues)=="resolved","work needs doing")
	issues.append({"action":"food","urgent":true})
	_check(Portrait.report_mood(w,issues)=="worried","shortage overrides prosperity")
	w.disaster = {"kind":"drought","eta":3}
	_check(Portrait.report_mood(w,issues)=="alert","disaster overrides shortage")
	w.disaster = {}
	for pair in [[20,"worried"],[55,"neutral"],[85,"pleased"]]:
		_check(Portrait.officer_mood({"loyalty":pair[0]})==pair[1],"loyalty "+str(pair[0]))
	_check(Portrait.officer_mood({"loyalty":55,"post":"admin"})=="resolved","serving official")
	for test: Array in [
		[{"kind":"event", "id":"new_seed"}, "neutral"],
		[{"kind":"event", "id":"workshop_fire"}, "alert"],
		[{"kind":"event", "id":"bumper_harvest"}, "pleased"],
		[{"kind":"event", "id":"drought"}, "worried"],
		[{"kind":"disaster"}, "alert"], [{"kind":"court"}, "resolved"],
		[{"kind":"report", "title":"report.lost"}, "worried"],
		[{"kind":"report", "title":"report.won"}, "pleased"],
	]:
		w.decision = test[0]
		_check(screens._letter_expression(w) == test[1], str(w.decision))
	w.decision = {"kind":"legacy"}
	for kept in [true, false]:
		w.legacy.story = {"kept":kept}
		_check(screens._letter_expression(w) == ("pleased" if kept else "worried"), "pledge kept: " + str(kept))
	w.legacy.story = {}
	for test: Array in [
		["court.accept.o", {}, "resolved"], ["dis.wait.o", {}, "worried"],
		["dis.drought.c1.o", {"mood":3}, "resolved"],
		["event", {"money":-5, "mood":3}, "resolved"],
		["event", {"burn":1}, "alert"], ["event", {"flag":"dike_weak"}, "worried"],
		["event", {"goods":{"rice":-5}}, "worried"], ["event", {}, "neutral"],
	]:
		_check(screens._reply_expression(test[0], test[1], EventSys.fx_lines(test[1], w)) == test[2], str(test))

	var person: Dictionary = w.candidates.front().duplicate()
	_check(OfficerSys.hire(w, person.id), "appoint officer")
	for dismissed in [false, true]:
		w.decision = {"kind":"officer", "oid":person.id, "amount":90} if dismissed else {"kind":"event", "id":"new_seed"}
		var before := w.rng.state
		var dialog: Variant = screens.decision(w)
		ui.add_child(dialog)
		await process_frame
		var face := dialog.find_child("ReaderPortrait", true, false) as TextureRect
		_check(face.get_meta("expression") == ("worried" if dismissed else "neutral"), "opening")
		_check(w.rng.state == before, "preview preserves RNG state")
		var choice: Button = dialog.body.find_children("*", "Button", false, false)[0]
		_check(not choice.disabled, "choice available")
		var opening := face.texture
		choice.pressed.emit()
		var reply := dialog.find_child("ReaderPortrait", true, false) as TextureRect
		var previous := reply.get_node_or_null("PreviousExpression") as TextureRect
		if dismissed:
			_check(previous == null, "unchanged worry has no redundant fade")
		else:
			_check(previous != null and previous.texture == opening, "fade starts on the same clerk")
		await create_timer(0.8).timeout
		var answer := dialog.find_child("ReaderPortrait", true, false) as TextureRect
		_check(not answer.has_node("PreviousExpression"), "transition finished")
		var expected := "worried" if dismissed else "pleased"
		_check(answer.get_meta("expression") == expected, "reply " + expected)
		if dismissed:
			_check(OfficerSys.find(w, person.id).is_empty(), "officer left")
		var image := Portrait.sitter(person if dismissed else {}, w.setting_id, w.map_seed, 100, expected)
		_check(answer.texture == image, "same sitter after ruling")
		dialog.queue_free()
		await process_frame
	ui.queue_free()
	root.get_node("Music").stop()
	await process_frame
	print("LETTER: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
