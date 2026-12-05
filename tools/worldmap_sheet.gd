extends SceneTree
## Preview sheet and consistency checks for the overseas-trade world map (PortDB):
##   godot --headless --path . -s res://tools/worldmap_sheet.gd
## Draws coasts, sea lanes, waypoints, ports (coloured by nation, labelled with their
## id) and pirate lairs into res://.shots/worldmap.png, then prints the ports of each
## era, any lane that touches land, any pair of ports without a route, the distance
## table of the home ports, and sanity checks on prices, lairs and i18n/trade.tsv.
## Exit code 1 when a check fails.
##
## A close-up of one part of the map, for looking at a coast or a strait (no checks):
##   ... -s res://tools/worldmap_sheet.gd -- zoom <west>,<south>,<east>,<north> <file.png>

const WIDTH := 1100
const OUT_DIR := "res://.shots"
const OUT := "res://.shots/worldmap.png"
const TSV := "res://i18n/trade.tsv"
const SETTINGS := "res://src/data/setting_db.gd"

## Ports that cities are founded at.
const REQUIRED: Array[String] = [
	"cheonghae", "byeokran", "busan", "yangzhou", "quanzhou", "ningbo", "guangzhou",
	"hakata", "sakai", "nagasaki",
]
const GOODS: Array[String] = [
	"rice", "fish", "meat", "fruit", "wood", "stone", "iron", "pottery", "cloth", "paper",
	"tea", "spice", "silk", "luxury",
]
const NATIONS: Array[String] = ["korea", "china", "japan", "other"]
## Routes printed in full, to see at a glance which way round the ships go.
const SAMPLE_ROUTES: Array = [
	["byeokran", "hakata"], ["cheonghae", "yangzhou"], ["busan", "ningbo"], ["hakata", "sakai"],
	["sakai", "naha"], ["nagasaki", "ningbo"], ["quanzhou", "luzon"], ["guangzhou", "hoian"],
]

const C_SEA := Color(0.45, 0.54, 0.60)
const C_LAND := Color(0.85, 0.78, 0.63)
const C_SHORE := Color(0.42, 0.34, 0.24)
const C_LANE := Color(0.93, 0.95, 0.97)
const C_NODE := Color(0.16, 0.22, 0.28)
const C_DEN := Color(0.82, 0.08, 0.08)
const C_TEXT := Color(0.08, 0.06, 0.05)
const C_HALO := Color(0.96, 0.93, 0.85)
const C_NATION := {
	"korea": Color(0.16, 0.40, 0.80),
	"china": Color(0.93, 0.70, 0.10),
	"japan": Color(0.98, 0.98, 0.98),
	"other": Color(0.20, 0.60, 0.32),
}

## Where a port's label goes relative to its dot (pixels); default is to the right.
const LABEL_AT := {
	"byeokran": Vector2(-70, -14),
	"cheonghae": Vector2(-78, 4),
	"tamna": Vector2(-22, 9),
	"busan": Vector2(-18, -18),
	"hakata": Vector2(8, -15),
	"nagasaki": Vector2(-72, -3),
	"bonotsu": Vector2(-62, -2),
	"hyogo": Vector2(-22, -18),
	"sakai": Vector2(9, 0),
	"dengzhou": Vector2(-30, -17),
	"yangzhou": Vector2(-70, -5),
	"mingzhou": Vector2(-70, -1),
	"ningbo": Vector2(-70, 11),
	"quanzhou": Vector2(-72, -5),
	"guangzhou": Vector2(-36, -17),
	"champa": Vector2(-56, -8),
	"hoian": Vector2(-56, 4),
	"luzon": Vector2(9, -4),
	"naha": Vector2(9, -4),
}

