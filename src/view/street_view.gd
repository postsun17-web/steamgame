extends Node2D
## Decorative vignettes. Only the derived district cache can be refreshed here.
## Never create simulated walkers, consume resources or advance the world's RNG.
const Stall := preload("res://src/view/street_stall.gd")
const GOLD := Color("ffdb74")
const JADE := Color("8ee9c6")
const SEA := Color("8dd8fc")
const SHADOW := Color("312923bb")
const MAX_TRAVELLERS := 64
var _fronts := {}
var _operating := {} # market / dock id -> last observed working state
var _tiers := {}
var _rises := {}
var _travellers: Array[Dictionary] = []
var _curbs: Array[Stall] = []
var _clock := 0.0
var _frame := -1
var _next_refresh := true
var _festive := false
var _show_time := 0.0
var _roads := -1
var _day := -1
var _focus_id := 0
var _focus_stamp := 0
var _rings: Array[Dictionary] = []
var _links := {}


func reset(w: World) -> void:
	for entry in _fronts.values():
		entry.stall.queue_free()
	_fronts.clear()
	_operating.clear()
	_tiers.clear()
	_rises.clear()
	_clear_travellers()
	_festive = false
	_next_refresh = true
	_focus_id = -1
	focus(w,null)


func invalidate() -> void:
	_next_refresh = true


func celebrate(active: bool, seconds: float) -> void:
	if _festive != active:
		_festive = active
		invalidate()
	_show_time = seconds


static func trade_activity(b: Building) -> float:
	var sales := maxf(float(b.ledger.get("today_sales",0.0)),float(b.ledger.get("sales",0.0)))
	return clampf(sales / 120.0,0.0,1.0)


## The existing ambience mixer cross-fades these local targets. Sample the shoreline
## around the listener, not the fraction of water on the whole map.
func ambience(w: World, camera: Vector2, zoom: float, festival: bool) -> Dictionary:
	var ear := Iso.to_ground(camera)
	var depth := clampf(zoom/2.0,0.25,1.0)
	var crowd := 0.0
	var harbor := 0.0
	for id in _operating:
		var b: Building = w.buildings.get(id)
		if b == null or not _working(b):
			continue
		var distance := ear.distance_to(b.centre())
		var gain := 1.0-smoothstep(1.0,13.0,distance)
		if b.def_id=="dock":
			harbor = maxf(harbor,gain*0.24)
			continue
		var d: Dictionary = w.districts.get(str(id),{})
		if not d.get("active",false) or int(d.get("bad",0))>=2:
			continue
		var trade := 0.12+0.045*int(d.get("stage",1))+0.28*trade_activity(b)
		crowd = maxf(crowd,gain*(trade+0.25 if festival else trade))
	if festival:
		for entry in _fronts.values():
			var p: Building = entry.building
			if p.def.effect=="festival" and p.has_road and not p.paused and not p.closed:
				crowd = maxf(crowd,0.56*(1.0-smoothstep(1.0,14.0,ear.distance_to(p.centre()))))
	var wet := 0.0
	for y in range(-6,7,2):
		for x in range(-6,7,2):
			var tile := Vector2i(ear.floor())+Vector2i(x,y)
			if w.inb(tile.x,tile.y) and Terrain.is_water(w.terrain_at(tile.x,tile.y)):
				wet += 1.0/(1.0+0.08*(x*x+y*y))
	return {"market":minf(0.85,crowd*depth),"sea":minf(0.72,wet*0.026+harbor)*lerpf(0.52,1.0,depth)}


func on_notice(_kind: String, key: String, _args: Array, _tile: Vector2i) -> void:
	if key.begins_with("district."):
		invalidate()


func register(b: Building, layer: Node2D) -> void:
	if b.def_id in ["market","dock"]:
		_operating[b.id] = _working(b)
	if b.def.is_house():
		_tiers[b.id] = b.tier
	elif b.def_id == "market" or b.def.effect == "festival":
		var stall := Stall.new()
		layer.add_child(stall)
		_fronts[b.id] = {"building":b,"stall":stall,"key":[]}
		_next_refresh = true


