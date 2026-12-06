extends Control
## A street-level plate drawn directly from the selected city's game atlases.
## The title village keeps its own tileset while the player browses other eras.
var style_id := ""
var chapter := 0
var nation := ""
var era := 0
var _objects: Texture2D
var _roads: Texture2D
var _people: Texture2D
var _meta := {}
var _pieces: Array = []
var _clock := 0.0
var _frame := 0

func _init() -> void:
	name = "CampaignCity"
	clip_contents = true
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_NEAREST
	custom_minimum_size = Vector2(620,202)
	size_flags_horizontal = SIZE_EXPAND_FILL

func show_place(st: Dictionary,number: int) -> void:
	if style_id != st.style:
		style_id = st.style
		nation = st.nation
		era = st.era
		_objects = Assets._tex("objects_%s.png"%style_id)
		_roads = Assets._tex("roads_%s.png"%style_id)
		_people = Assets._tex("walkers_%s.png"%style_id)
		_meta = Assets._json("objects_%s.json"%style_id).get("sprites",{})
	chapter = number
	_clock = 0.0
	_frame = 0
	_compose()
	queue_redraw()

func _process(delta: float) -> void:
	_clock += delta
	var next := int(_clock*6.0)
	if next!=_frame and is_visible_in_tree():
		_frame = next
		queue_redraw()

func _water(x: int,y: int) -> bool:
	match nation:
		"korea": return y>=6
		"china": return x==6 or x==7
	return false

func _street(x: int,y: int) -> bool:
	match nation:
		"korea": return y==5 or x==4
		"china": return y==4 or x==5 or x==8
	return x==3 or y==4 or y==8

func _top(x: int,y: int) -> Vector2:
	return Vector2(floorf(size.x/2.0)+(x-y)*32,(x+y)*16-20)

## Place a local industry or public building from the selected chapter on a
## two-tile plot. Some objectives are city-wide and use the regional fallback.
func _feature(fallback: String) -> String:
	var mission := CampaignDB.get_mission("%s_%d"%[style_id,chapter])
	for g: Array in mission.goals:
		var key := ""
		match g[0]:
			"build": key = BuildingDB.get_def(g[1]).sprite+"_0"
			"stock": key = {"pottery":"pottery_0","cloth":"weaver_0","paper":"papermill_0","rice":"granary_0","wood":"warehouse_0"}.get(g[1],"")
			"festival": key = "theatre_0"
		if _meta.get(key,{}).get("n",0)==2:
			return key
	return fallback

func _compose() -> void:
	_pieces.clear()
	var v := (chapter+era)%2
	var back := ["tree_2","pine_2","tree_1","bamboo_0"][era] as String
	# The front row always includes full-size homes. The skyline follows local
	# land use, and the chapter changes trades, home tiers and pedestrian dress.
	var plan: Array
	match nation:
		"korea":
			plan = [
				["pine_0",-2,3],["tree_1",-1,4],["tree_3",0,3],
				[["temple_0","office_0","office_0","temple_0"][era],0,0],
				["pagoda_0",3,0],["pine_1",3,1],["house3_0",3,2],
				["house2_0",1,3],["house2_1",1,4],["house1_1",0,4],
				["house%d_%d"%[4+era%3,v],2,3],["dock_0",2,6],
				["ship_1",1,8],["boat_0",0,9],["boat_1",3,9],["ship_0",5,7],
				["house3_1",5,-2],[back,6,-2],["house3_0",7,-2],["house2_2",8,-2],
				["house%d_0"%[5+v],5,-1],["house2_2",7,-1],["garden_1",7,0],["pine_2",8,0],
				[_feature(["market_0","warehouse_0","library_0","tradepost_0","theatre_0"][chapter-1]),5,1],
				["house3_1",7,1],["house2_1",8,1],["house2_0",9,1],["tree_0",10,1],
				["house3_0",5,3],["house3_1",5,4],["house%d_1"%[mini(6,3+chapter)],6,3],
				["tree_0",8,2],["house3_0",9,2],["house1_0",10,2],
				["shop_0",8,3],["house2_1",8,4],["pine_2",9,4],["house2_2",9,3],["house3_0",10,3]]
		"china":
			plan = [
				["pine_1",-4,6],["tree_1",-3,6],["house3_1",-2,6],["garden_1",-2,5],
				["house5_0",-1,5],["house3_1",-2,7],["house2_1",-1,7],["house3_0",0,7],
				["tree_1",0,8],["house6_1",1,8],["pine_0",0,9],["market_0",3,8],
				["tree_2",-1,3],["house3_0",0,3],["office_0",1,1],["pagoda_0",4,2],
				["garden_1",4,3],["tree_1",4,1],["tree_2",4,0],["house4_1",2,-1],
				[_feature(["library_0","market_0","school_0","tradepost_0"][era]),1,5],
				["house%d_%d"%[3+chapter,era%2],3,5],["shop_0",3,7],["house3_1",4,7],
				["boat_0",6,2],["boat_1",7,0],["boat_1",7,6],["bridge_0",6,4],["bridge_0",7,4],
				["house5_1",9,-1],["tree_0",9,1],["house3_0",10,1],["house6_0",9,2],
				["shop_0",11,2],["tree_2",11,3],["house4_0",9,5],[back,1,7]]
		_:
			plan = [
				["tree_1",-4,6],["bamboo_1",-3,6],["bamboo_0",-2,5],["house3_1",-2,6],
				["garden_1",-2,7],["house2_1",-1,7],["tree_3",0,7],
				["house%d_%d"%[5+v,era%2],-1,5],["house3_0",-1,9],
				["house4_0",0,9],["tree_0",2,9],["pine_2",1,7],["shop_0",2,7],
				[["weaver_0","market_0","pottery_0","tradepost_0"][era],1,5],
				["house3_0",0,3],["bamboo_1",0,2],["house5_1",1,2],["house2_2",2,1],
				["shop_0",4,-1],["tree_2",5,-1],["house4_1",6,-2],["pine_1",8,-1],
				["house6_0",4,0],["house3_0",6,0],["house3_1",7,0],["house2_0",8,0],
				["shop_0",4,2],["shop_0",4,3],["house3_1",5,3],["house3_0",5,2],
				["house2_2",6,1],["bamboo_0",6,2],["garden_0",6,3],["temple_0",7,1],
				["pine_2",10,2],["bamboo_1",10,3],["tree_0",11,3],
				[_feature(["market_0","pottery_0","weaver_0"][chapter-1]),4,5],
				["house3_1",4,7],["tavern_0",6,5],["shop_0",6,7],["house2_1",8,5],["house3_1",9,5]]
	for entry: Array in plan:
		var key: String = entry[0]
		var depth := int(_meta.get(key,{}).get("n",1))
		_pieces.append([entry[1]+entry[2]+depth,entry[1],entry[2],key])
	var lane := 5 if nation=="korea" else 4
	var cross := 4 if nation=="korea" else (5 if nation=="china" else 3)
	for i in range(-2,11,2):
		if not _water(i,lane) and (nation!="korea" or i>=0):
			_pieces.append([i+lane+1,i,lane,"",[Roles.PORTER,Roles.WOMAN,Roles.VENDOR,Roles.CITIZEN][posmod(i/2+chapter+era,4)],0])
	for j in range(0,9,2):
		if j!=lane and not _water(cross,j):
			_pieces.append([cross+j+1,cross,j,"",Roles.FISHER if nation=="korea" else Roles.CITIZEN,1])
	_pieces.sort_custom(func(a: Array,b: Array) -> bool: return a[0]<b[0])

