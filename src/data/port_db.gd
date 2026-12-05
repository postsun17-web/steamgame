class_name PortDB
extends RefCounted
## Ports, sea lanes and coastlines of the world map. Longitude / latitude in degrees.
##
## Everything is simplified by hand for a map roughly 1100 px wide: coasts are
## straightened, small islands are left out, and a few narrow straits and river mouths
## (the Yangtze and Pearl River estuaries, the strait between Kyushu and Honshu, the
## Inland Sea) are drawn a little wider than they are so that a ship's path stays in
## open water. The map is period-neutral: no borders, no country fills, no sea names.
##
## eras    [first, last]; 0 = 9th century, 1 = 11th-13th c., 2 = 15th-16th c., 3 = 17th-19th c.
## nation  "korea" / "china" / "japan", or "other" for ports outside the three.
## sells   goods a ship can buy there; the value multiplies Goods.PRICE (cheap at the source).
## buys    goods the port pays well for; same kind of multiplier.
##
## Check any change with:  godot --headless --path . -s res://tools/worldmap_sheet.gd

const LON0 := 104.0   # west edge of the map
const LON1 := 143.0   # east edge
const LAT0 := 10.0    # south edge
const LAT1 := 42.0    # north edge

## Equirectangular projection; east-west distances are shortened by cos(26 deg), the
## middle latitude of the map. ASPECT = width / height of the map drawn that way.
const COS_MID := 0.898794
const ASPECT := (LON1 - LON0) * COS_MID / (LAT1 - LAT0)

const KM_PER_DEG := 111.0

