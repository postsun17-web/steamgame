extends SceneTree
## No user saves. Check all art plates and a pre-portrait save for every period.
var failures := 0
var checks := 0

func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",msg)


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var seen := {}
	for setting: String in SettingDB.ids():
		var nation := SettingDB.nation_of(setting)
		var era := SettingDB.era_of(setting)
		for slot in Portrait.COUNT:
			var img := Portrait.original(nation,era,slot)
			var signature := hash(img.get_data())
			check(img.get_size()==Vector2i(160,192) and not seen.has(signature),setting+" distinct plate "+str(slot))
			seen[signature] = true
		var world := Scenario.new_game({"setting":setting,"seed":4242,"size":100,"map_kind":"harbor","city":"Naru"})
		var benchmark := world.rng.state
		var population := {}
		var fixture := World.new()
		fixture.setting_id = setting
		for i in 16:
			var p := {"age":24+i*2,"seed":71*i+1,"female":i>=12}
			OfficerSys.assign_portrait(fixture,p)
			var index := int(p.portrait_slot)
			check(not population.has(index),setting+" unique plate "+str(i))
			check((index in [4,5,12,13])==p.female,setting+" matching group")
			population[index] = true
			fixture.candidates.append(p)
			p.age = 73
			OfficerSys.assign_portrait(fixture,p)
			check(p.portrait_slot==index,setting+" retain face at old age")
		check(population.size()==16,setting+" entire cast reachable")
		for i in 8:
			var legacy := {"portrait_slot":i,"age":54,"seed":400+i}
			OfficerSys.assign_portrait(world,legacy)
			check(legacy.portrait_slot==i,setting+" previous slot")
		check(benchmark==world.rng.state,setting+" no RNG change")
		var old := world.to_dict().duplicate(true)
		for person: Dictionary in old.candidates:
			person.erase("portrait_slot")
		var loaded := World.from_dict(old)
		var state := loaded.rng.state
		var roster := {}
		for person: Dictionary in loaded.candidates:
			var plate := int(person.get("portrait_slot",-1))
			check(plate>=0 and not roster.has(plate),setting+" starting candidates differ")
			roster[plate] = true
			var tex := Portrait.sitter(person,setting,0,100)
			check(tex.get_size()==Vector2(100,120),setting+" report size")
			check(tex==Portrait.sitter(person,setting,0,100),setting+" cached report")
		check(state==loaded.rng.state,setting+" RNG unchanged")
		var lead: Dictionary = loaded.candidates[0]
		var selected := int(lead.portrait_slot)
		check(OfficerSys.hire(loaded,int(lead.id)),setting+" hire")
		var saved := World.from_dict(loaded.to_dict().duplicate(true))
		check(int(saved.officers[0].portrait_slot)==selected,setting+" retain sitter across hiring and save")
		var full := Portrait.sitter(saved.officers[0],setting,0,160)
		check(full.get_size()==Vector2(160,192),setting+" native size")
		var aged: Dictionary = saved.officers[0].duplicate()
		aged.age = 72
		check(hash(Portrait.sitter(aged,setting,0,160).get_image().get_data())!=hash(full.get_image().get_data()),setting+" age highlights")
	print("Portraits: ",seen.size()," plates, ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
