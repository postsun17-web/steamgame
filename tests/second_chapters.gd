extends RefCounted

## Build only the services these six founding districts need. Protect import
## capacity for mission goods and keep the productive workshops staffed.
const IDS := ["korea_goryeo_2", "china_song_2", "china_ming_2", "japan_muromachi_2", "korea_joseon2_2", "china_qing_2"]


static func act(g, m: int) -> bool:
	var w: World = g.w
	if w.mission not in IDS:
		return false
	g._count()
	w.wage = 24 if m < 4 else 16
	w.tax_rate = 0 if m < 4 else 5
	if m == 2:
		g._fill("well", 8)
		g._fill("market", 3)
		g._fill("clinic", 2)
	# Export only surplus timber. Joseon needs the visitor quota for cloth.
	if m > 1 and w.mission != "korea_joseon2_2":
		TradeSys.set_policy(w, "wood", TradeSys.MODE_EXPORT, 100)
	if m >= 3:
		TradeSys.set_policy(w, "rice", TradeSys.MODE_IMPORT, 12)
	if g.stock.has("pottery"):
		TradeSys.set_policy(w, "pottery", TradeSys.MODE_IMPORT, g.stock.pottery)
	match w.mission:
		"china_ming_2":
			TradeSys.set_policy(w, "rice", TradeSys.MODE_IMPORT, 35 if w.favor < 60 else 12)
			TradeSys.set_policy(w, "paper", TradeSys.MODE_IMPORT, g.stock.paper)
		"china_song_2", "china_qing_2":
			g._fill("tradepost", 3)
			g._fill("shipyard", 1)
			if w.ships.size() < g.targets.ships:
				TradeSys.build_ship(w, "merchant")
			if g.buildings.has("depot"):
				g._fill("depot", 1)
				if m >= 4:
					g._fill("weaver", 4)
			if g.stock.has("cloth"):
				TradeSys.set_policy(w, "cloth", TradeSys.MODE_EXPORT, g.stock.cloth)
				g._fill("weaver", 5)
		"japan_muromachi_2":
			TradeSys.set_policy(w, "stone", TradeSys.MODE_IMPORT, 24 if w.wall_count() < g.targets.wall else 0)
			TradeSys.set_policy(w, "iron", TradeSys.MODE_IMPORT, 100)
			g._fill("smithy", 3)
			g._fill("wall", g.targets.wall)
		"korea_joseon2_2":
			g._fill("weaver", 10)
			if m >= 3:
				TradeSys.set_policy(w, "wood", TradeSys.MODE_NONE, 0)
				TradeSys.set_policy(w, "rice", TradeSys.MODE_IMPORT, 20)
	if OS.get_cmdline_user_args().has("survey") and m % 10 == 0:
		g.survey()
	return true


static func supplies(g) -> bool:
	var w: World = g.w
	if w.mission not in IDS:
		return false
	# Ming earns court favor through real consignments, each from one depot.
	if w.mission == "china_ming_2" and w.favor < 60:
		for b in w.depots:
			if b.stored("rice") >= 20:
				CivicSys.order(w, 2, b.id)
	elif int(w.civic.get("done", 0)) < 2:
		CivicSys.order(w, 0)
	return true
