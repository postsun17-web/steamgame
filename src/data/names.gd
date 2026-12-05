class_name Names
extends RefCounted
## People's names per nation. Each entry holds three spellings: Korean (hangul), Chinese
## characters, and romanised; the interface picks by language. Identity is derived from a
## seed, so the same walker always shows the same person.

const KOREA_FAMILY: Array = [
	["김", "金", "Kim"], ["박", "朴", "Bak"], ["석", "昔", "Seok"], ["장", "張", "Jang"], ["최", "崔", "Choe"],
	["이", "李", "Yi"], ["정", "鄭", "Jeong"], ["손", "孫", "Son"], ["배", "裵", "Bae"], ["설", "薛", "Seol"],
	["궁", "弓", "Gung"], ["염", "廉", "Yeom"],
]
const KOREA_GIVEN_M: Array = [
	["돌쇠", "乭釗", "Dolsoe"], ["막동", "莫同", "Makdong"], ["아진", "阿珍", "Ajin"], ["거칠", "居柒", "Geochil"],
	["이사", "異斯", "Isa"], ["우로", "于老", "Uro"], ["흥광", "興光", "Heunggwang"], ["대성", "大成", "Daeseong"],
	["문수", "文殊", "Munsu"], ["구근", "仇近", "Gugeun"], ["비령", "丕寧", "Biryeong"], ["순지", "順之", "Sunji"],
	["명길", "明吉", "Myeonggil"], ["해달", "海達", "Haedal"], ["파도", "波濤", "Pado"], ["마루", "麻婁", "Maru"],
]
const KOREA_GIVEN_F: Array = [
	["아지", "阿之", "Aji"], ["보리", "菩利", "Bori"], ["달래", "達來", "Dallae"], ["소희", "素姬", "Sohui"],
	["연화", "蓮花", "Yeonhwa"], ["고비", "古比", "Gobi"], ["미실", "美室", "Misil"], ["선화", "善花", "Seonhwa"],
	["나리", "奈利", "Nari"], ["이슬", "伊瑟", "Iseul"], ["가람", "伽藍", "Garam"], ["버들", "柳", "Beodeul"],
]

const CHINA_FAMILY: Array = [
	["왕", "王", "Wang"], ["이", "李", "Li"], ["장", "張", "Zhang"], ["유", "劉", "Liu"], ["진", "陳", "Chen"],
	["양", "楊", "Yang"], ["황", "黃", "Huang"], ["조", "趙", "Zhao"], ["오", "吳", "Wu"], ["주", "周", "Zhou"],
	["서", "徐", "Xu"], ["임", "林", "Lin"],
]
const CHINA_GIVEN_M: Array = [
	["대산", "大山", "Dashan"], ["이랑", "二郎", "Erlang"], ["아복", "阿福", "Afu"], ["수인", "守仁", "Shouren"],
	["문원", "文遠", "Wenyuan"], ["덕명", "德明", "Deming"], ["장경", "長庚", "Changgeng"], ["소을", "小乙", "Xiaoyi"],
	["삼보", "三寶", "Sanbao"], ["유재", "有財", "Youcai"], ["원길", "元吉", "Yuanji"], ["세안", "世安", "Shi'an"],
	["백인", "伯仁", "Boren"], ["금수", "金水", "Jinshui"], ["해생", "海生", "Haisheng"], ["춘생", "春生", "Chunsheng"],
]
const CHINA_GIVEN_F: Array = [
	["수영", "秀英", "Xiuying"], ["옥란", "玉蘭", "Yulan"], ["소련", "小蓮", "Xiaolian"], ["월아", "月娥", "Yue'e"],
	["금화", "金花", "Jinhua"], ["취운", "翠雲", "Cuiyun"], ["교아", "巧兒", "Qiao'er"], ["계향", "桂香", "Guixiang"],
	["소정", "素貞", "Suzhen"], ["아교", "阿嬌", "Ajiao"], ["춘매", "春梅", "Chunmei"], ["홍옥", "紅玉", "Hongyu"],
]

