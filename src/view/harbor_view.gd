extends RefCounted
## Local skiffs shuttle between a pier and open water. One moored ship per
## pier represents actual merchants at home. No simulation or RNG writes.
var dirty := true
var lanes: Array[Dictionary] = []
var _merchants := -1


func day(w: World) -> void:
	var n := 0
	for s in w.ships:
		if s.kind == "merchant" and s.state == "home":
			n += 1
	if n != _merchants:
		_merchants = n
		dirty = true


func _lane(w: World, b: Building, used: Dictionary) -> Array[Vector2i]:
	var best: Array[Vector2i] = []
	var n := b.def.size
	for d in AtlasLayout.DIRS:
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
			if line.size() > best.size():
				best = line
	return best


func rebuild(w: World, layer: Node2D) -> void:
	for lane in lanes:
		lane.sprite.queue_free()
	lanes.clear()
	day(w)
	dirty = false
	var remaining := _merchants
	var used := {}
	for b: Building in w.buildings.values():
		if b.def_id not in ["dock","fishery"] or b.paused or b.closed:
			continue
		var path := _lane(w,b,used)
		if path.size() < 2:
			continue
		var merchant := b.def_id == "dock" and remaining > 0 and path.size() >= 3
		if merchant:
			remaining -= 1
			path.resize(3)
		for p in path:
			used[p] = true
		var axis := 0 if path[1].x != path[0].x else 1
		var key := ("ship_" if merchant else "boat_")+str(axis)
		var sp := Sprite2D.new()
		sp.name = "PierVessel%d" % b.id
		sp.texture = Assets.sprite(key)
		sp.centered = false
		sp.offset = -Assets.anchor(key) - Vector2(0,Iso.HH)
		layer.add_child(sp)
		var first := path[1] if merchant else path[0]
		var last := first if merchant else path.back() as Vector2i
		lanes.append({"sprite":sp,"pier":b.id,"merchant":merchant,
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
