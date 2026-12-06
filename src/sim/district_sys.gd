extends RefCounted
## A district follows road travel between access tiles. Only durable state is saved.
const COVER := ["food","water","health","edu","goods","culture","safety"]
const DERIVED := ["id","homes","dock","distance","plots","pop","active","recent","base","history","food","water","health","edu","goods","culture","safety"]

static func _t(key: String,args: Array = []) -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var lang := tree.root.get_node_or_null("Lang") if tree!=null else null
	return lang.t(key,args) if lang!=null else key

static func options(w: World) -> Array:
	match SettingDB.nation_of(w.setting_id):
		"china": return ["office","bazaar","school"]
		"japan": return ["craft","merchant","pottery"]
	return ["life","port"] if w.setting_id=="korea_silla" else ["life","port","inn","ship"]

static func fee(spec: String) -> int:
	if spec == "":
		return 0
	return 20 if spec in ["port","ship","bazaar","merchant"] else 12

## Local guild support changes the relative cost of the three paths by period.
const GUILD := {
	"korea_goryeo":"inn", "korea_joseon1":"ship", "korea_joseon2":"life",
	"china_tang":"bazaar", "china_song":"school", "china_ming":"office", "china_qing":"bazaar",
	"japan_heian":"craft", "japan_kamakura":"merchant", "japan_muromachi":"pottery", "japan_edo":"merchant"
}

static func monthly_fee(w: World,spec: String) -> int:
	if w.sandbox:
		return 0
	if spec!="" and GUILD.get(w.setting_id,"")==spec:
		return fee(spec) - 3 - SettingDB.era_of(w.setting_id)
	return fee(spec)

static func _new() -> Dictionary:
	return {"stage":1,"spec":"","streak":0,"bad":0,"fame":0,"pending":"","build":0,
		"name":"","income":0,"upkeep":0,"earned":0,"log":[],"last_arrival":-1000,"exported":false,
		"peak":1,"petition":0,"due":-1,"patron":{}}

static func save(w: World) -> Dictionary:
	var out := {}
	for k in w.districts:
		var d: Dictionary = w.districts[k].duplicate(true)
		for field in DERIVED:
			d.erase(field)
		out[k] = d
	return out

static func remove(w: World,b: Building) -> void:
	w.district_dirty = true
	if b.def_id == "market":
		var d: Dictionary = w.districts.get(str(b.id),{})
		for h in d.get("homes",[]):
			w.district_owner.erase(h)
		w.districts.erase(str(b.id))
	elif w.district_owner.has(b.id):
		var d: Dictionary = w.districts.get(str(w.district_owner[b.id]),{})
		if d.has("homes"):
			d.homes.erase(b.id)
		w.district_owner.erase(b.id)

## Sorted seeds plus FIFO guarantee that the lower ID wins equal distances.
static func _wave(w: World, seeds: Array, targets: Dictionary, limit: int) -> Dictionary:
	var found := {}
	if seeds.is_empty() or targets.is_empty():
		return found
	seeds.sort()
	var owner := {}
	var fringe: Array[Vector2i] = []
	for id in seeds:
		var p: Vector2i = w.buildings[id].access
		if not owner.has(p):
			owner[p] = id
			fringe.append(p)
	var steps := 0
	while not fringe.is_empty() and steps <= limit:
		var next: Array[Vector2i] = []
		for p in fringe:
			if targets.has(p):
				for id in targets[p]:
					found[id] = [owner[p],steps]
				targets.erase(p)
				if targets.is_empty():
					return found
			for v: Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
				var q := p+v
				if not owner.has(q) and w.inb(q.x,q.y) and w.road[q.y*w.w+q.x]!=0:
					owner[q] = owner[p]
					next.append(q)
		fringe = next
		steps += 1
	return found

static func _working(b: Building) -> bool:
	return b != null and b.has_road and b.staff>0 and not b.paused

