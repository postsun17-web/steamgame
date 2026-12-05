extends SceneTree
## Development probe: prints how the untouched starting village fares month by month.
##   godot --headless --path . -s res://tests/probe.gd -- [months]


func _init() -> void:
	var months := 12
	var show_walkers := false
	for a in OS.get_cmdline_user_args():
		if a.is_valid_int():
			months = int(a)
		elif a == "walkers":
			show_walkers = true
	var w := Scenario.new_game({"seed": 4242, "map_kind": "harbor", "size": 120, "city": "Probe"})
	w.notice.connect(func(kind: String, key: String, args: Array, _t: Vector2i) -> void:
		if kind != "good":
			print("    [%s] %s %s" % [kind, key, args]))
	for m in months:
		for i in Balance.TICKS_PER_DAY * Balance.DAYS_PER_MONTH:
			w.step()
		var line := "%d-%02d pop %d sent %.0f money %d |" % [w.year, w.month, w.pop, w.sentiment, w.money]
		for b: Building in w.buildings.values():
			var d := b.def
			if d.is_house():
				line += " H%d(t%d p%d f%d h%d %s)" % [b.id, b.tier, b.pop, b.stored_food(), b.hungry_days, ",".join(b.missing)]
			elif d.is_vendor():
				line += " %s(st%d shelf%d buy%d out%d)" % [d.id, b.staff, b.shelf(), b.buyer_out, b.walkers_out]
			elif d.is_depot():
				line += " %s(food%d)" % [d.id, b.stored_food()]
			elif d.produce != "":
				line += " %s(st%d out%d)" % [d.id, b.staff, b.out_stock]
		print(line)
		if show_walkers:
			for wk in w.walkers:
				if wk.kind == Walker.Kind.STROLLER:
					continue
				print("      walker kind %d role %d at (%d,%d)->(%d,%d) state %d steps %d home %d dest %d path %d/%d prog %.2f" % [
					wk.kind, wk.role, wk.x, wk.y, wk.nx, wk.ny, wk.state, wk.steps, wk.home, wk.dest, wk.pi, wk.path.size(), wk.prog])
	quit(0)