## 3 x 5 pixel letters, rows top to bottom.
const FONT := {
	"a": "010101111101101", "b": "110101110101110", "c": "011100100100011",
	"d": "110101101101110", "e": "111100110100111", "f": "111100110100100",
	"g": "011100101101011", "h": "101101111101101", "i": "111010010010111",
	"j": "001001001101010", "k": "101101110101101", "l": "100100100100111",
	"m": "101111111101101", "n": "110101101101101", "o": "010101101101010",
	"p": "110101110100100", "q": "010101101110011", "r": "110101110101101",
	"s": "011100010001110", "t": "111010010010010", "u": "101101101101111",
	"v": "101101101101010", "w": "101101111111101", "x": "101101010101101",
	"y": "101101010010010", "z": "111001010100111",
	"0": "111101101101111", "1": "010110010010111", "2": "110001010100111",
	"3": "110001010001110", "4": "101101111001001", "5": "111100110001110",
	"6": "011100111101111", "7": "111001010010010", "8": "111101111101111",
	"9": "111101111001110", "_": "000000000000111", "-": "000000111000000",
}

var _img: Image
var _w := 0
var _h := 0
var _view := Rect2()           # the window being drawn, in degrees
var _whole := true             # the window is the whole map
var _problems := 0
var _pos: Dictionary = {}      # node or port id -> Vector2(lon, lat)
var _is_port: Dictionary = {}  # port id -> true


func _init() -> void:
	for id: String in PortDB.NODES:
		_pos[id] = PortDB.NODES[id]
	for p in PortDB.PORTS:
		_pos[p["id"]] = Vector2(float(p["lon"]), float(p["lat"]))
		_is_port[p["id"]] = true

	var args := OS.get_cmdline_user_args()
	if args.size() == 3 and args[0] == "zoom":
		var n := args[1].split_floats(",")
		if n.size() != 4 or n[2] <= n[0] or n[3] <= n[1]:
			print("usage: worldmap_sheet.gd -- zoom <west>,<south>,<east>,<north> <file.png>")
			quit(1)
			return
		_render(Rect2(n[0], n[1], n[2] - n[0], n[3] - n[1]), args[2])
		quit(0 if _problems == 0 else 1)
		return

	_check_shapes()
	_check_ports()
	_check_lanes()
	_check_routes()
	_print_distances()
	_check_trade()
	_check_dens()
	_check_tsv()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	_render(_map_rect(), OUT)
	print("")
	if _problems == 0:
		print("worldmap_sheet: all checks clean")
	else:
		print("worldmap_sheet: %d problem(s), see the lines marked !!" % _problems)
	quit(0 if _problems == 0 else 1)


func _bad(msg: String) -> void:
	_problems += 1
	print("  !! " + msg)


func _map_rect() -> Rect2:
	return Rect2(PortDB.LON0, PortDB.LAT0, PortDB.LON1 - PortDB.LON0, PortDB.LAT1 - PortDB.LAT0)


# ---------------------------------------------------------------- geometry helpers

## Index of the land polygon that contains (lon, lat), or -1 at sea.
func _land_at(p: Vector2) -> int:
	for i in PortDB.COAST.size():
		var poly: PackedVector2Array = PortDB.COAST[i]
		if Geometry2D.is_point_in_polygon(p, poly):
			return i
	return -1


## True for the closing edges of a polygon that run along the frame of the map.
func _frame_edge(a: Vector2, b: Vector2) -> bool:
	if is_equal_approx(a.x, b.x) and (is_equal_approx(a.x, PortDB.LON0) or is_equal_approx(a.x, PortDB.LON1)):
		return true
	if is_equal_approx(a.y, b.y) and (is_equal_approx(a.y, PortDB.LAT0) or is_equal_approx(a.y, PortDB.LAT1)):
		return true
	return false


## Kilometres from (lon, lat) to the segment a-b (flat approximation around p).
func _km_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var k := cos(deg_to_rad(p.y))
	var pp := Vector2(p.x * k, p.y)
	var c := Geometry2D.get_closest_point_to_segment(pp, Vector2(a.x * k, a.y), Vector2(b.x * k, b.y))
	return pp.distance_to(c) * PortDB.KM_PER_DEG


