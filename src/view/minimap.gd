class_name Minimap
extends RefCounted
## Renders the whole map as a small diamond image: one pixel per tile, laid out the same
## way as the isometric view.

const COLORS := {
	Terrain.DEEP: Color("#1f4f6e"),
	Terrain.SHALLOW: Color("#3f86a0"),
	Terrain.RIVER: Color("#4f97ab"),
	Terrain.SAND: Color("#d6c493"),
	Terrain.GRASS: Color("#6f9a4c"),
	Terrain.FOREST: Color("#2f5d3a"),
	Terrain.ROCK: Color("#8a857c"),
}
const ROAD := Color("#b9976a")
const HOUSE := Color("#f1e3b0")
const FARM := Color("#c9c35a")
const WORK := Color("#d9743f")
const PUBLIC := Color("#e8d27a")


static func size_for(w: int, h: int) -> Vector2i:
	return Vector2i(w + h, (w + h + 1) / 2)


static func render(world: World) -> Image:
	var sz := size_for(world.w, world.h)
	var img := Image.create(sz.x, sz.y, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in world.h:
		for x in world.w:
			var i := y * world.w + x
			var c: Color = COLORS[world.terrain[i]]
			if world.terrain[i] == Terrain.GRASS and world.fert[i] >= 2:
				c = c.lightened(0.08)
			if world.road[i] != 0:
				c = ROAD
			var id := world.bmap[i]
			if id != 0:
				var b: Building = world.buildings.get(id)
				if b != null:
					if b.def.is_house():
						c = HOUSE
					elif b.def.farm != "":
						c = FARM
					elif b.def.cat == "public" or b.def.cat == "culture":
						c = PUBLIC
					else:
						c = WORK
			img.set_pixel(x - y + world.h - 1, (x + y) / 2, c)
	return img


## Minimap pixel of a map-view point.
static func from_map(world: World, p: Vector2) -> Vector2:
	return Vector2(p.x / Iso.HW + world.h - 0.5, p.y / (Iso.HH * 2.0))


## Map-view point of a minimap pixel.
static func to_map(world: World, m: Vector2) -> Vector2:
	return Vector2((m.x - world.h + 0.5) * Iso.HW, m.y * Iso.HH * 2.0)
