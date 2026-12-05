class_name EventDB
extends RefCounted
## Choice events. Pure data: EventSys decides when one happens and applies the effects.
##
## An event is a short situation with two or three choices; picking a choice draws one of
## its outcomes by weight and applies that outcome's effects. The words live in
## i18n/events.tsv under the keys returned by title_key() / text_key() / choice_key() /
## outcome_key(), in the same order as DATA.
##
## Event (every key except `id` and `choices` is optional):
##   id        lower_snake_case, unique
##   weight    relative chance among the eligible events, 1..20 (default 10)
##   cooldown  months before it may come again; 0 = happens once only
##   when      conditions, ALL of which must hold:
##     pop_min / pop_max        residents
##     months_min               months since the city was founded
##     season                   [0 spring, 1 summer, 2 autumn, 3 winter]
##     nation                   ["korea" | "china" | "japan"]
##     setting                  stage ids (see SettingDB)
##     era_min / era_max        0 ancient, 1 medieval, 2 early modern, 3 late
##     has                      at least one of EACH listed building stands
##     lacks                    none of the listed buildings stands
##     money_min / money_max    coins in the treasury
##     mood_min / mood_max      public mood, 0..100
##     stock                    {good: units} in the storehouses
##     troops_min / ships_min   soldiers under arms / trade ships owned
##     favor_min / favor_max    standing with the court, 0..100
##     threat_min               how hard raiders press in this game, 0..3
##     flag / no_flag           a story flag that must / must not be set
##   choices   2 or 3 of:
##     cost      coins needed, and paid, to pick the choice
##     need      {good: units} needed, and handed over
##     outcomes  one is drawn; `p` is its relative weight (left out when there is only one)
##       fx      effects, possibly empty:
##         money, mood, favor, pop       +/- coins, mood points, court standing, residents
##         goods                         {good: +/- units}
##         tools, weapons, materials     +/- farm tools, weapons, building materials
##         soldiers                      +/- soldiers
##         burn                          n buildings lost to fire
##         raid                          1 = the raiders come sooner
##         flag / unflag                 set / clear a story flag
##
## Story flags tie two events into a chain: a choice in the first sets the flag, the second
## requires it and every one of its outcomes clears it again.
##   dike_weak          dike_cracks      -> dike_breaks
##   merchant_helped    lost_merchant    -> merchant_returns
##   bell_cast          bell_casting     -> bell_ceremony
##   scholar_sponsored  talented_child   -> scholar_returns
##   refugees_settled   refugees         -> refugees_gratitude
##   raider_spared      captured_raider  -> raider_warning
##   venture_backed     voyage_backer    -> venture_returns
##   court_promise      court_commission -> court_collects
## The two halves of a chain sit in seasons that do not touch, so the second can never
## follow the first within the same month or two.
##
## Every event keeps at least one choice that costs nothing, so the player is never stuck.