## Land polygons (lon, lat), each closed implicitly. The mainland polygon follows the
## coast and then runs along the map edges to close. No polygon overlaps another.
## (A static var only because PackedVector2Array(...) is not a constant expression; it
## is filled when the script loads and must be treated as a constant.)
static var COAST: Array[PackedVector2Array] = [
	# 0 Mainland, clockwise from the north-east: the peninsula, the Yellow Sea and Bohai
	# shores, then the long coast south to the bottom edge.
	PackedVector2Array([
		Vector2(130.0, 42.0), Vector2(129.75, 40.85), Vector2(127.6, 39.8), Vector2(127.45, 39.2),
		Vector2(128.4, 38.5), Vector2(129.42, 37.0), Vector2(129.57, 36.0), Vector2(129.45, 35.5),
		Vector2(129.04, 35.1),    # Busanpo
		Vector2(128.8, 35.02), Vector2(128.72, 34.85), Vector2(128.6, 34.72), Vector2(128.35, 34.85),
		Vector2(127.8, 34.65), Vector2(127.3, 34.45),
		Vector2(126.74, 34.32),   # Cheonghaejin (Wando)
		Vector2(126.1, 34.35), Vector2(126.3, 34.8), Vector2(126.55, 35.9), Vector2(126.13, 36.75),
		Vector2(126.3, 37.0), Vector2(126.85, 36.95), Vector2(126.6, 37.45),
		Vector2(126.45, 37.85),   # Byeokrando
		Vector2(125.3, 37.7), Vector2(124.7, 38.1), Vector2(125.2, 38.7), Vector2(125.25, 39.5),
		Vector2(124.35, 39.9),    # Yalu mouth
		Vector2(123.0, 39.65), Vector2(121.2, 38.8), Vector2(122.1, 40.4), Vector2(121.7, 40.9),
		Vector2(119.6, 39.9), Vector2(117.75, 39.0), Vector2(117.8, 38.3), Vector2(119.2, 37.75),
		Vector2(118.95, 37.2), Vector2(119.9, 37.15),
		Vector2(120.75, 37.82),   # Dengzhou
		Vector2(122.7, 37.4), Vector2(122.45, 36.85), Vector2(120.35, 36.05), Vector2(119.25, 34.8),
		Vector2(120.3, 34.3),
		Vector2(121.9, 31.8),     # Yangtze estuary, north lip
		Vector2(120.6, 32.2),
		Vector2(119.45, 32.3),    # Yangzhou
		Vector2(120.6, 31.8), Vector2(121.8, 31.3),
		Vector2(121.95, 30.88), Vector2(120.5, 30.25), Vector2(121.3, 30.3),
		Vector2(121.72, 29.97),   # Mingzhou / Ningbo
		Vector2(122.1, 29.87), Vector2(121.6, 28.3), Vector2(120.5, 27.2), Vector2(119.65, 26.05),
		Vector2(119.1, 25.2),
		Vector2(118.68, 24.88),   # Quanzhou
		Vector2(117.8, 24.0), Vector2(116.75, 23.3),
		Vector2(114.3, 22.2),     # Pearl River estuary, east lip
		Vector2(113.8, 22.7),
		Vector2(113.5, 23.1),     # Guangzhou
		Vector2(113.35, 22.7), Vector2(113.5, 22.1),
		Vector2(112.0, 21.7), Vector2(110.5, 21.2), Vector2(110.55, 20.5), Vector2(110.2, 20.25),
		Vector2(109.75, 21.45), Vector2(109.1, 21.45), Vector2(108.0, 21.55), Vector2(107.0, 20.9),
		Vector2(106.55, 20.2), Vector2(105.75, 18.8), Vector2(106.5, 17.9), Vector2(107.7, 16.55),
		Vector2(108.25, 16.12),
		Vector2(108.38, 15.88),   # Champa harbour / Hoi An
		Vector2(109.3, 13.75), Vector2(109.45, 12.85), Vector2(109.0, 11.4), Vector2(107.3, 10.45),
		Vector2(106.8, 10.0), Vector2(104.0, 10.0), Vector2(104.0, 42.0),
	]),
	# 1 Honshu, clockwise from its south-west tip.
	PackedVector2Array([
		Vector2(130.93, 34.13), Vector2(130.9, 34.35), Vector2(131.4, 34.42), Vector2(132.65, 35.42),
		Vector2(135.2, 35.77), Vector2(135.9, 35.55), Vector2(136.75, 37.3), Vector2(137.35, 37.52),
		Vector2(137.05, 36.8), Vector2(138.25, 37.17), Vector2(139.85, 38.9), Vector2(139.72, 39.95),
		Vector2(140.33, 41.22), Vector2(140.75, 40.9), Vector2(140.9, 41.5), Vector2(141.45, 41.4),
		Vector2(141.5, 40.55), Vector2(142.05, 39.55), Vector2(141.5, 38.3), Vector2(140.87, 35.72),
		Vector2(139.87, 34.92), Vector2(139.9, 35.6), Vector2(139.65, 35.15), Vector2(138.85, 34.62),
		Vector2(138.6, 35.05), Vector2(138.22, 34.6), Vector2(137.05, 34.6), Vector2(136.75, 35.0),
		Vector2(136.55, 34.65), Vector2(136.9, 34.28), Vector2(135.77, 33.45), Vector2(135.1, 33.88),
		Vector2(135.15, 34.22),
		Vector2(135.46, 34.58),   # Sakai
		Vector2(135.43, 34.68),
		Vector2(135.18, 34.67),   # Hyogo
		Vector2(134.45, 34.75), Vector2(133.9, 34.55), Vector2(133.1, 34.45), Vector2(132.55, 34.25),
		Vector2(132.2, 34.2), Vector2(132.15, 33.95), Vector2(131.6, 34.05), Vector2(131.25, 34.02),
	]),
	# 2 Kyushu, clockwise from the north.
	PackedVector2Array([
		Vector2(130.97, 33.87), Vector2(131.1, 33.62), Vector2(131.7, 33.65), Vector2(131.9, 33.25),
		Vector2(131.7, 32.55), Vector2(131.45, 31.9), Vector2(131.35, 31.37), Vector2(130.67, 31.0),
		Vector2(130.55, 31.2),
		Vector2(130.22, 31.27),   # Bonotsu
		Vector2(130.2, 32.0), Vector2(130.0, 32.3), Vector2(129.73, 32.56),
		Vector2(129.86, 32.74),   # Nagasaki
		Vector2(129.63, 32.95), Vector2(129.5, 33.35), Vector2(129.95, 33.52),
		Vector2(130.4, 33.61),    # Hakata
		Vector2(130.5, 33.85), Vector2(130.8, 33.9),
	]),
	# 3 Shikoku, clockwise from its western cape.
	PackedVector2Array([
		Vector2(132.02, 33.35), Vector2(132.5, 33.62), Vector2(132.7, 33.85), Vector2(132.95, 34.05),
		Vector2(133.3, 33.97), Vector2(133.65, 34.1), Vector2(133.85, 34.25), Vector2(134.05, 34.27),
		Vector2(134.62, 34.2), Vector2(134.75, 33.83), Vector2(134.18, 33.25), Vector2(133.55, 33.5),
		Vector2(133.02, 32.72), Vector2(132.5, 33.2), Vector2(132.4, 33.42),
	]),
	# 4 The southern tip of the island north of Honshu (cut by the top edge).
	PackedVector2Array([
		Vector2(140.0, 42.0), Vector2(140.9, 42.0), Vector2(141.18, 41.8), Vector2(140.7, 41.72),
		Vector2(140.2, 41.4), Vector2(140.05, 41.7),
	]),
	# 5 Jeju.
	PackedVector2Array([
		Vector2(126.16, 33.3), Vector2(126.3, 33.45),
		Vector2(126.53, 33.52),   # Tamna
		Vector2(126.9, 33.52), Vector2(126.95, 33.4), Vector2(126.6, 33.23), Vector2(126.3, 33.2),
	]),
	# 6 Tsushima.
	PackedVector2Array([
		Vector2(129.45, 34.72), Vector2(129.48, 34.55), Vector2(129.33, 34.2), Vector2(129.22, 34.1),
		Vector2(129.17, 34.2), Vector2(129.25, 34.5),
	]),
	# 7 Okinawa.
	PackedVector2Array([
		Vector2(128.25, 26.87), Vector2(128.15, 26.6), Vector2(127.9, 26.3), Vector2(127.72, 26.08),
		Vector2(127.67, 26.21),   # Naha
		Vector2(127.88, 26.7),
	]),
	# 8 Taiwan (no ports).
	PackedVector2Array([
		Vector2(121.55, 25.3), Vector2(122.0, 25.0), Vector2(121.85, 24.6), Vector2(121.6, 24.0),
		Vector2(121.4, 23.1), Vector2(121.15, 22.75), Vector2(120.87, 21.92), Vector2(120.6, 22.4),
		Vector2(120.25, 22.65), Vector2(120.1, 23.1), Vector2(120.15, 23.7), Vector2(120.45, 24.2),
		Vector2(120.9, 24.8), Vector2(121.1, 25.1),
	]),
	# 9 Hainan.
	PackedVector2Array([
		Vector2(109.7, 19.95), Vector2(110.35, 20.02), Vector2(110.7, 20.1), Vector2(111.03, 19.65),
		Vector2(110.55, 18.8), Vector2(110.05, 18.4), Vector2(109.5, 18.2), Vector2(108.7, 18.5),
		Vector2(108.62, 19.1), Vector2(109.2, 19.75),
	]),
	# 10 Luzon, clockwise from the north-west cape. The whole island lies inside the map.
	PackedVector2Array([
		Vector2(120.57, 18.5), Vector2(121.6, 18.4), Vector2(122.15, 18.5), Vector2(122.45, 17.1),
		Vector2(121.6, 15.75), Vector2(121.7, 14.3), Vector2(122.95, 14.15), Vector2(123.9, 13.8),
		Vector2(124.1, 12.55), Vector2(123.6, 12.9), Vector2(122.9, 13.75), Vector2(122.6, 13.2),
		Vector2(121.6, 13.9), Vector2(120.65, 13.75), Vector2(120.6, 14.2),
		Vector2(120.97, 14.6),    # Luzon harbour (Manila Bay)
		Vector2(120.6, 14.8), Vector2(120.5, 14.5), Vector2(120.05, 15.3), Vector2(119.8, 16.4),
		Vector2(120.3, 16.1), Vector2(120.3, 16.6), Vector2(120.4, 17.55),
	]),
	# 11-17 The larger islands south of Luzon, much simplified (some cut by the bottom edge).
	PackedVector2Array([
		Vector2(120.3, 13.45), Vector2(121.2, 13.45), Vector2(121.55, 12.6), Vector2(121.2, 12.2),
		Vector2(120.75, 12.7),
	]),
	PackedVector2Array([
		Vector2(121.9, 11.9), Vector2(123.15, 11.5), Vector2(122.6, 10.7), Vector2(121.95, 10.45),
	]),
	PackedVector2Array([
		Vector2(122.95, 10.95), Vector2(123.55, 10.85), Vector2(123.2, 10.0), Vector2(122.85, 10.0),
	]),
	PackedVector2Array([
		Vector2(124.03, 11.28), Vector2(124.0, 10.6), Vector2(123.75, 10.0), Vector2(123.55, 10.0),
		Vector2(123.75, 10.9),
	]),
	PackedVector2Array([
		Vector2(124.35, 11.4), Vector2(124.95, 11.15), Vector2(125.2, 10.0), Vector2(124.75, 10.0),
		Vector2(124.4, 10.9),
	]),
	PackedVector2Array([
		Vector2(124.3, 12.55), Vector2(125.35, 12.55), Vector2(125.75, 11.05), Vector2(125.0, 11.3),
		Vector2(124.4, 12.0),
	]),
	PackedVector2Array([
		Vector2(119.4, 11.35), Vector2(119.6, 10.8), Vector2(119.2, 10.0), Vector2(118.8, 10.0),
		Vector2(119.15, 10.8),
	]),
]

