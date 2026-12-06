extends SceneTree
## Import a 4x4 portrait contact sheet for two consecutive periods.
## godot -s res://tools/pack_portraits.gd -- input.png korea 0
## Runtime assets are lossless Image resources, usable without an editor import.
func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() not in [3,4] or (args.size()==4 and args[3]!="extra") or args[1] not in ["korea","china","japan"] or args[2] not in ["0","2"]:
		quit(2)
		return
	var src := Image.load_from_file(args[0])
	if src == null or src.get_width() < 640 or src.get_height() < 768:
		quit(3)
		return
	src.convert(Image.FORMAT_RGB8)
	var cell := Vector2(src.get_size()) / 4.0
	var width := mini(int(cell.x)-10,roundi((cell.y-10)*5/6))
	var height := mini(int(cell.y)-10,roundi(width*1.2))
	for half in 2:
		var atlas := Image.create(640,384,false,Image.FORMAT_RGB8)
		for slot in 8:
			var centre := Vector2(slot%4+0.5,2*half+floori(slot/4.0)+0.5)*cell
			var cut := Rect2i(roundi(centre.x-width*0.5),roundi(centre.y-height*0.5),width,height)
			var tile := src.get_region(cut)
			tile.resize(160,192,Image.INTERPOLATE_LANCZOS)
			# Consolidate noise in paper and silk into distinct pixel clusters.
			var rgb := tile.get_data()
			for i in rgb.size():
				rgb[i] = mini(255, (int(rgb[i])+4) & ~7)
			tile.set_data(160,192,false,Image.FORMAT_RGB8,rgb)
			atlas.blit_rect(tile,Rect2i(0,0,160,192),Vector2i(slot%4*160,192*floori(slot/4.0)))
		var suffix := "_extra" if args.size()==4 else ""
		var path := "res://assets/portraits/%s_%d%s.res" % [args[1],int(args[2])+half,suffix]
		var result := ResourceSaver.save(atlas,path,ResourceSaver.FLAG_COMPRESS)
		if result != OK:
			push_error("Portrait pack failed: "+path)
			quit(4)
			return
		print(path)
	quit(0)
