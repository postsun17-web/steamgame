class_name MenuData
extends RefCounted
## Lists the interface offers. Kept free of any scene or autoload code so the tests can
## read them.

## Build-menu categories in display order ("road" holds the road tools).
const CATS: Array[String] = ["road", "housing", "food", "industry", "commerce", "public", "culture", "port"]

## Map overlays in display order.
const OVERLAYS: Array[String] = ["none", "water", "des", "fert", "road", "food"]

const MODES: Array[String] = ["free", "challenge", "sandbox"]