static func refresh(w: World) -> void:
	var markets := []
	var docks := []
	var houses := {}
	var ports := {}
	w.district_owner.clear()
	w.district_dirty = false
	for b: Building in w.buildings.values():
		if b.def_id=="market":
			var k := str(b.id)
			if not w.districts.has(k):
				w.districts[k] = _new()
			var d: Dictionary = w.districts[k]
			d.id = b.id
			d.homes = []
			d.dock = -1
			d.distance = 999999
			if b.has_road:
				markets.append(b.id)
				ports.get_or_add(b.access,[]).append(b.id)
		elif b.def_id=="dock" and _working(b):
			docks.append(b.id)
		elif b.def.is_house() and b.has_road and b.pop>0:
			houses.get_or_add(b.access,[]).append(b.id)
	for key in w.districts.keys():
		if not w.buildings.has(int(key)):
			w.districts.erase(key)
	var homes := _wave(w,markets,houses,18)
	for id in homes:
		var market: int = homes[id][0]
		w.district_owner[id] = market
		w.districts[str(market)].homes.append(id)
	var links := _wave(w,docks,ports,w.w*w.h)
	for id in links:
		var d: Dictionary = w.districts[str(id)]
		d.dock = links[id][0]
		d.distance = links[id][1]
	for d: Dictionary in w.districts.values():
		_measure(w,d)

static func _measure(w: World,d: Dictionary) -> void:
	d.active = _working(w.buildings.get(d.id))
	d.plots = 0
	d.pop = 0
	d.recent = w.months*30+w.day-int(d.last_arrival)<=90
	for key in COVER:
		d[key] = 0
	for id in d.homes:
		var b := w.buildings.get(id) as Building
		if b==null or b.pop<=0:
			continue
		var n := b.size()*b.size()
		d.plots += n
		d.pop += b.pop
		for key: String in COVER:
			if key=="food":
				if b.svc.has("market") and HousingSys.met(w,b,"food"):
					d.food += n
			elif HousingSys.met(w,b,key):
				d[key] += n
	for key in COVER:
		d[key] = floori(100.0*d[key]/maxi(1,d.plots))
	d.base = 1
	if d.active and d.plots>=6 and d.pop>=35:
		d.base = 3 if d.plots>=12 and d.pop>=80 and d.food>=80 else 2

static func _tag(w: World,d: Dictionary) -> String:
	if d.name!="":
		return "@literal:"+str(d.name)
	if not d.has("title"):
		return "@street:plain:%d" % d.id
	return "@street:%s:%d" % [w.setting_id,d.title]

static func _name(w: World,d: Dictionary) -> String:
	if d.name!="":
		return d.name
	if not d.has("title"):
		return _t("district.place.plain",[d.id])
	return formal_name(w.setting_id,d.title)

static func formal_name(setting: String,serial: int) -> String:
	var base := _t("district.place."+setting)
	if serial<=1:
		return base
	if serial<=5:
		return _t("district.side."+str(serial),[base])
	return base+" "+str(serial)

static func inspect(w: World,id: int,skip_refresh: bool=false) -> Dictionary:
	if not skip_refresh:
		refresh(w)
	if not w.districts.has(str(id)):
		return {}
	var d: Dictionary = w.districts[str(id)].duplicate(true)
	d.name = _name(w,d)
	d.history = []
	for item in d.log:
		d.history.push_front("%d.%02d  "%[item[0],item[1]] + _t(item[2],item[3]))
	return d

static func rename(w: World,id: int,text: String) -> bool:
	var clean := text.strip_edges()
	if clean.is_empty() or clean.length()>16 or clean.contains("\n") or clean.contains("\r") or not w.districts.has(str(id)):
		return false
	w.districts[str(id)].name = clean
	return true

static func _meets(d: Dictionary,s: String) -> bool:
	if d.base<3:
		return false
	match s:
		"life": return d.water>=80 and d.health>=80
		"port": return d.dock>=0 and d.recent
		"ship": return d.dock>=0 and d.recent and d.pop>=110
		"office": return d.safety>=80
		"school": return d.edu>=75
		"craft","pottery": return d.goods>=70
		"inn": return d.culture>=60
		"merchant","bazaar": return d.pop>=95
	return false

static func _famous(d: Dictionary) -> bool:
	match d.spec:
		"port","ship": return d.exported
		"life": return d.pop>=120 and d.food>=90
		"office": return d.safety>=95 and d.pop>=120
		"school": return d.edu>=90 and d.culture>=60
		"craft": return d.goods>=90
		"pottery": return d.goods>=90 and d.pop>=120
		"inn": return d.culture>=90
	return d.pop>=140 and d.food>=90

static func can_choose(w: World,id: int,spec: String) -> bool:
	if spec not in options(w):
		return false
	if w.district_dirty or w.layout_dirty:
		refresh(w)
	var d: Dictionary = w.districts.get(str(id),{})
	if d.is_empty() or d.build>0 or d.spec==spec or d.streak<2 or not _meets(d,spec):
		return false
	return d.spec=="" or w.can_afford(100)

