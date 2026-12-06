extends SceneTree
## godot --headless --path . -s res://tests/campaign_gallery_test.gd
## For 13 actual 720p PNGs, omit --headless and append -- out=<directory>.
const SCREEN := Vector2i(1280,720)
const LANGUAGES := ["ko","en","ja","zh_CN","zh_TW"]
var _checks := 0
var _failures := 0
var _out := ""
var _shots := 0
var _lang
var _assets
var _original: Array
var _locale := ""
var _completed := 0


func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out=") and arg.length()>4:
			_out = ProjectSettings.globalize_path(arg.trim_prefix("out="))
	# Isolate even the title menu's save-slot recovery scan. Never start a mission,
	# save a profile, or invoke the persistent language setter.
	var temp := OS.get_environment("TEMP")
	if temp.is_empty():
		temp = OS.get_cache_dir()
	var base := temp.path_join("naru-gallery-%s" % OS.get_process_id())
	Profile.PATH = base.path_join("profile.cfg")
	Settings.PATH = base.path_join("settings.cfg")
	SaveStore.DIR = base.path_join("saves")+"/"
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		if _failures <= 20:
			printerr("FAIL ",_locale," ",label)


func _frames(count: int = 2) -> void:
	for i in count:
		await process_frame


func _atlas_state() -> Array:
	return [_assets.style_id,_assets.skin,_assets.objects_tex,_assets.walkers_tex,
		_assets.roads_tex,_assets.ground_tiles,_assets.ui_tex,_assets.objects_img]


func _run() -> void:
	if _out != "" and (DisplayServer.get_name()=="headless" or DirAccess.make_dir_recursive_absolute(_out)!=OK):
		printerr("PNG captures require a graphical display and a writable out directory.")
		quit(2)
		return
	Settings.fullscreen = false
	Settings.ui_scale = 1.0
	Settings.last_setting = SettingDB.DEFAULT_ID
	Profile.load_file()
	root.size = SCREEN
	_lang = root.get_node("Lang")
	_assets = root.get_node("Assets")
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _frames(3)
	_check(root.get_visible_rect().size == Vector2(SCREEN),"1280x720 viewport: "+str(root.get_visible_rect()))
	_original = _atlas_state()
	for language in LANGUAGES:
		_locale = language
		_check(_lang.available.has(language),"translations available")
		_lang.locale = language
		_lang.changed.emit()
		await _frames()
		main.open_campaign()
		await _frames(4)
		var dialog: Control = main.ui.get_child(-1)
		await _gallery(dialog)
		dialog.queue_free()
		await _frames()
	_check(_completed == LANGUAGES.size(),"all locales completed")
	_check(_out.is_empty() or _shots == 13,"all PNG captures")
	_check(Profile.missions.is_empty() and not FileAccess.file_exists(Profile.PATH) and not FileAccess.file_exists(Settings.PATH),"no progress or preferences saved")
	main.queue_free()
	await _frames()
	# Let the audio thread release title music and ambience before driver shutdown.
	var music := root.get_node("Music")
	music.stop()
	music.set_process(false)
	for voice in root.get_node("Sfx").get_children()+music.get_children():
		if voice is AudioStreamPlayer:
			voice.stop()
	await create_timer(0.15).timeout
	print("Campaign gallery: %d checks, %d failures, %d PNGs" % [_checks,_failures,_shots])
	quit(1 if _failures else 0)


func _visible(c: Control) -> bool:
	return c != null and c.is_visible_in_tree() and c.size.x > 0 and c.size.y > 0 and root.get_visible_rect().grow(1).encloses(c.get_global_rect())


func _gallery(dialog) -> void:
	var start := dialog.find_child("CampaignStart",true,false) as Button
	var city := dialog.find_child("CampaignCity",true,false) as Control
	var mini := dialog.find_child("CampaignMap",true,false) as TextureRect
	_check(start != null,"start button")
	_check(city != null and mini != null,"preview nodes")
	if start == null or city == null or mini == null:
		return
	var seen := {}
	var locked := 0
	var largest := Vector2.ZERO
	for i in SettingDB.NATIONS.size():
		var nation := SettingDB.NATIONS[i]
		var pick := dialog.find_child("CampaignNation%d"%i,true,false) as Button
		_check(_visible(pick) and not pick.disabled,nation+" selector")
		if pick == null:
			continue
		pick.pressed.emit()
		await _frames()
		for era in SettingDB.ERAS:
			var setting := SettingDB.find(nation,era)
			for mission in CampaignDB.of_setting(setting.id):
				var id: String = mission.id
				var button := dialog.find_child(id,true,false) as Button
				_check(button != null and button.is_visible_in_tree() and not button.disabled,id+" selectable")
				if button == null:
					continue
				var ancestor := button.get_parent()
				while ancestor != null and not ancestor is ScrollContainer:
					ancestor = ancestor.get_parent()
				if ancestor != null:
					ancestor.ensure_control_visible(button)
				button.pressed.emit()
				await _frames()
				var chapter := CampaignDB.number(id)
				var is_locked := chapter > 1
				seen[id] = true
				locked += int(is_locked)
				var in_list := ancestor == null or (ancestor as ScrollContainer).get_global_rect().grow(1).encloses(button.get_global_rect())
				_check(button.button_pressed and _visible(button) and in_list,id+" selected and visible")
				_check(start.disabled == is_locked,id+" start lock")
				_check(_visible(dialog.frame) and _visible(start),id+" fits "+str(dialog.frame.get_global_rect()))
				largest = largest.max(dialog.frame.size)
				_check(_atlas_state()==_original,id+" preserved live atlases")
				_check(city.get("style_id")==setting.style and city.get("chapter")==chapter,id+" preview selection")
				var map_size := Minimap.size_for(mission.size,mission.size)
				_check(_visible(city) and _visible(mini) and mini.texture!=null and mini.texture.get_size()==Vector2(map_size),id+" artwork and map visible")
				if chapter==1:
					var detail := dialog.find_child("CampaignTerrainDetail",true,false) as TextureRect
					mini.mouse_entered.emit()
					await _frames()
					_check(_visible(detail) and detail.texture==mini.texture and detail.size.x>mini.size.x*2,id+" enlarged terrain")
					mini.mouse_exited.emit()
					_check(not detail.visible and city.modulate.a==1.0,id+" restored panorama")
				if _locale == "ko" and not _out.is_empty() and (chapter == 1 or id=="korea_silla_5"):
					await _capture(id)
	_check(seen.size()==38 and locked==26,"38 unique missions, 26 locked")
	print(_locale," missions=",seen.size()," locked=",locked," largest frame=",largest)
	_completed += 1


func _capture(id: String) -> void:
	await _frames(3)
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := _out.path_join(id+".png")
	_check(img.get_size()==SCREEN and img.save_png(path)==OK,"capture "+path)
	_shots += 1