func changed(b: Building) -> void:
	if b.def.is_house():
		if b.tier > int(_tiers.get(b.id,b.tier)) and b.tier > 0:
			_rises[b.id] = {"at":Iso.ground(b.centre().x,b.centre().y),"start":_clock,"size":b.size()}
			queue_redraw()
		_tiers[b.id] = b.tier
	elif _fronts.has(b.id):
		_next_refresh = true


func remove(b: Building) -> void:
	_operating.erase(b.id)
	if _fronts.has(b.id):
		_fronts[b.id].stall.queue_free()
		_fronts.erase(b.id)
	_tiers.erase(b.id)
	_rises.erase(b.id)
	_next_refresh = true
	_focus_stamp = -1
	queue_redraw()


func _clear_travellers() -> void:
	for curb in _curbs:
		curb.queue_free()
	_curbs.clear()
	for t in _travellers:
		t.sprite.queue_free()
	_travellers.clear()


func _route(layer: Node2D, role: int, path: Array[Vector2i], seed_id: int, age: int = -1) -> void:
	if path.size() < 2 or _travellers.size() >= MAX_TRAVELLERS:
		return
	var sp := Sprite2D.new()
	sp.texture = Assets.walkers_tex
	sp.region_enabled = true
	sp.centered = false
	sp.offset = Vector2(-10,-23)
	layer.add_child(sp)
	_travellers.append({"sprite":sp,"row":AtlasLayout.outfit_row(role,seed_id),"path":path,
		"seed":seed_id,"cargo":age>=0,"start":_clock-maxi(0,age)})


func _traffic(w: World, layer: Node2D) -> void:
	_clear_travellers()
	var occupied := {}
	for entry in _fronts.values():
		var m: Building = entry.building
		var stall: Stall = entry.stall
		if stall.dormant or stall.plaza:
			continue
		var d: Dictionary = w.districts.get(str(m.id),{})
		var homes: Array = d.get("homes",[])
		if stall.arrival:
			var dock: Building = w.buildings.get(int(d.get("dock",0)))
			if dock != null:
				_route(layer,Roles.PORTER,w.road_path(dock.access,m.access),m.id,_day-int(d.last_arrival))
		# Put decorations on the actual roadside between a house and its access tile,
		# never on a bridge or in the centre of a lane. Shared frontages get just one.
		var limit := stall.stage-1+(2 if stall.festival else 0)
		for id in homes:
			if limit<=0 or _curbs.size()>=96:
				break
			var h: Building = w.buildings.get(int(id))
			if h == null or not h.has_road or occupied.has(h.access) or w.road_at(h.access.x,h.access.y) not in [Terrain.ROAD_DIRT,Terrain.ROAD_PAVED]:
				continue
			var p := Vector2(h.access)+Vector2(0.5,0.5)
			var side := h.centre()-p
			p += Vector2(signf(side.x),0)*0.36 if absf(side.x)>absf(side.y) else Vector2(0,signf(side.y))*0.36
			var curb := Stall.new()
			curb.setup(w,m)
			curb.curb = 1+(limit-1)%3
			curb.spec = stall.spec
			curb.festival = stall.festival
			curb.position = Iso.ground(p.x,p.y).round()
			layer.add_child(curb)
			_curbs.append(curb)
			occupied[h.access] = true
			limit -= 1
		var count := mini(homes.size(),mini(3,stall.stage-1)+stall.customers+(2 if stall.festival else 0))
		var roles := [Roles.WOMAN,Roles.CHILD,Roles.VENDOR,Roles.CITIZEN,Roles.FARMER]
		for i in count:
			var h: Building = w.buildings.get(int(homes[(i+m.id)%homes.size()]))
			if h == null or h.pop <= 0:
				continue
			var role: int = roles[(i+m.id)%roles.size()]
			if stall.festival and i == 0:
				role = Roles.PERFORMER
			elif i == 1:
				role = {"school":Roles.TEACHER,"craft":Roles.WORKER,"office":Roles.OFFICIAL,
					"inn":Roles.FOREIGNER,"ship":Roles.FISHER,"port":Roles.PORTER}.get(stall.spec,role)
			_route(layer,role,w.road_path(h.access,m.access),m.id*13+i)


