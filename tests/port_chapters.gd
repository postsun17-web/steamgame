extends RefCounted
## Chapter-specific governors. These use the same construction, treasury,
## charter, trading and civic controls exposed by the city UI.
const CHAPTERS := ["japan_heian_3","japan_kamakura_3","korea_joseon1_3","japan_edo_3"]


static func act(g, m: int) -> bool:
	var w: World = g.w
	if w.mission not in CHAPTERS:
		return false
	g._count()
	var japan: bool = g.nation == "japan"
	var port := w.mission in ["japan_heian_3","japan_edo_3"]
	w.wage = 27
	w.tax_rate = 2 if w.sentiment >= 70 else 0
	w.labor_priority.assign(["industry","port","commerce","public","defense","culture","food","housing"])
	if m == 2: g._grid(17)
	if m == 8 and w.money > 2300: g._grid(21)
	if m >= 1:
		g._fill("lumber",5)
		g._fill("weaver",mini(20, 5+2*m))
		g._fill("tradepost",mini(8, 3+m))
	if m >= 3:
		TradeSys.set_policy(w,"wood",TradeSys.MODE_EXPORT,140)
		g._fill("well",10)
		g._fill("market",4)
		g._fill("guardpost",2)
		g._fill("clinic",2)
		g._fill("firehouse",3)
		g._fill("house",95)
	if m>=6 and w.money>2200:
		g._fill("warehouse",1)
		g._fill("granary",1)
		g._fill("market",6)
		g._fill("weaver",25)
		g._fill("tradepost",10)
		g._fill("house",110)
	if m>=8 and w.money>2600:
		if port:
			g._fill("shipyard",1)
			if w.ships.size()<2: TradeSys.build_ship(w,"merchant")
			if w.mission=="japan_heian_3":
				g._fill("library",1)
				TradeSys.set_policy(w,"paper",TradeSys.MODE_IMPORT,92)
			else:
				TradeSys.set_policy(w,"pottery",TradeSys.MODE_IMPORT,150)
		else:
			TradeSys.set_policy(w,"stone",TradeSys.MODE_IMPORT,45)
			TradeSys.set_policy(w,"iron",TradeSys.MODE_IMPORT,30)
			g._fill("barracks",1)
			g._fill("camp",4)
			g._fill("armory",2)
			g._fill("tower",10)
			if japan:
				g._fill("wall",maxi(0,40-int(g.built.get("tower",0))))
			else:
				g._fill("school",2)
	if m>=12 and w.money>4000:
		g._fill("tradepost",12)
		g._fill("weaver",30)
		g._fill("house",145)
		g._fill("clinic",4)
		g._fill("guardpost",4)
		g._fill("firehouse",6)
	if w.money>4500 and m>=15:
		if g.radius < 24: g._grid(24)
		g._fill("market",9)
		g._fill("house",int(g.targets.pop)/4+12)
		g._fill("weaver",37)
		g._fill("tradepost",15)
		if not port: g._fill("tower",17)
		g._fill("tavern",3)
		g._fill("temple",3)
		g._fill("school",3)
		g._fill("well",18)
		g._fill("ranch",8)
	if m>=12 and w.money>3000:
		w.labor_priority.assign(["commerce","public","defense","port","industry","culture","food","housing"])
	# Reopen the export route after setting aside goods for a court request.
	TradeSys.set_policy(w,"cloth",TradeSys.MODE_EXPORT,0)
	if m >= 26 and g.targets.has("sentiment"):
		_provision(g)
	if CourtSys.can_deliver(w): CourtSys.deliver(w)
	if g.targets.has("sentiment"):
		_court_reserve(w)
	if not w.request.is_empty() and w.request.kind=="goods":
		TradeSys.set_policy(w,w.request.good,TradeSys.MODE_IMPORT,int(w.request.n)+10)
	if OS.get_cmdline_user_args().has("survey") and m%5==0:
		print(w.mission," m=",m," buildings=",g.built," income=",w.last_ledger," iron=",w.stock("iron")," stone=",w.stock("stone")," favor=",w.favor," court=",w.request)
	return true


static func supplies(g) -> bool:
	var w: World = g.w
	if w.mission not in CHAPTERS:
		return false
	var room := w.food_total() < maxi(w.pop * 2,400)
	if room and w.money>500:
		if g.nation == "japan":
			for j in 3:
				CivicSys.order(w,0,j,1 if w.pop>330 and w.money>2600 else 0)
		else:
			for j in mini(w.known_ports.size(),3):
				CivicSys.order(w,0,j,1)
	if w.mission in ["japan_heian_3","japan_edo_3"]:
		var reserved := []
		for ship in w.ships:
			if ship.state!="home": reserved.append(ship.dest)
		for ship in w.ships:
			if ship.state!="home": continue
			for p in TradeSys.ports(w):
				if p.id not in reserved and not TradeSys.known(w,p.id):
					TradeSys.assign(w,ship.id,p.id)
					reserved.append(p.id)
					break
	if w.money>2000 and w.sentiment < 73 and g.targets.has("sentiment"):
		w.hold_festival()
	return true


static func _provision(g) -> void:
	var w: World = g.w
	w.wage = 30
	w.tax_rate = 0
	if w.money > 9000:
		if g.radius < 29: g._grid(29)
		g._fill("shipyard",1)
		if w.ships.size() < 2: TradeSys.build_ship(w,"merchant")
		g._fill("granary",2)
		g._fill("tradepost",23)
		g._fill("clinic",6)
		g._fill("temple",5)
		g._fill("theatre",3)
		g._fill("tavern",4)
		g._fill("pagoda",3)
		g._fill("well",26)
		g._fill("market",14)
		if w.setting_id=="japan_edo" and g.radius < 34:
			g._grid(34)
		g._fill("tower",24)
		TradeSys.set_policy(w,"stone",TradeSys.MODE_IMPORT,45)
		var industrial: bool = w.stock("stone")<18 or (g.nation=="korea" and w.stock("iron")<12)
		TradeSys.set_policy(w,"rice",TradeSys.MODE_NONE if industrial else TradeSys.MODE_IMPORT,1800)
	else:
		TradeSys.set_policy(w,"rice",TradeSys.MODE_NONE,0)


## Let a court shipment take priority over normal imports. A short market
## holiday for a rice request allows the granaries to hold the requested cargo.
static func _court_reserve(w: World) -> void:
	var good: String = w.request.get("good","")
	if not good.is_empty() and good!="rice":
		TradeSys.set_policy(w,"rice",TradeSys.MODE_NONE,0)
	for b: Building in w.buildings.values():
		if b.def_id=="market" and b.paused!=(good=="rice"):
			b.paused = good=="rice"
			w.layout_dirty = true
			w.labor_dirty = true
			w.building_changed.emit(b)
