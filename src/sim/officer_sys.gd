class_name OfficerSys
extends RefCounted
## Men (and a few women) of talent in the city's service. Each has five abilities; a post
## uses one of them and lifts that part of the city's work. Loyalty moves with pay and
## the mood of the town; the greedy and disloyal help themselves to the treasury.
##
## An officer is a Dictionary: id, seed, female, age, lead, might, wit, pol, charm,
## loyalty (0..100), greed (0..100, hidden), salary, post ("" = none), joined (month).

const STATS: Array[String] = ["lead", "might", "wit", "pol", "charm"]
const POSTS: Array[String] = ["admin", "farm", "works", "trade", "army", "navy", "justice", "rites"]
## Which ability a post draws on.
const POST_STAT := {
	"admin": "pol", "farm": "pol", "works": "wit", "trade": "charm",
	"army": "lead", "navy": "lead", "justice": "might", "rites": "charm",
}
const MAX_BONUS := 0.3             # what a perfect, devoted official adds
const MAX_OFFICERS := 10
const MAX_CANDIDATES := 4
const SIGN_MONTHS := 3             # hiring costs this many months of salary up front
const RETIRE_AGE := 62


static func setup(w: World) -> void:
	w.officers.clear()
	w.candidates.clear()
	w.posts.clear()
	for i in 3:
		w.candidates.append(make(w))


## Persist the original plate, including for people loaded from older games.
## Avoid lookalikes within the current roster without consuming any game RNG.
static func assign_portrait(w: World, person: Dictionary) -> void:
	if int(person.get("portrait_slot",-1)) in range(16):
		return
	var age := int(person.get("age",40))
	var female := bool(person.get("female",false))
	var group := [4,5,12,13] if female else [0,1,2,3,6,7,8,9,10,11,14,15]
	var used := {}
	for other: Dictionary in w.officers + w.candidates:
		var plate := int(other.get("portrait_slot",-1))
		used[plate] = int(used.get(plate,0))+1
	var preferred: int = group[0]
	var lowest := INF
	var salt := str(person.get("seed",0))+"|"+w.setting_id+"|"
	for plate: int in group:
		# The visible roster takes precedence. Retain a small age window and
		# use stable, setting-specific tie breaks instead of a fixed picking order.
		var delta := absf(float(age-CAST_AGE[plate]))
		var score := 1000.0*int(used.get(plate,0)) + maxf(0,delta-6)*1.35
		score += float(hash(salt+str(plate)+"-cast")%10007)/850.0
		if plate>=8:
			score -= 5.5
		if plate in [6,7] and int(person.get("might",0))>=65:
			score -= 4.0
		if plate == clerk_plate(w.setting_id) or plate == envoy_plate(w.setting_id):
			score += 19.0
		if score<lowest:
			lowest = score
			preferred = plate
	person["portrait_slot"] = preferred


const CAST_AGE := [26,37,48,68,27,46,29,51,25,36,47,59,26,51,30,43]
# Pick recognisable local readers independently of the order of recruitment.
const READERS := {
	"korea":[[10,1],[9,15],[10,8],[9,15]],
	"china":[[9,2],[10,11],[11,10],[10,9]],
	"japan":[[15,9],[8,10],[10,15],[9,11]]
}


static func clerk_plate(setting: String) -> int:
	return READERS[SettingDB.nation_of(setting)][SettingDB.era_of(setting)][0]


static func envoy_plate(setting: String) -> int:
	return READERS[SettingDB.nation_of(setting)][SettingDB.era_of(setting)][1]


static func make(w: World, best: String = "") -> Dictionary:
	var r := w.rng
	var o := {
		"id": w.next_oid, "seed": r.randi() & 0x7fffffff, "female": r.randf() < 0.12,
		"age": r.randi_range(22, 52), "loyalty": float(r.randi_range(50, 75)), "greed": r.randi_range(5, 95),
		"post": "", "joined": w.months,
	}
	w.next_oid += 1
	var total := 0
	for s in STATS:
		var v := r.randi_range(25, 75)
		# Everyone is good at something.
		if s == best:
			v = r.randi_range(72, 95)
		o[s] = v
		total += v
	if best == "":
		var gift: String = STATS[r.randi() % STATS.size()]
		total += 20
		o[gift] = mini(98, int(o[gift]) + 20)
	o["salary"] = 8 + total / 12
	assign_portrait(w,o)
	return o