func _km_to_coast(p: Vector2) -> float:
	var best := INF
	for poly: PackedVector2Array in PortDB.COAST:
		for i in poly.size():
			var a := poly[i]
			var b := poly[(i + 1) % poly.size()]
			if _frame_edge(a, b):
				continue
			best = minf(best, _km_to_segment(p, a, b))
	return best


func _km_to_lane(p: Vector2) -> float:
	var best := INF
	for lane: Array in PortDB.LANES:
		if _pos.has(lane[0]) and _pos.has(lane[1]):
			best = minf(best, _km_to_segment(p, _pos[lane[0]], _pos[lane[1]]))
	return best


func _id_at(lonlat: Vector2) -> String:
	for id: String in _pos:
		if _pos[id] == lonlat and not _is_port.has(id):
			return id
	for id: String in _pos:
		if _pos[id] == lonlat:
			return id
	return "?"


func _in_era(p: Dictionary, era: int) -> bool:
	var span: Array = p["eras"]
	return era >= int(span[0]) and era <= int(span[1])


func _ids(list: Array) -> String:
	var names: Array[String] = []
	for p: Dictionary in list:
		names.append(p["id"])
	return ", ".join(names)


# ---------------------------------------------------------------- checks

func _check_shapes() -> void:
	print("== Coast ==")
	var counts: Array[String] = []
	for i in PortDB.COAST.size():
		var poly: PackedVector2Array = PortDB.COAST[i]
		counts.append(str(poly.size()))
		if poly.size() < 3:
			_bad("polygon %d has fewer than 3 points" % i)
			continue
		for v in poly:
			if v.x < PortDB.LON0 or v.x > PortDB.LON1 or v.y < PortDB.LAT0 or v.y > PortDB.LAT1:
				_bad("polygon %d has a point outside the map: %s" % [i, v])
		if Geometry2D.triangulate_polygon(poly).is_empty():
			_bad("polygon %d cannot be triangulated (does its outline cross itself?)" % i)
		for j in PortDB.COAST.size():
			if j == i:
				continue
			var other: PackedVector2Array = PortDB.COAST[j]
			for v in poly:
				if Geometry2D.is_point_in_polygon(v, other):
					_bad("polygon %d overlaps polygon %d at %s" % [i, j, v])
					break
	print("%d land polygons, vertices: %s" % [PortDB.COAST.size(), " ".join(counts)])


func _check_ports() -> void:
	print("")
	print("== Ports by era ==")
	var seen: Dictionary = {}
	for p in PortDB.PORTS:
		var id: String = p["id"]
		if seen.has(id):
			_bad("duplicate port id " + id)
		seen[id] = true
		if not NATIONS.has(p["nation"]):
			_bad("%s: unknown nation %s" % [id, p["nation"]])
		var span: Array = p["eras"]
		if span.size() != 2 or int(span[0]) < 0 or int(span[1]) > 3 or int(span[0]) > int(span[1]):
			_bad("%s: bad eras %s" % [id, span])
		var at: Vector2 = _pos[id]
		if at.x < PortDB.LON0 or at.x > PortDB.LON1 or at.y < PortDB.LAT0 or at.y > PortDB.LAT1:
			_bad("%s lies outside the map" % id)
		var off := _km_to_coast(at)
		if off > 12.0:
			_bad("%s is %.0f km from the nearest coast (inland or out at sea)" % [id, off])
		if PortDB.get_port(id) != p or not PortDB.has(id) or PortDB.name_key(id) != "port." + id:
			_bad("%s: PortDB accessors disagree with PORTS" % id)
	for id in REQUIRED:
		if not seen.has(id):
			_bad("required port %s is missing" % id)
	if PortDB.has("nowhere") or not PortDB.get_port("nowhere").is_empty():
		_bad("PortDB knows a port that does not exist")
	for era in 4:
		var list := PortDB.ports_for(era)
		print("era %d (%d): %s" % [era, list.size(), _ids(list)])
		if list.size() < 8:
			_bad("era %d has fewer than 8 ports" % era)
		for i in list.size():
			for j in range(i + 1, list.size()):
				var d := PortDB.km(_pos[list[i]["id"]], _pos[list[j]["id"]])
				if d < 20.0:
					_bad("era %d: %s and %s are only %.0f km apart" % [era, list[i]["id"], list[j]["id"], d])
	print("%d ports in all" % PortDB.PORTS.size())