func _move_travellers(cast: Color) -> void:
	for t in _travellers:
		var path: Array[Vector2i] = t.path
		var sp: Sprite2D = t.sprite
		var n := path.size()-1
		var seed_id: int = t.seed
		var progress := _clock*(1.05+0.16*(seed_id%4))+seed_id*0.73
		if t.cargo:
			progress = (_clock-float(t.start))*maxf(1.6,n/6.0)
			sp.visible = progress < n
			if not sp.visible:
				continue
		var step := pingpong(progress,float(n))
		var k := mini(floori(step),n-1)
		var dir := path[k+1]-path[k]
		var p := Vector2(path[k])+Vector2(dir)*(step-k)+Vector2(0.5,0.5)
		if fmod(progress,2*n) >= n:
			dir = -dir
		var heading := (0 if dir.x>0 else 2) if dir.x else (1 if dir.y>0 else 3)
		sp.position = Iso.ground(p.x,p.y).round()+Vector2((seed_id%3-1)*5,1)
		sp.region_rect = Assets.walker_region(t.row,heading,(int(progress*4)+seed_id)%4)
		sp.self_modulate = cast


func _working(b: Building) -> bool:
	return b.has_road and b.staff > 0 and not b.paused and not b.closed


func _refresh_connections(w: World) -> void:
	# A labor priority edit may redistribute workers without a building_changed
	# signal. Check only markets and docks; run the road search once per edit.
	var dirty := w.district_dirty
	for id in _operating:
		var b: Building = w.buildings.get(id)
		if b == null:
			continue
		var working := _working(b)
		if working != _operating[id]:
			_operating[id] = working
			dirty = true
	if dirty:
		World.District.refresh(w)
		invalidate()


func _sync(w: World, layer: Node2D, day: int) -> void:
	var rebuild := _roads != w.road_version or _next_refresh
	_day = day
	_roads = w.road_version
	_next_refresh = false
	for entry in _fronts.values():
		var b: Building = entry.building
		var stall: Stall = entry.stall
		if entry.key.is_empty():
			stall.setup(w,b)
		var d: Dictionary = w.districts.get(str(b.id),{})
		var delay := day-int(d.get("last_arrival",-100))
		var open := b.has_road and not b.paused and not b.closed
		if not stall.plaza:
			open = _working(b) and bool(d.get("active",false))
		var festive := _festive and open
		var customers := ceili(trade_activity(b)*2.0) if open and not stall.plaza else 0
		var key := [d.get("stage",1), d.get("spec",""), int(d.get("bad",0))>=2 or not open,
			festive, delay>=0 and delay<8, d.get("dock",0), hash(d.get("homes",[])), b.access, d.is_empty(),customers]
		if key == entry.key:
			continue
		entry.key = key
		stall.stage = clampi(int(key[0]),1,5)
		stall.spec = key[1]
		stall.dormant = key[2]
		stall.festival = festive
		stall.arrival = key[4]
		stall.customers = customers
		stall.visible = festive if stall.plaza else not d.is_empty()
		stall.queue_redraw()
		rebuild = true
	if rebuild:
		_traffic(w,layer)
		_focus_stamp = -1
		_frame = -1


