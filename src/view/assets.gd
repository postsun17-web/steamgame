extends Node
## Autoload "Assets": the generated atlases, sprite metadata and the tile sets built from
## them. Everything here is plain PNG + JSON, so an artist can repaint the files without
## touching code.
##
## Buildings, walkers and roads each have an atlas per style (nation x era)
## and the interface frames in one skin per nation; use_style() / use_skin() switch them.

const DIR := "res://assets/generated/"
const SRC_TERRAIN := 0
const SRC_ROADS := 1
const WATER_FRAME_TIME := 0.42
const DEFAULT_STYLE := "korea_silla"

## Cells of cursors.png.
const MARK_VALID := Vector2i(0, 0)
const MARK_INVALID := Vector2i(1, 0)
const MARK_SELECT := Vector2i(2, 0)
const MARK_WHITE := Vector2i(3, 0)

## Tints available on the white marker tile (alternative tile id = index + 1).
const TINTS: Array[Color] = [
	Color(0.25, 0.55, 1.0, 0.55),   # 1 blue
	Color(0.25, 0.85, 0.45, 0.55),  # 2 green
	Color(0.65, 0.9, 0.35, 0.5),    # 3 yellow-green
	Color(1.0, 0.9, 0.3, 0.5),      # 4 yellow
	Color(1.0, 0.6, 0.25, 0.55),    # 5 orange
	Color(0.95, 0.3, 0.25, 0.6),    # 6 red
	Color(0.6, 0.35, 0.85, 0.5),    # 7 purple
	Color(1.0, 1.0, 1.0, 0.28),     # 8 faint white (ranges)
	Color(0.1, 0.1, 0.12, 0.45),    # 9 shade
]

var terrain_tex: Texture2D
var roads_tex: Texture2D
var objects_tex: Texture2D
var nature_tex: Texture2D
var walkers_tex: Texture2D
var cursors_tex: Texture2D
var ui_tex: Texture2D
var icons_tex: Texture2D
var objects_img: Image
var style_id: String = ""
var skin: String = ""

var sprites: Dictionary = {}       # name -> {x, y, w, h, ax, ay, n, flat}
var ui_meta: Dictionary = {}       # name -> {x, y, w, h, m}
var icon_meta: Dictionary = {}     # name -> {x, y, w, h}
var ground_tiles: TileSet
var nature_tiles: TileSet
var mark_tiles: TileSet

var _sprite_cache: Dictionary = {}
var _icon_cache: Dictionary = {}
var _box_cache: Dictionary = {}
var _preview_cache: Dictionary = {}


func _ready() -> void:
	terrain_tex = _tex("terrain.png")
	nature_tex = _tex("nature.png")
	cursors_tex = _tex("cursors.png")
	icons_tex = _tex("icons.png")
	var ui: Dictionary = _json("ui.json")
	ui_meta = ui.get("boxes", {})
	icon_meta = ui.get("icons", {})
	use_skin("korea")
	use_style(DEFAULT_STYLE)
	if nature_tex != null:
		_build_nature_tiles()
	if cursors_tex != null:
		_build_mark_tiles()


## Game creates its map layers after this switch, so each city owns the correct tileset.
func use_style(id: String) -> void:
	if id == style_id:
		return
	if not FileAccess.file_exists(DIR + "objects_%s.json" % id):
		push_warning("no sprites for style '%s'" % id)
		if style_id != "":
			return
	style_id = id
	objects_tex = _tex("objects_%s.png" % id)
	sprites = _json("objects_%s.json" % id).get("sprites", {})
	objects_img = objects_tex.get_image() if objects_tex != null else null
	walkers_tex = _tex("walkers_%s.png" % id)
	roads_tex = _tex("roads_%s.png" % id)
	if terrain_tex != null and roads_tex != null:
		_build_ground_tiles()
	_sprite_cache.clear()
	_icon_cache.clear()