func _check_lanes() -> void:
	print("")
	print("== Sea lanes ==")
	var links: Dictionary = {}
	var seen: Dictionary = {}
	var segs: Array = []
	for lane: Array in PortDB.LANES:
		var a: String = lane[0]
		var b: String = lane[1]
		if not _pos.has(a) or not _pos.has(b):
			_bad("lane %s - %s uses an unknown id" % [a, b])
			continue
		if a == b or seen.has(a + ">" + b) or seen.has(b + ">" + a):
			_bad("lane %s - %s is listed twice or joins a point to itself" % [a, b])
		seen[a + ">" + b] = true
		if _is_port.has(a) and _is_port.has(b):
			_bad("lane %s - %s joins two ports directly" % [a, b])
		links[a] = int(links.get(a, 0)) + 1
		links[b] = int(links.get(b, 0)) + 1
		segs.append([a, b])
	for id: String in PortDB.NODES:
		if _land_at(_pos[id]) >= 0:
			_bad("waypoint %s is on land" % id)
		if not links.has(id):
			_bad("waypoint %s has no lane" % id)
	for p in PortDB.PORTS:
		var n := int(links.get(p["id"], 0))
		if n < 1 or n > 2:
			_bad("port %s has %d lanes (should be 1 or 2)" % [p["id"], n])
	print("%d waypoints, %d lanes" % [PortDB.NODES.size(), PortDB.LANES.size()])

	# Midpoint and quarter points, then a much finer sweep that skips only the very
	# ends (ports sit exactly on the shoreline).
	var coarse := 0
	var fine := 0
	for s: Array in segs:
		var a: Vector2 = _pos[s[0]]
		var b: Vector2 = _pos[s[1]]
		for t: float in [0.25, 0.5, 0.75]:
			var hit := _land_at(a.lerp(b, t))
			if hit >= 0:
				coarse += 1
				_bad("lane %s - %s is on land (polygon %d) at %.2f of its length" % [s[0], s[1], hit, t])
		for i in range(1, 64):
			var hit := _land_at(a.lerp(b, i / 64.0))
			if hit >= 0:
				fine += 1
				_bad("lane %s - %s touches land (polygon %d) at %d/64 of its length" % [s[0], s[1], hit, i])
				break
	print("lanes on land at their midpoint or quarter points: %s" % ("none" if coarse == 0 else str(coarse)))
	print("lanes touching land anywhere (63 samples each): %s" % ("none" if fine == 0 else str(fine)))

	var tight := INF
	var tight_name := ""
	for s: Array in segs:
		if _is_port.has(s[0]) or _is_port.has(s[1]):
			continue
		var a: Vector2 = _pos[s[0]]
		var b: Vector2 = _pos[s[1]]
		for i in 65:
			var d := _km_to_coast(a.lerp(b, i / 64.0))
			if d < tight:
				tight = d
				tight_name = "%s - %s" % [s[0], s[1]]
	print("narrowest clearance between waypoints: %.0f km (%s)" % [tight, tight_name])

	var crossings := 0
	for i in segs.size():
		for j in range(i + 1, segs.size()):
			var s: Array = segs[i]
			var u: Array = segs[j]
			if s[0] == u[0] or s[0] == u[1] or s[1] == u[0] or s[1] == u[1]:
				continue
			if Geometry2D.segment_intersects_segment(_pos[s[0]], _pos[s[1]], _pos[u[0]], _pos[u[1]]) != null:
				crossings += 1
				_bad("lanes %s - %s and %s - %s cross away from a waypoint" % [s[0], s[1], u[0], u[1]])
	print("lanes crossing each other: %s" % ("none" if crossings == 0 else str(crossings)))


