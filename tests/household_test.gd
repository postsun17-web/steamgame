extends SceneTree

func _init() -> void:
	var w := Scenario.new_game({"seed":4242, "map_kind":"harbor", "size":120})
	var h: Building
	var m: Building
	for b: Building in w.buildings.values():
		if b.def.is_house(): h = b
		if b.def_id == "market": m = b
	for i in 28 * Balance.TICKS_PER_DAY: w.step()
	if h.get("ledger") == null or not h.get("ledger").has("cash"):
		printerr("FAIL: no household budget")
		quit(1)
		return
	print(h.get("ledger"), m.get("ledger"))
	var copy := World.from_dict(w.to_dict().duplicate(true))
	if copy.buildings[h.id].get("ledger") != h.get("ledger") or float(m.get("ledger").get("today_sales",0)) <= 0:
		printerr("FAIL: trading or ledger persistence")
		quit(1)
		return
	print("Household trading and persistence OK")
	quit()
