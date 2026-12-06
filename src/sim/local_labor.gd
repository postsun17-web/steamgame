extends RefCounted
## A bounded breadth-first search per residential entrance, not a pathfinder
## call per resident and vacancy. The road graph is disposable, not save data.
const LIMIT := 24
const CACHE := &"_local_jobs"


static func commute(w: World, home: Building, site: Building) -> int:
	if home == null or site == null or home.access.x < 0:
		return -1
	if not site.def.needs_road and site.access.x < 0:
		return absi(home.x-site.x)+absi(home.y-site.y)
	if site.access.x < 0 or not w.connected(home.access,site.access):
		return -1
	return w.road_path(home.access,site.access).size()-1


static func worker_count(home: Building) -> int:
	var n := 0
	for count in home.ledger.get("jobs",{}).values():
		n += int(count)
	return n


static func capacity(site: Building) -> int:
	if site.paused or not site.has_road:
		return 0
	var hiring := clampf(float(site.ledger.get("hiring",1.0)),0.0,1.0)
	return maxi(1,floori(site.def.workers*hiring)) if hiring>0 else 0


static func _visit(w: World, start: int, workplaces: Dictionary, streets: Dictionary) -> Array:
	var seen := {start:true}
	var queue: Array[int] = [start]
	var first := 0
	var choices := []
	for distance in LIMIT+1:
		var end := queue.size()
		while first < end:
			var k := queue[first]
			first += 1
			if workplaces.has(k):
				for job: Building in workplaces[k]:
					choices.append([job,distance])
			if distance == LIMIT:
				continue
			if not streets.has(k):
				var neighbours: Array[int] = []
				for p: int in [k-1,k+1,k-w.w,k+w.w]:
					if p<0 or p>=w.road.size() or w.road[p]==0:
						continue
					if absi(p-k)==1 and p/w.w!=k/w.w:
						continue
					neighbours.append(p)
				streets[k] = neighbours
			for p: int in streets[k]:
				if seen.has(p):
					continue
				seen[p] = true
				queue.append(p)
		if first == queue.size():
			break
	return choices


static func _graph(w: World) -> Dictionary:
	var signature := Vector3i(w.road_version,w.next_bid,w.buildings.size())
	var cached: Dictionary = w.get_meta(CACHE,{})
	if cached.get("signature",Vector3i(-1,-1,-1)) == signature:
		return cached
	var workplaces := {}
	var independent: Array[Building] = []
	var houses: Array[Building] = []
	for job: Building in w.buildings.values():
		if job.def.is_house():
			houses.append(job)
		if job.def.workers<=0:
			continue
		if job.access.x >= 0:
			workplaces.get_or_add(w.idx(job.access.x,job.access.y),[]).append(job)
		elif not job.def.needs_road:
			independent.append(job)
	var graph := {}
	var entrances := {}
	var streets := {}
	var nearby := {}
	var markets := {}
	for home in houses:
		if home.access.x < 0:
			continue
		var start := w.idx(home.access.x,home.access.y)
		if not entrances.has(start):
			entrances[start] = _visit(w,start,workplaces,streets)
		var choices: Array = entrances[start]
		if not independent.is_empty():
			choices = choices.duplicate()
			for job in independent:
				var distance := commute(w,home,job)
				if distance >= 0 and distance <= LIMIT:
					choices.append([job,distance])
		var reachable := {}
		var food: Array[Building] = []
		for pair: Array in choices:
			var job: Building = pair[0]
			reachable[job.id] = pair[1]
			if pair[1]<=WalkerSys.Home.SHOP_LIMIT and job.def.service=="food":
				food.append(job)
			var cat := job.def.cat
			if not graph.has(cat):
				var bands := []
				for i in LIMIT+1:
					bands.append([])
				graph[cat] = bands
			var band: Array = graph[cat][pair[1]]
			band.append(home)
			band.append(job)
		nearby[home.id] = reachable
		markets[home.id] = food
	cached = {"signature":signature,"graph":graph,"nearby":nearby,"markets":markets}
	w.set_meta(CACHE,cached)
	return cached


