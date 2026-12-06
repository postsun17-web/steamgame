extends RefCounted
## Hand-pixelled tools. Render once at the intended HUD resolution, with a one-pixel
## silhouette around the whole object instead of outlines around every colour patch.
static var _cache := {}
const INK := "241b23"
const DARK := "503233"
const WOOD := "935031"
const OCHRE := "ce8042"
const GOLD := "f4b952"
const LIGHT := "ffe395"
const WHITE := "fff3ce"
const STONE := "81878a"
const GRAY := "c7bca5"
const RED := "cf4832"
const LEAF := "72954a"
const WATER := "499fb7"

var img := Image.create(48,40,false,Image.FORMAT_RGBA8)
var n := 0
var deep: String
var mid: String
var bright: String


static func icon(cat: String, nation: String) -> Texture2D:
	var key := nation + "/" + cat
	if not _cache.has(key):
		var art := new()
		_cache[key] = ImageTexture.create_from_image(art._paint(cat,nation))
	return _cache[key]


func _paint(cat: String, nation: String) -> Image:
	n = maxi(0,["korea","china","japan"].find(nation))
	deep = ["1e484c","792b29","283b65"][n]
	mid = ["348c7d","d64d32","466daa"][n]
	bright = ["95e1bc","ff9960","a6d8ed"][n]
	match cat:
		"road": _road()
		"housing": _house()
		"food": _rice()
		"industry": _kiln()
		"commerce": _stall()
		"public": _well()
		"culture": _book()
		"defense": _gate()
		"port": _boat()
		"undo": _undo()
		"demolish": _demolish()
	var rim := Image.create(48,40,false,Image.FORMAT_RGBA8)
	for y in range(1,39):
		for x in range(1,47):
			if img.get_pixel(x,y).a > 0:
				rim.fill_rect(Rect2i(x-1,y-1,3,3),Color(INK))
	rim.blend_rect(img,Rect2i(0,0,48,40),Vector2i.ZERO)
	return rim


func _r(x:int,y:int,w:int,h:int,c:String) -> void:
	img.fill_rect(Rect2i(x,y,w,h),Color(c))


func _l(x:int,y:int,x2:int,y2:int,c:String) -> void:
	var count := maxi(1,maxi(absi(x2-x),absi(y2-y)))
	for i in count+1:
		var t := float(i)/count
		img.set_pixel(roundi(lerpf(x,x2,t)),roundi(lerpf(y,y2,t)),Color(c))


func _oval(x:int,y:int,a:int,b:int,c:String) -> void:
	for dy in range(-b,b+1):
		var dx := roundi(sqrt(1.0-float(dy*dy)/(b*b))*a)
		_r(x-dx,y+dy,2*dx+1,1,c)


func _pole(x:int,y:int,h:int) -> void:
	_r(x,y,4,h,DARK)
	_r(x,y,3,h-1,WOOD)
	_r(x,y,1,h-1,OCHRE)
	_r(x,y,3,2,LIGHT)


func _roof(y:int,half:int) -> void:
	# A bowed tile ridge, flared hip, or steep gable.
	var high := [9,10,12][n] as int
	var ridge := [9,6,1][n] as int
	for k in high+1:
		var span := ridge+roundi(float(half-ridge)*k/high)
		_r(24-span,y-high+k,span*2+1,1,mid if k%3 else deep)
		_r(24-span,y-high+k,2,1,bright)
		_r(23+span,y-high+k,2,1,deep)
	for i in range(-3,4):
		_l(24+roundi(i*ridge*0.25),y-high+1,24+roundi(i*half*0.25),y,deep)
	for x in range(-half,half+1):
		var lift := maxi(0,absi(x)-half+5)
		var e := y - int([int(lift*0.5),lift,0][n])
		_r(24+x,e,1,y-e+3,deep)
		_r(24+x,e,1,1,LIGHT if n == 1 else bright)
		if x%3 == 0:
			_r(24+x,e+1,1,1,mid)
	_r(23-ridge,y-high-1,2*ridge+3,2,GOLD if n == 1 else bright)
	if n == 2:
		_l(12,y,24,y-9,WHITE)
		_l(24,y-9,36,y,WHITE)