## Switches the interface frames to a nation's skin. The caller rebuilds the theme.
func use_skin(nation: String) -> void:
	if nation == skin:
		return
	skin = nation
	ui_tex = _tex("ui_%s.png" % nation)
	_box_cache.clear()


## Street scene of a style, for the screens where a setting is chosen.
func preview(style: String) -> Texture2D:
	if not _preview_cache.has(style):
		_preview_cache[style] = _tex("preview_%s.png" % style)
	return _preview_cache[style]


func _tex(file: String) -> Texture2D:
	var path := DIR + file
	if ResourceLoader.exists(path):
		var imported := load(path) as Texture2D
		if imported != null:
			return imported
	# Not imported yet (fresh checkout): read the PNG directly.
	if FileAccess.file_exists(path):
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		if img != null:
			return ImageTexture.create_from_image(img)
	push_warning("missing texture: " + path)
	return null


func _json(file: String) -> Dictionary:
	var path := DIR + file
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


# =======================================================================================
# Sprites
# =======================================================================================

func has_sprite(sprite_name: String) -> bool:
	return sprites.has(sprite_name)


func sprite(sprite_name: String) -> AtlasTexture:
	if _sprite_cache.has(sprite_name):
		return _sprite_cache[sprite_name]
	if not sprites.has(sprite_name):
		return null
	var m: Dictionary = sprites[sprite_name]
	var at := AtlasTexture.new()
	at.atlas = objects_tex
	at.region = Rect2(m["x"], m["y"], m["w"], m["h"])
	_sprite_cache[sprite_name] = at
	return at


## Anchor of a sprite: where the top corner of its footprint sits inside the image.
func anchor(sprite_name: String) -> Vector2:
	var m: Dictionary = sprites.get(sprite_name, {})
	return Vector2(m.get("ax", 0), m.get("ay", 0))


## True when the pixel of the sprite at `local` (relative to the image's top-left) is
## opaque. Used for picking buildings by their silhouette.
func sprite_hit(sprite_name: String, local: Vector2) -> bool:
	if objects_img == null or not sprites.has(sprite_name):
		return false
	var m: Dictionary = sprites[sprite_name]
	var px := int(local.x)
	var py := int(local.y)
	if px < 0 or py < 0 or px >= int(m["w"]) or py >= int(m["h"]):
		return false
	return objects_img.get_pixel(int(m["x"]) + px, int(m["y"]) + py).a > 0.3


func walker_region(role: int, dir: int, frame: int) -> Rect2:
	var c := AtlasLayout.walker_cell(role, dir, frame)
	return Rect2(c.x * AtlasLayout.WALKER_W, c.y * AtlasLayout.WALKER_H, AtlasLayout.WALKER_W, AtlasLayout.WALKER_H)


func walker_icon(role: int) -> AtlasTexture:
	var key := "walker_%d" % role
	if _icon_cache.has(key):
		return _icon_cache[key]
	var at := AtlasTexture.new()
	at.atlas = walkers_tex
	at.region = walker_region(role, 0, 0)
	_icon_cache[key] = at
	return at


func icon(icon_name: String) -> AtlasTexture:
	if _icon_cache.has(icon_name):
		return _icon_cache[icon_name]
	if not icon_meta.has(icon_name) or icons_tex == null:
		return null
	var m: Dictionary = icon_meta[icon_name]
	var at := AtlasTexture.new()
	at.atlas = icons_tex
	at.region = Rect2(m["x"], m["y"], m["w"], m["h"])
	_icon_cache[icon_name] = at
	return at