## Potential moves, including vacant lots. A closed shop cannot promise work,
## but a newly built market can attract the first family to staff it.
static func settlement_scores(w: World) -> Dictionary:
	var scores := {}
	var roads := _graph(w)
	var vacancies := {}
	for id in roads.nearby:
		var score := 0
		for job_id in roads.nearby[id]:
			if not vacancies.has(job_id):
				var job: Building = w.buildings[job_id]
				vacancies[job_id] = capacity(job)>job.staff
			if vacancies[job_id]:
				score = 2
				break
		for market: Building in roads.markets[id]:
			if not market.paused:
				score += 1
				break
		scores[id] = score
	return scores


## Keep the city-wide labour fraction exact even when many homes have odd
## populations. Award leftover workers to the largest remainders, then by ID.
static func _workers(w: World, homes: Array[Building]) -> Dictionary:
	var left := {}
	var remainder := {}
	var allocated := 0
	for h in homes:
		var raw := h.pop*roundi(Balance.WORKER_RATIO*100)
		var whole := raw/100
		left[h.id] = whole
		allocated += whole
		if raw%100:
			remainder.get_or_add(raw%100,[]).append(h.id)
	var extra := w.workforce-allocated
	for r in range(99,0,-1):
		if extra<=0:
			break
		for id in remainder.get(r,[]):
			left[id] += 1
			extra -= 1
			if extra<=0:
				break
	return left


static func assign(w: World) -> void:
	w.labor_dirty = false
	var homes: Array[Building] = []
	var sites: Array[Building] = []
	var old := {}
	var limits := {}
	w.pop = 0
	w.jobs = 0
	w.employed = 0
	for b: Building in w.buildings.values():
		if b.def.is_house():
			w.pop += b.pop
			homes.append(b)
			old[b.id] = b.ledger.get("jobs",{})
			b.ledger.jobs = {}
		elif b.def.workers>0:
			sites.append(b)
			b.staff = 0
			limits[b.id] = capacity(b)
			w.jobs += int(limits[b.id])
			b.ledger.skill = 0.0
			b.ledger.absence = 0.0
	w.workforce = floori(w.pop*Balance.WORKER_RATIO)
	if w.workforce == 0 or w.jobs == 0:
		return
	var free := _workers(w,homes)
	var roads := _graph(w)
	var graph: Dictionary = roads.graph
	# Check only actual contracts for the retention pass, not every vacancy.
	var contracts := {}
	for h in homes:
		var reach: Dictionary = roads.nearby.get(h.id,{})
		for id in old[h.id]:
			var job_id := int(id)
			if not reach.has(job_id):
				continue
			var site: Building = w.buildings[job_id]
			var cat := site.def.cat
			if not contracts.has(cat):
				var bands := []
				for d in LIMIT+1:
					bands.append([])
				contracts[cat] = bands
			var band: Array = contracts[cat][reach[job_id]]
			band.append(h)
			band.append(site)
	var priority := w.labor_priority.duplicate()
	for cat in graph:
		if not priority.has(cat):
			priority.append(cat)
	for cat in priority:
		if not graph.has(cat):
			continue
		# Retain valid contracts first. For vacancies prefer a first income
		# per household, then fill additional jobs, shortest commute first.
		for pass_id in 3:
			var source: Array = contracts.get(cat,[]) if pass_id==0 else graph[cat]
			for band: Array in source:
				if w.employed>=w.workforce:
					break
				for i in range(0,band.size(),2):
					var home: Building = band[i]
					if free[home.id]<=0:
						continue
					var job: Building = band[i+1]
					var n := mini(free[home.id],int(limits[job.id])-job.staff)
					if n<=0:
						continue
					var id := str(job.id)
					if pass_id==0:
						n = mini(n,old[home.id].get(id,0))
					elif pass_id==1:
						n = 1 if home.ledger.jobs.is_empty() else 0
					if n<=0:
						continue
					var jobs: Dictionary = home.ledger.jobs
					jobs[id] = int(jobs.get(id,0))+n
					free[home.id] -= n
					job.staff += n
					w.employed += n
					if home.svc.has("edu"):
						job.ledger.skill += n
					# Expected lost worker-days. Never draw RNG or pay a second wage.
					var absence := 0.0 if home.svc.has("health") else 0.06
					if home.hungry_days>5:
						absence += 0.12
					job.ledger.absence += n*absence
	for job in sites:
		if job.staff>0:
			job.ledger.skill /= job.staff
			job.ledger.absence /= job.staff