## Sea-lane graph: waypoints at sea (id -> lon, lat) and the lanes between them.
const NODES: Dictionary = {
	"yellow_n": Vector2(123.2, 38.2),
	"gyeonggi": Vector2(125.3, 37.1),
	"yellow_s": Vector2(123.7, 33.4),
	"korea_sw": Vector2(125.7, 34.05),
	"jeju_strait": Vector2(126.7, 33.95),
	"korea_s": Vector2(128.9, 34.6),
	"tsushima_n": Vector2(129.55, 34.95),
	"tsushima_s": Vector2(129.1, 33.8),
	"genkai": Vector2(130.15, 34.0),
	"kanmon": Vector2(130.68, 34.1),
	"suo": Vector2(131.4, 33.82),
	"iyo": Vector2(132.3, 33.75),
	"aki": Vector2(132.9, 34.2),
	"bisan": Vector2(133.95, 34.41),
	"osaka_bay": Vector2(134.93, 34.42),
	"kii": Vector2(134.93, 33.55),
	"tosa": Vector2(133.8, 32.2),
	"satsuma_s": Vector2(129.9, 30.4),
	"nagasaki_off": Vector2(129.35, 32.6),
	"yangtze_mouth": Vector2(122.8, 31.35),
	"zhoushan": Vector2(122.8, 30.4),
	"min_off": Vector2(121.0, 26.5),
	"quanzhou_off": Vector2(119.3, 24.4),
	"nanao": Vector2(117.7, 22.7),
	"pearl_mouth": Vector2(114.0, 21.65),
	"hainan_e": Vector2(111.7, 19.2),
	"hoian_off": Vector2(109.0, 16.3),
	"luzon_nw": Vector2(119.4, 18.9),
	"manila_off": Vector2(119.5, 13.85),
	"naha_w": Vector2(127.3, 26.48),
}

