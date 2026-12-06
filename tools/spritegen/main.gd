extends SceneTree
## Sprite generator entry point.
##   godot --headless --path . -s res://tools/spritegen/main.gd                 full build
##   godot --headless --path . -s res://tools/spritegen/main.gd -- house        preview only the
##                                                                              sprites whose name
##                                                                              starts with "house"
##   ... -- style=japan_edo            one style only (combine with a name filter if wanted)
##   ... -- streets                   walker and road sheets only
##   ... -- ui                         interface skins and icons only
## A full build writes, to res://assets/generated/: objects_<style>.png/.json and
## preview_<style>.png for each of the twelve styles, walkers_<style>.png and roads_<style>.png,
## ui_<nation>.png for each nation, and the shared terrain and nature atlases.
## Every run also writes a contact sheet to res://.shots/sprites_<style>.png.

const OUT_DIR := "res://assets/generated/"
const SHOT_DIR := "res://.shots/"
const ATLAS_W := 2048


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var filter := ""
	var only := ""
	for a in args:
		if a.begins_with("style="):
			only = a.substr(6)
		elif a != "":
			filter = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHOT_DIR))
	var t0 := Time.get_ticks_msec()
	if filter == "ui":
		_write_ui(SpriteStyle.get_style("korea_silla"))
		quit(0)
		return
	var ids: Array[String] = SpriteStyle.IDS.duplicate()
	if only != "":
		if not ids.has(only):
			push_error("unknown style: " + only)
			quit(1)
			return
		ids = [only]
	var total := 0

	for id in ids:
		var style := SpriteStyle.get_style(id)
		if filter == "streets":
			if not _write_streets(style):
				quit(1)
				return
			continue
		var shared := id == SpriteStyle.IDS[0]
		var sprites := _build_objects(style, filter, shared or filter != "")
		if filter == "" and (sprites.is_empty() or not _complete(sprites, shared)):
			push_error("Incomplete object atlas for " + id)
			quit(1)
			return
		total += sprites.size()
		_contact_sheet(style, sprites, "sprites_%s%s.png" % [id, ("_" + filter) if filter != "" else ""])
		if filter != "":
			continue
		_write_objects(sprites, "objects_" + id)
		_write_preview(style, sprites, id)
		if shared:
			_write_nature(sprites)
			_write_terrain(style)
		if not _write_streets(style):
			quit(1)
			return
	if filter == "" and only == "":
		_write_ui(SpriteStyle.get_style("korea_silla"))
	if filter == "streets":
		print("Generated %d street and walker sheets" % (2*ids.size()))
	else:
		print("spritegen: %d sprites, %d style(s) in %.1fs" % [total, ids.size(), (Time.get_ticks_msec() - t0) / 1000.0])
	quit(0)


