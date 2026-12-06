class_name SpriteStyle
extends RefCounted
## Colour and shape vocabulary for one culture x era. Building generators read everything
## from the style dictionary, so a new setting is a new dictionary rather than new code.
##
## A style is the Unified Silla base plus a list of overrides: `_tint` swaps a material's
## colour and keeps its surface pattern, `_mat` replaces the material outright, and the
## `roof_*` entries reshape the roofs (curve, corner lift, eave depth, pitch).

const IDS: Array[String] = [
	"korea_silla", "korea_goryeo", "korea_joseon1", "korea_joseon2",
	"china_tang", "china_song", "china_ming", "china_qing",
	"japan_heian", "japan_kamakura", "japan_muromachi", "japan_edo",
]


static func _ramps(codes: Array) -> Array:
	var out: Array = []
	for c in codes:
		out.append(Mat.ramp_from(Color.html(c)))
	return out


## Natural world: shared by every setting.
static func nature() -> Dictionary:
	return {
		"grass_ramps": _ramps(["#9a9a55", "#7f9f52", "#6fa84c"]),
		"dry_grass": Color.html("#b9aa68"),
		"flower_a": Color.html("#f2e9a0"),
		"flower_b": Color.html("#e9b7c4"),
		"sand_ramp": Mat.ramp_from(Color.html("#d9c48e")),
		"rock_ramp": Mat.ramp_from(Color.html("#9c9484")),
		"water_ramps": _ramps(["#4fa3a8", "#2f7493", "#5aa79a"]),
		"wet_sand": Color.html("#b7a67a"),
		"foam": Color.html("#e8f3ee"),
		"road_ramps": _ramps(["#c2a878", "#aaa79c"]),
		"leaf_pine": Mat.hex("#3d6b45", Mat.LEAF, 1.0, 0.16, 0.04),
		"leaf_pine2": Mat.hex("#2f5a43", Mat.LEAF, 1.0, 0.16, 0.04),
		"leaf_broad": Mat.hex("#5f9148", Mat.LEAF, 1.0, 0.18, 0.04),
		"leaf_light": Mat.hex("#86ab4f", Mat.LEAF, 1.0, 0.18, 0.04),
		"leaf_bamboo": Mat.hex("#7fae5a", Mat.LEAF, 1.0, 0.14, 0.04),
		"trunk": Mat.hex("#7a5238", Mat.PLANK_H, 3.0, 0.08, 0.04),
		"trunk_pine": Mat.hex("#9a5a3c", Mat.PLANK_H, 3.0, 0.08, 0.04),
		"rock": Mat.hex("#a39a8a", Mat.DIRT, 1.0, 0.16, 0.06),
		"rock_dark": Mat.hex("#857c70", Mat.DIRT, 1.0, 0.16, 0.06),
		"moss": Mat.hex("#6f9550", Mat.LEAF, 1.0, 0.14, 0.05),
	}