## Undirected edges between node ids and/or port ids. Every lane stays clear of COAST.
const LANES: Array = [
	# Ports to their nearest waypoints.
	["dengzhou", "yellow_n"],
	["byeokran", "gyeonggi"],
	["cheonghae", "jeju_strait"],
	["tamna", "jeju_strait"],
	["busan", "korea_s"],
	["busan", "tsushima_n"],
	["hakata", "genkai"],
	["nagasaki", "nagasaki_off"],
	["bonotsu", "satsuma_s"],
	["hyogo", "osaka_bay"],
	["sakai", "osaka_bay"],
	["yangzhou", "yangtze_mouth"],
	["mingzhou", "zhoushan"],
	["ningbo", "zhoushan"],
	["quanzhou", "quanzhou_off"],
	["guangzhou", "pearl_mouth"],
	["champa", "hoian_off"],
	["hoian", "hoian_off"],
	["luzon", "manila_off"],
	["naha", "naha_w"],
	# Yellow Sea and round the peninsula.
	["yellow_n", "gyeonggi"],
	["yellow_n", "yellow_s"],
	["gyeonggi", "yellow_s"],
	["gyeonggi", "korea_sw"],
	["korea_sw", "yellow_s"],
	["korea_sw", "jeju_strait"],
	["jeju_strait", "korea_s"],
	["korea_s", "tsushima_s"],
	["tsushima_n", "genkai"],
	["tsushima_s", "genkai"],
	["tsushima_s", "nagasaki_off"],
	# Through the Inland Sea to Osaka Bay, and back round Shikoku.
	["genkai", "kanmon"],
	["kanmon", "suo"],
	["suo", "iyo"],
	["iyo", "aki"],
	["aki", "bisan"],
	["bisan", "osaka_bay"],
	["osaka_bay", "kii"],
	["kii", "tosa"],
	["tosa", "satsuma_s"],
	["satsuma_s", "nagasaki_off"],
	# Across the open sea between the continent, Kyushu and the southern islands.
	["yellow_s", "yangtze_mouth"],
	["yangtze_mouth", "zhoushan"],
	["yangtze_mouth", "nagasaki_off"],
	["zhoushan", "nagasaki_off"],
	["zhoushan", "satsuma_s"],
	["zhoushan", "naha_w"],
	["naha_w", "satsuma_s"],
	["naha_w", "min_off"],
	# Down the continental coast and out to the south.
	["zhoushan", "min_off"],
	["min_off", "quanzhou_off"],
	["quanzhou_off", "nanao"],
	["nanao", "pearl_mouth"],
	["nanao", "luzon_nw"],
	["pearl_mouth", "luzon_nw"],
	["luzon_nw", "manila_off"],
	["pearl_mouth", "hainan_e"],
	["hainan_e", "hoian_off"],
]

