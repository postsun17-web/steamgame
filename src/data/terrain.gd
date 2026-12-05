class_name Terrain
extends RefCounted
## Terrain codes stored per map tile.

enum { DEEP, SHALLOW, RIVER, SAND, GRASS, FOREST, ROCK }

## Road codes stored per map tile.
enum { ROAD_NONE, ROAD_DIRT, ROAD_PAVED, ROAD_BRIDGE }


static func is_water(t: int) -> bool:
	return t <= RIVER


static func is_land(t: int) -> bool:
	return t >= SAND


static func is_buildable(t: int) -> bool:
	return t == SAND or t == GRASS
