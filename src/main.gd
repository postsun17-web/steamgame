extends Node
## Entry point: owns the current screen (title or a running game) and the menu windows
## on top of it.

const VERSION := "0.2.0"
const Journal = preload("res://src/ui/journal.gd")
const BACKDROP_SEED := 20828

var game: Game
var backdrop: Backdrop
var menu_layer: CanvasLayer
var ui: UiRoot
var _title: Control
var _dirty_since_save: bool = false
var _pending_checkpoint := false


func _ready() -> void:
	get_tree().set_auto_accept_quit(false)
	_apply_video()
	menu_layer = CanvasLayer.new()
	menu_layer.layer = 20
	add_child(menu_layer)
	ui = UiRoot.new()
	menu_layer.add_child(ui)
	Lang.changed.connect(_on_language)
	var auto := Autoplay.from_args(self)
	if auto != null:
		add_child(auto)
	else:
		show_title()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		request_quit()


func _apply_video() -> void:
	var want := DisplayServer.WINDOW_MODE_FULLSCREEN if Settings.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != want and DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(want)


func _process(delta: float) -> void:
	if game != null:
		var open := _dialog_count() > 0 or game.hud.has_report()
		if game.modal != open:
			game.modal = open
			game.cam.keys_enabled = not open
			game.hud.refresh_speed()
	_sound_t += delta
	if _sound_t >= 0.4:
		_sound_t = 0.0
		_soundscape()


func _dialog_count() -> int:
	var n := 0
	for c in ui.get_children():
		if c is Dialog and not c.is_queued_for_deletion():
			n += 1
	return n


func _on_language() -> void:
	# Fonts follow the language, so the theme is rebuilt.
	UI.reset_theme()
	ui.theme = UI.build_theme()
	if game != null:
		game.hud.root.theme = UI.build_theme()
	if _title != null:
		show_title()


func _on_setting_changed(what: String) -> void:
	match what:
		"video":
			_apply_video()
		"scale":
			ui.fit()
			if game != null:
				game.hud.root.fit()
		"input":
			if game != null:
				game.cam.edge_scroll = Settings.edge_scroll
		"language":
			# The settings window closed itself; reopen it in the new language.
			open_settings()


# =======================================================================================
# Title
# =======================================================================================

## Loads the pictures, interface skin and names of a setting.
func apply_setting(setting_id: String) -> void:
	var nation := SettingDB.nation_of(setting_id)
	Assets.use_style(SettingDB.style_of(setting_id))
	Lang.set_scope(setting_id, nation)
	if Assets.skin != nation:
		Assets.use_skin(nation)
		UI.reset_theme()
		ui.theme = UI.build_theme()


func show_title() -> void:
	Music.play_title()
	Music.set_mood("calm")
	Music.set_ambience({"sea": 0.3, "wind": 0.1})
	_close_dialogs()
	if game != null:
		game.queue_free()
		game = null
	if _title != null:
		_title.queue_free()
		_title = null
	apply_setting(SettingDB.DEFAULT_ID)
	Lang.set_scope("", "")
	if backdrop == null:
		backdrop = Backdrop.new(BACKDROP_SEED)
		add_child(backdrop)
		move_child(backdrop, 0)
	_title = Control.new()
	_title.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(_title)
	ui.move_child(_title, 0)

	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.07, 0.09, 0.35)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.add_child(shade)

	var box := UI.panel("window", 18)
	box.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.offset_left = 90
	box.custom_minimum_size.x = 380
	_title.add_child(box)
	var v := UI.vbox(10)
	box.add_child(v)
	var name_l := UI.heading(Lang.t("game.title"), 44)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(name_l)
	var sub := UI.label(Lang.t("game.subtitle"), 18, UI.PAPER)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	v.add_child(HSeparator.new())
	var saves := SaveStore.list()
	var buttons: Array = []
	if not saves.is_empty():
		var latest: String = saves[0]["slot"]
		buttons.append([Lang.t("title.continue"), func() -> void: load_slot(latest)])
	buttons.append([Lang.t("title.campaign"), open_campaign])
	buttons.append([Lang.t("title.new"), open_new_game])
	if not saves.is_empty():
		buttons.append([Lang.t("title.load"), func() -> void: open_saves("load")])
	buttons.append([Lang.t("title.settings"), open_settings])
	buttons.append([Lang.t("title.quit"), request_quit])
	for b in buttons:
		var btn := UI.button(b[0], b[1])
		if b[0] == Lang.t("title.new"):
			btn.name = "CustomGame"
		elif b[0] == Lang.t("title.continue"):
			btn.name = "ContinueCity"
		btn.custom_minimum_size.y = 42
		btn.add_theme_font_size_override("font_size", 17)
		v.add_child(btn)
	var ver := UI.label(Lang.t("title.version", [VERSION]), 12, UI.DIM)
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(ver)