static func name_of(o: Dictionary, locale: String, nation: String) -> String:
	var role := Roles.WOMAN if bool(o.get("female", false)) else Roles.OFFICIAL
	return str(Names.person(int(o["seed"]), role, locale, nation)["name"])


## How texts refer to a person, so each language can spell the name its own way.
static func tag(o: Dictionary) -> String:
	return "@p:%d:%d" % [int(o.get("seed", 0)), 1 if bool(o.get("female", false)) else 0]


static func find(w: World, id: int) -> Dictionary:
	for o in w.officers:
		if int(o["id"]) == id:
			return o
	return {}


static func holder(w: World, post: String) -> Dictionary:
	if not w.posts.has(post):
		return {}
	return find(w, int(w.posts[post]))


## Share added to the work of a post by whoever holds it.
static func bonus(w: World, post: String) -> float:
	var o := holder(w, post)
	if o.is_empty():
		return 0.0
	return rating(o, post)


static func rating(o: Dictionary, post: String) -> float:
	var stat := float(o.get(POST_STAT.get(post, "pol"), 0)) / 100.0
	return MAX_BONUS * stat * (0.5 + float(o.get("loyalty", 50.0)) / 200.0)


static func sign_cost(o: Dictionary) -> int:
	return int(o["salary"]) * SIGN_MONTHS


static func hire(w: World, id: int) -> bool:
	if w.officers.size() >= MAX_OFFICERS:
		return false
	for i in w.candidates.size():
		var o: Dictionary = w.candidates[i]
		if int(o["id"]) != id:
			continue
		if not w.sandbox and w.money < sign_cost(o):
			return false
		w.spend(sign_cost(o), "officer")
		o["joined"] = w.months
		w.candidates.remove_at(i)
		w.officers.append(o)
		w.log_chronicle("chron.officer_hired", [tag(o)])
		return true
	return false


static func appoint(w: World, id: int, post: String) -> void:
	var o := find(w, id)
	if o.is_empty():
		return
	# Leave the old post; whoever held the new one steps down.
	for p: String in w.posts.keys():
		if int(w.posts[p]) == id:
			w.posts.erase(p)
	o["post"] = ""
	if post == "" or not POSTS.has(post):
		return
	var old := holder(w, post)
	if not old.is_empty():
		old["post"] = ""
		old["loyalty"] = maxf(0.0, float(old["loyalty"]) - 6.0)
	w.posts[post] = id
	o["post"] = post


static func dismiss(w: World, id: int) -> void:
	for p: String in w.posts.keys():
		if int(w.posts[p]) == id:
			w.posts.erase(p)
	for i in w.officers.size():
		if int(w.officers[i]["id"]) == id:
			w.officers.remove_at(i)
			return


static func raise_pay(w: World, id: int) -> void:
	var o := find(w, id)
	if o.is_empty():
		return
	o["salary"] = int(ceil(int(o["salary"]) * 1.2))
	o["loyalty"] = minf(100.0, float(o["loyalty"]) + 10.0)


static func payroll(w: World) -> int:
	var n := 0
	for o in w.officers:
		n += int(o["salary"])
	return n


# =======================================================================================
# Time
# =======================================================================================

static func monthly(w: World) -> void:
	if w.officers.is_empty() and w.candidates.is_empty() and w.next_oid == 1:
		setup(w)
	w.spend(payroll(w), "officer")
	for o in w.officers:
		var target := 55.0 + (w.sentiment - 50.0) * 0.3 + (6.0 if str(o["post"]) != "" else -8.0)
		if w.money < 0:
			target -= 15.0
		o["loyalty"] = clampf(float(o["loyalty"]) + clampf(target - float(o["loyalty"]), -2.0, 1.5), 0.0, 100.0)
	_embezzle(w)
	if w.month == 3:
		_new_year(w)


