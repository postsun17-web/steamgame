class_name Iso
extends RefCounted
## Conversions between map tiles and map-view pixels (2:1 isometric, 64x32 tiles).
## Tile (i, j) covers the map square [i, i+1) x [j, j+1); +x runs down-right on screen,
## +y runs down-left.

const HW := 32.0
const HH := 16.0


## Screen position of a point given in (fractional) tile coordinates.
static func ground(fx: float, fy: float) -> Vector2:
	return Vector2((fx - fy) * HW, (fx + fy) * HH)


static func top(tx: int, ty: int) -> Vector2:
	return Vector2((tx - ty) * HW, (tx + ty) * HH)


static func centre(tx: int, ty: int) -> Vector2:
	return Vector2((tx - ty) * HW, (tx + ty + 1) * HH)


## Fractional tile coordinates of a screen point.
static func to_ground(p: Vector2) -> Vector2:
	var a := p.x / HW
	var b := p.y / HH
	return Vector2((a + b) * 0.5, (b - a) * 0.5)


static func to_tile(p: Vector2) -> Vector2i:
	var g := to_ground(p)
	return Vector2i(int(floor(g.x)), int(floor(g.y)))


## Bounding box of a w x h tile map in map-view pixels.
static func map_rect(w: int, h: int) -> Rect2:
	return Rect2(-h * HW, 0.0, (w + h) * HW, (w + h) * HH)


## Tiles from a to b: along the longer axis first, then the other (road drags).
static func l_path(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var p := a
	out.append(p)
	var x_first := absi(b.x - a.x) >= absi(b.y - a.y)
	for pass_i in 2:
		var along_x := x_first if pass_i == 0 else not x_first
		if along_x:
			while p.x != b.x:
				p.x += signi(b.x - p.x)
				out.append(p)
		else:
			while p.y != b.y:
				p.y += signi(b.y - p.y)
				out.append(p)
	return out


## All tiles of the rectangle spanned by two corners, in any drag direction.
static func rect_tiles(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in range(mini(a.y, b.y), maxi(a.y, b.y) + 1):
		for x in range(mini(a.x, b.x), maxi(a.x, b.x) + 1):
			out.append(Vector2i(x, y))
	return out