func animate(w: World, layer: Node2D, alpha: float, cast: Color, normal: bool) -> void:
	var mode_changed := visible != normal
	if mode_changed:
		visible = normal
	_clock = (w.tick+alpha)/Balance.TICKS_PER_SECOND
	_refresh_connections(w)
	var today := w.months*Balance.DAYS_PER_MONTH+w.day
	if _next_refresh or today != _day or w.road_version != _roads:
		_sync(w,layer,today)
	# Keep the number of draw calls independent of render rate. Pause with the simulation.
	var frame := floori((_show_time if _festive else _clock)*7)
	if _frame != frame or mode_changed:
		_frame = frame
		for curb in _curbs:
			curb.visible = normal
			curb.self_modulate = cast
			if normal and (curb.curb == 1 or curb.festival):
				curb.frame = frame
				curb.queue_redraw()
		for entry in _fronts.values():
			var stall: Stall = entry.stall
			stall.self_modulate = cast if normal else Color.TRANSPARENT
			if normal and stall.visible and not stall.dormant and (stall.stage>=2 or stall.festival):
				stall.frame = frame+entry.building.id
				stall.queue_redraw()
		if not _rises.is_empty():
			for id in _rises.keys():
				if _clock-_rises[id].start>1.6:
					_rises.erase(id)
			queue_redraw()
	_move_travellers(cast if normal else Color.TRANSPARENT)


func has_district(w: World, b: Building) -> bool:
	return b != null and (w.districts.has(str(b.id)) or w.district_owner.has(b.id))


func focus(w: World, b: Building) -> void:
	var id := 0
	if b != null:
		id = b.id if w.districts.has(str(b.id)) else int(w.district_owner.get(b.id,0))
	var market: Building = w.buildings.get(id)
	var d: Dictionary = w.districts.get(str(id),{})
	if market == null or d.is_empty():
		id = 0
	var stamp := hash([d.get("homes",[]),d.get("dock",0),w.road_version]) if id else 0
	if id == _focus_id and stamp == _focus_stamp:
		return
	_focus_stamp = stamp
	_focus_id = id
	_rings.clear()
	_links.clear()
	queue_redraw()
	if not id:
		return
	_outline(market,GOLD)
	if not _working(market) or not d.get("active",false) or int(d.get("bad",0)) >= 2:
		return
	var seen := {}
	for home_id in d.get("homes",[]):
		var h: Building = w.buildings.get(int(home_id))
		if h == null:
			continue
		_outline(h,JADE)
		if not seen.has(h.access):
			_link(w,market,h,JADE)
			seen[h.access] = true
	var dock: Building = w.buildings.get(int(d.get("dock",0)))
	if dock != null:
		_outline(dock,SEA)
		_link(w,market,dock,SEA)


func _link(w: World, a: Building, b: Building, color: Color) -> void:
	for tile in w.road_path(a.access,b.access):
		_links[Iso.centre(tile.x,tile.y)] = color


func _outline(b: Building, color: Color) -> void:
	var r := b.rect()
	var p := r.position
	var q := r.end
	var line := PackedVector2Array([Iso.top(p.x,p.y),Iso.top(q.x,p.y),Iso.top(q.x,q.y),Iso.top(p.x,q.y),Iso.top(p.x,p.y)])
	_rings.append({"points":line,"color":color})


func _draw() -> void:
	for p: Vector2 in _links:
		draw_rect(Rect2(p-Vector2(2,2),Vector2(5,5)),SHADOW)
		draw_rect(Rect2(p-Vector2(1,1),Vector2(3,3)),_links[p])
	for ring in _rings:
		var points: PackedVector2Array = ring.points
		var color: Color = ring.color
		draw_polyline(points,Color(SHADOW,0.42),2)
		draw_polyline(points,Color(color,0.78),1)
		for i in range(1,4):
			draw_rect(Rect2(points[i]-Vector2(1,1),Vector2(2,2)),color)
	for rise in _rises.values():
		var t: float = (_clock-rise.start)/1.6
		var p: Vector2 = rise.at
		for i in 7:
			var f := (t-i*0.04)*1.35
			if f<0 or f>1:
				continue
			var x := roundi((i-3)*6.0*rise["size"]+sin(i+f*3)*3)
			var y := -roundi(12+rise["size"]*11+f*25+sin(i*2)*6)
			var c := Color(GOLD,1.0-f*f)
			var r := 2 if i%2==0 else 1
			draw_rect(Rect2(p+Vector2(x-r,y),Vector2(r*2+1,1)),c)
			draw_rect(Rect2(p+Vector2(x,y-r),Vector2(1,r*2+1)),c)
