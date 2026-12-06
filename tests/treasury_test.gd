extends SceneTree

var failures := 0
var checks := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		printerr("FAIL ",label)
		failures += 1

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var w := Scenario.new_game(CampaignDB.start_opts("china_tang_3","Port"))
	TradeSys.set_policy(w,"rice",TradeSys.MODE_IMPORT,100)
	# Suppress transient menu sounds in the isolated headless UI test.
	root.get_node("Sfx").events.clear()
	load("res://src/ui/ui.gd").build_theme()
	var window = load("res://src/ui/world_window.gd").new(w)
	root.add_child(window)
	window.show_tab("goods")
	var found := false
	for button: Button in window.find_children("*", "Button", true, false):
		if button.text.ends_with("· 1500"):
			found = true
			button.pressed.emit()
			break
	check(found, "mission reserve preset visible")
	window.queue_free()
	await process_frame
	check(TradeSys.policy(w,"rice").keep == 1500,"contract can cover the rice target")
	check(TradeSys.policy(World.from_dict(w.to_dict().duplicate(true)),"rice").keep==1500,"keep survives save")
	check(FinanceSys.visitor_fees(w)==0,"no sales no receipts")
	var market: Building
	var pier: Building
	var office: Building
	for b: Building in w.buildings.values():
		if b.def_id=="market": market=b
		if b.def_id=="dock": pier=b
		if b.def_id=="office": office=b
	market.ledger.today_sales=60.0
	office.staff=3
	pier.staff=2
	market.staff=3
	check(FinanceSys.visitor_fees(w)==54,"capacity cap")
	pier.paused=true
	check(FinanceSys.visitor_fees(w)==48,"no idle pier fee")
	office.staff=1
	check(FinanceSys.visitor_fees(w)==16,"staff limits throughput")
	market.paused=true
	check(FinanceSys.visitor_fees(w)==0,"closed market earns nothing")
	market.paused=false
	w.sandbox=true
	check(FinanceSys.visitor_fees(w)==0,"sandbox")
	w.sandbox=false
	w.money=-1200
	w.loan=0
	w.accounts.unpaid_interest=0
	check(FinanceSys.interest_due(w)==10,"principal")
	w.money=-1210
	w.accounts.unpaid_interest=10
	check(FinanceSys.interest_due(w)==10,"no compound interest")
	w.loan=2000
	check(FinanceSys.interest_due(w)==27,"loan remains payable")
	w.money=-100000
	check(FinanceSys.interest_due(w)==59,"overdraft interest bounded")
	w.earn(100000, "trade")
	w.loan = 0
	w.spend(1210, "upkeep")
	check(FinanceSys.interest_due(w) == 11, "cleared debt cannot shelter new borrowing")
	w.months = 3
	market.ledger.today_sales = 0.0
	market.ledger.sales = 24.0
	market.ledger.previous_sales = 24.0
	market.ledger.prior_sales = 24.0
	office.staff = 3
	check(FinanceSys.visitor_fees(w) == 24, "month opening uses three completed months")
	TradeSys.set_policy(w, "cloth", TradeSys.MODE_IMPORT, 1800)
	check(TradeSys.policy(w,"cloth").keep == 990, "other contracts retain normal limit")
	print(checks," treasury checks, ",failures," failures")
	quit(1 if failures else 0)