## Unified Silla, 9th century. Thatch and mud for commoners, grey tile, white plaster and
## red-and-green painted timber for official and temple buildings.
static func korea_silla() -> Dictionary:
	var s := nature()
	s.merge({
		"id": "korea_silla",
		"nation": "korea",
		"pagoda": "stone",
		"gate": "hall",
		"thatch": Mat.hex("#cfae62", Mat.THATCH, 1.0, 0.13, 0.05),
		"thatch_old": Mat.hex("#b3995a", Mat.THATCH, 1.0, 0.13, 0.05),
		"thatch_edge": Mat.hex("#9c8148", Mat.THATCH, 1.0, 0.1, 0.05),
		"mud": Mat.hex("#c4a276", Mat.DIRT, 1.0, 0.07, 0.04),
		"plaster": Mat.hex("#ece2c9", Mat.PLAIN, 1.0, 0.0, 0.025),
		"wood": Mat.hex("#8a5f3c", Mat.PLANK_V, 3.0, 0.08, 0.03),
		"wood_h": Mat.hex("#8a5f3c", Mat.PLANK_H, 3.0, 0.08, 0.03),
		"wood_dark": Mat.hex("#5e4029", Mat.PLAIN, 1.0, 0.0, 0.03),
		"wood_light": Mat.hex("#b08a58", Mat.PLANK_V, 3.0, 0.09, 0.03),
		"deck": Mat.hex("#a9875a", Mat.PLANK_V, 4.0, 0.12, 0.04),
		"tile": Mat.hex("#5d6672", Mat.TILE, 3.0, 0.12, 0.03),
		"tile_ridge": Mat.hex("#c9c7bd", Mat.PLAIN, 1.0, 0.0, 0.03),
		"stone": Mat.hex("#a9a498", Mat.STONE, 4.0, 0.12, 0.04),
		"stone_wall": Mat.hex("#9d978a", Mat.STONE, 3.0, 0.16, 0.05),
		"dirt": Mat.hex("#c1a877", Mat.DIRT, 1.0, 0.07, 0.05),
		"dirt_dark": Mat.hex("#9f8a62", Mat.DIRT, 1.0, 0.08, 0.05),
		"paper": Mat.hex("#efe7cf", Mat.LATTICE, 3.0, 0.2, 0.0),
		"door": Mat.hex("#6e4a2f", Mat.PLANK_V, 2.0, 0.1, 0.02),
		"red": Mat.hex("#a8472f", Mat.PLAIN, 1.0, 0.0, 0.02),
		"green": Mat.hex("#3f8068", Mat.PLAIN, 1.0, 0.0, 0.02),
		"gold": Mat.hex("#d9b24a", Mat.PLAIN, 1.0, 0.0, 0.02),
		"jar": Mat.hex("#6b4a3a", Mat.PLAIN, 1.0, 0.0, 0.03),
		"jar_dark": Mat.hex("#3a2a22", Mat.PLAIN, 1.0, 0.0, 0.0),
		"sack": Mat.hex("#d2bd8c", Mat.WEAVE, 2.0, 0.06, 0.04),
		"cloth_a": Mat.hex("#b8553f", Mat.PLAIN, 1.0, 0.0, 0.03),
		"cloth_b": Mat.hex("#3f7f8a", Mat.PLAIN, 1.0, 0.0, 0.03),
		"cloth_c": Mat.hex("#e3d9b8", Mat.PLAIN, 1.0, 0.0, 0.03),
		"cloth_d": Mat.hex("#c79a3d", Mat.PLAIN, 1.0, 0.0, 0.03),
		"water_still": Mat.hex("#5f9aa0", Mat.PLAIN, 1.0, 0.0, 0.05),
		"paddy_water": Mat.hex("#6f9c8f", Mat.PLAIN, 1.0, 0.0, 0.05),
		"soil": Mat.hex("#8f7350", Mat.PLANK_V, 4.0, 0.12, 0.06),
		"crop_young": Mat.hex("#8fbf5a", Mat.LEAF, 1.0, 0.16, 0.05),
		"crop_green": Mat.hex("#5f9c40", Mat.LEAF, 1.0, 0.16, 0.05),
		"crop_gold": Mat.hex("#d8b648", Mat.LEAF, 1.0, 0.16, 0.05),
		"fish": Mat.hex("#b9c4c9", Mat.PLAIN, 1.0, 0.0, 0.04),
		"iron": Mat.hex("#5a5a62", Mat.PLAIN, 1.0, 0.0, 0.04),
		"ember": Mat.hex("#e07a2c", Mat.PLAIN, 1.0, 0.0, 0.0),
		"flag": Mat.hex("#2f7f86", Mat.PLAIN, 1.0, 0.0, 0.02),
		"roof_thatch": {"type": IsoCanvas.ROUND, "p": 3.0, "curve": 0.72, "bumps": 1.3, "thick": 2.6, "eave": 3.5, "rise": 11.0},
		"roof_tile": {"type": IsoCanvas.HIPGABLE, "g": 0.5, "curve": 1.4, "lift": 3.2, "thick": 2.0, "eave": 4.5, "rise": 12.0, "ridge_w": 1.3},
		"roof_tile_hip": {"type": IsoCanvas.HIP, "curve": 1.4, "lift": 3.2, "thick": 2.0, "eave": 4.5, "rise": 11.0, "ridge_w": 1.3},
	})
	return s