func _road() -> void:
	for y in range(8,37):
		var dx := roundi(sin((y-8)*0.205)*7)
		var a := 3+int((y-8)*0.32)
		_r(23+dx-a,y,a*2+1,1,WOOD)
		_r(24+dx-a,y,a*2-1,1,[OCHRE,GRAY,"d49e69"][n])
		_r(24+dx-a,y,2,1,LIGHT)
		if y in [11,15,20,26,33]:
			_r(25+dx-a,y,a*2-3,1,WOOD)
			_r(25+dx-a,y+1,a*2-3,1,LIGHT)
		elif y%4 == 0:
			_r(24+dx,y,2,1,WOOD)
	for x in [7,32,37]:
		_l(x,33,x-3,29,LEAF)
		_l(x,33,x+1,27,"a8c55a")
		_l(x,33,x+4,30,LEAF)
	_pole(12,4,21)
	for k in range(-3,4):
		_r(5,12+k,17-absi(k),1,mid if k<2 else deep)
	_r(5,9,14,1,LIGHT)
	_r(8,12,9,1,WHITE)
	_l(15,10,17,12,WHITE)
	_l(17,12,15,14,WHITE)


func _house() -> void:
	_r(6,33,37,3,STONE)
	_r(7,32,35,2,GRAY)
	_r(10,16,29,16,DARK)
	_r(11,19,26,12,LIGHT)
	for x in [10,19,27,36]:
		_pole(x,17,15)
	for x in [14,31]:
		_r(x,21,5,7,WOOD)
		_r(x,22,4,5,WHITE)
		_r(x+2,22,1,5,WOOD)
		_r(x,24,4,1,WOOD)
	_r(21,21,7,11,deep)
	_r(22,22,5,9,mid)
	_r(24,22,1,9,deep)
	_r(25,26,1,2,LIGHT)
	_r(18,32,13,2,WHITE)
	_r(16,35,17,2,GRAY)
	_roof(17,20)
	if n == 1:
		for x in [8,40]:
			_oval(x,21,2,3,RED)
			_r(x-1,20,1,3,LIGHT)
			_r(x,25,1,2,GOLD)


func _rice() -> void:
	for i in 3:
		var x := 8+i*8
		var y := [8,4,6][i] as int
		_l(x,y,25,30,OCHRE)
		_l(x+1,y,26,30,LIGHT)
		for j in 4:
			var px := x+j*2
			var py := y+j*3
			_oval(px-2,py+2,2,1,GOLD)
			_oval(px+2,py,1,2,LIGHT)
			_r(px-3,py+1,2,1,WHITE)
	for i in 5:
		_l(4+i,17+i,24,29,LEAF if i<3 else "b5c55c")
		_l(40-i,10+i,31,25,"b5c55c" if i<2 else LEAF)
	_oval(27,23,14,6,GRAY)
	_oval(26,22,13,5,WHITE)
	for p in [[17,21],[21,19],[26,21],[31,20],[35,23]]:
		_r(p[0],p[1],2,1,"ebce97")
	for k in 11:
		var w := 15-roundi(9*pow(k/10.0,2))
		_r(27-w,24+k,w*2+1,1,deep)
		_r(28-w,24+k,w+4,1,mid)
		_r(30-w,24+k,2,1,bright)
	_r(11,24,33,2,LIGHT)
	_r(20,35,15,2,GOLD)
	for x in range(20,36,5):
		_r(x,29,3,1,bright)
		_r(x+1,28,1,3,bright)


func _kiln() -> void:
	for p in [[20,10,3],[17,7,4],[23,5,4],[29,4,2]]:
		_oval(p[0],p[1],p[2],2,GRAY)
	_r(13,10,12,14,WOOD)
	_r(14,10,4,14,OCHRE)
	_r(11,10,16,3,DARK)
	_r(11,10,16,1,LIGHT)
	_oval(19,26,14,10,WOOD)
	_r(5,28,29,8,WOOD)
	for y in [19,23,27,31,35]:
		var w: int = 14 if y>24 else y-11
		_r(19-w,y,w*2,1,DARK)
		for x in range(20-w,18+w,6):
			_r(x,y-2,4,1,OCHRE)
	_oval(18,30,8,8,DARK)
	_r(10,30,17,6,DARK)
	_oval(18,31,6,5,RED)
	_oval(18,32,4,4,GOLD)
	_l(14,32,16,26,GOLD)
	_l(16,34,20,29,WHITE)
	_r(4,35,30,2,GRAY)
	_oval(35,29,8,7,deep)
	_oval(34,28,7,6,mid)
	_r(30,19,10,7,mid)
	_r(29,18,12,3,deep)
	_r(29,18,12,1,LIGHT)
	_r(31,20,2,6,bright)
	_r(29,26,3,4,bright)
	_r(29,30,13,1,GOLD)
	_r(30,35,10,2,deep)

