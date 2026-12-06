extends SceneTree
## Render every face at its actual report size. Optional output directory after --.
const MOODS := ["neutral","pleased","worried","alert","resolved"]
var failures := 0
var checks := 0

func check(ok: bool,msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",msg)


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := OS.get_cmdline_user_args()
	var sample := Image.create(5*166,6*198,false,Image.FORMAT_RGB8)
	sample.fill(Color("132c30"))
	var row := 0
	for nation: String in Portrait.NATIONS:
		for era in 4:
			var sheet := Image.create(5*106,Portrait.COUNT*126,false,Image.FORMAT_RGB8)
			sheet.fill(Color("132c30"))
			for slot in Portrait.COUNT:
				var seed_value := 4242+slot
				var opts := {"plate":slot,"age":51,"width":100}
				var seen := {}
				var original := Portrait.make(seed_value,nation,era,opts)
				var tag := nation+str(era)+"/"+str(slot)
				var pick := [[10,12],[9,10],[15,11]][Portrait.NATIONS.find(nation)] as Array
				for i in MOODS.size():
					opts.expression = MOODS[i]
					var texture := Portrait.texture(seed_value,nation,era,opts)
					var img := texture.get_image()
					var signature := hash(img.get_data())
					check(not seen.has(signature),tag+" distinct "+MOODS[i])
					seen[signature] = true
					check(img.get_size()==Vector2i(100,120),tag+" report size")
					sheet.blit_rect(img,Rect2i(0,0,100,120),Vector2i(3+i*106,3+slot*126))
					var face := Portrait.make(seed_value,nation,era,opts)
					var bounds := Rect2i(0,170,160,22)
					check(face.get_region(bounds).get_data()==original.get_region(bounds).get_data(),tag+" clothing unchanged")
					if era in [0,3] and slot==pick[era/3]:
						sample.blit_rect(face,Rect2i(0,0,160,192),Vector2i(3+i*166,3+row*198))
				if era in [0,3] and slot==pick[era/3]:
					row+=1
				check(Portrait.make(seed_value,nation,era,{"plate":slot,"age":51}).get_data()==original.get_data(),tag+" neutral restored")
			if not out.is_empty():
				check(sheet.save_png(out[0].path_join(nation+str(era)+".png"))==OK,"write sheet")
	if not out.is_empty():
		check(sample.save_png(out[0].path_join("expressions.png"))==OK,"write sample")
	print("Expressions: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