static func _tint(s: Dictionary, colours: Dictionary) -> void:
	for key: String in colours:
		var m: Mat = s[key]
		s[key] = Mat.make(Color.html(colours[key]), m.pat, m.scale, m.strength, m.noise)


static func _roofs(s: Dictionary, curve: float, lift: float, eave: float, rise: float, thick: float = 2.0, g: float = 0.5) -> void:
	s["roof_tile"] = {"type": IsoCanvas.HIPGABLE, "g": g, "curve": curve, "lift": lift, "thick": thick, "eave": eave, "rise": rise, "ridge_w": 1.3}
	s["roof_tile_hip"] = {"type": IsoCanvas.HIP, "curve": curve, "lift": lift, "thick": thick, "eave": eave, "rise": rise - 1.0, "ridge_w": 1.3}


## Commoners' roofs that are not thatch: a plain gable in the given material.
static func _gable_homes(s: Dictionary, roof: Mat, edge: String, gable_wall: String, rise: float, eave: float) -> void:
	s["thatch"] = roof
	s["thatch_old"] = Mat.make(roof.ramp[4].darkened(0.06), roof.pat, roof.scale, roof.strength, roof.noise)
	s["thatch_edge"] = Mat.hex(edge, Mat.PLAIN, 1.0, 0.0, 0.03)
	s["thatch_gable"] = gable_wall
	s["roof_thatch"] = {"type": IsoCanvas.GABLE, "curve": 1.08, "lift": 0.5, "thick": 1.6, "eave": eave, "rise": rise, "ridge_w": 1.0}


