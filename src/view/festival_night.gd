extends Node2D
## A transient, real-time lantern festival. Loading a save never replays a celebration.
signal changed(active: bool)
const DURATION := 16.0
const DUSK := 1.8
const DAWN := 2.4
const HONEY := Color("ffac41")
const PEACH := Color("ff6539")
const PAPER := Color("fff0ad")
const SKY := Color("93d6e5")
var active := false
var elapsed := 0.0
var amount := 0.0
var _w: World
var _seen := 0
var _frame := -1
var _halo: Texture2D
var _bounds := Rect2()
var _nation := ""
var _lights: Array[Building] = []


func bind(w: World) -> void:
	_w = w
	_seen = w.festivals
	_nation = SettingDB.nation_of(w.setting_id)
	_bounds = Iso.map_rect(w.w,w.h).grow(640)
	visible = false
	w.notice.connect(_notice)
	w.building_added.connect(_register)
	w.building_removed.connect(_remove)
	for b: Building in w.buildings.values():
		_register(b)


func _register(b: Building) -> void:
	if b.def.is_house() or b.def_id in ["dock","office","plaza","market","tavern","shop","temple","fishery"]:
		_lights.append(b)


func _remove(b: Building) -> void:
	_lights.erase(b)


func _notice(kind: String, key: String, _args: Array, _tile: Vector2i) -> void:
	if kind != "good" or key != "notice.festival" or _w.festivals <= _seen:
		return
	_seen = _w.festivals
	if _halo == null:
		# A single soft falloff behind the crisp hand-drawn pixels of each lamp.
		var gradient := Gradient.new()
		gradient.offsets = PackedFloat32Array([0.0,0.18,0.55,1.0])
		gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,0.65),Color(1,1,1,0.17),Color.TRANSPARENT])
		var tex := GradientTexture2D.new()
		tex.gradient = gradient
		tex.width = 48
		tex.height = 48
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5,0.5)
		tex.fill_to = Vector2(1,0.5)
		_halo = tex
	elapsed = 0.0
	_frame = -1
	active = true
	changed.emit(true)


func skip() -> void:
	if not active:
		return
	active = false
	visible = false
	amount = 0.0
	changed.emit(false)


func advance(delta: float, inspecting: bool) -> void:
	if not active:
		return
	elapsed += delta
	if elapsed >= DURATION:
		skip()
		return
	amount = 0.0 if inspecting else smoothstep(0.0,DUSK,elapsed)*smoothstep(0.0,DAWN,DURATION-elapsed)
	visible = amount>0
	self_modulate.a = amount
	var index := floori(elapsed*10.0)
	if visible and index != _frame:
		_frame = index
		queue_redraw()


func _glow(p: Vector2, radius: int, color: Color, strength: float) -> void:
	var extent := Vector2.ONE*radius
	draw_texture_rect(_halo,Rect2(p-extent,extent*2),false,Color(color,strength))


func _bar(p: Vector2, x: int, y: int, width: int, height: int, color: Color) -> void:
	draw_rect(Rect2(p+Vector2(x,y),Vector2(width,height)),color)


func _lamp(p: Vector2, seed_id: int, small: bool = false) -> void:
	var flicker := 0.93+0.07*sin(_frame*0.48+seed_id)
	var color := PEACH if seed_id%3==0 else HONEY
	_glow(p,14 if small else 24,color,0.78*flicker)
	if small:
		_bar(p,-1,-2,3,4,color)
		_bar(p,0,-1,1,2,PAPER)
		return
	var r := 3 if _nation=="china" else 2
	var h := 4 if _nation=="japan" else 3
	_bar(p,-2,-h-2,5,2,Color("5e3930"))
	_bar(p,-r,-h+1,2*r+1,h*2-1,color)
	_bar(p,-r+1,-h,2*r-1,h*2+1,color)
	_bar(p,-1,-h+1,2,h*2-2,PAPER)
	_bar(p,-2,h,5,1,Color("9c4a28"))
	_bar(p,0,h+1,1,2,HONEY)
	if _nation=="korea":
		_bar(p,-2,1,5,2,Color("e35533") if seed_id%2 else Color("5facc9"))