const PORTS: Array[Dictionary] = [
	# ---- Korea ----
	{"id": "cheonghae", "lon": 126.74, "lat": 34.32, "nation": "korea", "eras": [0, 0],
	 "sells": {"pottery": 0.8, "cloth": 0.85, "paper": 0.85},
	 "buys": {"silk": 1.3, "tea": 1.25, "spice": 1.4, "iron": 1.2}},
	{"id": "tamna", "lon": 126.53, "lat": 33.52, "nation": "korea", "eras": [0, 1],
	 "sells": {"fish": 0.7, "fruit": 0.75, "meat": 0.8},
	 "buys": {"rice": 1.4, "iron": 1.3, "cloth": 1.25, "pottery": 1.2}},
	{"id": "byeokran", "lon": 126.45, "lat": 37.85, "nation": "korea", "eras": [1, 1],
	 "sells": {"pottery": 0.75, "paper": 0.8, "cloth": 0.85},
	 "buys": {"silk": 1.3, "tea": 1.3, "spice": 1.45, "luxury": 1.2}},
	{"id": "busan", "lon": 129.04, "lat": 35.1, "nation": "korea", "eras": [2, 3],
	 "sells": {"cloth": 0.75, "paper": 0.8, "pottery": 0.85},
	 "buys": {"spice": 1.45, "iron": 1.3, "silk": 1.3, "luxury": 1.25}},
	# ---- China ----
	{"id": "dengzhou", "lon": 120.75, "lat": 37.82, "nation": "china", "eras": [0, 1],
	 "sells": {"silk": 0.8, "tea": 0.9, "pottery": 0.9},
	 "buys": {"luxury": 1.35, "paper": 1.3, "cloth": 1.2, "iron": 1.2}},
	{"id": "yangzhou", "lon": 119.45, "lat": 32.3, "nation": "china", "eras": [0, 1],
	 "sells": {"silk": 0.7, "tea": 0.75, "pottery": 0.85},
	 "buys": {"spice": 1.4, "luxury": 1.4, "iron": 1.25, "paper": 1.2}},
	{"id": "mingzhou", "lon": 121.72, "lat": 29.97, "nation": "china", "eras": [0, 1],
	 "sells": {"pottery": 0.7, "tea": 0.8, "silk": 0.8},
	 "buys": {"wood": 1.4, "iron": 1.3, "luxury": 1.3, "spice": 1.3, "paper": 1.2}},
	{"id": "ningbo", "lon": 121.72, "lat": 29.97, "nation": "china", "eras": [2, 3],
	 "sells": {"silk": 0.7, "tea": 0.75, "pottery": 0.8},
	 "buys": {"spice": 1.4, "luxury": 1.4, "iron": 1.35, "paper": 1.2}},
	{"id": "quanzhou", "lon": 118.68, "lat": 24.88, "nation": "china", "eras": [1, 2],
	 "sells": {"pottery": 0.7, "tea": 0.8, "silk": 0.8},
	 "buys": {"luxury": 1.4, "spice": 1.3, "wood": 1.3, "iron": 1.2, "paper": 1.2}},
	{"id": "guangzhou", "lon": 113.5, "lat": 23.1, "nation": "china", "eras": [0, 3],
	 "sells": {"tea": 0.7, "pottery": 0.75, "silk": 0.8},
	 "buys": {"luxury": 1.4, "iron": 1.3, "spice": 1.25, "rice": 1.25, "cloth": 1.15}},
	# ---- Japan ----
	{"id": "hakata", "lon": 130.4, "lat": 33.61, "nation": "japan", "eras": [0, 3],
	 "sells": {"wood": 0.7, "iron": 0.75, "luxury": 0.85, "paper": 0.9},
	 "buys": {"silk": 1.35, "spice": 1.35, "tea": 1.3, "pottery": 1.3, "cloth": 1.25}},
	{"id": "bonotsu", "lon": 130.22, "lat": 31.27, "nation": "japan", "eras": [0, 2],
	 "sells": {"wood": 0.75, "iron": 0.8, "fish": 0.8},
	 "buys": {"silk": 1.3, "pottery": 1.3, "tea": 1.25, "rice": 1.25}},
	{"id": "hyogo", "lon": 135.18, "lat": 34.67, "nation": "japan", "eras": [1, 1],
	 "sells": {"wood": 0.75, "luxury": 0.8, "paper": 0.85},
	 "buys": {"silk": 1.4, "spice": 1.4, "pottery": 1.35, "tea": 1.3}},
	{"id": "sakai", "lon": 135.46, "lat": 34.58, "nation": "japan", "eras": [2, 3],
	 "sells": {"iron": 0.75, "luxury": 0.8, "paper": 0.85},
	 "buys": {"silk": 1.4, "spice": 1.4, "pottery": 1.3, "cloth": 1.25}},
	{"id": "nagasaki", "lon": 129.86, "lat": 32.74, "nation": "japan", "eras": [3, 3],
	 "sells": {"iron": 0.8, "pottery": 0.8, "luxury": 0.8},
	 "buys": {"silk": 1.45, "spice": 1.4, "tea": 1.25, "cloth": 1.2}},
	# ---- Elsewhere ----
	{"id": "naha", "lon": 127.67, "lat": 26.21, "nation": "other", "eras": [2, 3],
	 "sells": {"fruit": 0.75, "spice": 0.8, "fish": 0.8},
	 "buys": {"rice": 1.4, "iron": 1.4, "pottery": 1.25, "cloth": 1.2, "silk": 1.2}},
	{"id": "champa", "lon": 108.38, "lat": 15.88, "nation": "other", "eras": [0, 1],
	 "sells": {"spice": 0.65, "rice": 0.8, "luxury": 0.85},
	 "buys": {"silk": 1.35, "pottery": 1.3, "iron": 1.3, "tea": 1.2}},
	{"id": "hoian", "lon": 108.38, "lat": 15.88, "nation": "other", "eras": [2, 3],
	 "sells": {"spice": 0.65, "fruit": 0.7, "wood": 0.8, "rice": 0.85},
	 "buys": {"iron": 1.35, "luxury": 1.3, "pottery": 1.25, "silk": 1.25, "tea": 1.2}},
	{"id": "luzon", "lon": 120.97, "lat": 14.6, "nation": "other", "eras": [2, 3],
	 "sells": {"fruit": 0.7, "luxury": 0.75, "wood": 0.75, "spice": 0.8},
	 "buys": {"silk": 1.5, "pottery": 1.35, "iron": 1.35, "cloth": 1.25}},
]

