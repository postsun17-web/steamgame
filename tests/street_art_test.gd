extends SceneTree


const ROOT := "res://assets/generated/"
const PEOPLE := [Roles.CITIZEN, Roles.WOMAN, Roles.FARMER, Roles.FISHER, Roles.VENDOR, Roles.PORTER, Roles.PHYSICIAN, Roles.TEACHER, Roles.OFFICIAL, Roles.CHILD]
var seen := {}
var failed := 0
var frames := 0
var tiles := 0


func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://.shots")
	for nation in SettingDB.NATIONS:
		var sheet := Image.create(676,4*90,false,Image.FORMAT_RGBA8)
		sheet.fill(Color("839063"))
		for id in SpriteStyle.IDS:
			if not id.begins_with(nation+"_"):
				continue
			var y := 90 * SettingDB.era_of(id)
			var people := _load_image("walkers_"+id)
			var roads := _load_image("roads_"+id)
			if people == null or roads == null:
				continue
			_check(people.get_size()==Vector2i(AtlasLayout.WALKER_W*16,AtlasLayout.WALKER_H*AtlasLayout.walker_rows()),id+" walker size")
			_check(roads.get_size()==Vector2i(1024,64),id+" road size")
			for role in AtlasLayout.walker_rows():
				for dir in AtlasLayout.WALKER_DIRS:
					for frame in AtlasLayout.WALKER_FRAMES:
						var cell := AtlasLayout.walker_cell(role,dir,frame)
						var area := Rect2i(cell.x*20,cell.y*26,20,26)
						var img := people.get_region(area)
						_check(img.get_used_rect().size.y >= 10,id+" empty walker")
						frames += 1
				if role in WalkerGen.CIVILIANS or role >= Roles.COUNT:
					_unique(id,"role"+str(role),people.get_region(Rect2i(0,role*26,320,26)))
				if role in PEOPLE:
					sheet.blend_rect(people,Rect2i(20,role*26,20,26),Vector2i(8+PEOPLE.find(role)*24,y+31))
			for kind in 2:
				_unique(id,"road"+str(kind),roads.get_region(Rect2i(0,kind*32,1024,32)))
				for mask in 16:
					var road := roads.get_region(Rect2i(mask*64,kind*32,64,32))
					_check(road.get_pixel(32,16).a>0.5,id+" road centre")
					for side in 4:
						var p: Vector2i = [Vector2i(46,8),Vector2i(46,23),Vector2i(17,23),Vector2i(17,8)][side]
						_check((road.get_pixelv(p).a>0.5)==bool(mask & (1<<side)),id+" exit "+str([kind,mask,side]))
					tiles += 1
				for i in 3:
					for j in 3:
						var links := (5 if i==1 else 0) | (10 if j==1 else 0)
						if i!=1 and j!=1:
							continue
						sheet.blend_rect(roads,Rect2i(links*64,kind*32,64,32),Vector2i(271+kind*116+(i-j)*32,y+13+(i+j)*16))
			var atlas := _load_image("objects_"+id)
			var names: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ROOT+"objects_"+id+".json")).sprites
			sheet.fill_rect(Rect2i(494,y+1,182,88),Color("437d88"))
			for key in ["boat_0","boat_1","ship_0","ship_1"]:
				var m: Dictionary = names[key]
				var area := Rect2i(m.x,m.y,m.w,m.h)
				_unique(id,key,atlas.get_region(area))
				if key.ends_with("_0"):
					var x := 536 if key=="boat_0" else 623
					sheet.blend_rect(atlas,area,Vector2i(x-m.ax,y+47-m.ay))
		sheet.resize(1352,720,Image.INTERPOLATE_NEAREST)
		sheet.save_png("res://.shots/life_"+nation+".png")
	_check(frames == SpriteStyle.IDS.size()*AtlasLayout.walker_rows()*16,"Incomplete walker sheets")
	_check(tiles == SpriteStyle.IDS.size()*32,"Incomplete road sheets")
	print("Walker frames %d, road tiles %d, failures %d" % [frames,tiles,failed])
	quit(1 if failed else 0)


func _load_image(key: String) -> Image:
	var f := ROOT+key+".png"
	_check(FileAccess.file_exists(f),"Missing "+key)
	if not FileAccess.file_exists(f):
		return null
	var image := Image.load_from_file(ProjectSettings.globalize_path(f))
	_check(image != null and not image.is_empty(),"Unreadable "+key)
	return image


func _unique(id: String, key: String, image: Image) -> void:
	var tag := key+":"+str(hash(image.get_data()))
	_check(not seen.has(tag),id+" repeated "+key+" from "+str(seen.get(tag,"")))
	seen[tag] = id


func _check(ok: bool, label: String) -> void:
	if not ok:
		failed += 1
		if failed <= 20:
			print(label)
