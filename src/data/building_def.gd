class_name BuildingDef
extends RefCounted
## Static description of one building type. Instances live in BuildingDB.

var id: String = ""
var cat: String = ""            # build-menu category
var size: int = 1               # footprint is size x size tiles
var sprite: String = ""         # atlas sprite base name
var variants: int = 1
var flat: bool = false          # drawn on the ground layer (fields)
var cost: int = 0
var wood: int = 0
var stone: int = 0
var upkeep: int = 0             # coins per month
var workers: int = 0
var place: String = "land"      # land | fertile | shore | pier | near_forest | near_rock
var needs_road: bool = true
var unique: bool = false
var menu: bool = true           # shown in the build menu

var service: String = ""        # service carried by a roaming walker
var roamer_role: int = -1
var radius_service: String = "" # service given to everything within `radius`
var radius: int = 0

var produce: String = ""        # good produced
var cycle_days: int = 0         # days per batch at full staff
var batch: int = 0
var farm: String = ""           # "paddy" | "field": seasonal crop instead of cycle_days
var yield_year: int = 0         # farm output per year at full staff and good soil

var store_food: int = 0         # capacity (units) for food
var store_goods: int = 0        # capacity for everything else

var des: int = 0                # desirability effect at the building, fading over des_range
var des_range: int = 0
var fire: int = 0               # fire risk growth per month


func name_key() -> String:
	return "b." + id


func desc_key() -> String:
	return "b." + id + ".desc"


func is_storage() -> bool:
	return store_food > 0 or store_goods > 0


func is_house() -> bool:
	return id == "house"
