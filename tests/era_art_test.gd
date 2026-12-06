extends SceneTree
## Check every building, growth frame and orientation in the shipped atlases.
## Save aligned comparison sheets ordered in campaign chronology.
const GROUPS := {
	"homes":["house1","house2","house3","house4","house5","house6"],
	"town":["office","market","taxoffice","roadoffice","guardpost","firehouse"],
	"life":["well","garden","clinic","school","library","park"],
	"culture":["temple","pagoda","theatre","plaza","shop","tavern"],
	"food":["paddy","field","orchard","farmhut","ranch","fishery"],
	"stores":["fishmarket","foodstore","granary","warehouse","depot","lot"],
	"work":["smithy","carpentry","pottery","weaver","papermill","lumber"],
	"water":["ironmine","quarry","reservoir","canal","bridge","dock"],
	"port":["shipyard","tradepost","boat","ship","gate","wall"],
	"city":["tower","beacon","barracks","armory","camp","warship"]
}

func _init() -> void:
	var seen := {}
	var failures := 0
	var frames := 0
	DirAccess.make_dir_recursive_absolute("res://.shots")
	for nation in SettingDB.NATIONS:
		var pages := {}
		for group in GROUPS:
			var page := Image.create(6*224,4*184,false,Image.FORMAT_RGBA8)
			page.fill(Color("839063"))
			pages[group] = page
		for id in SpriteStyle.IDS:
			if not id.begins_with(nation + "_"):
				continue
			var era := SettingDB.era_of(id)
			var path := "res://assets/generated/objects_" + id
			var atlas := Image.load_from_file(ProjectSettings.globalize_path(path + ".png"))
			var entries: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path + ".json")).sprites
			for item in SpriteCatalog.entries():
				if item.get("nature",false):
					continue
				var group := ""
				for g in GROUPS:
					if item.name in GROUPS[g]:
						group = g
				if group.is_empty():
					push_error("Missing group: "+item.name)
					failures += 1
					continue
				for v in int(item.variants):
					var key := "%s_%d" % [item.name,v]
					if not entries.has(key):
						push_error("Missing sprite: "+id+" "+key)
						failures += 1
						continue
					var e: Dictionary = entries[key]
					var area := Rect2i(e.x,e.y,e.w,e.h)
					if not Rect2i(Vector2i.ZERO,atlas.get_size()).encloses(area) or e.n != item.n:
						failures += 1
					var data := atlas.get_region(area).get_data()
					var signature := key + "_" + str(hash(data))
					if seen.has(signature):
						print("Duplicate ",key," ",seen[signature]," / ",id)
						failures += 1
					seen[signature] = id
					frames += 1
					if v == 0:
						var column: int = GROUPS[group].find(item.name)
						pages[group].blend_rect(atlas,area,Vector2i(column*224+108-e.ax,era*184+77-e.ay))
		for g in pages:
			pages[g].save_png("res://.shots/era_%s_%s.png" % [nation,g])
	print("Regional frames: ",frames,", failures: ",failures)
	quit(1 if failures else 0)
