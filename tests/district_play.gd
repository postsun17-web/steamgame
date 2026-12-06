extends "res://tests/campaign_play.gd"
## Paid construction and normal service walkers on Cheonghaejin's second map.
func _init() -> void:
	_street.call_deferred()

func _street() -> void:
	var w := Scenario.new_game(CampaignDB.start_opts("korea_silla_2","청해진"))
	# Keep households employed long enough to supply the landmark district.
	w.wage = 24
	w.tax_rate = 2
	for i in 8:
		_place(w,"house",w.start)
	for kind in ["guardpost","clinic","well","firehouse","well","ranch","ranch","ranch","weaver","weaver","lumber","tradepost"]:
		_place(w,kind,w.start)
	TradeSys.set_policy(w,"rice",TradeSys.MODE_IMPORT,600)
	var chosen := -1
	for m in 32:
		CivicSys.order(w,0)
		for i in Balance.DAYS_PER_MONTH*Balance.TICKS_PER_DAY:
			if i % (10*Balance.TICKS_PER_DAY)==0 and w.food_stock()<350:
				CivicSys.order(w,0)
			if not w.decision.is_empty():
				EventSys.choose(w,0 if w.decision.kind=="district" else EventSys.default_choice(w))
			w.step()
		for d: Dictionary in w.districts.values():
			print(m+1," market ",d.id," size ",d.plots," pop ",d.pop," food ",d.food," water ",d.water," health ",d.health," stage ",d.stage," streak ",d.streak," fame ",d.fame)
			if chosen<0 and World.District.choose(w,d.id,"life"):
				chosen = d.id
			if d.stage==5:
				print("Cheonghaejin landmark reached in month ",m+1)
				quit(0)
				return
	quit(1)
