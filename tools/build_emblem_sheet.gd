extends SceneTree
## Visual regression sheet for all 33 toolbar emblems. Output stays in the OS temp directory.
const Emblems = preload("res://src/ui/build_emblems.gd")

func _init() -> void:
	var sheet := Image.create(11*56,3*48,false,Image.FORMAT_RGBA8)
	var seen := {}
	var ok := true
	for row in 3:
		var nation: String = ["korea","china","japan"][row]
		for col in 11:
			var cat: String = (MenuData.CATS + (["undo","demolish"] as Array[String]))[col]
			var pic: Image = Emblems.icon(cat,nation).get_image()
			var key := hash(pic.get_data())
			if seen.has(key) or pic.get_size()!=Vector2i(48,40) or pic.get_used_rect().size.x<20:
				push_error("Invalid emblem: "+nation+"/"+cat)
				ok = false
			seen[key] = true
			var p := Vector2i(56*col,48*row)
			sheet.fill_rect(Rect2i(p,Vector2i(56,48)),Color("ac8152"))
			sheet.fill_rect(Rect2i(p+Vector2i.ONE,Vector2i(54,46)),Color(["193a39","452326","1c2c47"][row]))
			sheet.blend_rect(pic,Rect2i(0,0,48,40),p+Vector2i(4,4))
	sheet.resize(sheet.get_width()*3,sheet.get_height()*3,Image.INTERPOLATE_NEAREST)
	var path := OS.get_environment("TEMP").path_join("naru-build-emblems.png")
	var result := sheet.save_png(path)
	print(seen.size()," emblems, sheet ",path)
	quit(0 if ok and result == OK else 1)
