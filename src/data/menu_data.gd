class_name MenuData
extends RefCounted
## Lists the interface offers. Kept free of any scene or autoload code so the tests can
## read them.

## Build-menu categories in display order ("road" holds the road tools).
const CATS: Array[String] = ["road", "housing", "food", "industry", "commerce", "public", "culture", "defense", "port"]

## Map overlays in display order.
const OVERLAYS: Array[String] = [
	"none", "water", "food", "edu", "health", "religion", "safety", "fire", "des", "road",
	"pol", "labor", "growth", "fert",
	"need_money", "need_stock", "need_route", "need_jobless",
]

## Services listed with their coverage in the city statistics.
const STAT_SERVICES: Array[String] = [
	"water", "market", "health", "safety", "edu", "religion", "goods", "culture", "book", "fun", "tax",
]

## Ledger categories in the order the finance window lists them.
const LEDGER: Array[String] = ["tax", "passage", "commerce", "trade", "loan", "wage", "upkeep", "officer", "build", "army", "interest", "festival", "event", "theft"]

const MODES: Array[String] = ["free", "challenge", "sandbox"]