func _check_routes() -> void:
	print("")
	print("== Routes ==")
	var missing := 0
	for era in 4:
		var list := PortDB.ports_for(era)
		for i in list.size():
			for j in range(i + 1, list.size()):
				var a: String = list[i]["id"]
				var b: String = list[j]["id"]
				var there := PortDB.route(a, b)
				var back := PortDB.route(b, a)
				if there.is_empty() or back.is_empty():
					missing += 1
					_bad("era %d: no route between %s and %s" % [era, a, b])
					continue
				if there[0] != _pos[a] or there[-1] != _pos[b]:
					_bad("route %s -> %s does not start and end at the ports" % [a, b])
				if absf(PortDB.distance(a, b) - PortDB.distance(b, a)) > 0.5:
					_bad("route %s <-> %s has two different lengths" % [a, b])
				for k in range(1, there.size() - 1):
					for p in PortDB.PORTS:
						if there[k] == _pos[p["id"]]:
							_bad("route %s -> %s sails through the port %s" % [a, b, p["id"]])
	print("port pairs of the same era without a route: %s" % ("none" if missing == 0 else str(missing)))
	for pair: Array in SAMPLE_ROUTES:
		var names: Array[String] = []
		for at in PortDB.route(pair[0], pair[1]):
			names.append(_id_at(at))
		if names.size() >= 2:
			names[0] = pair[0]
			names[-1] = pair[1]
		print("%s (%d km)" % [" > ".join(names), int(round(PortDB.distance(pair[0], pair[1])))])
	if not PortDB.route("busan", "nowhere").is_empty() or PortDB.distance("busan", "nowhere") != 0.0:
		_bad("route to an unknown port should be empty")
	var probe := PortDB.to_map(PortDB.LON1, PortDB.LAT0)
	if not probe.is_equal_approx(Vector2.ONE) or not PortDB.to_map(PortDB.LON0, PortDB.LAT1).is_equal_approx(Vector2.ZERO):
		_bad("to_map does not span 0..1")


func _print_distances() -> void:
	print("")
	print("== Distances from the home ports (km along the lanes) ==")
	for id in REQUIRED:
		var home := PortDB.get_port(id)
		if home.is_empty():
			continue
		var span: Array = home["eras"]
		var rows: Array = []
		var done: Dictionary = {}
		for era in range(int(span[0]), int(span[1]) + 1):
			for p in PortDB.ports_for(era):
				var other: String = p["id"]
				if other == id or done.has(other):
					continue
				done[other] = true
				rows.append([PortDB.distance(id, other), other])
		rows.sort()
		var cells: Array[String] = []
		for r: Array in rows:
			cells.append("%s %d" % [r[1], int(round(float(r[0])))])
		var eras := str(span[0]) if span[0] == span[1] else "%s-%s" % [span[0], span[1]]
		print("%s (era %s): %s" % [id, eras, ", ".join(cells)])


