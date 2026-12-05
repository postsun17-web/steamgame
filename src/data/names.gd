class_name Names
extends RefCounted
## People's names per setting. Each entry pairs the native spelling with a romanised
## one; the interface picks by language. Identity is derived from a seed, so the same
## walker always shows the same person.

const KOREA_FAMILY: Array = [
	["김", "Kim"], ["박", "Bak"], ["석", "Seok"], ["장", "Jang"], ["최", "Choe"], ["이", "Yi"],
	["정", "Jeong"], ["손", "Son"], ["배", "Bae"], ["설", "Seol"], ["궁", "Gung"], ["염", "Yeom"],
]
const KOREA_GIVEN_M: Array = [
	["돌쇠", "Dolsoe"], ["막동", "Makdong"], ["아진", "Ajin"], ["거칠", "Geochil"], ["이사", "Isa"],
	["우로", "Uro"], ["흥광", "Heunggwang"], ["대성", "Daeseong"], ["문수", "Munsu"], ["구근", "Gugeun"],
	["비령", "Biryeong"], ["순지", "Sunji"], ["명길", "Myeonggil"], ["해달", "Haedal"], ["파도", "Pado"],
	["마루", "Maru"],
]
const KOREA_GIVEN_F: Array = [
	["아지", "Aji"], ["보리", "Bori"], ["달래", "Dallae"], ["소희", "Sohui"], ["연화", "Yeonhwa"],
	["고비", "Gobi"], ["미실", "Misil"], ["선화", "Seonhwa"], ["나리", "Nari"], ["이슬", "Iseul"],
	["가람", "Garam"], ["버들", "Beodeul"],
]
const FOREIGN: Array = [
	["아부 하산", "Abu Hasan"], ["술라이만", "Sulaiman"], ["왕 대인", "Master Wang"], ["엔닌", "Ennin"],
	["이소노", "Isono"], ["압둘라", "Abdullah"],
]


static func _mix(seed_value: int, salt: int) -> int:
	var n := seed_value * 2654435761 + salt * 40503
	n = n ^ (n >> 15)
	return n & 0x7fffffff


## Returns {"name": String, "age": int, "female": bool}.
static func person(seed_value: int, role: int, locale: String) -> Dictionary:
	var col := 0 if locale == "ko" else 1
	var female := role == Roles.WOMAN or role == Roles.VENDOR or role == Roles.WATER
	var age := 16 + _mix(seed_value, 3) % 42
	if role == Roles.CHILD:
		age = 6 + _mix(seed_value, 3) % 8
	var full := ""
	if role == Roles.FOREIGNER:
		full = FOREIGN[_mix(seed_value, 1) % FOREIGN.size()][col]
	else:
		var fam: Array = KOREA_FAMILY[_mix(seed_value, 1) % KOREA_FAMILY.size()]
		var pool: Array = KOREA_GIVEN_F if female else KOREA_GIVEN_M
		var given: Array = pool[_mix(seed_value, 2) % pool.size()]
		full = (fam[0] + given[0]) if col == 0 else ("%s %s" % [fam[1], given[1]])
	return {"name": full, "age": age, "female": female}