## Nine-patch style box cut from ui.png. `pad` adds content margin inside the frame.
func box(box_name: String, pad: float = 0.0) -> StyleBox:
	var key := "%s/%s" % [box_name, pad]
	if _box_cache.has(key):
		return _box_cache[key]
	var sb: StyleBox
	if ui_tex == null or not ui_meta.has(box_name):
		var flat := StyleBoxFlat.new()
		flat.bg_color = Color(0.07, 0.2, 0.22, 0.95)
		flat.border_color = Color(0.75, 0.6, 0.3)
		flat.set_border_width_all(2)
		flat.set_content_margin_all(6 + pad)
		sb = flat
	else:
		var m: Dictionary = ui_meta[box_name]
		var tx := StyleBoxTexture.new()
		tx.texture = ui_tex
		tx.region_rect = Rect2(m["x"], m["y"], m["w"], m["h"])
		var margin: float = m["m"]
		tx.set_texture_margin_all(margin)
		tx.set_content_margin_all(margin + pad)
		tx.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		tx.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		sb = tx
	_box_cache[key] = sb
	return sb


# =======================================================================================
# Tile sets
# =======================================================================================

func _iso_tileset() -> TileSet:
	var ts := TileSet.new()
	ts.tile_shape = TileSet.TILE_SHAPE_ISOMETRIC
	ts.tile_layout = TileSet.TILE_LAYOUT_DIAMOND_DOWN
	ts.tile_size = Vector2i(AtlasLayout.TILE_W, AtlasLayout.TILE_H)
	return ts


func _build_ground_tiles() -> void:
	var L := AtlasLayout
	ground_tiles = _iso_tileset()
	var ter := TileSetAtlasSource.new()
	ter.texture = terrain_tex
	ter.texture_region_size = Vector2i(L.TILE_W, L.TILE_H)
	for tier in L.GRASS_TIERS:
		for mask in 16:
			ter.create_tile(L.grass_mask_cell(tier, mask))
		for v in L.GRASS_VARIANTS:
			ter.create_tile(L.grass_variant_cell(tier, v))
	for v in L.SAND_VARIANTS:
		ter.create_tile(L.sand_cell(v))
	for v in L.ROCK_VARIANTS:
		ter.create_tile(L.rock_cell(v))
	for kind in L.WATER_KINDS:
		for mask in 16:
			var cell := L.water_cell(kind, mask)
			ter.create_tile(cell)
			ter.set_tile_animation_columns(cell, L.WATER_FRAMES)
			ter.set_tile_animation_frames_count(cell, L.WATER_FRAMES)
			for fr in L.WATER_FRAMES:
				ter.set_tile_animation_frame_duration(cell, fr, WATER_FRAME_TIME)
	ground_tiles.add_source(ter, SRC_TERRAIN)
	var rd := TileSetAtlasSource.new()
	rd.texture = roads_tex
	rd.texture_region_size = Vector2i(L.TILE_W, L.TILE_H)
	for kind in L.ROAD_KINDS:
		for mask in 16:
			rd.create_tile(L.road_cell(kind, mask))
	ground_tiles.add_source(rd, SRC_ROADS)


func _build_nature_tiles() -> void:
	var L := AtlasLayout
	nature_tiles = _iso_tileset()
	var src := TileSetAtlasSource.new()
	src.texture = nature_tex
	src.texture_region_size = Vector2i(L.NATURE_CELL, L.NATURE_CELL)
	# The tile's centre sits half a tile below its top corner inside the cell.
	var origin := Vector2i(L.NATURE_ORIGIN.x - L.NATURE_CELL / 2, L.NATURE_ORIGIN.y + L.HALF_H - L.NATURE_CELL / 2)
	for i in L.NATURE_NAMES.size():
		var cell := L.nature_cell(i)
		src.create_tile(cell)
		var td := src.get_tile_data(cell, 0)
		td.texture_origin = origin
	nature_tiles.add_source(src, 0)


func _build_mark_tiles() -> void:
	var L := AtlasLayout
	mark_tiles = _iso_tileset()
	var src := TileSetAtlasSource.new()
	src.texture = cursors_tex
	src.texture_region_size = Vector2i(L.TILE_W, L.TILE_H)
	for i in 4:
		src.create_tile(Vector2i(i, 0))
	for i in TINTS.size():
		var alt := src.create_alternative_tile(MARK_WHITE, i + 1)
		src.get_tile_data(MARK_WHITE, alt).modulate = TINTS[i]
	mark_tiles.add_source(src, 0)
