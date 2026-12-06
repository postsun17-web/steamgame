extends SceneTree
## A closed business keeps its private inventory, even without space at a depot.
const Home = preload("res://src/sim/household.gd")
var failures := 0
var checks := 0


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ",message)


func _town() -> World:
	var w := World.new()
	w.init_map(50,32)
	w.terrain.fill(Terrain.GRASS)
	w.entry = Vector2i(1,10)
	for x in range(1,48):
		w.place_road(x,10,Terrain.ROAD_DIRT,true)
	return w


func _returning(w: World, wk: Walker) -> bool:
	for tick in 250:
		WalkerSys.tick(w)
		if wk.state == Walker.State.BACK:
			return true
	return false


func _closure(full: bool) -> void:
	var w := _town()
	var h := w.place("house",3,11,true,false)
	h.pop = 6
	h.tier = 2
	Home.open(h)
	var shop := w.place("market",13,11,true,false)
	shop.staff = 3
	shop.add("rice",10)
	var depot := w.place("granary",20,11,true,false)
	depot.add("rice",40)
	var firms: Array[Building] = [shop]
	Home.shop_trip(w,h,firms)
	var trip: Walker = w.walkers.back()
	var buyer := WalkerSys.spawn_buyer(w,shop,depot)
	check(_returning(w,trip) and buyer.state == Walker.State.BACK,"two return trips in progress")
	check(trip.amount>0 and buyer.cargo.get("rice",0)==40,"unpaid basket and paid shipment")
	if full:
		depot.add("rice",depot.free_space("rice"))
	var public_before := Home.public_units(depot,"rice")
	var private_cash := float(shop.ledger.cash)
	var family := float(h.ledger.cash)
	var treasury := w.money
	w.remove_building(shop,0.0)
	check(trip.dead and buyer.dead and not h.ledger.has("shopping"),"closure releases both walkers immediately")
	var restored := World.from_dict(bytes_to_var(var_to_bytes(w.to_dict())))
	for tick in 120:
		WalkerSys.tick(restored)
	var rebuilt := restored.place("market",13,11,true,false)
	check(Home.public_units(restored.buildings[depot.id],"rice")==public_before,"no free public stock")
	check(rebuilt.stored("rice")==50,"shelves, reservation and purchase restored exactly once")
	check(is_equal_approx(rebuilt.ledger.cash,private_cash) and is_equal_approx(restored.buildings[h.id].ledger.cash,family) and restored.money==treasury,"no duplicate payment")
	restored.remove_building(rebuilt,0.0)
	check(restored.place("market",13,11,true,false).stored("rice")==50,"repeated closure does not duplicate inventory")


func _workshop() -> void:
	var w := _town()
	var mill := w.place("pottery",5,11,true,false)
	var depot := w.place("warehouse",15,11,true,false)
	depot.add("wood",30)
	mill.out_stock = 12
	var fetch := WalkerSys.spawn_buyer(w,mill,depot)
	check(_returning(w,fetch) and fetch.amount>0,"workshop raw material paid")
	var paid := fetch.amount
	var porter := WalkerSys.spawn_porter(w,mill,depot,9)
	w.remove_building(mill,0.0)
	var rebuilt := w.place("pottery",5,11,true,false)
	for tick in 180:
		WalkerSys.tick(w)
	check(porter.dead and fetch.dead and rebuilt.out_stock==12 and rebuilt.in_stock==paid,"raw material and outbound production reclaimed")
	check(depot.stored("pottery")==0 and depot.stored("wood")==30-paid,"no stray delivery or duplicated raw material")


func _old_save() -> void:
	# Pre-fix saves can contain a walker whose employer was already erased.
	var w := _town()
	var depot := w.place("granary",20,11,true,false)
	for kind in [Walker.Kind.SHOPPER, Walker.Kind.BUYER, Walker.Kind.PORTER]:
		var wk := Walker.new()
		wk.kind = kind
		wk.state = Walker.State.BACK
		wk.dest = 101 if kind == Walker.Kind.SHOPPER else depot.id
		wk.home = 101
		wk.good = "rice"
		if kind == Walker.Kind.BUYER:
			wk.cargo["rice"] = 5
		else:
			wk.amount = 3
		w.add_walker(wk)
		WalkerSys._stranded(w,wk)
		WalkerSys._stranded(w,wk)
	var copy := World.from_dict(bytes_to_var(var_to_bytes(w.to_dict())))
	check(copy.accounts.get("unclaimed_goods",{}).get("101",{}).get("rice",0)==11,"old owner retains a single private claim")
	check(copy.stock("rice")==0 and copy.walkers.is_empty(),"unclaimed cargo cannot finance public spending")


func _init() -> void:
	_closure(false)
	_closure(true)
	_workshop()
	_old_save()
	print("Business closure: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