func _shared(a: Dictionary, b: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for g: String in a:
		if b.has(g):
			out.append(g)
	return out


func _check_trade() -> void:
	print("")
	print("== Prices ==")
	for p in PortDB.PORTS:
		var id: String = p["id"]
		var sells: Dictionary = p["sells"]
		var buys: Dictionary = p["buys"]
		if sells.size() < 2 or sells.size() > 4:
			_bad("%s sells %d goods (should be 2-4)" % [id, sells.size()])
		if buys.size() < 3 or buys.size() > 5:
			_bad("%s buys %d goods (should be 3-5)" % [id, buys.size()])
		for g: String in sells:
			if not GOODS.has(g):
				_bad("%s sells an unknown good: %s" % [id, g])
			if float(sells[g]) < 0.6 or float(sells[g]) > 0.95:
				_bad("%s sells %s at %s (should be 0.6-0.95)" % [id, g, sells[g]])
			if buys.has(g):
				_bad("%s both sells and buys %s" % [id, g])
		for g: String in buys:
			if not GOODS.has(g):
				_bad("%s buys an unknown good: %s" % [id, g])
			if float(buys[g]) < 1.15 or float(buys[g]) > 1.6:
				_bad("%s buys %s at %s (should be 1.15-1.6)" % [id, g, buys[g]])
	print("goods, price ranges and counts checked for %d ports" % PortDB.PORTS.size())

	# A loop: carry something the home port sells to a port that pays well for it, and
	# bring back something that port sells and the home port pays well for.
	print("two-way trading partners of each home port, by the port tables:")
	for id in REQUIRED:
		var home := PortDB.get_port(id)
		if home.is_empty():
			continue
		var span: Array = home["eras"]
		for era in range(int(span[0]), int(span[1]) + 1):
			var partners: Array[String] = []
			for p in PortDB.ports_for(era):
				if p["id"] == id:
					continue
				var out := _shared(home["sells"], p["buys"])
				var back := _shared(p["sells"], home["buys"])
				if not out.is_empty() and not back.is_empty():
					partners.append("%s (%s > < %s)" % [p["id"], "/".join(out), "/".join(back)])
			print("  %s era %d: %d - %s" % [id, era, partners.size(), "; ".join(partners)])
			if partners.is_empty():
				_bad("%s has no two-way trading partner in era %d" % [id, era])

	# The same from the side of the city the player builds: its exports and imports.
	var script: GDScript = load(SETTINGS)
	if script == null or not script.get_script_constant_map().has("DATA"):
		print("(SettingDB could not be read; skipped the check against city exports and imports)")
		return
	print("two-way trading partners of each city, by its exports and imports:")
	var data: Array = script.get_script_constant_map()["DATA"]
	for s: Dictionary in data:
		var home_id: String = s.get("home", "")
		var era := int(s.get("era", 0))
		var home := PortDB.get_port(home_id)
		if home.is_empty():
			_bad("%s: home port %s is not in PortDB" % [s["id"], home_id])
			continue
		if not _in_era(home, era):
			_bad("%s: home port %s does not exist in era %d" % [s["id"], home_id, era])
		var exports: Array = s.get("exports", [])
		var imports: Array = s.get("imports", [])
		var sale: Array[String] = []
		var both: Array[String] = []
		for p in PortDB.ports_for(era):
			if p["id"] == home_id:
				continue
			var out := false
			var back := false
			for g: String in exports:
				if (p["buys"] as Dictionary).has(g):
					out = true
			for g: String in imports:
				if (p["sells"] as Dictionary).has(g):
					back = true
			if out and back:
				both.append(p["id"])
			elif out:
				sale.append(p["id"])
		print("  %s at %s: %d - %s%s" % [s["id"], home_id, both.size(), ", ".join(both),
			("" if sale.is_empty() else "  (sale only: %s)" % ", ".join(sale))])
		if both.is_empty():
			_bad("%s has no port to trade with both ways" % s["id"])


func _check_dens() -> void:
	print("")
	print("== Pirate lairs ==")
	if PortDB.DENS.size() < 5 or PortDB.DENS.size() > 7:
		_bad("%d lairs (should be 5-7)" % PortDB.DENS.size())
	var seen: Dictionary = {}
	for d in PortDB.DENS:
		var id: String = d["id"]
		if seen.has(id):
			_bad("duplicate lair id " + id)
		seen[id] = true
		var at := Vector2(float(d["lon"]), float(d["lat"]))
		if _land_at(at) >= 0:
			_bad("%s is on land" % id)
		var near := ""
		var near_km := INF
		for n: String in PortDB.NODES:
			var k := PortDB.km(at, PortDB.NODES[n])
			if k < near_km:
				near_km = k
				near = n
		if near != d["node"]:
			_bad("%s: nearest waypoint is %s, not %s" % [id, near, d["node"]])
		var port_km := INF
		for p in PortDB.PORTS:
			port_km = minf(port_km, PortDB.km(at, _pos[p["id"]]))
		var coast_km := _km_to_coast(at)
		var lane_km := _km_to_lane(at)
		print("%s: waypoint %s %.0f km, nearest lane %.0f km, nearest coast %.0f km, nearest port %.0f km" % [
			id, near, near_km, lane_km, coast_km, port_km])
		if coast_km < 80.0:
			_bad("%s is only %.0f km from a coast" % [id, coast_km])
		if lane_km > 120.0:
			_bad("%s is %.0f km from the nearest lane" % [id, lane_km])


func _check_tsv() -> void:
	print("")
	print("== i18n/trade.tsv ==")
	if not FileAccess.file_exists(TSV):
		_bad("trade.tsv is missing")
		return
	var lines := FileAccess.get_file_as_string(TSV).split("\n")
	if lines.size() > 0 and lines[-1] == "":
		lines.remove_at(lines.size() - 1)
	if lines.is_empty() or lines[0] != "key\tko\ten":
		_bad("first line must be exactly: key<TAB>ko<TAB>en")
		return
	var keys: Dictionary = {}
	for i in range(1, lines.size()):
		var cells := lines[i].split("\t")
		if cells.size() != 3:
			_bad("line %d has %d cells (should be 3)" % [i + 1, cells.size()])
			continue
		for c in cells:
			if c.strip_edges() == "" or c != c.strip_edges():
				_bad("line %d has an empty or padded cell" % (i + 1))
		if keys.has(cells[0]):
			_bad("key %s appears twice" % cells[0])
		keys[cells[0]] = true
	var want: Dictionary = {}
	for p in PortDB.PORTS:
		want[PortDB.name_key(p["id"])] = true
		want[PortDB.desc_key(p["id"])] = true
	for d in PortDB.DENS:
		want[PortDB.den_key(d["id"])] = true
	for k: String in want:
		if not keys.has(k):
			_bad("trade.tsv lacks the key " + k)
	for k: String in keys:
		if not want.has(k):
			_bad("trade.tsv has a key nothing uses: " + k)
	print("%d keys, %d expected" % [keys.size(), want.size()])


# ---------------------------------------------------------------- drawing

func _px(lonlat: Vector2) -> Vector2:
	if _whole:
		var m := PortDB.to_map(lonlat.x, lonlat.y)
		return Vector2(m.x * _w, m.y * _h)
	return Vector2((lonlat.x - _view.position.x) / _view.size.x * _w,
		(_view.end.y - lonlat.y) / _view.size.y * _h)


func _plot(x: int, y: int, col: Color) -> void:
	if x >= 0 and y >= 0 and x < _w and y < _h:
		_img.set_pixel(x, y, col)


func _rect(x: int, y: int, w: int, h: int, col: Color) -> void:
	for dy in h:
		for dx in w:
			_plot(x + dx, y + dy, col)


func _fill(poly: PackedVector2Array, col: Color) -> void:
	var x0 := _w
	var y0 := _h
	var x1 := 0
	var y1 := 0
	for v in poly:
		x0 = mini(x0, int(floor(v.x)))
		y0 = mini(y0, int(floor(v.y)))
		x1 = maxi(x1, int(ceil(v.x)))
		y1 = maxi(y1, int(ceil(v.y)))
	x0 = maxi(x0, 0)
	y0 = maxi(y0, 0)
	x1 = mini(x1, _w - 1)
	y1 = mini(y1, _h - 1)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), poly):
				_img.set_pixel(x, y, col)