static func _embezzle(w: World) -> void:
	if w.sandbox or w.money < 400 or not w.decision.is_empty():
		return
	for o in w.officers:
		if str(o["post"]) == "":
			continue
		var chance := float(o["greed"]) / 100.0 * (1.0 - float(o["loyalty"]) / 100.0) * 0.06
		if w.rng.randf() >= chance:
			continue
		var amount := clampi(int(w.money * w.rng.randf_range(0.03, 0.08)), 40, 500)
		w.spend(amount, "theft")
		# The justice official catches most of it; otherwise it is only sometimes noticed.
		var caught := 0.4 + bonus(w, "justice") * 2.0
		if w.rng.randf() < caught:
			EventSys.ask(w, {"kind": "officer", "id": "embezzle", "oid": int(o["id"]), "amount": amount})
		return


## Each spring: people age, the old retire, new talent comes looking for a post.
static func _new_year(w: World) -> void:
	for o: Dictionary in w.officers.duplicate():
		o["age"] = int(o["age"]) + 1
		if int(o["age"]) >= RETIRE_AGE and w.rng.randf() < 0.25:
			var post := str(o["post"])
			w.post("info", "notice.officer_retired", [tag(o)], Vector2i(-1, -1))
			w.log_chronicle("chron.officer_retired", [tag(o)])
			# A loyal servant recommends someone to follow him.
			if float(o["loyalty"]) >= 60.0 and post != "":
				var heir := make(w, str(POST_STAT[post]))
				heir["age"] = w.rng.randi_range(24, 36)
				heir.erase("portrait_slot")
				assign_portrait(w,heir)
				heir["heir"] = true
				w.candidates.push_front(heir)
			dismiss(w, int(o["id"]))
	for o in w.candidates:
		o["age"] = int(o["age"]) + 1
	# Those who waited a year without an offer move on.
	while w.candidates.size() > 1 and not bool(w.candidates[w.candidates.size() - 1].get("heir", false)):
		w.candidates.pop_back()
		if w.candidates.size() <= 2:
			break
	while w.candidates.size() < MAX_CANDIDATES - 1:
		w.candidates.append(make(w))
	if w.candidates.size() < MAX_CANDIDATES and w.sentiment >= 60.0:
		w.candidates.append(make(w))


# =======================================================================================
# Caught with a hand in the treasury
# =======================================================================================

static func describe(w: World) -> Dictionary:
	var oid := int(w.decision.get("oid", 0))
	var amount := int(w.decision.get("amount", 0))
	return {"title": ["off.embezzle", []], "text": ["off.embezzle.text", [tag(find(w, oid)), amount]], "choices": [
		{"label": ["off.embezzle.c0", []], "cost": 0, "need": {}, "ok": true},
		{"label": ["off.embezzle.c1", []], "cost": 0, "need": {}, "ok": true},
		{"label": ["off.embezzle.c2", []], "cost": 0, "need": {}, "ok": true},
	]}


static func choose(w: World, c: int) -> Dictionary:
	var oid := int(w.decision.get("oid", 0))
	var amount := int(w.decision.get("amount", 0))
	var o := find(w, oid)
	if o.is_empty():
		return {"text": ["off.embezzle.gone", []], "fx": {}}
	match c:
		0:
			# Dismissed, and made to give most of it back.
			var back := amount * 2 / 3
			w.earn(back, "theft")
			dismiss(w, oid)
			for other in w.officers:
				other["loyalty"] = minf(100.0, float(other["loyalty"]) + 2.0)
			return {"text": ["off.embezzle.c0.o", []], "fx": {"money": back}}
		1:
			# Pays it back and keeps the post, resentful.
			w.earn(amount, "theft")
			o["loyalty"] = maxf(0.0, float(o["loyalty"]) - 15.0)
			return {"text": ["off.embezzle.c1.o", []], "fx": {"money": amount}}
	# Overlooked: grateful, and no wiser.
	o["loyalty"] = minf(100.0, float(o["loyalty"]) + 12.0)
	w.sentiment = maxf(0.0, w.sentiment - 2.0)
	return {"text": ["off.embezzle.c2.o", []], "fx": {"mood": -2}}
