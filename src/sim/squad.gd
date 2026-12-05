class_name Squad
extends RefCounted
## A company of soldiers (or a band of raiders) that moves and fights as one. Plain data:
## MilitarySys moves it and resolves its fights.

enum State { IDLE, MOVE, FIGHT, LOOT, FLEE }
enum Stance { DEFEND, HOLD, ATTACK }

var id: int = 0
var side: int = 0                # 0 = the city, 1 = raiders
var kind: String = "spear"       # UnitDB id
var n: int = 0                   # men standing
var n_max: int = 0               # men when it was at full strength
var hp: float = 0.0              # hit points of the whole company
var x: float = 0.0               # position in tiles
var y: float = 0.0
var path: Array[Vector2i] = []
var pi: int = 0
var post: Vector2i = Vector2i(-1, -1)   # where it stands when idle; raiders: where they came from
var goal: Vector2i = Vector2i(-1, -1)   # raiders: what they march on
var home: int = 0                # camp building id (city companies)
var stance: int = Stance.DEFEND
var state: int = State.IDLE
var foe: int = 0                 # squad id being fought
var prey: int = 0                # building id being broken down
var loot: int = 0                # coins carried off
var timer: int = 0               # rounds spent looting
var face: int = 0                # 0 = +x, 1 = +y, 2 = -x, 3 = -y
var seed: int = 0
var dead: bool = false
var hit_tick: int = -100         # last tick it struck (for the view)


func unit() -> Dictionary:
	return UnitDB.unit(kind)


func tile() -> Vector2i:
	return Vector2i(int(roundf(x)), int(roundf(y)))


func moving() -> bool:
	return (state == State.MOVE or state == State.FLEE) and pi < path.size()


func strength() -> float:
	return float(n) / float(maxi(1, n_max))


func to_dict() -> Dictionary:
	return {
		"id": id, "side": side, "kind": kind, "n": n, "nm": n_max, "hp": hp, "x": x, "y": y,
		"path": path, "pi": pi, "post": post, "goal": goal, "home": home, "stance": stance,
		"state": state, "foe": foe, "prey": prey, "loot": loot, "timer": timer, "face": face, "seed": seed,
	}


static func from_dict(d: Dictionary) -> Squad:
	var s := Squad.new()
	s.id = d["id"]
	s.side = d.get("side", 0)
	s.kind = d.get("kind", "spear")
	s.n = d.get("n", 0)
	s.n_max = d.get("nm", s.n)
	s.hp = d.get("hp", 0.0)
	s.x = d.get("x", 0.0)
	s.y = d.get("y", 0.0)
	var p: Array[Vector2i] = []
	for v in d.get("path", []):
		p.append(v as Vector2i)
	s.path = p
	s.pi = d.get("pi", 0)
	s.post = d.get("post", Vector2i(-1, -1))
	s.goal = d.get("goal", Vector2i(-1, -1))
	s.home = d.get("home", 0)
	s.stance = d.get("stance", 0)
	s.state = d.get("state", 0)
	s.foe = d.get("foe", 0)
	s.prey = d.get("prey", 0)
	s.loot = d.get("loot", 0)
	s.timer = d.get("timer", 0)
	s.face = d.get("face", 0)
	s.seed = d.get("seed", 0)
	return s
