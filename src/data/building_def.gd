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
var place: String = "land"      # land | fertile | soil | shore | pier | near_forest | near_rock
var needs_road: bool = true
var unique: bool = false
var menu: bool = true           # shown in the build menu
var house: bool = false         # people live here (plots and merged manors)

var service: String = ""        # service carried by a roaming walker
var roamer_role: int = -1
var radius_service: String = "" # "water" | "roads": given to everything within `radius`
var radius: int = 0
var sells: Array = []           # goods a vendor building keeps on its shelves
var supply: String = ""         # good used up every month to stay open (paper for a library)
var supply_n: int = 0
var effect: String = ""         # special rule: "canal" | "festival" | "monument"

var produce: String = ""        # good produced ("tools" / "materials" go to city counters)
var cycle_days: int = 0         # days per batch at full staff
var batch: int = 0
var consume: String = ""        # input good used per batch
var consume_n: int = 0
var farm: String = ""           # "paddy" | "field" | "orchard": seasonal crop instead of cycle_days
var yield_year: int = 0         # farm output per year at full staff and good soil

var store_food: int = 0         # capacity (units) for food
var store_goods: int = 0        # capacity for everything else
var accept: Array = []          # storages: goods taken in ([] = everything of the class)

var des: int = 0                # desirability effect at the building, fading over des_range
var des_range: int = 0
var pollute: int = 0            # smoke and dust, fading over pollute_range
var pollute_range: int = 0
var fire: int = 0               # fire risk growth per month
var hp: int = 0                 # what raiders must batter down (0 = by footprint)
var garrison: int = 0           # soldiers a camp quarters


func name_key() -> String:
	return "b." + id


func desc_key() -> String:
	return "b." + id + ".desc"


func is_storage() -> bool:
	return store_food > 0 or store_goods > 0


## Storehouses that porters deliver to (vendors keep their own shelves).
func is_depot() -> bool:
	return is_storage() and sells.is_empty() and not house


func is_house() -> bool:
	return house


func is_vendor() -> bool:
	return not sells.is_empty()


## Walls, gates and towers: what a raid has to break through.
func is_defence() -> bool:
	return effect == "wall" or effect == "gate" or effect == "tower"
