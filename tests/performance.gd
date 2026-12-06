extends SceneTree
## Render benchmark: godot --path . --resolution 1600x900 --disable-vsync -s res://tests/performance.gd
## Synthetic stress fixture. All benchmark settings are process-local. No profile or save writes.

const COUNT := 3000
const SAMPLES := 240
const KINDS := ["house", "garden", "shop", "well", "firehouse", "guardpost", "roadoffice", "pagoda"]


func _init() -> void:
	_run.call_deferred()


func _city() -> World:
	var w := Scenario.new_game({"setting":"korea_silla", "city":"청해진", "size":160, "map_kind":"harbor", "seed":828, "threat":0})
	var cells: Array[Vector2i] = []
	for y in w.h:
		for x in w.w:
			if w.terrain_at(x, y) == Terrain.FOREST:
				w.clear_forest(x, y, true)
			if x % 5 == 0 or y % 5 == 0:
				w.place_road(x, y, Terrain.ROAD_DIRT, true)
			elif w.is_free_land(x, y):
				cells.append(Vector2i(x, y))
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.distance_squared_to(w.start) < b.distance_squared_to(w.start))
	for t in cells:
		if w.buildings.size() >= COUNT:
			break
		var b := w.place(KINDS[w.buildings.size() % KINDS.size()], t.x, t.y, true, false)
		if b != null and b.def.is_house() and b.has_road:
			b.tier = 2
			b.variant = b.id % 3
			b.pop = 2
			b.store["rice"] = 8
			WalkerSys.spawn_stroller(w, b, Roles.CITIZEN)
	w.recompute_layout()
	EconomySys.assign_labor(w)
	return w


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("An actual display is required.")
		quit(1)
		return
	Settings.autosave_months = 0
	Profile.PATH = "user://benchmark_profile.cfg"
	var w := _city()
	if w.buildings.size() != COUNT or w.pop < 400 or w.walkers.size() < 200:
		printerr("Invalid fixture: ", w.buildings.size(), " buildings, ", w.pop, " people, ", w.walkers.size(), " walkers")
		quit(1)
		return
	# Time the daily lookup load separately, outside of the frame sample.
	var lookups := 0
	var lookup_start := Time.get_ticks_usec()
	for b: Building in w.buildings.values():
		if b.def.is_vendor() and b.staff > 0 and b.has_road:
			WalkerSys.nearest_storage(w, b.access, b.def.sells, false)
			lookups += 1
	print("Vendor stock lookups: %d in %.2f ms" % [lookups, (Time.get_ticks_usec() - lookup_start) / 1000.0])
	var game: Node = load("res://src/game/game.gd").new(w)
	root.add_child(game)
	game.cam.edge_scroll = false
	game.cam.keys_enabled = false
	game.cam.set_zoom_index(0)
	print("Renderer: ", RenderingServer.get_current_rendering_method(), " / ", RenderingServer.get_video_adapter_name())
	print("CPU: ", OS.get_processor_name(), " / resolution: ", root.size, " / vsync mode: ", DisplayServer.window_get_vsync_mode())
	print("Map: ", w.w, "x", w.h, " / buildings: ", w.buildings.size(), " / population: ", w.pop, " / walkers: ", w.walkers.size(), " / zoom: ", game.cam.zoom.x, " / sim speed: ", game.speed())
	for i in 45:
		await RenderingServer.frame_post_draw
	var frames: Array[float] = []
	var centre: Vector2 = game.cam.position
	var start := Time.get_ticks_usec()
	var prev := start
	for i in SAMPLES:
		game.cam.focus_point(centre + Vector2(240.0 * sin(TAU * i / SAMPLES), 100.0 * cos(TAU * i / SAMPLES)))
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		frames.append((now - prev) / 1000.0)
		prev = now
	frames.sort()
	var mean := (prev - start) / (SAMPLES * 1000.0)
	print("Rendered frames: %d / mean %.2f ms / P95 %.2f ms / %.1f FPS" % [SAMPLES, mean, frames[ceili(0.95 * SAMPLES) - 1], 1000.0 / mean])
	print("P99 %.2f ms / max %.2f ms / frames over 50 ms: %d" % [frames[ceili(0.99 * SAMPLES) - 1], frames.back(), frames.filter(func(ms: float) -> bool: return ms > 50.0).size()])
	print("End: ", w.buildings.size(), " buildings, ", w.pop, " residents, ", w.walkers.size(), " walkers")
	game.queue_free()
	await process_frame
	quit(0)
