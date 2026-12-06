extends Control
## A miniature frontispiece for each ledger. Drawn only when the panel changes
## size, using the same era-specific atlas as the city below the window.

const PALETTES := {
	"korea": ["#87bdbc", "#f2ddb1", "#e99857", "#96a599", "#527d76", "#376768", "#569696", "#8ec8b8"],
	"china": ["#d98f63", "#ffe3a6", "#fff3be", "#c48962", "#966146", "#704533", "#aea154", "#deb967"],
	"japan": ["#5b6994", "#d6abb0", "#ffedbf", "#797397", "#515574", "#353d54", "#68667d", "#a98787"],
}
var nation: String


func _init(country: String) -> void:
	nation = country
	mouse_filter = MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(374, 130)
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _draw() -> void:
	var p: Array = PALETTES[nation]
	var era := SettingDB.era_of(Assets.style_id)
	var width := int(size.x)
	var sky := Color(p[0]).lerp(Color(p[4]),[0.0,0.22,0.10,0.40][era])
	for i in 12:
		draw_rect(Rect2(0, i * 8, width, 8), sky.lerp(Color(p[1]), i / 11.0))
	# Round sun or moon with stepped edges.
	var sun := Vector2(82, 44) if nation != "japan" else Vector2(width - 82, 40)
	sun += Vector2([0,48,86,32][era] * (-1 if nation == "japan" else 1), [0,8,-10,16][era])
	for i in range(-9, 10):
		var dx := roundi(sqrt(90.0 - i * i)) * 2
		draw_rect(Rect2(sun.x - dx, sun.y + 2 * i, 2 * dx, 2), Color(p[2]))
	for cloud: Vector3i in [Vector3i(6, 31, 54), Vector3i(28, 27, 18), Vector3i(205, 20, 42),
			Vector3i(218, 16, 20), Vector3i(272, 46, 64), Vector3i(318, 42, 27)]:
		draw_rect(Rect2(cloud.x, cloud.y, cloud.z, 2), Color(UI.PAPER, 0.46))
	for band in 3:
		for x in range(0, width, 2):
			var phase := x * 0.029 + band * 2.1 + era * 1.42
			var ridge := 64 + band * 11 + int(9 * sin(phase) + 4 * cos(phase * 2.9) + 2 * sin(phase * 6.1))
			draw_rect(Rect2(x, ridge, 2, 98 - ridge), Color(p[3 + band]))
	draw_rect(Rect2(0, 92, width, size.y - 92), Color(p[6]))
	for k in 75:
		draw_rect(Rect2((k * 71) % width, 94 + (k * 13) % 36, 3 + k % 13, 1 + k % 2), Color(p[7]))
	if nation != "korea":
		var road := Color("#c19a61") if nation == "china" else Color("#a68472")
		for y in 7:
			for x in range(-16, width, 16):
				var pos := Vector2(x + (y % 2) * 8, 92 + 6 * y)
				draw_rect(Rect2(pos, Vector2(15, 5)), road.lightened(0.03 * posmod(x + y, 4)))
		for x in range(0, width, 23):
			_sprite("tree_0", x - 18, 64 + x % 7)
	match nation:
		"korea":
			_sprite("boat_0", 32, 81)
			_sprite("ship_0", 88, 65)
			_sprite("ship_0", 222, 14, 2)
			_sprite("dock_0", -48, 103)
		"china":
			_sprite("pagoda_0", 25, 43)
			_sprite("granary_0", 84, 60)
			_sprite("office_0", 176, 36)
			_sprite("pine_0", 317, 75)
			_sprite("pine_0", 59, 94)
		"japan":
			_sprite("pagoda_0", 201, 34)
			_sprite("house3_0", 266, 65)
			_sprite("market_0", 23, 49)
			_sprite("shop_0", 160, 76)
			_sprite("tree_0", 120, 75)
			_sprite("shop_0", 239, 94)
			_sprite("pine_0", -8, 94)
	draw_rect(Rect2(0, size.y - 2, size.x, 2), Color("#9f7b46"))


func _sprite(id: String, x: int, y: int, factor: int = 1) -> void:
	var tex := Assets.sprite(id)
	if tex != null:
		draw_texture_rect(tex, Rect2(Vector2(x, y), tex.get_size() * factor), false)