const JAPAN_FAMILY: Array = [
	["야마다", "山田", "Yamada"], ["다나카", "田中", "Tanaka"], ["고바야시", "小林", "Kobayashi"],
	["나카무라", "中村", "Nakamura"], ["기노시타", "木下", "Kinoshita"], ["마쓰모토", "松本", "Matsumoto"],
	["이노우에", "井上", "Inoue"], ["오노", "大野", "Ono"], ["하마다", "浜田", "Hamada"], ["모리", "森", "Mori"],
	["이시카와", "石川", "Ishikawa"], ["시마", "島", "Shima"],
]
const JAPAN_GIVEN_M: Array = [
	["다로", "太郎", "Taro"], ["지로", "次郎", "Jiro"], ["사부로", "三郎", "Saburo"], ["야스케", "弥助", "Yasuke"],
	["겐타", "源太", "Genta"], ["헤이스케", "平助", "Heisuke"], ["마타하치", "又八", "Matahachi"],
	["덴베에", "伝兵衛", "Denbei"], ["요이치", "与一", "Yoichi"], ["곤로쿠", "権六", "Gonroku"],
	["기치조", "吉蔵", "Kichizo"], ["신키치", "新吉", "Shinkichi"], ["마쓰키치", "松吉", "Matsukichi"],
	["사스케", "佐助", "Sasuke"], ["조지", "長次", "Choji"], ["세이하치", "清八", "Seihachi"],
]
const JAPAN_GIVEN_F: Array = [
	["하나", "花", "Hana"], ["우메", "梅", "Ume"], ["기쿠", "菊", "Kiku"], ["하루", "春", "Haru"],
	["지요", "千代", "Chiyo"], ["마쓰", "松", "Matsu"], ["유키", "雪", "Yuki"], ["쓰루", "鶴", "Tsuru"],
	["이토", "糸", "Ito"], ["나쓰", "夏", "Natsu"], ["미쓰", "光", "Mitsu"], ["시즈", "静", "Shizu"],
]

const FOREIGN: Array = [
	["아부 하산", "阿布·哈桑", "Abu Hasan"], ["술라이만", "蘇萊曼", "Sulaiman"], ["압둘라", "阿卜杜拉", "Abdullah"],
	["이븐 유수프", "伊本·優素福", "Ibn Yusuf"], ["사만", "薩曼", "Saman"], ["라시드", "拉希德", "Rashid"],
]

## Traditional -> Simplified for the characters used in the name lists.
const SIMPLIFIED := {
	"張": "张", "鄭": "郑", "孫": "孙", "劉": "刘", "陳": "陈", "楊": "杨", "黃": "黄", "趙": "赵", "吳": "吴",
	"遠": "远", "長": "长", "寶": "宝", "財": "财", "蘭": "兰", "蓮": "莲", "雲": "云", "兒": "儿", "貞": "贞",
	"嬌": "娇", "紅": "红", "釗": "钊", "興": "兴", "順": "顺", "達": "达", "濤": "涛", "寧": "宁", "婁": "娄",
	"異": "异", "來": "来", "藍": "蓝", "伝": "传", "衛": "卫", "権": "权", "蔵": "藏", "鶴": "鹤", "糸": "丝",
	"蘇": "苏", "萊": "莱", "薩": "萨", "優": "优", "島": "岛", "浜": "滨", "弥": "弥", "静": "静", "姬": "姬",
	"裵": "裴", "乭": "乭",
}


static func _mix(seed_value: int, salt: int) -> int:
	var n := seed_value * 2654435761 + salt * 40503
	n = n ^ (n >> 15)
	return n & 0x7fffffff


static func _col(locale: String) -> int:
	if locale == "ko":
		return 0
	if locale == "ja" or locale.begins_with("zh"):
		return 1
	return 2


static func _pools(nation: String) -> Array:
	match nation:
		"china":
			return [CHINA_FAMILY, CHINA_GIVEN_M, CHINA_GIVEN_F]
		"japan":
			return [JAPAN_FAMILY, JAPAN_GIVEN_M, JAPAN_GIVEN_F]
	return [KOREA_FAMILY, KOREA_GIVEN_M, KOREA_GIVEN_F]


static func simplify(s: String) -> String:
	var out := ""
	for ch in s:
		out += SIMPLIFIED.get(ch, ch)
	return out


## Joins family and given name the way each language writes them.
static func join(fam: Array, given: Array, locale: String, nation: String) -> String:
	var col := _col(locale)
	var s := ""
	if col == 2:
		s = "%s %s" % [fam[2], given[2]]
	elif col == 0 and nation == "japan":
		s = "%s %s" % [fam[0], given[0]]
	else:
		s = str(fam[col]) + str(given[col])
	return simplify(s) if locale == "zh_CN" else s


## Returns {"name": String, "age": int, "female": bool}.
static func person(seed_value: int, role: int, locale: String, nation: String = "korea") -> Dictionary:
	var female := role == Roles.WOMAN or role == Roles.VENDOR or role == Roles.WATER
	var age := 16 + _mix(seed_value, 3) % 42
	if role == Roles.CHILD:
		age = 6 + _mix(seed_value, 3) % 8
	var full := ""
	if role == Roles.FOREIGNER:
		var e: Array = FOREIGN[_mix(seed_value, 1) % FOREIGN.size()]
		full = e[_col(locale)]
		if locale == "zh_CN":
			full = simplify(full)
	else:
		var pools := _pools(nation)
		var fam: Array = (pools[0] as Array)[_mix(seed_value, 1) % (pools[0] as Array).size()]
		var pool: Array = pools[2] if female else pools[1]
		var given: Array = pool[_mix(seed_value, 2) % pool.size()]
		full = join(fam, given, locale, nation)
	return {"name": full, "age": age, "female": female}