func _line(a: Vector2, b: Vector2, col: Color, thick: int) -> void:
	var n := int(ceil(maxf(absf(b.x - a.x), absf(b.y - a.y)))) + 1
	for i in n + 1:
		var p := a.lerp(b, float(i) / float(n))
		_rect(int(floor(p.x)) - (thick - 1) / 2, int(floor(p.y)) - (thick - 1) / 2, thick, thick, col)


func _disc(c: Vector2, r: int, col: Color) -> void:
	var cx := int(floor(c.x))
	var cy := int(floor(c.y))
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			if dx * dx + dy * dy <= r * r + r / 2:
				_plot(cx + dx, cy + dy, col)


func _cross(c: Vector2, r: int, col: Color) -> void:
	_line(c + Vector2(-r, -r), c + Vector2(r, r), col, 2)
	_line(c + Vector2(-r, r), c + Vector2(r, -r), col, 2)


func _text(x: int, y: int, s: String, col: Color) -> void:
	for layer in 2:
		var cx := x
		for ch in s:
			var g: String = FONT.get(ch, "")
			if g != "":
				for r in 5:
					for c in 3:
						if g[r * 3 + c] == "1":
							if layer == 0:
								_rect(cx + c * 2 - 1, y + r * 2 - 1, 4, 4, C_HALO)
							else:
								_rect(cx + c * 2, y + r * 2, 2, 2, col)
			cx += 8