static func choose(w: World,id: int,spec: String) -> bool:
	refresh(w)
	if not can_choose(w,id,spec):
		return false
	var d: Dictionary = w.districts[str(id)]
	d.bad = 0
	d.fame = 0
	d.exported = false
	if d.spec!="":
		w.spend(100,"build")
		d.pending = spec
		d.build = 2
		d.spec = ""
		d.stage = 3
		_log(w,d,"rebuild",spec)
	else:
		d.spec = spec
		d.stage = 4
		_log(w,d,"special",spec)
	return true

static func _log(w: World,d: Dictionary,what: String,spec: String="") -> void:
	var key := "district.log."+what
	var args := [_tag(w,d)]
	if spec!="":
		args.append("district.spec."+spec)
	d.log.append([w.year,w.month,key,args])
	if d.log.size()>12:
		d.log.pop_front()
	w.log_chronicle(key,args)
	var m: Building = w.buildings[d.id]
	w.post("bad" if what in ["warning","stop","lost"] else "good",key,args,Vector2i(m.x,m.y))

static func _advance(w: World,d: Dictionary) -> void:
	d.streak = mini(2,d.streak+1) if d.base==3 else 0
	d.upkeep = monthly_fee(w,d.spec)
	# Attribute each family's fractional payment to its own neighbourhood.
	var receipts := float(d.get("tax_carry",0.0))
	d.income = d.earned + floori(receipts)
	d.tax_carry = receipts - floori(receipts)
	d.earned = 0
	if d.build>0:
		d.build -= 1
		if d.build==0:
			d.spec = d.pending
			d.pending = ""
			d.stage = 4
			_log(w,d,"special",d.spec)
		return
	if d.spec=="":
		d.stage = d.base
		if d.stage==3 and not d.has("title"):
			w.flags["named_streets"] = int(w.flags.get("named_streets",0))+1
			d.title = w.flags.named_streets
		if d.stage>d.peak:
			d.peak = d.stage
			_log(w,d,"grow")
		if d.streak==2 and not d.get("invited",false):
			d.invited = true
			_log(w,d,"ready")
		return
	if not _meets(d,d.spec):
		d.fame = 0
		if w.district_grace>0:
			return
		d.bad += 1
		_log(w,d,["","warning","stop","lost"][d.bad],d.spec)
		if d.bad>=3:
			d.spec = ""
			d.stage = d.base
			d.bad = 0
			d.invited = false
		return
	if d.bad>0:
		_log(w,d,"return",d.spec)
	d.bad = 0
	d.fame = mini(6,d.fame+1) if _famous(d) else 0
	if d.fame==6 and d.stage<5:
		d.stage = 5
		_log(w,d,"fame",d.spec)

static func monthly(w: World) -> void:
	refresh(w)
	for d: Dictionary in w.districts.values():
		_advance(w,d)
		_story(w,d)
		d.exported = false
	w.district_grace = maxi(0,w.district_grace-1)

static func upkeep(w: World) -> int:
	var sum := 0
	for d: Dictionary in w.districts.values():
		sum += int(d.upkeep)
	return sum

static func service_days(w: World,source: int,house: int,kind: String) -> int:
	var id: int = w.district_owner.get(house,-1)
	if id<0:
		return Balance.SERVICE_DAYS
	var d: Dictionary = w.districts[str(id)]
	if d.bad<2 and d.active:
		if (d.spec=="life" and kind=="market" and id==source) or (d.spec=="school" and kind=="edu") or (d.spec=="office" and kind=="safety") or (d.spec=="craft" and kind=="goods") or (d.spec=="inn" and kind=="culture"):
			return roundi(Balance.SERVICE_DAYS*1.2)
	return Balance.SERVICE_DAYS

