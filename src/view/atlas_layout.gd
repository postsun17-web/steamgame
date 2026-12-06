class_name AtlasLayout
extends RefCounted
## Grid layout of the generated terrain and road atlases. Shared by the sprite generator
## (which paints the cells) and the map view (which builds the TileSet from them).

const TILE_W := 64
const TILE_H := 32
const HALF_W := 32
const HALF_H := 16

## Neighbour bit order used by every edge mask: bit0 = (x, y-1), bit1 = (x+1, y),
## bit2 = (x, y+1), bit3 = (x-1, y).
const DIRS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]

# ---- terrain.png -------------------------------------------------------------------
const TERRAIN_COLS := 16
const GRASS_TIERS := 3          # 0 = poor soil, 1 = normal, 2 = fertile
const GRASS_VARIANTS := 6       # extra plain variants per tier
const SAND_VARIANTS := 6
const ROCK_VARIANTS := 4
const WATER_FRAMES := 4
const WATER_KINDS := 3          # 0 = shallow sea, 1 = deep sea, 2 = river

const ROW_GRASS := 0            # per tier: one row of 16 masks, then one row of variants
const ROW_SAND := 6
const ROW_ROCK := 7
const ROW_WATER := 8            # per kind: 4 rows (4 masks per row x 4 frames)
const TERRAIN_ROWS := 20


static func grass_mask_cell(tier: int, mask: int) -> Vector2i:
	return Vector2i(mask, ROW_GRASS + tier * 2)


static func grass_variant_cell(tier: int, variant: int) -> Vector2i:
	return Vector2i(variant, ROW_GRASS + tier * 2 + 1)


static func sand_cell(variant: int) -> Vector2i:
	return Vector2i(variant, ROW_SAND)


static func rock_cell(variant: int) -> Vector2i:
	return Vector2i(variant, ROW_ROCK)


## First animation frame of a water tile; the other frames follow in the next columns.
static func water_cell(kind: int, mask: int) -> Vector2i:
	return Vector2i((mask % 4) * WATER_FRAMES, ROW_WATER + kind * 4 + mask / 4)


# ---- roads_<style>.png ---------------------------------------------------------------------
const ROAD_COLS := 16
const ROAD_KINDS := 2           # 0 = dirt path, 1 = paved road
const ROAD_ROWS := 2


static func road_cell(kind: int, mask: int) -> Vector2i:
	return Vector2i(mask, kind)


# ---- walkers_<style>.png -------------------------------------------------------------------
const WALKER_W := 20
const WALKER_H := 26
const WALKER_FRAMES := 4
const WALKER_DIRS := 4          # 0 = +x (down-right), 1 = +y (down-left), 2 = -x (up-left), 3 = -y (up-right)


## Keep the original role rows stable. Everyday dress variations follow them.
const EVERYDAY := [Roles.CITIZEN, Roles.WOMAN, Roles.FARMER, Roles.FISHER,
	Roles.VENDOR, Roles.PORTER, Roles.WORKER, Roles.MIGRANT, Roles.WATER, Roles.CHILD]
static func walker_rows() -> int:
	return Roles.COUNT + 2 * EVERYDAY.size()


static func outfit_row(role: int, seed_value: int) -> int:
	var variant := posmod(seed_value,3)
	if variant == 0:
		return role
	var index := EVERYDAY.find(role)
	return role if index < 0 else Roles.COUNT + (variant-1)*EVERYDAY.size() + index


static func walker_cell(role: int, dir: int, frame: int) -> Vector2i:
	return Vector2i(dir * WALKER_FRAMES + frame, role)


## Screen offset of the top corner of tile (tx, ty) relative to the top corner of tile (0, 0).
static func tile_top(tx: float, ty: float) -> Vector2:
	return Vector2((tx - ty) * HALF_W, (tx + ty) * HALF_H)


# ---- nature.png --------------------------------------------------------------------
## Trees and peaks live in their own uniform grid so a Y-sorted TileMapLayer can draw them.
const NATURE_CELL := 128
const NATURE_COLS := 8
const NATURE_ROWS := 2
## Where the top corner of the tile sits inside a nature cell.
const NATURE_ORIGIN := Vector2i(64, 88)
## Sprite names in cell order. Forest tiles store 1..10, rock tiles 1..6 in World.nat.
const NATURE_NAMES: Array[String] = [
	"pine_0", "pine_1", "pine_2", "pine_3", "tree_0", "tree_1", "tree_2", "tree_3",
	"bamboo_0", "bamboo_1", "mount_0", "mount_1", "mount_2", "mount_3", "mount_4", "mount_5",
]
const NATURE_FOREST_BASE := 0
const NATURE_ROCK_BASE := 10


static func nature_cell(index: int) -> Vector2i:
	return Vector2i(index % NATURE_COLS, index / NATURE_COLS)
