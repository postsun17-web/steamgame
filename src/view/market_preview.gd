extends Node2D
## Read-only placement preview. Only the two noise rings and at most 145 reachable
## street cells are visited, independent of the map size and population.
const LIMIT := 8
const WALK := Color("66f2db")
var noise := {}
var steps := {}
var homes := {}
var version := -1
var origin := Vector2i.ZERO


func _init() -> void:
	hide()


func show_at(w: World, o: Vector2i) -> void:
	origin = o
	version = w.road_version
	noise.clear()
	steps.clear()
	homes.clear()
	var market := BuildingDB.get_def("market")
	var n := market.size
	var r := market.des_range
	var queue: Array[Vector2i] = []
	# World.refresh_access picks the first cardinal neighbour in row-major order.
	for y in range(-r,n+r):
		for x in range(-r,n+r):
			var p := o+Vector2i(x,y)
			var dx := maxi(-x,x-n+1)
			var dy := maxi(-y,y-n+1)
			var d := maxi(dx,dy)
			if d<=0 or not w.inb(p.x,p.y):
				continue
			if queue.is_empty() and d==1 and mini(dx,dy)<=0 and w.road_at(p.x,p.y)!=0:
				steps[p] = 0
				queue.append(p)
			if Terrain.is_land(w.terrain_at(p.x,p.y)):
				noise[p] = d
	var i := 0
	while i<queue.size():
		var p := queue[i]
		i += 1
		if steps[p]>=LIMIT:
			continue
		for dir in AtlasLayout.DIRS:
			var next := p+dir
			if not steps.has(next) and w.road_at(next.x,next.y)!=0:
				steps[next] = steps[p]+1
				queue.append(next)
	# Homes have an assigned entrance up to two tiles away. Only the 3–8
	# step band earns the full access bonus, independent of local noise.
	if not queue.is_empty():
		var reach := LIMIT+2
		for y in range(queue[0].y-reach,queue[0].y+reach+1):
			for x in range(queue[0].x-reach,queue[0].x+reach+1):
				var b := w.building_at(x,y)
				if b != null and b.def.is_house() and int(steps.get(b.access,-1))>=3:
					homes[Vector2i(x,y)] = true
	show()
	queue_redraw()


func _diamond(p: Vector2i, fill: Color, line: Color) -> void:
	var c := Iso.centre(p.x,p.y)
	var poly := PackedVector2Array([c+Vector2(0,-16),c+Vector2(32,0),c+Vector2(0,16),c-Vector2(32,0)])
	draw_colored_polygon(poly,fill)
	poly.append(poly[0])
	draw_polyline(poly,line,1.0)


func _draw() -> void:
	for p: Vector2i in noise:
		var hue := Color("ff783c") if noise[p]==1 else Color("ffc25a")
		_diamond(p,Color(hue,0.36 if noise[p]==1 else 0.18),Color(hue,0.62))
	for p: Vector2i in homes:
		if not noise.has(p):
			_diamond(p,Color(WALK,0.22),WALK)
	for p: Vector2i in steps:
		var c := Iso.centre(p.x,p.y)
		for dir in [Vector2i.RIGHT, Vector2i.DOWN]:
			if steps.has(p+dir):
				var end := Iso.centre(p.x+dir.x,p.y+dir.y)
				draw_line(c,end,Color("17413e"),5)
				draw_line(c,end,WALK,2)
		draw_rect(Rect2(c-Vector2(3,3),Vector2(6,6)),Color("17413e"))
		draw_rect(Rect2(c-Vector2(2,2),Vector2(4,4)),Color("fff7ce") if steps[p]==0 else WALK)