func _close_dialogs() -> void:
	for c in ui.get_children():
		if c is Dialog:
			c.queue_free()


# =======================================================================================
# Starting and leaving games
# =======================================================================================

func start_world(w: World) -> void:
	_pending_checkpoint = false
	_close_dialogs()
	if _title != null:
		_title.queue_free()
		_title = null
	if backdrop != null:
		backdrop.queue_free()
		backdrop = null
	if game != null:
		game.queue_free()
	apply_setting(w.setting_id)
	game = Game.new(w)
	add_child(game)
	move_child(game, 0)
	game.menu_requested.connect(open_pause_menu)
	game.saved.connect(_city_saved)
	game.hud.city_policy_changed.connect(func() -> void: _dirty_since_save = true)
	w.day_passed.connect(func() -> void: _dirty_since_save = true)
	w.mission_ended.connect(_on_mission_ended)
	w.month_passed.connect(_award_titles)
	w.building_added.connect(_mark_changed)
	w.building_changed.connect(_mark_changed)
	w.trade_changed.connect(func() -> void: _dirty_since_save = true)
	w.building_removed.connect(_mark_changed)
	w.tile_changed.connect(func(_x: int, _y: int) -> void: _dirty_since_save = true)
	w.decision_raised.connect(_show_decision)
	game.add_child(WeatherView.new(w))
	if not w.decision.is_empty():
		_show_decision.call_deferred()
	_dirty_since_save = false
	game.map.festival.changed.connect(_festival_changed)
	Music.play_setting(w.setting_id)
	_soundscape()
	Sfx.play("start")


## Starts a campaign mission and shows its briefing.
func start_mission(id: String, carry: Dictionary = {}, checkpoint: bool = false) -> bool:
	if not CampaignDB.has(id):
		return false
	var old_setting := Lang.scope_setting
	var old_nation := Lang.scope_nation
	var setting: String = CampaignDB.get_mission(id)["setting"]
	Lang.set_scope(setting, SettingDB.nation_of(setting))
	var city := Lang.t(SettingDB.city_key(setting))
	var opts := CampaignDB.start_opts(id, city)
	opts["legacy"] = carry
	var next := Scenario.new_game(opts)
	if checkpoint and not _save_transition(next, "legacy.after"):
		Lang.set_scope(old_setting, old_nation)
		return false
	start_world(next)
	ui.add_child(Screens.briefing(game.world))
	return true


func _save_transition(w: World, key: String) -> bool:
	var label := Lang.t(key, [w.city_name, str(w.legacy.run).left(5)])
	return SaveStore.save_world(SaveStore.new_slot(), w, label, Minimap.render(w))


func _on_mission_ended(won: bool) -> void:
	if game == null:
		return
	var w := game.world
	if w.mode == "challenge":
		Sfx.play("win" if won else "lose")
		var result := Journal.challenge_result(w)
		ui.add_child(result)
		return
	Sfx.play("win" if won else "lose")
	if won:
		if not Profile.record_win(w.mission, w.months):
			_profile_error()
		if CampaignDB.next_of(w.mission) == "":
			_checkpoint_result()
			return
	_campaign_result()


