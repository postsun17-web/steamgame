class_name Goods
extends RefCounted
## Tradeable goods. Money is tracked separately on the world.

const ALL: Array[String] = [
	"rice", "fish", "meat", "fruit",
	"wood", "stone", "iron",
	"pottery", "cloth", "paper",
	"tea", "spice", "silk", "luxury",
]

const FOODS: Array[String] = ["rice", "fish", "meat", "fruit"]

## Base price per unit in coins; markets abroad move around this.
const PRICE := {
	"rice": 4, "fish": 5, "meat": 8, "fruit": 6,
	"wood": 6, "stone": 8, "iron": 14,
	"pottery": 20, "cloth": 24, "paper": 22,
	"tea": 30, "spice": 45, "silk": 60, "luxury": 90,
}


static func is_food(g: String) -> bool:
	return FOODS.has(g)


static func name_key(g: String) -> String:
	return "good." + g