## One local dock handles each civic landing, even when many streets share it.
static func arrival(w: World,action: int,pay: int) -> int:
	refresh(w)
	var best := {}
	for d: Dictionary in w.districts.values():
		if d.dock<0 or not d.active:
			continue
		var rank := 0 if d.spec in ["port","ship"] and d.bad<2 else 2
		# Share the month's exports across specialised streets before repeating.
		if action==1 and rank==0 and d.exported:
			rank = 1
		if action!=1 and not d.recent:
			rank = -1
		var score: int = rank*100000+d.distance
		if best.is_empty() or score<best.score or (score==best.score and d.id<best.id):
			best = {"score":score,"id":d.id,"dock":d.dock}
	if best.is_empty():
		return 0
	for d: Dictionary in w.districts.values():
		if d.dock==best.dock:
			d.last_arrival = w.months*30+w.day
			d.recent = true
	var street: Dictionary = w.districts[str(best.id)]
	if action!=1 or street.bad>=2 or street.spec not in ["port","ship"]:
		return 0
	street.exported = true
	var rate := 0.15 if street.stage==5 else 0.1
	if street.spec=="ship":
		rate += 0.05
	var bonus := roundi(pay*rate)
	street.earned += bonus
	return bonus

## One local voice per specialised street. Its seed is independent of the simulation RNG.
static func _story(w: World,d: Dictionary) -> void:
	# The calendar turns before district accounting, but w.months advances
	# afterwards. Check the calendar as well so December loans settle in March.
	var calendar := w.year*12 + w.month-1
	if d.due>=0 and (w.months>=d.due or calendar>=int(d.get("promised",1<<30))):
		var reason := "idle" if not d.active else ("small" if d.stage<3 else ("warning" if d.bad>0 else ""))
		if reason=="":
			d.due = -1
			d.promise = "paid"
			w.earn(90,"commerce")
			d.income += 90
			_remember(w,d,"repaid",[90])
		elif d.get("promise","")!=reason:
			d.promise = reason
			_remember(w,d,"delay",["promise."+reason])
	if d.spec=="" or d.petition!=0 or w.months<3 or not w.decision.is_empty() or w.months<int(w.flags.get("district_next",0)):
		return
	var seed_id := absi(hash("%s/%d/%d" % [w.setting_id,w.map_seed,d.id]))
	var role := "festival" if d.spec in ["life","school","inn","office"] else "shop"
	if w.setting_id=="korea_silla":
		role = "investment"
	var o := {"seed":seed_id,"female":seed_id%2==0,"age":26+seed_id%31}
	OfficerSys.assign_portrait(w,o)
	d.petition = 1
	d.patron = o
	w.flags["district_next"] = w.months+4
	EventSys.ask(w,{"kind":"district","market":d.id,"place":_tag(w,d),"person":o.duplicate(),"request":role})

static func describe(w: World) -> Dictionary:
	var q := w.decision
	var key := "promise.ask" if q.request in ["investment","food"] else "district.ask."+str(q.request)
	return {"title":["district.ask.title",[]],"text":[key,[q.place]],
		"choices":[{"label":["district.ask.yes",[]],"cost":60,"need":{},"ok":w.districts.has(str(q.market)) and EventSys.affordable(w,60,{})},
			{"label":["district.ask.no",[]],"cost":0,"need":{},"ok":true}]}

static func _remember(w: World,d: Dictionary,kind: String,extra: Array = []) -> void:
	var key := "district.person."+kind
	var args := [OfficerSys.tag(d.patron),_tag(w,d)]
	args.append_array(extra)
	w.log_chronicle(key,args)
	d.log.append([w.year,w.month,key,args])
	if d.log.size()>12:
		d.log.pop_front()
	if kind in ["repaid","delay"]:
		var m: Building = w.buildings[d.id]
		w.post("good" if kind=="repaid" else "warn",key,args,Vector2i(m.x,m.y))

static func answer(w: World,c: int) -> Dictionary:
	var d: Dictionary = w.districts.get(str(w.decision.market),{})
	if d.is_empty() or d.petition!=1:
		return {}
	d.petition = 2
	if c!=0 or not EventSys.affordable(w,60,{}):
		d.promise = "declined"
		_remember(w,d,"decline")
		return {"text":["promise.declined",[]],"fx":{}}
	w.spend(60,"commerce")
	d.due = w.months+3
	d.promised = w.year*12+w.month-1+3
	d.promise = "pending"
	var fx := {"money":-60}
	match w.decision.request:
		"festival":
			w.sentiment = minf(100,w.sentiment+3)
			fx.mood = 3
		"shop":
			w.materials += 4
			fx.materials = 4
	var date := "%d.%02d" % [int(d.promised)/12,int(d.promised)%12+1]
	_remember(w,d,"pledged",[date,60,90])
	return {"text":["promise.accepted",[date,90]],"fx":fx}