func _checkpoint_result() -> void:
	var w := game.world
	if _save_transition(w, "legacy.final_save" if CampaignDB.following(w.mission) == "" else "legacy.before"):
		_pending_checkpoint = false
		_campaign_result()
	else:
		_pending_checkpoint = true
		Dialog.confirm(ui, Lang.t("save.failed"), Lang.t("legacy.try_save"), Lang.t("camp.retry"), Lang.t("camp.keep"), _checkpoint_result)


func _campaign_result() -> void:
	if _pending_checkpoint:
		_checkpoint_result()
		return
	var w := game.world
	LegacySys.finish(w)
	var won := w.mission_state == "won"
	var nx := CampaignDB.following(w.mission)
	var actions: Array = [
		[Lang.t("camp.keep"), func() -> void: pass],
		[Lang.t("camp.to_list"), func() -> void:
			show_title()
			open_campaign()]]
	if not won:
		actions.append([Lang.t("camp.retry"), func() -> void: start_mission(w.mission, LegacySys.retry(w))])
	elif CampaignDB.next_of(w.mission) != "":
		actions.append([Lang.t("camp.next"), func() -> void: start_mission(nx, LegacySys.advance(w))])
	elif nx != "":
		actions.append([Lang.t("legacy.choose"), func() -> void:
			var d := LegacyWindow.chooser(w, func(kind: String) -> bool:
				var carry := LegacySys.advance(w, kind)
				return not carry.is_empty() and start_mission(nx, carry, true))
			d.closed.connect(_campaign_result)
			ui.add_child(d)])
	ui.add_child(Screens.mission_result(w, won, actions))


func start_new(opts: Dictionary) -> void:
	start_world(Scenario.new_game(opts))
	if game.world.mode == "challenge" or opts.get("guide", false):
		open_journal()


func _mark_changed(_building: Building) -> void:
	_dirty_since_save = true


func _award_titles() -> void:
	var w := game.world
	var unlocked: Array[String] = []
	for id: String in Profile.HONOURS:
		if not Profile.has_achievement(id) and Profile.qualifies(w, id) and Profile.earn(id):
			w.log_chronicle("journal.earned", ["honour." + id])
			unlocked.append(Lang.t("honour." + id))
	if not unlocked.is_empty() and Profile.save_failed:
		_profile_error()
	elif not unlocked.is_empty():
		game.hud.toast(Lang.t("journal.earned", [", ".join(unlocked)]))


func _profile_error() -> void:
	game.hud.toast(Lang.t("legacy.profile_error"), 7.0)
	Sfx.play("error")


func _city_saved(_slot: String) -> void:
	_dirty_since_save = false
	if Profile.save_failed and not Profile.save_file():
		_profile_error()


func open_journal() -> void:
	if game != null and _dialog_count() == 0:
		ui.add_child(Journal.new(game.world))


func load_slot(slot: String) -> void:
	var w := SaveStore.load_world(slot)
	if w == null:
		Dialog.confirm(ui, Lang.t("save.title_load"), Lang.t("save.bad_file"), Lang.t("ui.ok"), Lang.t("ui.close"), func() -> void: pass)
		return
	_confirm_leave(func() -> void:
		start_world(w)
		if w.mode == "campaign" and w.mission_state != "" and CampaignDB.has(w.mission):
			_campaign_result())


func save_to(slot: String, title: String) -> void:
	if game == null:
		return
	if SaveStore.save_world(slot, game.world, title, game.minimap_image()):
		game.hud.toast(Lang.t("save.done"))
		Sfx.play("save")
		_city_saved(slot)
	else:
		game.hud.toast(Lang.t("save.failed"))
		Sfx.play("error")


# =======================================================================================
# Windows
# =======================================================================================

func open_campaign() -> void:
	ui.add_child(Screens.campaign(start_mission))


func open_new_game() -> void:
	ui.add_child(Screens.new_game(start_new))


func open_saves(mode: String) -> void:
	var title := ""
	if game != null:
		title = "%s · %s" % [game.world.city_name, Lang.date(game.world.year, game.world.month)]
	ui.add_child(Screens.saves(mode, ui, title, save_to, load_slot))


func open_settings() -> void:
	ui.add_child(Screens.settings(ui, _on_setting_changed))