func _stall() -> void:
	_pole(8,10,25)
	_pole(36,10,25)
	_r(10,7,28,4,WOOD)
	_r(9,6,30,2,GOLD)
	for y in 10:
		var w := 14+int(y*0.6)
		for x in range(-w,w+1):
			var stripe := int((x+w)*7.0/(2*w+1))
			_r(24+x,y+9,1,1,(mid if y<7 else deep) if stripe%2==0 else (WHITE if y<7 else GOLD))
	for i in 7:
		_oval(6+6*i,18,3,2,mid if i%2==0 else LIGHT)
	for x in [13,17,22,26,31,34]:
		_oval(x,26,3,3,RED if x < 20 else (LEAF if x < 30 else GOLD))
		_r(x-1,24,2,1,LIGHT)
	_r(7,27,34,9,DARK)
	_r(6,27,36,2,LIGHT)
	for x in range(9,39,5):
		_r(x,30,4,5,WOOD)
		_r(x,30,1,5,OCHRE)
	_oval(32,31,6,6,WOOD)
	_oval(32,30,6,6,GOLD)
	_oval(32,30,4,4,OCHRE)
	_r(30,28,5,5,LIGHT)
	_r(31,29,3,3,DARK)


func _well() -> void:
	_pole(9,11,20)
	_pole(35,11,20)
	_r(6,16,35,3,WOOD)
	_r(6,16,35,1,LIGHT)
	_oval(23,17,4,4,deep)
	_oval(23,17,2,2,GOLD)
	_r(22,18,2,11,LIGHT)
	_roof(13,18)
	_oval(23,31,17,6,STONE)
	_r(6,25,35,7,STONE)
	for i in range(8,38,8):
		_r(i,28,6,4,GRAY)
		_r(i+3,33,6,2,GRAY)
	_oval(23,25,17,5,WHITE)
	_oval(23,25,14,4,deep)
	_oval(23,26,12,2,WATER)
	_r(14,25,5,1,WHITE)
	_r(25,27,4,1,WHITE)
	_r(30,25,10,10,DARK)
	_r(31,26,8,8,mid)
	_r(32,26,2,8,bright)
	_r(30,27,10,1,GOLD)
	_r(30,32,10,1,GOLD)


func _book() -> void:
	for x in range(4,43):
		var dx := absi(x-23)
		var y := 11+roundi(0.04*(dx-11)*(dx-11))
		_r(x,y+2,1,20,deep)
		_r(x,y+1,1,19,bright)
		_r(x,y,1,18,LIGHT if x>23 else WHITE)
		if dx<3 or dx>16:
			_r(x,y,1,18,GRAY if dx<3 else mid)
	for x in [9,13,17,28,32,36]:
		_r(x,15,1,8 if x%3 else 6,WOOD)
		_r(x-1,16,3,1,DARK)
		_r(x,19,2,1,DARK)
	_r(9,24,5,4,RED)
	_r(10,25,3,2,LIGHT)
	for k in 6:
		_l(20+k,27,37+k,4,[INK,WOOD,LIGHT,GOLD,WOOD,DARK][k])
		_l(20+k,27,17,33,INK if k<3 else DARK)
	_l(22,24,25,27,deep)
	_l(23,23,26,26,bright)
	_l(35,8,38,11,deep)
	_l(36,7,39,10,bright)