static func get_style(id: String) -> Dictionary:
	var s := korea_silla()
	s["era"] = SettingDB.era_of(id)
	match id:
		"korea_silla":
			pass
		# Goryeo: celadon greens, bluer tile, bolder eaves.
		"korea_goryeo":
			_tint(s, {"tile": "#4f6a72", "tile_ridge": "#c2cbc3", "thatch": "#cdb068", "plaster": "#eee6d2",
				"red": "#9e4030", "green": "#3f8a76", "flag": "#3f8a76", "cloth_b": "#4f9a8a", "wood": "#855a3a", "wood_h": "#855a3a"})
			_roofs(s, 1.65, 5.0, 5.3, 14.0, 2.4, 0.68)
		# Early Joseon: rice-straw thatch, ochre earth walls, dark tile, restrained paint.
		"korea_joseon1":
			_tint(s, {"thatch": "#d4b565", "thatch_old": "#b59c5c", "mud": "#cdb083", "plaster": "#f2ecdc",
				"tile": "#4c5058", "tile_ridge": "#bdbcb4", "wood": "#74502f", "wood_h": "#74502f", "wood_dark": "#4f3723",
				"red": "#8f3d2c", "green": "#4c7c60", "flag": "#a8392c", "cloth_a": "#a8392c", "cloth_b": "#35608a",
				"stone_wall": "#a8a08f"})
			_roofs(s, 1.22, 2.0, 3.8, 10.0, 1.8, 0.34)
		# Late Joseon: darker tile and timber, indigo cloth, busier market colours.
		"korea_joseon2":
			_tint(s, {"thatch": "#d0b060", "thatch_old": "#b0975a", "mud": "#c9ab7c", "plaster": "#efe9da",
				"tile": "#41454d", "tile_ridge": "#b1b0aa", "wood": "#6b4a2e", "wood_h": "#6b4a2e", "wood_dark": "#48321f",
				"red": "#7e3528", "green": "#3f6f58", "flag": "#35608a", "cloth_a": "#b5452f", "cloth_b": "#2f5580",
				"cloth_d": "#c9a24a", "stone": "#a39d90", "stone_wall": "#989182"})
			_roofs(s, 1.44, 3.4, 4.7, 13.5, 2.3, 0.52)

		# Tang: broad, gently curved roofs, vermilion posts on white walls.
		"china_tang":
			s["nation"] = "china"
			s["pagoda"] = "brick"
			_tint(s, {"thatch": "#c4ad6e", "thatch_old": "#a8935e", "thatch_edge": "#96804e", "mud": "#cdb78f",
				"plaster": "#f0e8d6", "tile": "#55585c", "tile_ridge": "#8d9194", "red": "#b53c2b", "green": "#4d8057",
				"wood": "#7f4a31", "wood_h": "#7f4a31", "wood_dark": "#5a3020", "flag": "#b53c2b", "cloth_a": "#b53c2b",
				"cloth_b": "#3f6f9a", "cloth_d": "#d9a93d", "paper": "#e9dfc6"})
			_roofs(s, 1.22, 1.6, 5.6, 10.5, 2.3)
		# Song: slimmer timber, sharply upturned eaves, grey-green tile.
		"china_song":
			s["nation"] = "china"
			s["pagoda"] = "brick"
			_tint(s, {"thatch": "#c7ae6a", "thatch_old": "#ab955c", "mud": "#d2c09c", "plaster": "#f3efe3",
				"tile": "#5f6d68", "tile_ridge": "#b7c2b3", "red": "#a53c2d", "green": "#3f806c", "wood": "#74482f",
				"wood_h": "#74482f", "wood_dark": "#4f2e20", "flag": "#3f806c", "cloth_a": "#a53c2d", "cloth_b": "#3f806c",
				"cloth_d": "#d2a640"})
			_roofs(s, 1.6, 4.8, 4.8, 12.5)
		# Ming, Jiangnan: white walls and black tile, even on common houses.
		"china_ming":
			s["nation"] = "china"
			s["pagoda"] = "brick"
			_tint(s, {"mud": "#e9e4d6", "plaster": "#f5f2ea", "tile": "#3d4147", "tile_ridge": "#6a6f75",
				"wood": "#5f4030", "wood_h": "#5f4030", "wood_dark": "#3f2a20", "red": "#8f3026", "green": "#3d6a58",
				"stone": "#a5a59f", "flag": "#c7a23c", "cloth_a": "#8f3026", "cloth_b": "#35557a", "cloth_d": "#c7a23c"})
			s["mud"] = Mat.hex("#e9e4d6", Mat.PLAIN, 1.0, 0.0, 0.035)
			s["stone_wall"] = Mat.hex("#8f9396", Mat.BRICK, 2.0, 0.14, 0.04)
			_gable_homes(s, Mat.hex("#585c62", Mat.TILE, 3.0, 0.12, 0.03), "#3d4046", "plaster", 9.0, 2.6)
			_roofs(s, 1.32, 2.7, 3.6, 11.5)
			s.roof_tile.type = IsoCanvas.GABLE
		# Qing, Lingnan: grey brick walls, green glazed tile, bright ridges.
		"china_qing":
			s["nation"] = "china"
			s["pagoda"] = "brick"
			_tint(s, {"tile": "#3f7d5c", "tile_ridge": "#c9a24a", "wood": "#5a3a2a", "wood_h": "#5a3a2a",
				"wood_dark": "#3a241b", "red": "#a33327", "green": "#2f7a66", "flag": "#c9a24a", "cloth_a": "#a33327",
				"cloth_b": "#2f5f8f", "cloth_d": "#d9b24a", "stone": "#a2a39f"})
			s["mud"] = Mat.hex("#8d9296", Mat.BRICK, 2.0, 0.14, 0.03)
			s["plaster"] = Mat.hex("#a3a8aa", Mat.BRICK, 2.0, 0.1, 0.03)
			s["stone_wall"] = Mat.hex("#868b8f", Mat.BRICK, 2.0, 0.16, 0.04)
			_gable_homes(s, Mat.hex("#5d6166", Mat.TILE, 3.0, 0.12, 0.03), "#3f4348", "mud", 9.5, 2.2)
			_roofs(s, 1.3, 2.2, 3.6, 11.5)

		# Heian: reed thatch and board walls, cypress-bark roofs on unpainted timber.
		"japan_heian":
			s["nation"] = "japan"
			s["pagoda"] = "wood"
			s["gate"] = "torii"
			_tint(s, {"thatch": "#a98f58", "thatch_old": "#8f7a4f", "thatch_edge": "#6f5c3a", "plaster": "#efe8d6",
				"red": "#c5472e", "green": "#58785a", "wood": "#8f6843", "wood_h": "#8f6843", "wood_dark": "#5e4330",
				"wood_light": "#b8935f", "flag": "#6a4f8f", "cloth_a": "#c5472e", "cloth_b": "#4f6f9a", "cloth_c": "#efe6cc",
				"cloth_d": "#b8963d", "tile_ridge": "#4f4238"})
			s["mud"] = Mat.hex("#a5835a", Mat.PLANK_V, 3.0, 0.1, 0.03)
			s["tile"] = Mat.hex("#6d5b4c", Mat.THATCH, 1.0, 0.07, 0.04)
			s["roof_thatch"] = {"type": IsoCanvas.ROUND, "p": 2.6, "curve": 0.8, "bumps": 1.0, "thick": 2.8, "eave": 3.8, "rise": 12.5}
			_roofs(s, 1.28, 1.4, 5.8, 12.0, 2.7, 0.42)
		# Kamakura: board roofs and plank walls, darker and plainer.
		"japan_kamakura":
			s["nation"] = "japan"
			s["pagoda"] = "wood"
			s["gate"] = "torii"
			_tint(s, {"plaster": "#e8e0cc", "red": "#9f3f2b", "green": "#4f6a52", "wood": "#7d5a3b", "wood_h": "#7d5a3b",
				"wood_dark": "#4c3626", "flag": "#e6e0d0", "cloth_a": "#9f3f2b", "cloth_b": "#3f5f7a", "tile_ridge": "#3f352e"})
			s["mud"] = Mat.hex("#94714c", Mat.PLANK_V, 3.0, 0.1, 0.03)
			s["tile"] = Mat.hex("#5f5046", Mat.THATCH, 1.0, 0.07, 0.04)
			_gable_homes(s, Mat.hex("#8a7257", Mat.PLANK_V, 3.0, 0.12, 0.04), "#5f4d3a", "mud", 8.0, 2.8)
			_roofs(s, 1.13, 1.0, 3.5, 13.0, 2.2, 0.26)
			s.roof_tile.type = IsoCanvas.GABLE
		# Muromachi, Sakai: earthen walls, board roofs for the many and grey tile for merchants.
		"japan_muromachi":
			s["nation"] = "japan"
			s["pagoda"] = "wood"
			s["gate"] = "torii"
			_tint(s, {"mud": "#c2a67c", "plaster": "#f0ebdd", "tile": "#5b6067", "tile_ridge": "#8a8f95",
				"wood": "#70502f", "wood_h": "#70502f", "wood_dark": "#44301f", "red": "#a8402c", "green": "#4a6f5a",
				"flag": "#35557a", "cloth_a": "#35557a", "cloth_b": "#a8402c", "cloth_d": "#c9a24a"})
			_gable_homes(s, Mat.hex("#84705a", Mat.PLANK_V, 3.0, 0.12, 0.04), "#5a4937", "mud", 8.0, 2.8)
			_roofs(s, 1.3, 1.8, 4.8, 12.0, 2.0, 0.42)
		# Edo, Nagasaki: silver-black tile, white storehouse plaster, dark lattice fronts.
		"japan_edo":
			s["nation"] = "japan"
			s["pagoda"] = "wood"
			s["gate"] = "torii"
			_tint(s, {"plaster": "#f4f1e7", "tile": "#474b52", "tile_ridge": "#7a7f86", "wood": "#5f432c",
				"wood_h": "#5f432c", "wood_dark": "#3a281c", "red": "#b0412e", "green": "#3f6a5c", "flag": "#2f4f7a",
				"cloth_a": "#2f4f7a", "cloth_b": "#b0412e", "cloth_d": "#c9a24a"})
			s["mud"] = Mat.hex("#6a4c35", Mat.PLANK_V, 2.0, 0.14, 0.03)
			_gable_homes(s, Mat.hex("#62676d", Mat.TILE, 3.0, 0.12, 0.03), "#44484e", "plaster", 8.5, 2.6)
			_roofs(s, 1.28, 1.5, 4.5, 11.5, 2.0, 0.42)
		_:
			push_warning("unknown sprite style: " + id)
	s["id"] = id
	return s