## Fictional pirate lairs: invented islets in open water near a lane, away from any real
## island or port and belonging to no nation. `node` is the nearest waypoint.
const DENS: Array[Dictionary] = [
	{"id": "den1", "lon": 124.3, "lat": 35.8, "node": "gyeonggi"},
	{"id": "den2", "lon": 127.5, "lat": 31.0, "node": "satsuma_s"},
	{"id": "den3", "lon": 125.5, "lat": 28.6, "node": "naha_w"},
	{"id": "den4", "lon": 118.6, "lat": 22.2, "node": "nanao"},
	{"id": "den5", "lon": 118.3, "lat": 19.8, "node": "luzon_nw"},
	{"id": "den6", "lon": 109.9, "lat": 17.0, "node": "hoian_off"},
	{"id": "den7", "lon": 132.9, "lat": 31.3, "node": "tosa"},
]

static var _by_id: Dictionary = {}    # port id -> its entry in PORTS
static var _pos: Dictionary = {}      # node or port id -> Vector2(lon, lat)
static var _adj: Dictionary = {}      # node or port id -> Array of [neighbour id, km]
static var _routes: Dictionary = {}   # "a>b" -> PackedVector2Array


static func _index() -> void:
	if not _pos.is_empty():
		return
	for id: String in NODES:
		_pos[id] = NODES[id]
	for p in PORTS:
		var id: String = p["id"]
		_by_id[id] = p
		_pos[id] = Vector2(float(p["lon"]), float(p["lat"]))
	for lane: Array in LANES:
		var a: String = lane[0]
		var b: String = lane[1]
		if not (_pos.has(a) and _pos.has(b)):
			continue
		var d := km(_pos[a], _pos[b])
		if not _adj.has(a):
			_adj[a] = []
		if not _adj.has(b):
			_adj[b] = []
		(_adj[a] as Array).append([b, d])
		(_adj[b] as Array).append([a, d])


