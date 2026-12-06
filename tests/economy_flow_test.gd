extends SceneTree
const Home = preload("res://src/sim/household.gd")
var failures := 0
var checks := 0

func check(ok: bool, desc: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",desc)

func _init() -> void:
	var w := World.new()
	w.init_map(50, 40)
	w.terrain.fill(Terrain.GRASS)
	w.fert.fill(2)
	w.money = 4000
	for x in 48: w.place_road(x, 20, Terrain.ROAD_DIRT, true)
	w.entry = Vector2i(0,20)
	var h := w.place("house", 8,19,true,false)
	h.pop = 6
	h.tier = 2
	var shop := w.place("market",14,21,true,false)
	var farm := w.place("paddy",20,21,true,false)
	var st := w.place("granary",24,21,true,false)
	Home.open(farm)
	Home.open(shop)
	Home.open(h)
	var funds := w.money
	var seed := float(farm.ledger.cash)
	var working := float(shop.ledger.cash)
	st.add("rice",4)
	Home.deposit(st,farm,"rice",20)
	check(Home.public_units(st,"rice") == 4 and is_equal_approx(farm.ledger.cash,seed),"storage preserves ownership")
	var n := Home.withdraw(w,st,"rice",10,shop)
	shop.store.rice = n
	check(n == 10 and is_equal_approx(farm.ledger.cash - seed,working - shop.ledger.cash) and w.money == funds,"private wholesale clears once")
	check(w.take_stock("rice",6)==6 and Home.public_units(st,"rice")==0 and st.stored("rice")==8,"public procurement uses own stock first")
	check(is_equal_approx(funds-w.money-float(w.accounts.get("commerce",0)),Home.wholesale("rice")*2),"only two units purchased")
	st.take("rice",4)
	check(Home.owners(st,"rice")[str(farm.id)]==4,"spoiled private stock no longer sellable")
	var before := float(h.ledger.cash)
	shop.staff = 2
	var shops: Array[Building] = [shop]
	Home.shop_trip(w,h,shops)
	var wk := w.walkers.back() as Walker
	check(wk.kind==Walker.Kind.SHOPPER, "actual shopper")
	for i in 120:
		WalkerSys.tick(w)
		if wk.state==Walker.State.BACK: break
	check(wk.amount>0 and h.stored_food()==0 and is_equal_approx(h.ledger.cash,before),"nothing spent or consumed in transit")
	var restored := World.from_dict(w.to_dict().duplicate(true))
	Home.cancel(w,wk)
	check(shop.stored("rice")==n and is_equal_approx(h.ledger.cash,before),"cancel returns stock")
	var rc: Building = restored.buildings[h.id]
	var rm: Building = restored.buildings[shop.id]
	for i in 150: WalkerSys.tick(restored)
	check(rc.stored_food()+rm.stored("rice")==n and rc.stored_food()>0 and is_equal_approx(before-rc.ledger.cash,rm.ledger.today_sales),"saved basket settles once")
	h.ledger.cash = 0.0
	Home.shop_trip(w,h,shops)
	check(not h.ledger.has("shopping") and h.ledger.issue=="money" and h.stored_food()==0,"no free food")
	h.ledger.jobs = {str(shop.id):2}
	h.svc.tax = 10
	shop.staff = 2
	var private_before := float(shop.ledger.cash)
	funds = w.money
	for i in 30: Home.daily(w)
	check(is_equal_approx(private_before-shop.ledger.cash,h.ledger.income),"company pays wages")
	check(is_equal_approx(h.ledger.cash+h.ledger.tax,h.ledger.income) and is_equal_approx(h.ledger.tax,w.money-funds+float(w.accounts.tax)),"net wages plus actual taxes")
	var after_trading := float(shop.ledger.cash)
	w.remove_building(shop,0.0)
	var rebuilt := w.place("market",14,21,true,false)
	Home.open(rebuilt)
	check(is_equal_approx(rebuilt.ledger.cash, after_trading), "rebuilding does not refresh opening funds")
	var old := w.to_dict().duplicate(true)
	for building in old.buildings: building.erase("ledger")
	old.erase("accounts")
	var migrated := World.from_dict(old)
	Home.daily(migrated)
	check(migrated.buildings[h.id].ledger.has("cash"),"old save migration")
	var luxury := World.new()
	luxury.init_map(48,40)
	luxury.terrain.fill(Terrain.GRASS)
	var stock := luxury.place("warehouse",10,21,true,false)
	stock.store.tea = 2
	for x in [16,20]:
		var manor := luxury.place("manor",x,21,true,false)
		manor.tier = 4
		manor.pop = 40
		manor.svc.market = 15
		manor.ledger.cash = 200.0
	TradeSys._comforts(luxury)
	check(is_equal_approx(luxury.comforts,1.0), "one imported category covers one of four needs, not two units")
	print(checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)
