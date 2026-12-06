class_name Walker
extends RefCounted
## One person (or group) moving along the roads. Plain data: WalkerSys moves it.

enum Kind { ROAMER, IMMIGRANT, EMIGRANT, PORTER, BUYER, STROLLER, SHOPPER }
enum State { OUT, BACK }

var id: int = 0
var kind: int = Kind.STROLLER
var role: int = 0
var state: int = State.OUT
var x: int = 0
var y: int = 0
var nx: int = 0
var ny: int = 0
var px: int = -1                 # previous tile, so roamers do not turn back needlessly
var py: int = -1
var prog: float = 0.0            # 0..1 between (x, y) and (nx, ny)
var speed: float = 0.16
var path: Array[Vector2i] = []
var pi: int = 0
var home: int = 0                # building id the walker belongs to
var dest: int = 0                # building id it is heading for
var steps: int = 0
var svc: String = ""
var good: String = ""
var amount: int = 0
var cargo: Dictionary = {}       # buyers carry several foods
var count: int = 1               # people in a migrant group
var seed: int = 0                # identity seed (name, age) for the info panel
var dead: bool = false


func pos() -> Vector2:
	return Vector2(lerpf(x, nx, prog), lerpf(y, ny, prog))


## 0 = +x, 1 = +y, 2 = -x, 3 = -y (matches the sprite sheet).
func dir() -> int:
	var dx := nx - x
	var dy := ny - y
	if dx == 0 and dy == 0:
		dx = x - px
		dy = y - py
	if dx > 0:
		return 0
	if dy > 0:
		return 1
	if dx < 0:
		return 2
	if dy < 0:
		return 3
	return 0


func to_dict() -> Dictionary:
	return {
		"id": id, "k": kind, "r": role, "s": state, "x": x, "y": y, "nx": nx, "ny": ny, "px": px, "py": py,
		"pg": prog, "sp": speed, "path": path, "pi": pi, "home": home, "dest": dest, "steps": steps,
		"svc": svc, "good": good, "amt": amount, "cargo": cargo, "cnt": count, "seed": seed,
	}


static func from_dict(d: Dictionary) -> Walker:
	var wk := Walker.new()
	wk.id = d["id"]
	wk.kind = d["k"]
	wk.role = d["r"]
	wk.state = d["s"]
	wk.x = d["x"]
	wk.y = d["y"]
	wk.nx = d["nx"]
	wk.ny = d["ny"]
	wk.px = d["px"]
	wk.py = d["py"]
	wk.prog = d["pg"]
	wk.speed = d["sp"]
	var p: Array[Vector2i] = []
	for v in d.get("path", []):
		p.append(v as Vector2i)
	wk.path = p
	wk.pi = d.get("pi", 0)
	wk.home = d.get("home", 0)
	wk.dest = d.get("dest", 0)
	wk.steps = d.get("steps", 0)
	wk.svc = d.get("svc", "")
	wk.good = d.get("good", "")
	wk.amount = d.get("amt", 0)
	wk.cargo = d.get("cargo", {})
	wk.count = d.get("cnt", 1)
	wk.seed = d.get("seed", 0)
	return wk