static func has(id: String) -> bool:
	_index()
	return _by_id.has(id)


## The port's entry in PORTS (read-only), or {} when unknown.
static func get_port(id: String) -> Dictionary:
	_index()
	return _by_id.get(id, {})


## Ports that exist in `era` (0..3), in the order of PORTS.
static func ports_for(era: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in PORTS:
		var span: Array = p["eras"]
		if era >= int(span[0]) and era <= int(span[1]):
			out.append(p)
	return out


static func name_key(id: String) -> String:
	return "port." + id


static func desc_key(id: String) -> String:
	return "port." + id + ".desc"


## Translation key of a pirate lair's name.
static func den_key(id: String) -> String:
	return "den." + id


## Longitude / latitude of a port or waypoint; Vector2.ZERO when unknown.
static func lonlat(id: String) -> Vector2:
	_index()
	return _pos.get(id, Vector2.ZERO)


## Map position 0..1 (x east, y south). Multiply by a rectangle whose width / height
## equals ASPECT to draw it undistorted.
static func to_map(lon: float, lat: float) -> Vector2:
	return Vector2((lon - LON0) / (LON1 - LON0), (LAT1 - lat) / (LAT1 - LAT0))


## Approximate distance in kilometres between two (lon, lat) points.
static func km(p: Vector2, q: Vector2) -> float:
	var dy := (q.y - p.y) * KM_PER_DEG
	var dx := (q.x - p.x) * KM_PER_DEG * cos(deg_to_rad((p.y + q.y) * 0.5))
	return sqrt(dx * dx + dy * dy)


## Shortest way along the lanes from port `a` to port `b` as (lon, lat) points, both
## ends included; empty when either id is unknown or the two are not connected. Other
## ports are never sailed through. (Waypoint ids are accepted as ends too.)
static func route(a: String, b: String) -> PackedVector2Array:
	_index()
	var out := PackedVector2Array()
	if not (_pos.has(a) and _pos.has(b)):
		return out
	if a == b:
		out.append(_pos[a])
		return out
	var key := a + ">" + b
	if _routes.has(key):
		return (_routes[key] as PackedVector2Array).duplicate()
	var dist: Dictionary = {a: 0.0}
	var prev: Dictionary = {}
	var done: Dictionary = {}
	while true:
		var cur := ""
		var best := INF
		for id: String in dist:
			if not done.has(id) and float(dist[id]) < best:
				best = float(dist[id])
				cur = id
		if cur == "" or cur == b:
			break
		done[cur] = true
		if cur != a and _by_id.has(cur):
			continue
		for e: Array in _adj.get(cur, []):
			var to: String = e[0]
			var nd := best + float(e[1])
			if nd < float(dist.get(to, INF)):
				dist[to] = nd
				prev[to] = cur
	if dist.has(b):
		var ids: Array[String] = [b]
		while ids[-1] != a:
			ids.append(prev[ids[-1]])
		ids.reverse()
		for id in ids:
			out.append(_pos[id])
	_routes[key] = out
	return out.duplicate()


## Length of route(a, b) in kilometres (about 111 km per degree of latitude, longitude
## scaled by cos(latitude)); 0.0 when there is no route.
static func distance(a: String, b: String) -> float:
	var pts := route(a, b)
	var total := 0.0
	for i in range(1, pts.size()):
		total += km(pts[i - 1], pts[i])
	return total
