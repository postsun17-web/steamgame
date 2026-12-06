extends RefCounted
## Reusable painted materials. Every mark is aligned to the original sprite grid.
static var _cache := {}
const STOCK := {"korea":"efe2bf","china":"f2dfb3","japan":"e7e3cf"}
const PRINT := {"korea":"486858","china":"9e4732","japan":"495e78"}
const MARKS := {
	"korea":["00100100/01111110/10011001/11011011/01111110/00111100/01011010/10000001",
		"00011000/00100100/11111111/00111100/01111110/01000010/01111110/00111100",
		"00011000/01111110/11000011/11111111/10100101/10100101/11111111/01000010",
		"00010000/00111000/01111100/11111110/00010000/11111111/01111110/10011001"],
	"china":["00011000/00111100/01100110/11011011/11011011/01100110/00111100/00011000",
		"11100111/10100101/11111111/00111100/00111100/11111111/10100101/11100111",
		"11111111/10011001/10111101/10100101/10100101/10111101/10011001/11111111",
		"01111110/11011011/10100101/11111111/11111111/10100101/11011011/01111110"],
	"japan":["00111100/11111111/10100101/01011010/01111110/00111100/00011000/00100100",
		"00011000/00111100/01111110/00000000/01000010/11100111/11111111/01100110",
		"11000011/11100111/01111110/00111100/00111100/01111110/11100111/11000011",
		"00111100/01011010/10100101/11100111/11100111/10100101/01011010/00111100"]
}


static func seal(nation: String,era: int) -> Texture2D:
	if not MARKS.has(nation):
		nation = "korea"
	var key := nation+str(era)
	if not _cache.has(key):
		var img := Image.create(16,16,false,Image.FORMAT_RGBA8)
		var dye := Color("ac3926")
		var silk := Color("ffe5ac")
		img.fill_rect(Rect2i(1,1,14,14),Color("65271f"))
		img.fill_rect(Rect2i(1,1,13,13),dye)
		img.fill_rect(Rect2i(2,2,12,12),silk)
		img.fill_rect(Rect2i(3,3,10,10),dye)
		var rows: PackedStringArray = MARKS[nation][era].split("/")
		for y in 8:
			for x in 8:
				if rows[y][x] == "1":
					img.set_pixel(x+4,y+4,silk)
		_cache[key] = ImageTexture.create_from_image(img)
	return _cache[key]


static func paper(nation: String,pad: float) -> StyleBoxTexture:
	if not STOCK.has(nation):
		nation = "korea"
	var key := "sheet"+nation
	if not _cache.has(key):
		var img := Image.create(96,80,false,Image.FORMAT_RGBA8)
		var base := Color(STOCK[nation])
		var pen := Color(PRINT[nation])
		var grain := RandomNumberGenerator.new()
		grain.seed = 991
		for y in 80:
			for x in 96:
				var edge := mini(mini(x,95-x),mini(y,79-y))
				var v := grain.randf_range(-0.013,0.012)
				var c := base.darkened(v+maxf(0,5-edge)*0.017)
				if edge == 0:
					c = Color("a18051")
				elif edge == 1:
					c = base.lightened(0.21)
				elif (x == 5 or x == 90) and y > 3 and y < 76:
					c = c.lerp(pen,0.44)
				elif nation == "china" and x in [7,88]:
					c = c.lerp(pen,0.18)
				elif nation == "japan" and y in [5,74]:
					c = c.lerp(pen,0.22)
				img.set_pixel(x,y,c)
		_cache[key] = ImageTexture.create_from_image(img)
	var box := StyleBoxTexture.new()
	box.texture = _cache[key]
	box.set_texture_margin_all(9)
	box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	box.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	box.set_content_margin_all(pad)
	box.content_margin_left = maxf(pad,11)
	box.content_margin_right = maxf(pad,11)
	return box


