extends Node2D
## A little market front on the near edge of its plot. All measurements are map pixels.
## The node is Y-sorted at ground level; awnings never float over nearer roofs.
const INK := Color("3c2824")
const WOOD := Color("895133")
const BAMBOO := Color("d5a45b")
const SILK := Color("ffedc4")
const LIGHT := Color("ffca56")
const RED := Color("cf442d")
const BLUE := Color("366884")
const JADE := Color("468d78")
const SHADE := Color("392a246a")
const DYES := {
	"korea":[Color("bf4b36"),Color("438c80"),Color("336d9c"),Color("954660")],
	"china":[Color("a93531"),Color("327670"),Color("b44a21"),Color("42588a")],
	"japan":[Color("836298"),Color("7c4333"),Color("346852"),Color("344572")]
}
var nation := "korea"
var era := 0
var stage := 1
var spec := ""
var dormant := false
var festival := false
var arrival := false
var customers := 0
var frame := 0
var ink := RED
var plaza := false
var curb := 0


func setup(w: World, b: Building) -> void:
	nation = SettingDB.nation_of(w.setting_id)
	era = SettingDB.era_of(w.setting_id)
	ink = DYES[nation][era]
	plaza = b.def.effect == "festival"
	position = Iso.top(b.x+b.def.size,b.y+b.def.size) - Vector2(0,4)


func _box(x: int, y: int, width: int, height: int, color: Color) -> void:
	draw_rect(Rect2(x,y,width,height),color)


func _pole(x: int, y: int, h: int) -> void:
	_box(x-3,y-1,8,2,SHADE)
	_box(x-1,y-h,3,h,INK)
	_box(x,y-h,1,h-1,BAMBOO)
	_box(x-1,y-h,3,2,LIGHT)


func _lantern(x: int, y: int, i: int) -> void:
	var swing := roundi(sin(frame*0.47+i)*1.2)
	_box(x,y,1,4,INK)
	x += swing
	y += 4
	var dye := (RED if i%2 else ink) if not festival else [RED,JADE,LIGHT,BLUE][i%4] as Color
	var r := 4 if nation == "china" else 3
	var h := 9 if nation == "japan" else 7
	_box(x-2,y-1,5,h+3,INK)
	_box(x-r,y+1,2*r+1,h-1,INK)
	_box(x-r+1,y+1,2*r,h-2,dye.darkened(0.3))
	_box(x-r+1,y,2*r-2,h-1,dye)
	_box(x-r+2,y+1,2,h-3,SILK if festival else LIGHT)
	if nation == "korea":
		_box(x-2,y+4,5,3,BLUE if i%2 else RED)
	elif nation == "japan":
		_box(x-2,y+3,5,1,INK)
		_box(x-2,y+6,5,1,INK)
	else:
		_box(x-2,y+h,5,1,LIGHT)
	_box(x,y+h+2,1,2+era%2,RED)


func _banner(x: int, y: int) -> void:
	var h := 25+era*2
	_pole(x,y,h+3)
	y -= h
	if nation == "korea":
		# Forked streamers. Each tail has its own phase of the breeze.
		for j in 7:
			var dy := roundi(sin(frame*0.6-j*0.65)*1.4)
			_box(x+1+j*2,y+dy,2,8-j/2,ink)
			_box(x+1+j*2,y+dy,2,1,LIGHT)
			_box(x+1+j*2,y+dy+5,2,2,SILK if j<3 else RED)
		_box(x+5,y+3,3,3,SILK)
	else:
		var h2 := 11+era*2
		_box(x-2,y,15,2,INK)
		_box(x+1,y+1,10,h2+1,INK)
		_box(x+2,y+1,8,h2,ink)
		if nation == "japan":
			_box(x+2,y+2,8,1,SILK)
			_box(x+2,y+h2-1,8,1,SILK)
			_box(x+5,y+4,2,4,SILK)
			_box(x+4,y+5,4,2,SILK)
		else:
			_box(x+3,y+2,6,h2-2,LIGHT)
			_box(x+4,y+3,4,h2-4,ink)
			for k in 3:
				_box(x+2+3*k,y+h2+2,1,2+k%2,LIGHT)


func _cargo(x: int, y: int) -> void:
	_box(x-7,y-1,15,3,SHADE)
	_box(x-6,y-8,12,8,INK)
	_box(x-5,y-7,10,6,WOOD)
	_box(x-5,y-7,10,2,BAMBOO)
	for i in [-3,3]:
		_box(x+i,y-7,1,6,LIGHT)
	_box(x-3,y-11,8,3,BLUE)
	_box(x-2,y-11,6,1,SILK)


