class_name SpriteStyle
extends RefCounted
## Colour and shape vocabulary for one culture x era. Building generators read everything
## from the style dictionary, so a new setting is a new dictionary rather than new code.

static func _ramps(codes: Array) -> Array:
	var out: Array = []
	for c in codes:
		out.append(Mat.ramp_from(Color.html(c)))
	return out


## Natural world: shared by every setting (seasonal variants come later).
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