## Small painted command signs. A single shared outline and contrasting materials.
const SIGNS := {
	"city":[".....a.....","....aga....","...agwga...","..aggggga..",".aaaaaaaaa.","..wawawaw..","..wawawaw..","..gagagag..",".aaaaaaaaa.","ggggggggggg"],
	"coin":["...ggggg...","..gwwwwga..",".gwgggggga.","agggwwwggga","aggwa.aagga","aggwa.aagga","agggwwwggga",".aggggggga.","..aagggga..","...aaaaa..."],
	"pop":["...www.....","..wwwwg.aa.","..wgggg.wwg","...ggg..ggg","..aaaaa..a.",".gwwwwwgggg","gwttwttwgag","gtttwtttgag","gtttwtttgag",".aaaaaaa.aa"],
	"labor":["....ggg....","..ggwwwgg..",".gwwggggga.","gggggggggga","....aaa....","....awa...g","....awa..gg","....aaa.gg.","..tttttgg..",".ttttttt..."],
	"officer":["...aaa.....","..attta....","..attta....","gggggggggg.","..wgwgw....","..ggggg....","...aaa.....",".ttgwgtt...","ttttgtttt..","ttttgtttt.."],
	"trade":[".....g.....","....wga....","...wwgww...","..wwwgwww..",".wwwwgwwww.",".....g.....","aggggggggga",".aaaaaaaaa.","..ttt.ttt..","ttt.ttt.ttt"],
	"army":["..ggggggg..","..gwwwwwga.","..gwrrrwg..","..gwwwwga..","..ggggggg..","..a........","..a........","..a........",".ggg......."],
	"graphs":[".........tt",".........tt",".....gg..tt",".....gg..tt",".....gg..tt",".ww..gg..tt",".ww..gg..tt",".ww..gg..tt","aaaaaaaaaaa"],
	"journal":[".ggggggggg.","agwwwwwwwga","agwgggwgwga","agwwwwwwwga","agwgggggwga","agwwwwwwwga","agwgggwrwga","agwwwwwrrga",".ggggggrgg.",".aaaaaar.a."],
	"food":[".....g.....","..w..gg.ww.","..gw.g.gw..","..aggwgga..",".wwwwwwwww.","aggggggggga",".aaarrrraa.","..aaagaaa..","...ggggg...","..aaaaaaa.."],
	"mood":["...ggggg...","..gwwwwga..",".gwgggggga.","aggagggagga","aggggggggga","aggagggagga",".agggaagga.","..aggggga..","...aaaaa..."],
	"wood":[".......aaa.","......agwga","...aaagwaga","..agwgaagaa",".agwagaaaa.","..agaaaaga.","..aaagwaga.",".agwgaagaa.","agwagaaaa..",".agaaa....."],
	"stone":["....wwww...","...wssssa..","..wsssssaa.",".wssssssaaa",".wssssaaaaa","..aaaaaa...","....wwwwaa.","...wsssssaa","..wssssaaaa","...aaaaaaa."],
	"spring":[".....r.....","..rrrwr....","..rwwwrrr..","...wwgwwr..",".rrwwwrr...","..rrwrr....","....r...tt.",".....tttt..","....tt....."],
	"summer":[".....g.....","..g.....g..","....ggg....","...gwwwg...","g..gwwwg..g","...gwwwg...","....ggg....","..g.....g..",".....g....."],
	"autumn":[".....r.....","..r.rrr.r..","..rrrrrrr..","gggrrgrrrgg",".gggggrrrr.","..rrrgrrr..",".rr..g..rr.","....g......","...g......."],
	"winter":[".....w.....","..w.tw..w..","...w.w.w...","....www....",".twwwwwwwt.","....www....","...w.w.w...","..w..wt.w..",".....w....."]
}


static func sign_texture(id: String) -> Texture2D:
	var nation := Assets.skin
	var key := "sign/"+nation+"/"+id
	if not _cache.has(key):
		var matching := {"city":"housing","trade":"port","journal":"culture","food":"food"}
		if matching.has(id):
			var miniature: Image = preload("res://src/ui/build_emblems.gd").icon(matching[id],nation).get_image()
			miniature.resize(24,20,Image.INTERPOLATE_BILINEAR)
			var label := Image.create(24,24,false,Image.FORMAT_RGBA8)
			label.blit_rect(miniature,Rect2i(0,0,24,20),Vector2i(0,2))
			_cache[key] = ImageTexture.create_from_image(label)
			return _cache[key]
		var art: Array = SIGNS[id]
		var img := Image.create(24,24,false,Image.FORMAT_RGBA8)
		var tones := {"a":Color("aa7944"),"g":Color("e7b952"),"w":Color("ffedc5"),"t":Color("7ec4ad"),"s":Color("a5bbc1"),"r":Color("dc6842")}
		for y in art.size():
			for x in mini(11,art[y].length()):
				if tones.has(art[y][x]):
					var ink: Color = tones[art[y][x]]
					if art[y][x] == "t":
						ink = {"korea":Color("6bbcad"),"china":Color("ec8364"),"japan":Color("90b9e6")}.get(nation,ink)
					var p := Vector2i(1+2*x,2+2*y)
					img.fill_rect(Rect2i(p,Vector2i(2,2)),ink)
					img.set_pixelv(p,ink.lightened(0.15))
					img.set_pixelv(p+Vector2i.ONE,ink.darkened(0.16))
		_cache[key] = ImageTexture.create_from_image(img)
	return _cache[key]