func open_pause_menu() -> void:
	if game == null or _dialog_count() > 0:
		return
	var actions := [
		[Lang.t("menu.resume"), func() -> void: pass],
		[Lang.t("menu.save"), func() -> void: open_saves("save")],
		[Lang.t("menu.load"), func() -> void: open_saves("load")],
		[Lang.t("menu.settings"), open_settings],
		[Lang.t("menu.to_title"), func() -> void: _confirm_leave(show_title)],
		[Lang.t("menu.quit"), func() -> void: _confirm_leave(func() -> void: get_tree().quit())],
	]
	var w := game.world
	if w.mode == "campaign" and CampaignDB.has(w.mission):
		if w.mission_state == "":
			actions.insert(1, [Lang.t("legacy.history"), func() -> void: ui.add_child(LegacyWindow.history(w))])
		else:
			actions.insert(1, [Lang.t("legacy.review"), _campaign_result])
	ui.add_child(Screens.menu(Lang.t("menu.title"), actions))


func _confirm_leave(then: Callable) -> void:
	if Profile.save_failed and not Profile.save_file():
		Dialog.confirm(ui, Lang.t("menu.unsaved"), Lang.t("legacy.profile_leave"), Lang.t("ui.yes"), Lang.t("ui.no"), then)
	elif game != null and _dirty_since_save:
		Dialog.confirm(ui, Lang.t("menu.unsaved"), Lang.t("menu.unsaved_q"), Lang.t("ui.yes"), Lang.t("ui.no"), then)
	else:
		then.call()


func request_quit() -> void:
	_confirm_leave(func() -> void: get_tree().quit())


## A question has come up in the city: the game waits until it is answered.
func _show_decision() -> void:
	if game == null or game.world.decision.is_empty():
		return
	for c in ui.get_children():
		if c.has_meta("decision") and not c.is_queued_for_deletion():
			return
	var d := Screens.decision(game.world)
	if d == null:
		return
	d.set_meta("decision", true)
	Sfx.play("request")
	ui.add_child(d)


# =======================================================================================
# Music and ambience
# =======================================================================================

var _sound_t: float = 0.0


func _festival_changed(active: bool) -> void:
	if active:
		_dirty_since_save = true
	_soundscape()


## The mood of the music and the sounds of the place follow what is going on in the city.
func _soundscape() -> void:
	if game == null:
		return
	var w := game.world
	var raid := MilitarySys.raid_active(w)
	var mood := "calm"
	if raid:
		mood = "tense"
	elif game.map.festival.active:
		mood = "festive"
	elif w.pop >= 400:
		mood = "busy"
	Music.set_mood(mood)
	var clear := w.weather == "clear"
	var place := game.map.street.ambience(w,game.cam.position,game.cam.zoom.x,game.map.festival.active)
	var amb := {"sea": place.sea}
	match w.weather:
		"rain":
			amb["rain"] = 0.7
			amb["wind"] = 0.15
		"storm":
			amb["rain"] = 1.0
			amb["wind"] = 0.9
		"snow":
			amb["wind"] = 0.45
		_:
			amb["wind"] = 0.3 if w.season() == 3 else 0.1
	if clear and not raid:
		if game.map.festival.active:
			amb["crickets"] = 0.18 if w.season()!=3 else 0.0
		elif w.month >= 3 and w.month <= 6:
			amb["birds"] = 0.35
		elif w.month >= 7 and w.month <= 9:
			amb["crickets"] = 0.25
			amb["birds"] = 0.12
		elif w.month == 10:
			amb["crickets"] = 0.12
	if w.weather != "storm" and not raid:
		amb["market"] = place.market
		if not w.civic.get("jobs", []).is_empty():
			match SettingDB.nation_of(w.setting_id):
				"korea": amb["sea"] = minf(0.8, place.sea*1.28)
				"china": amb["market"] = minf(0.85, place.market*1.12)
				"japan": amb["market"] = minf(0.85, place.market*1.2)
	if raid and MilitarySys.enemies(w) > 0:
		amb["battle"] = 0.7
	Music.set_ambience(amb)