const DATA: Array[Dictionary] = [
	# ==== General events (any nation, any stage) =========================================

	# ---- Harvest and farming ------------------------------------------------------------
	{"id": "bumper_harvest", "weight": 10, "cooldown": 48,
		"when": {"season": [2], "has": ["paddy"], "pop_min": 60},
		"choices": [
			{"outcomes": [{"fx": {"goods": {"rice": 120}}}]},
			{"outcomes": [{"fx": {"goods": {"rice": 40}, "mood": 4}}]},
			{"outcomes": [{"fx": {"money": 380}}]},
		]},
	{"id": "locust_swarm", "weight": 8, "cooldown": 72,
		"when": {"season": [1, 2], "has": ["paddy"], "months_min": 12, "stock": {"rice": 100}},
		"choices": [
			{"outcomes": [
				{"p": 60, "fx": {"goods": {"rice": -30}, "money": -100}},
				{"p": 40, "fx": {"goods": {"rice": -90}, "money": -100, "mood": -2}},
			]},
			{"need": {"wood": 40}, "outcomes": [{"fx": {"goods": {"rice": -20}}}]},
		]},
	{"id": "new_seed", "weight": 8, "cooldown": 96,
		"when": {"season": [3, 0], "has": ["paddy"]},
		"choices": [
			{"cost": 250, "outcomes": [
				{"p": 70, "fx": {"goods": {"rice": 150}}},
				{"p": 30, "fx": {"goods": {"rice": 40}}},
			]},
			{"outcomes": [
				{"p": 50, "fx": {"goods": {"rice": 40}}},
				{"p": 50, "fx": {}},
			]},
		]},
	{"id": "drought", "weight": 8, "cooldown": 60,
		"when": {"season": [1], "has": ["paddy"], "lacks": ["reservoir"], "months_min": 12},
		"choices": [
			{"outcomes": [{"fx": {"goods": {"rice": -50}, "mood": -2}}]},
			{"cost": 300, "outcomes": [{"fx": {"goods": {"rice": -10}, "mood": 1}}]},
			{"need": {"rice": 20}, "outcomes": [
				{"p": 40, "fx": {"mood": 3}},
				{"p": 60, "fx": {"goods": {"rice": -60}, "mood": -1}},
			]},
		]},
	{"id": "wild_boars", "weight": 8, "cooldown": 60,
		"when": {"season": [1, 2], "pop_max": 500},
		"choices": [
			{"outcomes": [
				{"p": 65, "fx": {"goods": {"meat": 40}, "mood": 1}},
				{"p": 35, "fx": {"goods": {"rice": -40}, "mood": -1}},
			]},
			{"need": {"wood": 30}, "outcomes": [{"fx": {"mood": 2}}]},
			{"outcomes": [{"fx": {"goods": {"rice": -10}}}]},
		]},

	# ---- Fishing and the sea ------------------------------------------------------------
	{"id": "great_shoal", "weight": 10, "cooldown": 48,
		"when": {"season": [0, 2], "has": ["fishery"]},
		"choices": [
			{"outcomes": [
				{"p": 75, "fx": {"goods": {"fish": 130}}},
				{"p": 25, "fx": {"goods": {"fish": 50}}},
			]},
			{"outcomes": [{"fx": {"money": 400}}]},
			{"outcomes": [{"fx": {"goods": {"fish": 40}, "mood": 4}}]},
		]},
	{"id": "whale_ashore", "weight": 5, "cooldown": 0,
		"when": {"has": ["fishery"], "pop_max": 1500},
		"choices": [
			{"outcomes": [{"fx": {"goods": {"meat": 90}, "money": 150, "mood": -2}}]},
			{"outcomes": [
				{"p": 60, "fx": {"mood": 4}},
				{"p": 40, "fx": {"mood": 1}},
			]},
		]},
	{"id": "storm_at_sea", "weight": 8, "cooldown": 60,
		"when": {"season": [1, 2, 3], "has": ["fishery"], "pop_min": 50},
		"choices": [
			{"outcomes": [
				{"p": 60, "fx": {"mood": 4}},
				{"p": 40, "fx": {"pop": -8, "mood": -2}},
			]},
			{"outcomes": [
				{"p": 50, "fx": {"mood": 1}},
				{"p": 50, "fx": {"pop": -5, "mood": -2}},
			]},
		]},
	{"id": "drifting_cargo", "weight": 8, "cooldown": 72,
		"when": {"season": [1, 2], "has": ["dock"]},
		"choices": [
			{"outcomes": [
				{"p": 65, "fx": {"goods": {"cloth": 20, "pottery": 15}}},
				{"p": 35, "fx": {"goods": {"cloth": 20, "pottery": 15}, "favor": -3}},
			]},
			{"outcomes": [
				{"p": 60, "fx": {"money": 250, "favor": 2}},
				{"p": 40, "fx": {"goods": {"cloth": 10}}},
			]},
			{"outcomes": [{"fx": {"mood": 3}}]},
		]},

	# ---- Weather and seasons ------------------------------------------------------------
	{"id": "typhoon", "weight": 8, "cooldown": 48,
		"when": {"season": [1, 2], "months_min": 6},
		"choices": [
			{"outcomes": [
				{"p": 50, "fx": {"money": -150, "goods": {"rice": -30}}},
				{"p": 50, "fx": {"money": -350, "goods": {"rice": -60}, "mood": -2}},
			]},
			{"cost": 300, "outcomes": [
				{"p": 75, "fx": {"mood": 1}},
				{"p": 25, "fx": {"money": -150}},
			]},
		]},
	{"id": "harsh_winter", "weight": 8, "cooldown": 60,
		"when": {"season": [3], "pop_min": 80},
		"choices": [
			{"need": {"wood": 60}, "outcomes": [{"fx": {"mood": 3}}]},
			{"cost": 250, "outcomes": [{"fx": {"mood": 2}}]},
			{"outcomes": [
				{"p": 50, "fx": {"mood": -2}},
				{"p": 50, "fx": {"mood": -4, "pop": -6}},
			]},
		]},
	{"id": "mild_winter", "weight": 8, "cooldown": 60,
		"when": {"season": [3], "months_min": 12},
		"choices": [
			{"outcomes": [{"fx": {"materials": 15}}]},
			{"outcomes": [{"fx": {"mood": 3}}]},
			{"outcomes": [{"fx": {"goods": {"wood": 60}, "mood": -1}}]},
		]},
	{"id": "dike_cracks", "weight": 8, "cooldown": 96,
		"when": {"season": [2, 3], "has": ["paddy"], "months_min": 24, "no_flag": "dike_weak"},
		"choices": [
			{"cost": 350, "outcomes": [{"fx": {"mood": 1}}]},
			{"need": {"wood": 50}, "outcomes": [
				{"p": 70, "fx": {}},
				{"p": 30, "fx": {"flag": "dike_weak"}},
			]},
			{"outcomes": [{"fx": {"flag": "dike_weak"}}]},
		]},
	{"id": "dike_breaks", "weight": 20, "cooldown": 12,
		"when": {"flag": "dike_weak", "season": [1]},
		"choices": [
			{"outcomes": [
				{"p": 50, "fx": {"goods": {"rice": -40}, "mood": 1, "unflag": "dike_weak"}},
				{"p": 50, "fx": {"goods": {"rice": -100}, "money": -200, "unflag": "dike_weak"}},
			]},
			{"outcomes": [{"fx": {"goods": {"rice": -60}, "mood": -1, "unflag": "dike_weak"}}]},
		]},

	# ---- Trade and merchants ------------------------------------------------------------
	{"id": "lost_merchant", "weight": 10, "cooldown": 0,
		"when": {"season": [2], "pop_min": 80, "no_flag": "merchant_helped"},
		"choices": [
			{"cost": 200, "outcomes": [{"fx": {"flag": "merchant_helped", "mood": 1}}]},
			{"outcomes": [
				{"p": 60, "fx": {"money": 80}},
				{"p": 40, "fx": {"mood": -1}},
			]},
			{"outcomes": [{"fx": {}}]},
		]},
	{"id": "merchant_returns", "weight": 20, "cooldown": 0,
		"when": {"flag": "merchant_helped", "season": [0, 1]},
		"choices": [
			{"outcomes": [{"fx": {"goods": {"silk": 8, "tea": 15}, "unflag": "merchant_helped"}}]},
			{"outcomes": [
				{"p": 70, "fx": {"money": 700, "mood": 2, "unflag": "merchant_helped"}},
				{"p": 30, "fx": {"money": 250, "unflag": "merchant_helped"}},
			]},
			{"outcomes": [{"fx": {"pop": 20, "tools": 5, "unflag": "merchant_helped"}}]},
		]},
	{"id": "merchant_fair", "weight": 10, "cooldown": 48,
		"when": {"season": [0, 1, 2], "has": ["market"], "pop_min": 150},
		"choices": [
			{"outcomes": [{"fx": {"money": 300, "mood": 1}}]},
			{"outcomes": [{"fx": {"mood": 3, "pop": 8}}]},
			{"cost": 350, "outcomes": [{"fx": {"goods": {"spice": 10, "silk": 5}}}]},
		]},
	{"id": "grain_hoarders", "weight": 8, "cooldown": 72,
		"when": {"season": [0, 1], "has": ["market"], "pop_min": 300},
		"choices": [
			{"outcomes": [
				{"p": 60, "fx": {"mood": 3, "money": -150}},
				{"p": 40, "fx": {"mood": -1, "money": -150}},
			]},
			{"need": {"rice": 80}, "outcomes": [{"fx": {"mood": 4}}]},
			{"outcomes": [
				{"p": 50, "fx": {"money": 200, "mood": -3}},
				{"p": 50, "fx": {"mood": -1}},
			]},
		]},
	{"id": "false_measures", "weight": 8, "cooldown": 72,
		"when": {"has": ["market"], "pop_min": 250},
		"choices": [
			{"cost": 150, "outcomes": [
				{"p": 70, "fx": {"money": 300, "mood": 2}},
				{"p": 30, "fx": {"mood": 1}},
			]},
			{"outcomes": [{"fx": {"money": 150, "mood": -1}}]},
			{"outcomes": [
				{"p": 50, "fx": {"mood": 2}},
				{"p": 50, "fx": {"mood": -3}},
			]},
		]},

	# ---- Craftsmen and workshops --------------------------------------------------------
	{"id": "master_potter", "weight": 6, "cooldown": 120,
		"when": {"has": ["pottery"], "pop_min": 150},
		"choices": [
			{"cost": 300, "outcomes": [{"fx": {"goods": {"pottery": 40}, "pop": 5}}]},
			{"outcomes": [
				{"p": 70, "fx": {"goods": {"pottery": 25}, "mood": 1}},
				{"p": 30, "fx": {"goods": {"pottery": 10}}},
			]},
			{"cost": 150, "outcomes": [{"fx": {"favor": 4}}]},
		]},
	{"id": "workshop_fire", "weight": 6, "cooldown": 72,
		"when": {"has": ["smithy"], "lacks": ["firehouse"], "months_min": 12},
		"choices": [
			{"outcomes": [{"fx": {"materials": -15, "mood": -1}}]},
			{"outcomes": [
				{"p": 55, "fx": {"mood": 2}},
				{"p": 45, "fx": {"burn": 1, "mood": -2}},
			]},
		]},
	{"id": "smiths_demand", "weight": 8, "cooldown": 72,
		"when": {"has": ["smithy"], "pop_min": 250},
		"choices": [
			{"cost": 250, "outcomes": [{"fx": {"mood": 3, "tools": 5}}]},
			{"need": {"rice": 70}, "outcomes": [{"fx": {"mood": 2}}]},
			{"outcomes": [
				{"p": 50, "fx": {"mood": -2}},
				{"p": 50, "fx": {"mood": -3, "tools": -4, "pop": -5}},
			]},
		]},

	# ---- Religion and festivals ---------------------------------------------------------
	{"id": "bell_casting", "weight": 8, "cooldown": 0,
		"when": {"season": [0, 1], "has": ["temple"], "pop_min": 200, "no_flag": "bell_cast"},
		"choices": [
			{"cost": 300, "outcomes": [{"fx": {"flag": "bell_cast", "mood": 1}}]},
			{"need": {"iron": 20}, "outcomes": [{"fx": {"flag": "bell_cast", "mood": 1}}]},
			{"outcomes": [{"fx": {"mood": -1}}]},
		]},
	{"id": "bell_ceremony", "weight": 20, "cooldown": 0,
		"when": {"flag": "bell_cast", "season": [3]},
		"choices": [
			{"cost": 200, "outcomes": [{"fx": {"mood": 6, "favor": 2, "unflag": "bell_cast"}}]},
			{"outcomes": [{"fx": {"mood": 3, "unflag": "bell_cast"}}]},
			{"outcomes": [
				{"p": 65, "fx": {"money": 350, "mood": 2, "unflag": "bell_cast"}},
				{"p": 35, "fx": {"money": -100, "mood": 1, "unflag": "bell_cast"}},
			]},
		]},
	{"id": "pilgrims", "weight": 8, "cooldown": 60,
		"when": {"season": [0, 2], "has": ["temple"], "pop_min": 100},
		"choices": [
			{"need": {"rice": 40}, "outcomes": [{"fx": {"mood": 3, "favor": 1}}]},
			{"outcomes": [{"fx": {"money": 250}}]},
			{"outcomes": [
				{"p": 50, "fx": {"pop": 8, "mood": 2}},
				{"p": 50, "fx": {}},
			]},
		]},

	# ---- Learning and culture -----------------------------------------------------------
	{"id": "talented_child", "weight": 8, "cooldown": 0,
		"when": {"season": [0], "has": ["school"], "pop_min": 150, "no_flag": "scholar_sponsored"},
		"choices": [
			{"cost": 300, "outcomes": [{"fx": {"flag": "scholar_sponsored", "mood": 1}}]},
			{"outcomes": [
				{"p": 60, "fx": {"money": 100, "mood": 1}},
				{"p": 40, "fx": {"mood": -1}},
			]},
			{"outcomes": [{"fx": {}}]},
		]},
	{"id": "scholar_returns", "weight": 12, "cooldown": 0,
		"when": {"flag": "scholar_sponsored", "season": [2, 3]},
		"choices": [
			{"outcomes": [{"fx": {"favor": 6, "unflag": "scholar_sponsored"}}]},
			{"outcomes": [{"fx": {"mood": 4, "pop": 8, "unflag": "scholar_sponsored"}}]},
		]},
	{"id": "mocking_verses", "weight": 8, "cooldown": 96,
		"when": {"pop_min": 300, "months_min": 24, "mood_max": 65},
		"choices": [
			{"outcomes": [
				{"p": 70, "fx": {"mood": 2}},
				{"p": 30, "fx": {"mood": 1, "favor": -2}},
			]},
			{"outcomes": [{"fx": {"favor": 2, "mood": -2}}]},
			{"outcomes": [
				{"p": 50, "fx": {"mood": 4}},
				{"p": 50, "fx": {"mood": -2}},
			]},
		]},

	# ---- Crime and justice --------------------------------------------------------------
	{"id": "granary_thief", "weight": 8, "cooldown": 72,
		"when": {"has": ["granary"], "pop_min": 100},
		"choices": [
			{"outcomes": [{"fx": {"favor": 2, "mood": -2}}]},
			{"outcomes": [
				{"p": 70, "fx": {"mood": 3, "goods": {"rice": -10}}},
				{"p": 30, "fx": {"goods": {"rice": -50}}},
			]},
			{"outcomes": [{"fx": {"materials": 8}}]},
		]},
	{"id": "road_bandits", "weight": 8, "cooldown": 60,
		"when": {"pop_min": 150, "months_min": 18},
		"choices": [
			{"outcomes": [
				{"p": 60, "fx": {"mood": 3, "money": 100}},
				{"p": 40, "fx": {"pop": -5, "mood": -2}},
			]},
			{"cost": 250, "outcomes": [{"fx": {"mood": 1}}]},
			{"outcomes": [{"fx": {"money": -150, "mood": -1}}]},
		]},

	# ---- Health -------------------------------------------------------------------------
	{"id": "fever_outbreak", "weight": 8, "cooldown": 60,
		"when": {"season": [1, 2], "pop_min": 150, "lacks": ["clinic"]},
		"choices": [
			{"outcomes": [
				{"p": 70, "fx": {"mood": -2}},
				{"p": 30, "fx": {"mood": -2, "pop": -6}},
			]},
			{"cost": 350, "outcomes": [
				{"p": 80, "fx": {"mood": 2}},
				{"p": 20, "fx": {"pop": -5}},
			]},
			{"outcomes": [
				{"p": 40, "fx": {}},
				{"p": 60, "fx": {"pop": -15, "mood": -3}},
			]},
		]},
	{"id": "foul_well", "weight": 8, "cooldown": 72,
		"when": {"has": ["well"], "pop_min": 80},
		"choices": [
			{"cost": 200, "outcomes": [{"fx": {"mood": 1}}]},
			{"outcomes": [
				{"p": 60, "fx": {}},
				{"p": 40, "fx": {"pop": -8, "mood": -2}},
			]},
			{"outcomes": [{"fx": {"mood": -2}}]},
		]},

	# ---- Migrants and refugees ----------------------------------------------------------
	{"id": "refugees", "weight": 8, "cooldown": 120,
		"when": {"season": [3], "months_min": 12, "no_flag": "refugees_settled"},
		"choices": [
			{"need": {"rice": 80}, "outcomes": [{"fx": {"pop": 25, "flag": "refugees_settled"}}]},
			{"outcomes": [
				{"p": 50, "fx": {"pop": 15, "mood": -2}},
				{"p": 50, "fx": {"pop": 6, "mood": -3}},
			]},
			{"outcomes": [{"fx": {"mood": -1}}]},
		]},
	{"id": "refugees_gratitude", "weight": 20, "cooldown": 12,
		"when": {"flag": "refugees_settled", "season": [2]},
		"choices": [
			{"outcomes": [{"fx": {"goods": {"rice": 100}, "mood": 2, "unflag": "refugees_settled"}}]},
			{"outcomes": [{"fx": {"pop": 20, "mood": 3, "unflag": "refugees_settled"}}]},
		]},
	{"id": "skilled_migrants", "weight": 8, "cooldown": 72,
		"when": {"pop_min": 60, "pop_max": 1200, "mood_min": 55},
		"choices": [
			{"cost": 200, "outcomes": [{"fx": {"pop": 15, "tools": 5}}]},
			{"outcomes": [
				{"p": 60, "fx": {"pop": 10}},
				{"p": 40, "fx": {}},
			]},
		]},

	# ---- Officials and taxes ------------------------------------------------------------
	{"id": "court_inspector", "weight": 8, "cooldown": 96,
		"when": {"months_min": 24, "pop_min": 200},
		"choices": [
			{"outcomes": [
				{"p": 60, "fx": {"favor": 3}},
				{"p": 40, "fx": {"money": -250, "favor": 1}},
			]},
			{"cost": 250, "outcomes": [
				{"p": 75, "fx": {"favor": 6}},
				{"p": 25, "fx": {"favor": -3}},
			]},
		]},
	{"id": "dishonest_clerk", "weight": 8, "cooldown": 96,
		"when": {"has": ["taxoffice"], "pop_min": 300},
		"choices": [
			{"outcomes": [{"fx": {"money": -200, "mood": 2}}]},
			{"outcomes": [
				{"p": 60, "fx": {"money": 100}},
				{"p": 40, "fx": {"money": 100, "mood": -3}},
			]},
			{"outcomes": [{"fx": {"money": -200, "favor": 3}}]},
		]},
	{"id": "storehouse_surplus", "weight": 8, "cooldown": 96,
		"when": {"season": [3], "has": ["warehouse"], "months_min": 24},
		"choices": [
			{"outcomes": [{"fx": {"money": 350}}]},
			{"outcomes": [{"fx": {"mood": 4}}]},
			{"outcomes": [{"fx": {"favor": 4}}]},
		]},

	# ---- The garrison and raiders -------------------------------------------------------
	{"id": "strange_sails", "weight": 8, "cooldown": 60,
		"when": {"threat_min": 1, "has": ["dock"], "months_min": 24},
		"choices": [
			{"cost": 200, "outcomes": [{"fx": {"mood": 1}}]},
			{"outcomes": [
				{"p": 50, "fx": {"mood": 3}},
				{"p": 50, "fx": {"raid": 1, "pop": -5}},
			]},
			{"outcomes": [
				{"p": 60, "fx": {}},
				{"p": 40, "fx": {"raid": 1}},
			]},
		]},
	{"id": "captured_raider", "weight": 8, "cooldown": 120,
		"when": {"threat_min": 1, "troops_min": 5, "season": [2, 3], "no_flag": "raider_spared"},
		"choices": [
			{"outcomes": [{"fx": {"materials": 10}}]},
			{"outcomes": [{"fx": {"flag": "raider_spared", "mood": -1}}]},
			{"outcomes": [{"fx": {"favor": 2}}]},
		]},
	{"id": "raider_warning", "weight": 20, "cooldown": 12,
		"when": {"flag": "raider_spared", "threat_min": 1, "season": [1]},
		"choices": [
			{"cost": 250, "outcomes": [{"fx": {"weapons": 8, "soldiers": 3, "unflag": "raider_spared"}}]},
			{"outcomes": [
				{"p": 65, "fx": {"soldiers": 5, "mood": -1, "unflag": "raider_spared"}},
				{"p": 35, "fx": {"soldiers": 2, "money": -150, "unflag": "raider_spared"}},
			]},
			{"outcomes": [
				{"p": 50, "fx": {"unflag": "raider_spared"}},
				{"p": 50, "fx": {"raid": 1, "unflag": "raider_spared"}},
			]},
		]},
	{"id": "garrison_grumbles", "weight": 8, "cooldown": 60,
		"when": {"troops_min": 10},
		"choices": [
			{"cost": 300, "outcomes": [{"fx": {"soldiers": 2, "mood": 1}}]},
			{"need": {"rice": 60}, "outcomes": [{"fx": {"mood": 1}}]},
			{"outcomes": [
				{"p": 50, "fx": {}},
				{"p": 50, "fx": {"soldiers": -4, "mood": -1}},
			]},
		]},
	{"id": "veteran_drillmaster", "weight": 6, "cooldown": 96,
		"when": {"has": ["barracks"], "pop_min": 200},
		"choices": [
			{"cost": 250, "outcomes": [{"fx": {"soldiers": 4, "weapons": 4}}]},
			{"outcomes": [
				{"p": 60, "fx": {"soldiers": 3, "mood": 1}},
				{"p": 40, "fx": {"mood": -1}},
			]},
		]},

	# ---- Ships and voyages --------------------------------------------------------------
	{"id": "voyage_backer", "weight": 8, "cooldown": 96,
		"when": {"season": [0], "has": ["dock"], "pop_min": 200, "money_min": 600, "no_flag": "venture_backed"},
		"choices": [
			{"cost": 500, "outcomes": [{"fx": {"flag": "venture_backed"}}]},
			{"need": {"pottery": 25}, "outcomes": [{"fx": {"flag": "venture_backed"}}]},
			{"outcomes": [{"fx": {}}]},
		]},
	{"id": "venture_returns", "weight": 20, "cooldown": 12,
		"when": {"flag": "venture_backed", "season": [2, 3]},
		"choices": [
			{"outcomes": [
				{"p": 55, "fx": {"money": 900, "unflag": "venture_backed"}},
				{"p": 30, "fx": {"money": 550, "unflag": "venture_backed"}},
				{"p": 15, "fx": {"money": 150, "unflag": "venture_backed"}},
			]},
			{"outcomes": [
				{"p": 60, "fx": {"goods": {"spice": 14, "silk": 6}, "unflag": "venture_backed"}},
				{"p": 40, "fx": {"goods": {"tea": 15}, "unflag": "venture_backed"}},
			]},
		]},
	{"id": "ship_overdue", "weight": 8, "cooldown": 60,
		"when": {"ships_min": 1, "season": [1, 2, 3]},
		"choices": [
			{"cost": 150, "outcomes": [
				{"p": 60, "fx": {"mood": 2}},
				{"p": 40, "fx": {"money": -100}},
			]},
			{"outcomes": [
				{"p": 50, "fx": {}},
				{"p": 50, "fx": {"money": -350, "mood": -1}},
			]},
		]},
	{"id": "new_hull", "weight": 6, "cooldown": 96,
		"when": {"has": ["shipyard"], "pop_min": 300},
		"choices": [
			{"cost": 400, "outcomes": [
				{"p": 65, "fx": {"money": 900, "mood": 1}},
				{"p": 35, "fx": {"materials": 10}},
			]},
			{"outcomes": [{"fx": {}}]},
		]},

	# ---- Court requests and envoys ------------------------------------------------------
	{"id": "court_levy", "weight": 8, "cooldown": 72,
		"when": {"months_min": 24, "pop_min": 200, "stock": {"rice": 150}, "favor_max": 90},
		"choices": [
			{"need": {"rice": 120}, "outcomes": [{"fx": {"favor": 6}}]},
			{"cost": 350, "outcomes": [{"fx": {"favor": 4}}]},
			{"outcomes": [
				{"p": 40, "fx": {"favor": -2}},
				{"p": 60, "fx": {"favor": -6}},
			]},
		]},
	{"id": "court_commission", "weight": 8, "cooldown": 96,
		"when": {"season": [0, 1], "months_min": 24, "pop_min": 250, "no_flag": "court_promise"},
		"choices": [
			{"need": {"cloth": 30}, "outcomes": [{"fx": {"favor": 6}}]},
			{"outcomes": [{"fx": {"flag": "court_promise", "favor": 1}}]},
			{"outcomes": [{"fx": {"favor": -4}}]},
		]},
	{"id": "court_collects", "weight": 20, "cooldown": 12,
		"when": {"flag": "court_promise", "season": [3]},
		"choices": [
			{"need": {"cloth": 30}, "outcomes": [{"fx": {"favor": 5, "unflag": "court_promise"}}]},
			{"cost": 700, "outcomes": [{"fx": {"favor": 3, "unflag": "court_promise"}}]},
			{"outcomes": [{"fx": {"favor": -8, "unflag": "court_promise"}}]},
		]},
	{"id": "court_reward", "weight": 6, "cooldown": 120,
		"when": {"favor_min": 65, "months_min": 36},
		"choices": [
			{"outcomes": [{"fx": {"goods": {"silk": 8}, "money": 200}}]},
			{"outcomes": [{"fx": {"money": 600}}]},
			{"outcomes": [{"fx": {"soldiers": 4, "pop": 10}}]},
		]},

	# ---- Everyday life ------------------------------------------------------------------
	{"id": "boundary_quarrel", "weight": 10, "cooldown": 60,
		"when": {"pop_min": 40},
		"choices": [
			{"cost": 80, "outcomes": [{"fx": {"mood": 2}}]},
			{"outcomes": [
				{"p": 50, "fx": {"mood": 1}},
				{"p": 50, "fx": {"mood": -2}},
			]},
			{"outcomes": [
				{"p": 60, "fx": {"mood": 1}},
				{"p": 40, "fx": {"mood": -1, "pop": -5}},
			]},
		]},
	{"id": "wedding_feast", "weight": 10, "cooldown": 48,
		"when": {"season": [0, 2], "pop_min": 60},
		"choices": [
			{"cost": 150, "outcomes": [{"fx": {"mood": 4}}]},
			{"need": {"cloth": 10}, "outcomes": [{"fx": {"mood": 3}}]},
			{"outcomes": [{"fx": {"mood": 1}}]},
		]},
	{"id": "old_coins", "weight": 6, "cooldown": 180,
		"when": {"months_min": 12, "pop_min": 100},
		"choices": [
			{"outcomes": [{"fx": {"money": 400, "mood": -1}}]},
			{"outcomes": [{"fx": {"money": 200, "mood": 2}}]},
			{"outcomes": [
				{"p": 40, "fx": {"mood": 4, "favor": 1}},
				{"p": 60, "fx": {"money": 250, "mood": 1}},
			]},
		]},

	# ==== Stage events (two for each of the twelve stages) ===============================

	# ---- Unified Silla · Cheonghaejin ---------------------------------------------------
	{"id": "silla_sea_patrol", "weight": 12, "cooldown": 0,
		"when": {"setting": ["korea_silla"], "months_min": 12},
		"choices": [
			{"need": {"rice": 80}, "outcomes": [{"fx": {"favor": 4, "money": 200}}]},
			{"outcomes": [
				{"p": 60, "fx": {"soldiers": 3, "mood": 2}},
				{"p": 40, "fx": {"goods": {"fish": -40}, "mood": -1}},
			]},
			{"outcomes": [{"fx": {"favor": -2}}]},
		]},
	{"id": "silla_tang_quarter", "weight": 12, "cooldown": 96,
		"when": {"setting": ["korea_silla"], "has": ["dock"], "pop_min": 120},
		"choices": [
			{"need": {"pottery": 30}, "outcomes": [
				{"p": 75, "fx": {"money": 900}},
				{"p": 25, "fx": {"money": 400}},
			]},
			{"cost": 400, "outcomes": [{"fx": {"goods": {"silk": 6, "tea": 14}}}]},
			{"outcomes": [{"fx": {"pop": 8, "mood": 1}}]},
		]},

	# ---- Tang · Yangzhou ----------------------------------------------------------------
	{"id": "tang_grain_barges", "weight": 12, "cooldown": 96,
		"when": {"setting": ["china_tang"], "months_min": 12},
		"choices": [
			{"outcomes": [{"fx": {"favor": 5, "mood": -2}}]},
			{"outcomes": [
				{"p": 70, "fx": {"favor": 3, "goods": {"rice": 40}}},
				{"p": 30, "fx": {"favor": -2}},
			]},
			{"outcomes": [{"fx": {"favor": -3, "mood": 1}}]},
		]},
	{"id": "tang_foreign_shops", "weight": 12, "cooldown": 0,
		"when": {"setting": ["china_tang"], "has": ["market"], "pop_min": 200},
		"choices": [
			{"outcomes": [{"fx": {"money": 400, "goods": {"spice": 10}, "mood": -1}}]},
			{"outcomes": [
				{"p": 60, "fx": {"pop": 15, "goods": {"spice": 15}}},
				{"p": 40, "fx": {"pop": 5, "mood": -1}},
			]},
			{"outcomes": [{"fx": {"mood": 2}}]},
		]},

	# ---- Heian · Hakata -----------------------------------------------------------------
	{"id": "heian_embassy_ships", "weight": 12, "cooldown": 0,
		"when": {"setting": ["japan_heian"], "has": ["dock"], "months_min": 12},
		"choices": [
			{"need": {"wood": 80}, "outcomes": [{"fx": {"favor": 6}}]},
			{"need": {"rice": 80}, "outcomes": [{"fx": {"favor": 4, "mood": 1}}]},
			{"outcomes": [
				{"p": 50, "fx": {"favor": 2}},
				{"p": 50, "fx": {"favor": 1, "materials": -8}},
			]},
		]},
	{"id": "heian_korokan", "weight": 12, "cooldown": 96,
		"when": {"setting": ["japan_heian"], "pop_min": 150},
		"choices": [
			{"outcomes": [{"fx": {"favor": 3, "goods": {"silk": 5}}}]},
			{"outcomes": [
				{"p": 60, "fx": {"money": 500, "goods": {"pottery": 15}}},
				{"p": 40, "fx": {"money": 200, "favor": -5}},
			]},
			{"cost": 200, "outcomes": [{"fx": {"goods": {"tea": 15}, "mood": 2}}]},
		]},

	# ---- Goryeo · Byeongnando -----------------------------------------------------------
	{"id": "goryeo_celadon", "weight": 12, "cooldown": 96,
		"when": {"setting": ["korea_goryeo"], "has": ["pottery"]},
		"choices": [
			{"need": {"pottery": 40}, "outcomes": [{"fx": {"money": 1100}}]},
			{"need": {"pottery": 10}, "outcomes": [{"fx": {"favor": 5}}]},
			{"outcomes": [
				{"p": 60, "fx": {"money": 350}},
				{"p": 40, "fx": {}},
			]},
		]},
	{"id": "goryeo_far_west_ship", "weight": 12, "cooldown": 0,
		"when": {"setting": ["korea_goryeo"], "has": ["dock"], "pop_min": 200},
		"choices": [
			{"cost": 200, "outcomes": [{"fx": {"favor": 5, "goods": {"spice": 10}}}]},
			{"outcomes": [
				{"p": 70, "fx": {"money": 450, "goods": {"spice": 10}}},
				{"p": 30, "fx": {"money": 150}},
			]},
			{"cost": 600, "outcomes": [{"fx": {"goods": {"spice": 20, "luxury": 5}}}]},
		]},

	# ---- Song · Quanzhou ----------------------------------------------------------------
	{"id": "song_trade_office", "weight": 12, "cooldown": 0,
		"when": {"setting": ["china_song"], "has": ["dock"], "months_min": 6},
		"choices": [
			{"outcomes": [{"fx": {"favor": 4, "money": 300, "mood": -2}}]},
			{"outcomes": [
				{"p": 60, "fx": {"mood": 3, "pop": 10}},
				{"p": 40, "fx": {"mood": 1, "favor": -3}},
			]},
			{"cost": 250, "outcomes": [{"fx": {"favor": 2, "mood": 2}}]},
		]},
	{"id": "song_kaiyuan_pagoda", "weight": 12, "cooldown": 0,
		"when": {"setting": ["china_song"], "has": ["temple"], "pop_min": 250},
		"choices": [
			{"outcomes": [
				{"p": 75, "fx": {"mood": 3, "pop": 10}},
				{"p": 25, "fx": {"mood": -2, "pop": 10}},
			]},
			{"cost": 350, "outcomes": [{"fx": {"mood": 4, "favor": 2}}]},
			{"outcomes": [
				{"p": 50, "fx": {"favor": 2, "mood": 2}},
				{"p": 50, "fx": {"favor": 2, "money": -200}},
			]},
		]},

	# ---- Kamakura · Hakata --------------------------------------------------------------
	{"id": "kamakura_zen_hall", "weight": 12, "cooldown": 0,
		"when": {"setting": ["japan_kamakura"], "pop_min": 150},
		"choices": [
			{"need": {"wood": 60}, "outcomes": [{"fx": {"mood": 4, "goods": {"tea": 15}}}]},
			{"outcomes": [
				{"p": 60, "fx": {"mood": 2, "pop": 8}},
				{"p": 40, "fx": {"mood": 1}},
			]},
			{"outcomes": [
				{"p": 50, "fx": {"goods": {"tea": 25}}},
				{"p": 50, "fx": {"mood": -1}},
			]},
		]},
	{"id": "kamakura_stone_rampart", "weight": 12, "cooldown": 0,
		"when": {"setting": ["japan_kamakura"], "months_min": 24},
		"choices": [
			{"need": {"stone": 80}, "outcomes": [{"fx": {"favor": 6, "mood": 1}}]},
			{"cost": 400, "outcomes": [{"fx": {"favor": 4, "mood": 2}}]},
			{"outcomes": [{"fx": {"favor": 2, "mood": -3}}]},
		]},

	# ---- Early Joseon · Busanpo ---------------------------------------------------------
	{"id": "joseon1_trade_ships", "weight": 12, "cooldown": 72,
		"when": {"setting": ["korea_joseon1"], "has": ["dock"], "months_min": 12},
		"choices": [
			{"outcomes": [{"fx": {"favor": 3, "mood": -1}}]},
			{"need": {"cloth": 30}, "outcomes": [
				{"p": 70, "fx": {"goods": {"spice": 14, "iron": 30}}},
				{"p": 30, "fx": {"goods": {"spice": 14, "iron": 30}, "favor": -4}},
			]},
			{"need": {"rice": 50}, "outcomes": [{"fx": {"favor": 2, "mood": 2}}]},
		]},
	{"id": "joseon1_naval_timber", "weight": 12, "cooldown": 96,
		"when": {"setting": ["korea_joseon1"], "months_min": 18},
		"choices": [
			{"need": {"wood": 80}, "outcomes": [{"fx": {"soldiers": 4, "favor": 2}}]},
			{"cost": 350, "outcomes": [{"fx": {"weapons": 8, "favor": 3}}]},
			{"outcomes": [
				{"p": 50, "fx": {}},
				{"p": 50, "fx": {"favor": -3}},
			]},
		]},

	# ---- Ming · Ningbo ------------------------------------------------------------------
	{"id": "ming_rival_missions", "weight": 12, "cooldown": 0,
		"when": {"setting": ["china_ming"], "has": ["dock"], "months_min": 12},
		"choices": [
			{"outcomes": [
				{"p": 60, "fx": {"favor": 3}},
				{"p": 40, "fx": {"favor": -2, "mood": -3}},
			]},
			{"cost": 250, "outcomes": [{"fx": {"favor": 2, "mood": 1}}]},
			{"outcomes": [
				{"p": 50, "fx": {"favor": 2, "money": -150}},
				{"p": 50, "fx": {"favor": -1, "mood": -2}},
			]},
		]},
	{"id": "ming_sea_ban", "weight": 12, "cooldown": 96,
		"when": {"setting": ["china_ming"], "has": ["fishery"]},
		"choices": [
			{"outcomes": [
				{"p": 70, "fx": {"goods": {"fish": 70}, "mood": 3}},
				{"p": 30, "fx": {"goods": {"fish": 70}, "mood": 3, "favor": -5}},
			]},
			{"outcomes": [{"fx": {"favor": 3, "mood": -3}}]},
			{"outcomes": [
				{"p": 40, "fx": {"favor": 1, "mood": 4}},
				{"p": 60, "fx": {"favor": -1, "mood": 1}},
			]},
		]},

	# ---- Muromachi · Sakai --------------------------------------------------------------
	{"id": "muromachi_arrow_money", "weight": 12, "cooldown": 120,
		"when": {"setting": ["japan_muromachi"], "months_min": 18, "pop_min": 200},
		"choices": [
			{"cost": 500, "outcomes": [{"fx": {"mood": 2}}]},
			{"outcomes": [
				{"p": 60, "fx": {"mood": 5}},
				{"p": 40, "fx": {"goods": {"rice": -60}, "money": -250, "mood": -1}},
			]},
			{"need": {"tea": 15}, "outcomes": [
				{"p": 70, "fx": {"mood": 3}},
				{"p": 30, "fx": {"money": -300}},
			]},
		]},
	{"id": "muromachi_gunsmiths", "weight": 12, "cooldown": 0,
		"when": {"setting": ["japan_muromachi"], "has": ["smithy"]},
		"choices": [
			{"need": {"iron": 40}, "outcomes": [{"fx": {"money": 500, "weapons": 8}}]},
			{"cost": 400, "outcomes": [
				{"p": 70, "fx": {"money": 900, "pop": 8}},
				{"p": 30, "fx": {"money": 250}},
			]},
			{"outcomes": [{"fx": {"tools": 6}}]},
		]},

	# ---- Late Joseon · Dongnae ----------------------------------------------------------
	{"id": "joseon2_ginseng", "weight": 12, "cooldown": 72,
		"when": {"setting": ["korea_joseon2"], "pop_min": 200},
		"choices": [
			{"outcomes": [{"fx": {"money": 300, "favor": 2}}]},
			{"cost": 500, "outcomes": [
				{"p": 65, "fx": {"money": 1100}},
				{"p": 35, "fx": {"money": 450, "favor": -3}},
			]},
			{"outcomes": [{"fx": {"mood": 3}}]},
		]},
	{"id": "joseon2_waegwan_repair", "weight": 12, "cooldown": 120,
		"when": {"setting": ["korea_joseon2"], "season": [1, 2], "months_min": 12},
		"choices": [
			{"need": {"wood": 60}, "outcomes": [{"fx": {"favor": 3, "money": 250}}]},
			{"outcomes": [{"fx": {"money": 400, "favor": -2}}]},
			{"outcomes": [
				{"p": 50, "fx": {"favor": 2}},
				{"p": 50, "fx": {"money": -150, "mood": -1}},
			]},
		]},

	# ---- Qing · Guangzhou ---------------------------------------------------------------
	{"id": "qing_tea_season", "weight": 12, "cooldown": 60,
		"when": {"setting": ["china_qing"], "has": ["dock"], "season": [2, 3]},
		"choices": [
			{"need": {"tea": 30}, "outcomes": [{"fx": {"money": 1300}}]},
			{"cost": 400, "outcomes": [
				{"p": 70, "fx": {"money": 850}},
				{"p": 30, "fx": {"money": 250}},
			]},
			{"outcomes": [{"fx": {"money": 150}}]},
		]},
	{"id": "qing_chiming_clock", "weight": 12, "cooldown": 0,
		"when": {"setting": ["china_qing"], "pop_min": 250},
		"choices": [
			{"cost": 500, "outcomes": [
				{"p": 80, "fx": {"favor": 8}},
				{"p": 20, "fx": {"favor": 3}},
			]},
			{"need": {"tea": 15}, "outcomes": [{"fx": {"mood": 5}}]},
			{"outcomes": [{"fx": {"mood": 1}}]},
		]},

	# ---- Edo · Nagasaki -----------------------------------------------------------------
	{"id": "edo_dejima_ship", "weight": 12, "cooldown": 72,
		"when": {"setting": ["japan_edo"], "has": ["dock"], "season": [1, 2]},
		"choices": [
			{"need": {"pottery": 40}, "outcomes": [{"fx": {"money": 1100}}]},
			{"cost": 300, "outcomes": [{"fx": {"mood": 4, "pop": 8}}]},
			{"outcomes": [{"fx": {"money": 200, "favor": 2}}]},
		]},
	{"id": "edo_chinese_junks", "weight": 12, "cooldown": 96,
		"when": {"setting": ["japan_edo"], "has": ["dock"], "pop_min": 200},
		"choices": [
			{"outcomes": [
				{"p": 60, "fx": {"money": 300, "goods": {"silk": 6}, "mood": 1}},
				{"p": 40, "fx": {"money": 300, "goods": {"silk": 6}, "favor": -5}},
			]},
			{"outcomes": [{"fx": {"favor": 3, "mood": -1}}]},
			{"cost": 300, "outcomes": [{"fx": {"money": 400, "goods": {"silk": 10}, "favor": 2}}]},
		]},
]

static var _by_id: Dictionary = {}


static func _load() -> void:
	if not _by_id.is_empty():
		return
	for d in DATA:
		_by_id[d["id"]] = d


static func has(id: String) -> bool:
	_load()
	return _by_id.has(id)


## The event with that id, or an empty dictionary when there is none.
static func get_event(id: String) -> Dictionary:
	_load()
	return _by_id.get(id, {})


static func ids() -> Array[String]:
	var out: Array[String] = []
	for d in DATA:
		out.append(d["id"])
	return out


static func title_key(id: String) -> String:
	return "ev." + id


static func text_key(id: String) -> String:
	return "ev." + id + ".text"


## Label of choice `c` (counted from 0).
static func choice_key(id: String, c: int) -> String:
	return "ev.%s.c%d" % [id, c]


## What happened when outcome `o` of choice `c` was drawn (both counted from 0).
static func outcome_key(id: String, c: int, o: int) -> String:
	return "ev.%s.c%d.o%d" % [id, c, o]