func _gate() -> void:
	_pole(22,3,24)
	for i in 14:
		var lift := int(i/7.0)
		_r(26+i,5+lift,1,(9-int(i*0.6)) if n==0 else (12 if n==2 else 8),mid)
		_r(26+i,5+lift,1,1,bright)
	_r(29,7,3,3,LIGHT)
	_r(5,22,38,14,STONE)
	for x in range(5,43,8):
		_r(x,17,6,6,GRAY)
		_r(x,17,6,1,WHITE)
	for y in range(22,36,4):
		_r(5,y,38,1,"535460")
		for x in range(6+(y%8),41,8):
			_r(x,y+1,1,3,"535460")
			_r(x+1,y+1,4,1,GRAY)
	_r(15,15,19,8,deep)
	_r(17,16,15,5,mid)
	for x in [19,24,29]:
		_r(x,17,2,4,INK)
	_r(13,14,23,2,GOLD)
	_r(12,21,25,2,LIGHT)
	_oval(24,31,8,7,GRAY)
	_oval(24,31,6,6,DARK)
	_r(18,30,13,6,DARK)
	for x in range(19,31,3):
		_r(x,29,2,7,WOOD)
		_r(x,31,1,1,GOLD)


func _boat() -> void:
	_r(22,3,2,27,OCHRE)
	_r(24,4,9,3,mid)
	_r(24,4,5,1,bright)
	for i in 17:
		var w := [9+int(i*0.28),6+int(i*0.48),11][n] as int
		var x := 23-int(w*0.8)+roundi(sin(i*0.18)*3)
		_r(x,8+i,w+4,1,LIGHT if n!=1 else mid)
		_r(x,8+i,3,1,GOLD if n!=1 else bright)
		if i%4==0 and n!=2:
			_r(x-1,8+i,w+6,1,WOOD)
		if n==2:
			_r(x+5,8+i,1,1,WHITE)
			_r(x+10,8+i,1,1,WHITE)
	if n==2:
		_oval(26,16,3,3,RED)
	_l(21,6,6,26,GRAY)
	_l(32,10,41,26,GRAY)
	for y in 8:
		_r(4+y,25+y,40-2*y,1,WOOD if y<5 else DARK)
	_r(4,25,40,2,GOLD)
	_r(7,28,34,2,mid)
	for x in range(10,40,6):
		_r(x,28,2,2,LIGHT)
	for x in [5,17,29]:
		_r(x,34,11,2,WATER)
		_r(x+3,33,7,1,WHITE)
		_r(x+5,36,8,1,"366885")


func _undo() -> void:
	for i in 26:
		var angle := i*0.083-1.63
		var x := roundi(25+14*cos(angle))
		var y := roundi(22+12*sin(angle))
		var w := 5-maxi(0,int((i-13)/3.0))
		_oval(x,y+2,w,w,deep)
		_oval(x,y,w,w,mid)
		_oval(x-1,y-1,w-1,w-1,bright)
	_r(15,6,12,12,deep)
	_r(15,6,12,9,mid)
	_r(15,6,13,6,bright)
	for dy in range(-10,11):
		var x := 4+int(absi(dy)*1.25)
		_r(x,13+dy,15-x+3,1,bright if dy<0 else mid)
		_r(x,13+dy,2,1,LIGHT)
	_l(5,14,17,24,deep)
	_l(17,24,17,18,deep)
	_r(11,31,19,4,WOOD)
	_r(11,31,19,1,GOLD)
	_r(15,26,10,4,GRAY)
	_r(15,26,10,1,WHITE)


func _demolish() -> void:
	for p in [[5,32],[17,32],[31,32],[11,26],[24,25]]:
		_r(p[0],p[1],11,5,WOOD)
		_r(p[0],p[1],10,3,"cf6141")
		_r(p[0],p[1],10,1,"ffa569")
	for i in 6:
		_l(8+i,31,30+i,9,[DARK,OCHRE,LIGHT,OCHRE,WOOD,DARK][i])
	for i in 11:
		var tone: String = [DARK,STONE,STONE,STONE,GRAY,GRAY,GRAY,GRAY,WHITE,WHITE,GRAY][i]
		_l(19+i,12-i,33+i,26-i,tone)
		_l(19+i,13-i,33+i,27-i,tone)
	for i in 5:
		_l(24+i,17+i,34+i,7+i,deep if i in [0,4] else mid)
		_l(24+i,18+i,34+i,8+i,deep if i in [0,4] else mid)
	_l(25,18,37,6,bright)
	_l(31,24,41,14,DARK)
	_l(9,17,13,20,LIGHT)
	_l(14,12,16,17,GOLD)
	_r(6,23,4,2,RED)