func _goods(x: int, y: int) -> void:
	match spec:
		"pottery", "inn":
			for i in 3:
				var c := JADE if spec == "pottery" else WOOD
				var px := x+i*6-6
				var h := 5+2*(i%2)
				_box(px-3,y-h+1,6,h-1,INK)
				_box(px-2,y-h,4,h-1,c)
				_box(px-1,y-h-2,2,2,c)
				_box(px-2,y-h-2,4,1,SILK)
				_box(px-2,y-h+1,1,2,LIGHT)
		"office", "school":
			for i in 3:
				_box(x-7+i*2,y-i*3-3,11,3,BLUE if i%2 else WOOD)
				_box(x-6+i*2,y-i*3-2,8,1,SILK)
			_box(x+7,y-6,4,6,INK)
			_box(x+8,y-10,1,5,BAMBOO)
			_box(x+10,y-9,1,4,BAMBOO)
		"craft", "merchant", "bazaar":
			for i in 4:
				var c: Color = [RED,JADE,BLUE,LIGHT][i]
				_box(x-9+5*i,y-6-(i%2)*2,5,8,c.darkened(0.3))
				_box(x-9+5*i,y-6-(i%2)*2,4,5,c)
				_box(x-9+5*i,y-5-(i%2)*2,4,1,SILK)
		"ship", "port":
			_cargo(x-4,y)
			_box(x+4,y-5,8,5,WOOD)
			_box(x+4,y-5,8,1,SILK)
			_box(x+6,y-7,5,2,BLUE)
		_:
			for i in 3:
				var px := x+i*7-7
				_box(px-3,y-4,6,4,WOOD)
				_box(px-3,y-4,6,1,BAMBOO)
				_box(px-2,y-6,5,2,[RED,SILK,JADE][i])
				_box(px-1,y-7,2,2,LIGHT)


func _awning(x: int, y: int) -> void:
	# The canopy follows the 2:1 slope of the near-left street.
	_pole(x-11,y+5,18)
	_pole(x+11,y-6,18)
	for i in 12:
		var px := x-12+i*2
		var py := y-i-12
		var rise := [1,3,2,4][era] as int
		var c := ink if i%4 < 3 else SILK
		_box(px,py-rise,2,6+rise,INK)
		_box(px,py-rise,2,4+rise,c)
		_box(px,py-rise,2,1,c.lightened(0.33))
		_box(px,py+3,2,2+(i%2),c.darkened(0.35))
		if nation == "japan" and i%3 != 2:
			_box(px,py+5,2,4,ink)
			_box(px,py+6,2,1,SILK)
		elif nation == "china" and i%4 == 0:
			_box(px,py+5,1,3,LIGHT)
		elif nation == "korea" and i%3 == 0:
			_box(px,py+4,2,2,RED if i%2 else BLUE)


func _draw() -> void:
	if curb > 0:
		if curb == 1 or festival:
			_pole(0,0,22+era)
			_box(-1,-21-era,10,2,INK)
			_lantern(6,-20-era,era)
		elif curb == 2:
			_box(-9,-1,19,2,SHADE)
			_box(-10,-4,20,4,INK)
			_box(-9,-3,18,2,WOOD)
			_goods(0,-4)
		else:
			_banner(-4,0)
		return
	if dormant:
		if not plaza:
			_pole(-32,-14,15)
			_box(-31,-27,5,10,Color("7d705f"))
			_box(-31,-23,5,2,WOOD)
		return
	if not plaza:
		_box(-13,-1,24,3,SHADE)
		_box(-12,-6,23,6,INK)
		_box(-11,-5,21,4,WOOD)
		_box(-11,-5,21,1,BAMBOO)
		_goods(0,-6)
		if stage >= 2:
			_banner(-36,-15)
		if stage >= 3:
			_awning(-17,-5)
		if stage >= 4:
			_pole(35,-15,28)
			_box(25,-41,13,2,INK)
			_lantern(28,-40,3)
		if stage >= 5:
			_awning(19,-7)
		if arrival:
			_cargo(32,-8)
		if customers>0:
			_goods(-16,-4)
		if customers>1:
			_goods(17,-5)
	if festival or stage == 5:
		var span := 39 if not plaza else 48
		_pole(-span,-17,33)
		_pole(span,-17,33)
		var n := 7 if festival else 5
		var prev := Vector2(-span,-48)
		for i in range(1,n+2):
			var f := float(i)/(n+1)
			var p := Vector2(roundi(lerpf(-span,span,f)), -48+roundi(8*sin(f*PI)))
			draw_line(prev,p,INK,1.0)
			if i <= n:
				_lantern(int(p.x),int(p.y),i)
			prev = p
	if festival:
		for i in 13:
			var t := (frame+i*7)%27
			_box(-36+(i*17)%74+roundi(3*sin(i+t*0.4)),t*2-62,2,1+i%2,[RED,SILK,LIGHT][i%3])
