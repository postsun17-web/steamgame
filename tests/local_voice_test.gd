extends SceneTree

const Voices = preload("res://src/sim/local_voice.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", message)

func _init() -> void:
	var w := Scenario.new_game(CampaignDB.start_opts("korea_silla_1","Port"))
	var h: Building
	var market: Building
	for b: Building in w.buildings.values():
		if b.def.is_house() and b.pop > 0: h = b
		if b.def_id == "market": market = b
	market.staff = 2
	market.store = {"rice": 22}
	h.store.clear()
	h.ledger.jobs = {}
	h.ledger.cash = 0.0
	check(Voices.problem(w,h) == "money", "stocked market but no cash")
	check(Voices.scan(w).money.has(h.id), "linked money problem")
	h.ledger.cash = 99.0
	check(Voices.problem(w,h) == "", "recovered")
	market.store.clear()
	check(Voices.problem(w,h) == "stock", "empty shelves")
	market.paused = true
	check(Voices.problem(w,h) == "route", "market paused")
	h.ledger.shopping = 555
	check(Voices.problem(w,h) == "", "trip in progress")
	h.ledger.erase("shopping")
	h.store.rice = h.pop
	check(Voices.problem(w,h) == "", "enough food")
	check(Voices.scan(w).jobless.has(h.id), "job search can overlap")
	h.ledger.jobs = {market.id: 1}
	check(not Voices.scan(w).jobless.has(h.id), "household found work")
	h.pop = 0
	check(not Voices.scan(w).jobless.has(h.id), "vacant")
	check(Voices.objective(w, market).is_empty(), "no irrelevant market prompt")
	print("Local voices: ",failures," failures")
	quit(1 if failures else 0)