func _window(p: Vector2, id: int, large: bool) -> void:
	var color := HONEY if id%3 else Color("ff8658")
	_glow(p,19 if large else 12,color,0.46)
	# Shutters sit on the sloping eave, with a dark mullion between panes.
	for i in (3 if large else 2):
		_bar(p,i*3-3,-2+i,2,4,color)
		_bar(p,i*3-3,-1+i,2,2,PAPER)


func _reflect(p: Vector2, seed_id: int, color: Color, length: int = 10) -> void:
	for i in length:
		var x := roundi(3.0*sin(i*3+seed_id+_frame*0.52))
		var width := 2+(seed_id+i*5+_frame/3)%6
		var q := p+Vector2(x,i*2)
		var tile := Iso.to_tile(q)
		if _w.inb(tile.x,tile.y) and Terrain.is_water(_w.terrain_at(tile.x,tile.y)) and _w.road_at(tile.x,tile.y)==0 and _w.building_at(tile.x,tile.y)==null:
			_bar(q,-width/2,0,width,1,Color(color,(1.0-float(i)/length)*(0.76 if i%3 else 0.38)))


func _pier(p: Vector2, b: Building) -> void:
	for side in [-1,1]:
		var post := p+Vector2(side*28,10)
		_bar(post,-1,-16,2,17,Color("714533"))
		_bar(post,-1,-16,1,14,HONEY)
		_lamp(post-Vector2(0,16),b.id+side+1)
		_reflect(post+Vector2(0,3),b.id+side,HONEY,16)


func _draw() -> void:
	if not active or not visible:
		return
	draw_rect(_bounds,Color(0.025,0.082,0.205,0.62))
	var screen := (get_canvas_transform().affine_inverse()*get_viewport_rect()).grow(110)
	var street = get_parent().street
	for b in _lights:
		var p := Iso.ground(b.centre().x,b.centre().y)
		if not screen.has_point(p) or b.paused or b.closed:
			continue
		var n := b.size()
		if b.def.is_house():
			if b.pop>0 and b.tier>0 and b.id%5!=0:
				_window(p+Vector2(-6*n,1 if n==1 else 5),b.id,n>1)
		elif b.def_id in ["dock","fishery"]:
			_pier(p,b)
		elif b.def_id in ["plaza","market"]:
			if not street._fronts.has(b.id):
				continue
			var stall = street._fronts[b.id].stall
			if not stall.visible or stall.dormant:
				continue
			var span := 48 if b.def_id=="plaza" else 39
			for i in range(1,8):
				var f := float(i)/8.0
				var q: Vector2 = stall.position + Vector2(roundi(lerpf(-span,span,f)),-41+roundi(8*sin(f*PI)))
				_lamp(q,i+b.id)
			_glow(p+Vector2(0,9),45,HONEY,0.27)
		else:
			_window(p+Vector2(-9*n,1),b.id,true)
			_window(p+Vector2(8*n,1),b.id+1,true)
	for curb in street._curbs:
		if curb.visible and screen.has_point(curb.position):
			_lamp(curb.position+Vector2(6,-12-curb.era),curb.era)
	for lane in get_parent().harbor.lanes:
		var pos: Vector2 = lane.sprite.position
		if not screen.has_point(pos):
			continue
		_lamp(pos-Vector2(0,10 if lane.id>0 else 5),int(lane.pier),true)
		_reflect(pos+Vector2(0,5),int(lane.pier),HONEY)
	# A few floating wish lamps drift on open water by each working waterfront.
	for lane in get_parent().harbor.lanes:
		var origin: Vector2 = lane.from
		if not screen.grow(180).has_point(origin):
			continue
		for i in 7:
			var p := origin+Vector2(-114+i*37+floori(elapsed*1.6),47+(i*31)%59+roundi(1.5*sin(elapsed+i)))
			var tile := Iso.to_tile(p)
			if not _w.inb(tile.x,tile.y) or not Terrain.is_water(_w.terrain_at(tile.x,tile.y)) or _w.road_at(tile.x,tile.y)!=0 or _w.building_at(tile.x,tile.y)!=null:
				continue
			_bar(p,-4,0,8,2,Color("ac5339"))
			_lamp(p-Vector2(0,2),i,true)
			_reflect(p+Vector2(0,3),i,HONEY if i%2 else SKY,7)
