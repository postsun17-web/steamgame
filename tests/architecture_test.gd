extends SceneTree
## Measure the outline above the yard, ignoring changes to colour and shading.
## The contact sheets use the exact atlas anchors from the game.
func _init() -> void:
	var failures := 0
	var count := 0
	var by_nation := {}
	DirAccess.make_dir_recursive_absolute("res://.shots")
	for era in 4:
		var sheet := Image.create(6 * 156, 3 * 138, false, Image.FORMAT_RGBA8)
		sheet.fill(Color("839063"))
		var street := Image.create(8*220,3*193,false,Image.FORMAT_RGBA8)
		street.fill(Color("839063"))
		var row := 0
		var shapes := {}
		for id in SpriteStyle.IDS:
			if SettingDB.era_of(id) != era:
				continue
			var path := "res://assets/generated/objects_" + id
			var atlas := Image.load_from_file(ProjectSettings.globalize_path(path + ".png"))
			var entries: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path + ".json")).sprites
			var column := 0
			for kind in ["office","market","dock","shop","tavern","school","temple","tradepost"]:
				var building: Dictionary = entries[kind+"_0"]
				var area := Rect2i(building.x,building.y,building.w,building.h)
				street.blend_rect(atlas,area,Vector2i(column*220+105-building.ax,row*193+84-building.ay))
				column += 1
			var previous := {}
			for tier in range(1,7):
				for v in (3 if tier < 4 else 2):
					var entry: Dictionary = entries["house%d_%d" % [tier,v]]
					var rect := Rect2i(entry.x,entry.y,entry.w,entry.h)
					var anchor := Vector2i(entry.ax,entry.ay)
					var sprite := atlas.get_region(rect)
					var mask := {}
					for y in mini(rect.size.y,anchor.y + 10 * int(entry.n)):
						for x in rect.size.x:
							if sprite.get_pixel(x,y).a > 0.8:
								mask[Vector2i(x,y) - anchor] = true
					if v == 0:
						var family := "%s_%d" % [SettingDB.get_setting(id).nation,tier]
						if by_nation.has(family):
							failures += compare(mask,by_nation[family],"%s T%d eras" % [id,tier],0.10)
						by_nation[family] = mask
						sheet.blend_rect(atlas,rect,Vector2i((tier-1)*156+78,row*138+65)-anchor)
						for other in shapes.get(tier,[]):
							failures += compare(mask,other,"%s T%d nations" % [id,tier])
						if not shapes.has(tier):
							shapes[tier] = []
						shapes[tier].append(mask)
					if tier > 1:
						failures += compare(mask,previous[v],"%s T%d variant %d" % [id,tier,v])
					previous[v] = mask
					count += 1
			row += 1
		street.save_png("res://.shots/streets_%d.png" % era)
		sheet.resize(sheet.get_width()*2,sheet.get_height()*2,Image.INTERPOLATE_NEAREST)
		sheet.save_png("res://.shots/architecture_%d.png" % era)
	if count != 180:
		failures += 1
	print("Housing sprites: %d, silhouette failures: %d" % [count,failures])
	quit(1 if failures else 0)


func compare(a: Dictionary, b: Dictionary, label: String, minimum := 0.14) -> int:
	var common := 0
	for xy in a:
		if b.has(xy):
			common += 1
	var delta := 1.0 - float(common) / maxi(1,a.size()+b.size()-common)
	if delta < minimum:
		print(label," outline difference ",snappedf(delta,0.001))
		return 1
	return 0
