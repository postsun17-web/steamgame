extends RefCounted
## Local skiffs shuttle between a pier and open water. Each dock can show one vessel of each
## class at home when there is enough clear water. No simulation or RNG writes.
var dirty := true
var lanes: Array[Dictionary] = []
var _merchants := -1
var _warships := -1


## A skiff leaves a broken trail of foam. Moored ships have only a few
## glints on either side of their hull. Keep the pixels on open water.
class Wake extends Node2D:
	var sea: World
	var frame := -1
	var axis := Vector2.ZERO
	var speed := 0.0

	func update_water(w: World, t: float, direction: Vector2, stroke: float) -> void:
		var now := floori(t*0.75)
		if now == frame:
			return
		frame = now
		sea = w
		axis = direction
		speed = stroke
		queue_redraw()

	func _draw() -> void:
		var moored := axis == Vector2.ZERO
		var at := (get_parent() as Sprite2D).position
		var motion := absf(speed)
		if not moored and motion < 0.08:
			return
		for side in [-1,1]:
			for i in (3 if moored else 6):
				var k := (i*4+frame%4)
				var q := Vector2(side*(15+k),5-k/3)
				if not moored:
					var trail := axis*signf(-speed)
					q = trail*(7+k)+trail.orthogonal()*side*(5+k*0.46)
					q.y *= 0.5
				q = q.round()
				var tile := Iso.to_tile(at+q)
				if not sea.inb(tile.x,tile.y) or not Terrain.is_water(sea.terrain_at(tile.x,tile.y)):
					continue
				if sea.road_at(tile.x,tile.y)!=0 or sea.building_at(tile.x,tile.y)!=null:
					continue
				var strength := 0.4 if moored else motion*(0.84-k*0.028)
				draw_rect(Rect2(q,Vector2(2+(i+frame)%4,1)),Color(0.78,1,0.94,strength))


func day(w: World) -> void:
	var n := 0
	var navy := 0
	for s in w.ships:
		if s.kind == "merchant" and s.state == "home":
			n += 1
		elif s.kind == "war" and s.state == "home":
			navy += 1
	if n != _merchants or navy != _warships:
		_warships = navy
		_merchants = n
		dirty = true


## Match the actual sprite offset, including the one-pixel bob at either end.
func _bounds(key: String, p: Vector2i) -> Rect2:
	var texture := Assets.sprite(key)
	var size := texture.get_size() if texture != null else Vector2(40,40)
	return Rect2(Iso.top(p.x,p.y) - Assets.anchor(key), size).grow(2)


func _lane(w: World, b: Building, used: Dictionary, kind: String, occupied: Array[Rect2]) -> Array[Vector2i]:
	var best: Array[Vector2i] = []
	var least := INF
	var clearance := 0
	var n := b.def.size
	for d in AtlasLayout.DIRS:
		var key := kind + ("_0" if d.x != 0 else "_1")
		for i in n:
			var start := Vector2i(b.x + i,b.y + (n if d.y>0 else -1))
			if d.x != 0:
				start = Vector2i(b.x + (n if d.x>0 else -1),b.y + i)
			var line: Array[Vector2i] = []
			for step in 6:
				var p := start + d * step
				if not w.inb(p.x,p.y) or not Terrain.is_water(w.terrain_at(p.x,p.y)):
					break
				if used.has(p) or w.road_at(p.x,p.y) != 0 or w.building_at(p.x,p.y) != null:
					break
				line.append(p)
			if kind == "boat":
				# Keep the skiff's entire journey clear of the berthed silhouettes.
				var clear := 0
				for p in line:
					var area := _bounds(key,p)
					if occupied.any(func(r: Rect2) -> bool: return r.intersects(area)):
						break
					clear += 1
				if clear > best.size():
					best = line.slice(0,clear)
				continue
			# Leave one free water tile at either end. Try a deeper berth if
			# adjacent parallel lanes put the upper works over another ship.
			for k in range(1,line.size()-1):
				var box := _bounds(key,line[k])
				var overlap := 0.0
				for r in occupied:
					overlap += r.intersection(box).get_area()
				var nearer := k+2 < best.size() or (k+2 == best.size() and line.size() > clearance)
				if overlap < least or (overlap == least and nearer):
					least = overlap
					clearance = line.size()
					best = line.slice(0,k+2)
				if overlap == 0.0:
					break
	return best


func rebuild(w: World, layer: Node2D) -> void:
	for lane in lanes:
		lane.sprite.queue_free()
	lanes.clear()
	day(w)
	dirty = false
	var remaining := {"warship":[], "ship":[]}
	for ship in w.ships:
		if ship.state == "home":
			remaining["warship" if ship.kind == "war" else "ship"].append(ship.id)
	var used := {}
	var occupied: Array[Rect2] = []
	var skiffs: Array[Building] = []
	for b: Building in w.buildings.values():
		if b.def_id not in ["dock","fishery"] or b.paused or b.closed:
			continue
		var berthed := false
		if b.def_id == "dock":
			for kind in ["warship","ship"]:
				if remaining[kind].is_empty():
					continue
				var berth := _lane(w,b,used,kind,occupied)
				if berth.size() < 3:
					break
				_add_vessel(layer,b,berth,used,kind,remaining[kind].pop_front())
				var key: String = kind + ("_0" if berth[0].x != berth[1].x else "_1")
				occupied.append(_bounds(key,berth[-2]))
				berthed = true
		if not berthed:
			skiffs.append(b)
	for b in skiffs:
		var path := _lane(w,b,used,"boat",occupied)
		if path.size() >= 2:
			_add_vessel(layer,b,path,used,"boat")


func ship_at(point: Vector2) -> int:
	for lane in lanes:
		var sp: Sprite2D = lane.sprite
		if lane.id > 0 and sp.is_pixel_opaque(point-sp.position):
			return lane.id
	return -1


func _add_vessel(layer: Node2D, b: Building, path: Array[Vector2i], used: Dictionary, kind: String, id: int = -1) -> void:
	for p in path:
		used[p] = true
	var axis := 0 if path[1].x != path[0].x else 1
	var key := kind+"_"+str(axis)
	var sp := Sprite2D.new()
	sp.name = "Pier%d_%s" % [b.id,kind]
	sp.texture = Assets.sprite(key)
	sp.centered = false
	sp.offset = -Assets.anchor(key) - Vector2(0,Iso.HH)
	layer.add_child(sp)
	var wake := Wake.new()
	wake.name = "Wake"
	wake.show_behind_parent = true
	sp.add_child(wake)
	var first := path[0] if kind == "boat" else path[-2]
	var last: Vector2i = path.back() if kind == "boat" else first
	lanes.append({"id":id,"sprite":sp,"wake":wake,"pier":b.id,"merchant":kind == "ship","warship":kind == "warship",
		"from":Iso.centre(first.x,first.y),"to":Iso.centre(last.x,last.y),"phase":float(b.id)*2.4})


func animate(w: World, layer: Node2D, alpha: float, cast: Color) -> void:
	if dirty:
		rebuild(w,layer)
	var t := float(w.tick)+alpha
	for lane in lanes:
		var sp: Sprite2D = lane.sprite
		var a: Vector2 = lane.from
		var z: Vector2 = lane.to
		var phase: float = lane.phase
		var progress := 0.5 - 0.5*cos(t*0.024+phase)
		sp.position = (a.lerp(z,progress)+Vector2(0,sin(t*0.32+phase)*0.75)).round()
		sp.self_modulate = cast
		lane.wake.update_water(w,t+phase,((z-a)*Vector2(1,2)).normalized(),sin(t*0.024+phase))