func _draw() -> void:
	if _objects==null:
		return
	for row in range(-2,15):
		for x in range(-6,14):
			var y := row-x
			var p := _top(x,y)-Vector2(32,0)
			if p.x < -64 or p.x>size.x:
				continue
			var dest := Rect2(p,Vector2(64,32))
			var sea := _water(x,y)
			var path := _street(x,y)
			var mask := 0
			if sea or path:
				for i in 4:
					var q := Vector2i(x,y)+AtlasLayout.DIRS[i]
					if (sea and not _water(q.x,q.y)) or (not sea and _street(q.x,q.y)):
						mask |= 1<<i
			var cell := AtlasLayout.grass_variant_cell(1,posmod(x*13+y*5,6))
			if sea:
				cell = AtlasLayout.water_cell(2 if nation=="china" else 0,mask)
				cell.x += (_frame/3)%4
			draw_texture_rect_region(Assets.terrain_tex,dest,Rect2(cell.x*64,cell.y*32,64,32))
			if path and not sea:
				draw_texture_rect_region(_roads,dest,Rect2(mask*64,32,64,32))
	for item: Array in _pieces:
		var p := _top(item[1],item[2])
		var key: String = item[3]
		if key=="":
			var t := posmod(_frame+int(item[0])*7+int(item[1])*5,48)
			var offset := mini(t,48-t)-12
			var dir: int = item[5]+(2 if t>=24 else 0)
			var role := AtlasLayout.outfit_row(item[4],chapter+int(item[0])+int(item[5]))
			var foot := p+Vector2(offset if item[5]==0 else -offset,16+floori(offset*0.5))
			draw_texture_rect_region(_people,Rect2(foot-Vector2(10,23),Vector2(20,26)),Assets.walker_region(role,dir,t%4))
		elif not _meta.has(key):
			# Bamboo and mountain cells are shared rather than repeated in regional atlases.
			var i := AtlasLayout.NATURE_NAMES.find(key)
			if i>=0:
				var cell := AtlasLayout.nature_cell(i)*AtlasLayout.NATURE_CELL
				var side := Vector2.ONE*AtlasLayout.NATURE_CELL
				draw_texture_rect_region(Assets.nature_tex,Rect2(p-Vector2(AtlasLayout.NATURE_ORIGIN),side),Rect2(Vector2(cell),side))
			else:
				push_error("Missing campaign art: "+style_id+"/"+key)
		else:
			var a: Dictionary = _meta[key]
			if key.begins_with("boat") or key.begins_with("ship"):
				p.y += roundf(sin(_frame*0.4+item[0]))
			draw_texture_rect_region(_objects,Rect2(p-Vector2(a.ax,a.ay),Vector2(a.w,a.h)),Rect2(a.x,a.y,a.w,a.h))
