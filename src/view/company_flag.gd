extends RefCounted
## Fictional textile badges, kept on the same pixel grid as the figures.
## Each pattern starts at the hoist. + is brocade, o is undyed silk.
const CLOTH := {
	"korea_silla": ["bf652f","++++++++++++","+....+.....","+...+o+...","+..+ooo+.", "+...+o+...","+....+.....","++++++++++++"],
	"korea_goryeo": ["217770","++++++++++++","+..........+","+..oooo....+","+..o..o...","+..oooo..","+.......","+..........","++++++++++++"],
	"korea_joseon1": ["395983","+++++++++++","+...o.....+","+..o+o....+","+..+o+....+","+...o.....+","+++++++++++","++..++..++","++..++..++"],
	"korea_joseon2": ["922f32","++++++++++++","+..........+","+..o..o....+","+...++.....+","+..o..o....+","+..........+","++++++++++++","+++    +++","++      ++","+        +"],
	"china_tang": ["a13424","++++++++++++","+....+.....+","+...+++....+","+..++o++...+","+...+++....+","+....+.....+","++++++++++++","  +  +  +  +"],
	"china_song": ["265951","+++++++++", "+ooooooo+","+o.....o+","+o..+..o+","+o.+++.o+","+o..+..o+","+o.....o+","+ooooooo+","+++++++++"],
	"china_ming": ["bf3923","++++++++++++","++........+","+.++.....+","+.+++...+","+.++++.+","+.+++...+","+.++.....+","++........+","++++++++++++"],
	"china_qing": ["c38a27","++++++++++++","+.........+","+.oooo...+","+.o..oo.+","+.oooo.+","+...o.+","+.oo.+","+...+","++++"],
	"japan_heian": ["714769","++++++","+....+","+..o.+","+.oo.+","+....+","+..o.+","+.oo.+","+....+","++++++","++  ++","++  ++"],
	"japan_kamakura": ["334d6c","+++++++","+.....+","+.ooo.+","+.ooo.+","+.....+","+.ooo.+","+.ooo.+","+.....+","+++++++","+++++++"],
	"japan_muromachi": ["88332c","+++++++","+.....+","+..o..+","+.ooo.+","+..o..+","+.....+","+++++++","+.....+","+++++++","+.....+","+++++++"],
	"japan_edo": ["24394e","+++++++", "+.....+","+.ooo.+","+ooooo+","+.ooo.+","+.....+","+++++++","+.....+","+++++++","+.....+","+.....+","+++++++"]
}


static func make(id: String, frame: int) -> Image:
	var pattern: Array = CLOTH.get(id,CLOTH["korea_silla"])
	var base := Color(pattern[0])
	var ink := Color("30232a")
	var gold := Color("efbc60")
	var image := Image.create(16,18,false,Image.FORMAT_RGBA8)
	image.fill_rect(Rect2i(0,1,3,17),ink)
	image.fill_rect(Rect2i(1,1,1,16),Color("bb8248"))
	image.fill_rect(Rect2i(1,0,1,3),gold)
	# Outline the cloth first, then fill it without seams at folds.
	for outline in [true,false]:
		for row in range(1,pattern.size()):
			var line: String = pattern[row]
			for x in line.length():
				if line[x] == " ":
					continue
				var wave: int = [0,-1,0,1][(frame+x/3)%4] if x >= 3 else 0
				var p := Vector2i(3+x,2+row+wave)
				if outline:
					image.fill_rect(Rect2i(p-Vector2i.ONE,Vector2i(3,3)),ink)
				else:
					var c := gold if line[x] == "+" else (Color("fff0cc") if line[x] == "o" else base)
					image.set_pixelv(p,c.darkened(0.16) if wave == 1 or x == 0 else c)
	return image