func _build_objects(style: Dictionary, filter: String, with_nature: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e in SpriteCatalog.entries():
		var ename: String = e["name"]
		if filter != "" and not ename.begins_with(filter):
			continue
		if e.get("nature", false) and not with_nature and ename != "pine" and ename != "tree":
			continue
		var n: int = e["n"]
		var head: int = e["head"]
		var pad: int = 44 if e.get("ship", false) else 24
		for v in int(e["variants"]):
			var cw := n * 64 + pad * 2 + 30
			var ch := head + n * 32 + pad
			var c := IsoCanvas.new(cw, ch, pad + n * 32.0, float(head), ename.hash() % 9973 + v * 131)
			(e["fn"] as Callable).call(c, style, v)
			var flat: bool = e.get("flat", false)
			if not flat:
				c.cast_shadows()
				c.outline()
			var rect := c.used_rect()
			if rect.size.x == 0:
				push_warning("empty sprite: %s_%d" % [ename, v])
				continue
			var img := c.to_image().get_region(rect)
			out.append({
				"name": "%s_%d" % [ename, v],
				"img": img,
				"ax": int(c.ox) - rect.position.x,
				"ay": int(c.oy) - rect.position.y,
				"n": n,
				"flat": flat,
			})
	return out


func _write_objects(sprites: Array[Dictionary], base: String) -> void:
	var order := sprites.duplicate()
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return (a["img"] as Image).get_height() > (b["img"] as Image).get_height())
	var x := 1
	var y := 1
	var row_h := 0
	var placed: Array[Dictionary] = []
	for s in order:
		var img: Image = s["img"]
		if x + img.get_width() + 1 > ATLAS_W:
			x = 1
			y += row_h + 1
			row_h = 0
		placed.append({"s": s, "x": x, "y": y})
		x += img.get_width() + 1
		row_h = maxi(row_h, img.get_height())
	var atlas_h := nearest_po2(y + row_h + 1)
	var atlas := Image.create(ATLAS_W, atlas_h, false, Image.FORMAT_RGBA8)
	atlas.fill(Color(0, 0, 0, 0))
	var meta := {}
	for p in placed:
		var s: Dictionary = p["s"]
		var img: Image = s["img"]
		atlas.blit_rect(img, Rect2i(0, 0, img.get_width(), img.get_height()), Vector2i(p["x"], p["y"]))
		meta[s["name"]] = {
			"x": p["x"], "y": p["y"], "w": img.get_width(), "h": img.get_height(),
			"ax": s["ax"], "ay": s["ay"], "n": s["n"], "flat": s["flat"],
		}
	atlas.save_png(OUT_DIR + base + ".png")
	var f := FileAccess.open(OUT_DIR + base + ".json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"sprites": meta}, "\t"))
	f.close()
	print("  %s.png %dx%d, %d sprites" % [base, ATLAS_W, atlas_h, meta.size()])


## Trees and peaks again, this time on a uniform grid for the Y-sorted nature TileMapLayer.
func _write_nature(sprites: Array[Dictionary]) -> void:
	var L := AtlasLayout
	var atlas := Image.create(L.NATURE_COLS * L.NATURE_CELL, L.NATURE_ROWS * L.NATURE_CELL, false, Image.FORMAT_RGBA8)
	atlas.fill(Color(0, 0, 0, 0))
	var by_name := {}
	for s in sprites:
		by_name[s["name"]] = s
	for i in L.NATURE_NAMES.size():
		var s: Dictionary = by_name.get(L.NATURE_NAMES[i], {})
		if s.is_empty():
			push_warning("nature sprite missing: " + L.NATURE_NAMES[i])
			continue
		var img: Image = s["img"]
		var cell := L.nature_cell(i)
		var at := Vector2i(cell.x * L.NATURE_CELL + L.NATURE_ORIGIN.x - int(s["ax"]), cell.y * L.NATURE_CELL + L.NATURE_ORIGIN.y - int(s["ay"]))
		if int(s["ax"]) > L.NATURE_ORIGIN.x or int(s["ay"]) > L.NATURE_ORIGIN.y:
			push_warning("nature sprite too large for its cell: " + L.NATURE_NAMES[i])
		atlas.blit_rect(img, Rect2i(0, 0, img.get_width(), img.get_height()), at)
	atlas.save_png(OUT_DIR + "nature.png")
	print("  nature.png %dx%d" % [atlas.get_width(), atlas.get_height()])


func _write_terrain(style: Dictionary) -> void:
	var tg := TileGen.new(style)
	var L := AtlasLayout
	var atlas := Image.create(L.TERRAIN_COLS * L.TILE_W, L.TERRAIN_ROWS * L.TILE_H, false, Image.FORMAT_RGBA8)
	atlas.fill(Color(0, 0, 0, 0))
	for tier in L.GRASS_TIERS:
		for mask in 16:
			_put_cell(atlas, tg.grass(tier, mask, 100 + tier * 20 + mask), L.grass_mask_cell(tier, mask))
		for v in L.GRASS_VARIANTS:
			_put_cell(atlas, tg.grass(tier, 0, 500 + tier * 20 + v), L.grass_variant_cell(tier, v))
	for v in L.SAND_VARIANTS:
		_put_cell(atlas, tg.sand(900 + v), L.sand_cell(v))
	for v in L.ROCK_VARIANTS:
		_put_cell(atlas, tg.rock(950 + v), L.rock_cell(v))
	for kind in L.WATER_KINDS:
		for mask in 16:
			var cell := L.water_cell(kind, mask)
			for fr in L.WATER_FRAMES:
				_put_cell(atlas, tg.water(kind, mask, fr, 1000 + kind * 50), cell + Vector2i(fr, 0))
	atlas.save_png(OUT_DIR + "terrain.png")
	print("  terrain.png %dx%d" % [atlas.get_width(), atlas.get_height()])


func _write_streets(style: Dictionary) -> bool:
	var id := str(style.id)
	var walkers := WalkerGen.new(style).render_sheet(SHOT_DIR + "walkers_%s.png" % id)
	var tg := TileGen.new(style)
	var L := AtlasLayout
	var atlas := Image.create(L.ROAD_COLS * L.TILE_W, L.ROAD_ROWS * L.TILE_H, false, Image.FORMAT_RGBA8)
	atlas.fill(Color(0, 0, 0, 0))
	for kind in L.ROAD_KINDS:
		for mask in 16:
			_put_cell(atlas, tg.road(kind, mask, 40 + kind * 16 + mask), L.road_cell(kind, mask))
	return _save_sheet(walkers,"walkers_"+id) and _save_sheet(atlas,"roads_"+id)


## Validate the encoded bytes on disk before replacing the last working sheet.
func _save_sheet(image: Image, name: String) -> bool:
	var dst := ProjectSettings.globalize_path(OUT_DIR+name+".png")
	var temp := dst+".tmp"
	var bytes := image.save_png_to_buffer()
	var file := FileAccess.open(temp,FileAccess.WRITE)
	if file == null or bytes.is_empty():
		push_error("Cannot write "+temp)
		return false
	file.store_buffer(bytes)
	file.close()
	if FileAccess.get_file_as_bytes(temp) != bytes:
		push_error("Incomplete PNG write for "+name)
		return false
	if DirAccess.rename_absolute(temp,dst) != OK:
		push_error("Could not replace "+dst)
		return false
	print("  %s.png %dx%d" % [name,image.get_width(),image.get_height()])
	return true


func _write_ui(style: Dictionary) -> void:
	var tg := TileGen.new(style)
	var img := Image.create(64 * 4, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cells: Array = [
		tg.cursor(Color(0.55, 1.0, 0.6, 0.38), Color(0.75, 1.0, 0.75, 0.95)),
		tg.cursor(Color(1.0, 0.35, 0.3, 0.42), Color(1.0, 0.6, 0.55, 0.95)),
		tg.cursor(Color(1.0, 0.9, 0.45, 0.2), Color(1.0, 0.92, 0.55, 0.95)),
		tg.cursor(Color(1.0, 1.0, 1.0, 0.55), Color(1.0, 1.0, 1.0, 0.55)),
	]
	for i in cells.size():
		img.blit_rect(cells[i], Rect2i(0, 0, 64, 32), Vector2i(i * 64, 0))
	img.save_png(OUT_DIR + "cursors.png")
	UiGen.write(OUT_DIR)


func _put_cell(atlas: Image, tile: Image, cell: Vector2i) -> void:
	atlas.blit_rect(tile, Rect2i(0, 0, AtlasLayout.TILE_W, AtlasLayout.TILE_H), Vector2i(cell.x * AtlasLayout.TILE_W, cell.y * AtlasLayout.TILE_H))


## Lays the sprites out on a grass field at 2x so they can be judged the way the game
## shows them.
func _contact_sheet(style: Dictionary, sprites: Array[Dictionary], file_name: String) -> void:
	if sprites.is_empty():
		return
	var tg := TileGen.new(style)
	var cols := 6
	var cell_w := 0
	var cell_h := 0
	for s in sprites:
		cell_w = maxi(cell_w, (s["img"] as Image).get_width() + 12)
		cell_h = maxi(cell_h, (s["img"] as Image).get_height() + 12)
	if cell_w > 200:
		cols = 4
	var rows := int(ceil(sprites.size() / float(cols)))
	var sheet := Image.create(cols * cell_w, rows * cell_h, false, Image.FORMAT_RGBA8)
	sheet.fill((style["grass_ramps"][1] as PackedColorArray)[5])
	# Grass texture background.
	var g := tg.grass(1, 0, 3)
	var ty := -16
	var odd := false
	while ty < sheet.get_height():
		var tx := -32 if odd else 0
		while tx < sheet.get_width():
			sheet.blend_rect(g, Rect2i(0, 0, 64, 32), Vector2i(tx, ty))
			tx += 64
		ty += 16
		odd = not odd
	for i in sprites.size():
		var img: Image = sprites[i]["img"]
		var cx := (i % cols) * cell_w + (cell_w - img.get_width()) / 2
		var cy := (i / cols) * cell_h + (cell_h - img.get_height()) / 2
		sheet.blend_rect(img, Rect2i(0, 0, img.get_width(), img.get_height()), Vector2i(cx, cy))
	sheet.resize(sheet.get_width() * 2, sheet.get_height() * 2, Image.INTERPOLATE_NEAREST)
	sheet.save_png(SHOT_DIR + file_name)
	print("  contact sheet: ", SHOT_DIR + file_name)


## A small street scene per style, shown when the player picks a setting.
func _write_preview(style: Dictionary, sprites: Array[Dictionary], id: String) -> void:
	var by_name := {}
	for s in sprites:
		by_name[s["name"]] = s
	var tg := TileGen.new(style)
	var img := Image.create(400, 250, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var origin := Vector2i(200, 58)
	for ty in 6:
		for tx in 6:
			var g := tg.grass(1, 0, 700 + tx * 7 + ty * 13)
			img.blend_rect(g, Rect2i(0, 0, 64, 32), origin + Vector2i((tx - ty) * 32 - 32, (tx + ty) * 16))
	var scene: Array = [
		["office_0", 0, 0], ["pagoda_0", 3, 0], ["garden_0", 4, 0], ["tree_1", 5, 0],
		["house3_0", 3, 1], ["shop_0", 4, 1], ["house2_1", 5, 1],
		["house3_1", 3, 2], ["house1_2", 4, 2], ["pine_0", 5, 2],
		["market_0", 0, 3], ["house2_0", 2, 3], ["well_0", 3, 3], ["house2_2", 4, 3], ["house1_0", 5, 3],
		["house1_1", 2, 4], ["tree_0", 3, 4], ["guardpost_0", 4, 4], ["house2_0", 5, 4],
		["firehouse_0", 0, 5], ["house1_2", 1, 5], ["garden_1", 2, 5], ["house1_0", 3, 5], ["tree_2", 4, 5],
	]
	scene.sort_custom(func(a: Array, b: Array) -> bool:
		var na: int = by_name.get(a[0], {}).get("n", 1)
		var nb: int = by_name.get(b[0], {}).get("n", 1)
		return int(a[1]) + int(a[2]) + na * 2 < int(b[1]) + int(b[2]) + nb * 2)
	for e: Array in scene:
		var s: Dictionary = by_name.get(e[0], {})
		if s.is_empty():
			continue
		var sp: Image = s["img"]
		var at := origin + Vector2i((int(e[1]) - int(e[2])) * 32 - int(s["ax"]), (int(e[1]) + int(e[2])) * 16 - int(s["ay"]))
		img.blend_rect(sp, Rect2i(0, 0, sp.get_width(), sp.get_height()), at)
	img.save_png(OUT_DIR + "preview_%s.png" % id)


func _complete(sprites: Array[Dictionary], shared: bool) -> bool:
	var expected := 0
	for entry in SpriteCatalog.entries():
		if not shared and entry.get("nature", false) and entry.name not in ["pine", "tree"]:
			continue
		expected += int(entry.variants)
	return sprites.size() == expected