func _port_dot(c: Vector2, nation: String) -> void:
	_disc(c, 6, C_TEXT)
	_disc(c, 4, C_NATION.get(nation, Color.MAGENTA))


## Draws the window `view` (position = west and south edge, size in degrees) to `path`.
func _render(view: Rect2, path: String) -> void:
	_view = view
	_whole = view.is_equal_approx(_map_rect())
	_w = WIDTH
	_h = int(round(WIDTH * view.size.y / (view.size.x * PortDB.COS_MID)))
	if _whole and _h != int(round(WIDTH / PortDB.ASPECT)):
		_bad("PortDB.ASPECT does not match the map's extent")
	_img = Image.create(_w, _h, false, Image.FORMAT_RGB8)
	_img.fill(C_SEA)
	for poly: PackedVector2Array in PortDB.COAST:
		var shape := PackedVector2Array()
		for v in poly:
			shape.append(_px(v))
		_fill(shape, C_LAND)
	for poly: PackedVector2Array in PortDB.COAST:
		for i in poly.size():
			var a := poly[i]
			var b := poly[(i + 1) % poly.size()]
			if not _frame_edge(a, b):
				_line(_px(a), _px(b), C_SHORE, 1)
	for lane: Array in PortDB.LANES:
		if _pos.has(lane[0]) and _pos.has(lane[1]):
			_line(_px(_pos[lane[0]]), _px(_pos[lane[1]]), C_LANE, 1)
	for id: String in PortDB.NODES:
		_disc(_px(_pos[id]), 2, C_NODE)
	for d in PortDB.DENS:
		_cross(_px(Vector2(float(d["lon"]), float(d["lat"]))), 5, C_DEN)
	for p in PortDB.PORTS:
		_port_dot(_px(_pos[p["id"]]), p["nation"])
	for p in PortDB.PORTS:
		var id: String = p["id"]
		var at := _px(_pos[id]) + (LABEL_AT.get(id, Vector2(9, -4)) as Vector2)
		_text(int(at.x), int(at.y), id, C_TEXT)

	# Legend, in the empty ocean of the lower right corner.
	if _whole:
		var lx := _w - 150
		var ly := _h - 110
		for n in NATIONS:
			_port_dot(Vector2(lx, ly), n)
			_text(lx + 12, ly - 4, n, C_TEXT)
			ly += 17
		_disc(Vector2(lx, ly), 2, C_NODE)
		_text(lx + 12, ly - 4, "waypoint", C_TEXT)
		ly += 17
		_cross(Vector2(lx, ly), 5, C_DEN)
		_text(lx + 12, ly - 4, "pirate lair", C_TEXT)

	var err := _img.save_png(path)
	print("")
	if err != OK:
		_bad("could not write %s (error %d)" % [path, err])
	else:
		print("wrote %s (%d x %d)" % [path, _w, _h])
