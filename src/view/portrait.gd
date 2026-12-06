class_name Portrait
extends RefCounted
## Sixteen individually painted sitters per period. No simulation RNG or persistent
## texture IDs. A sitter's pose and textile dye follow them between appointments.
const Expressions = preload("res://src/view/expressions.gd")
const W := 160
const H := 192
const COUNT := 16
const NATIONS := ["korea", "china", "japan"]
const DYES := [0x92443a, 0x295b65, 0x41365b, 0x38644a, 0x894c25, 0x35456b]
static var _pages := {}
static var _cache := {}


static func original(nation: String, era: int, slot: int) -> Image:
	var key := "%s_%d" % [nation if nation in NATIONS else "korea",clampi(era,0,3)]
	var plate := clampi(slot,0,COUNT-1)
	if plate >= 8:
		key += "_extra"
	if not _pages.has(key):
		_pages[key] = load("res://assets/portraits/"+key+".res") as Image
	var sheet: Image = _pages[key]
	var index := plate%8
	return sheet.get_region(Rect2i(index%4*W,floori(index/4.0)*H,W,H))


static func _identity(sd: int, opts: Dictionary) -> Array:
	var variation := hash(str(sd)+"-atelier") & 0x7fffffff
	var age := clampi(int(opts.get("age",22 + variation%45)),18,95)
	var initial := age
	var female := bool(opts.get("female",false))
	var ceremonial := bool(opts.get("martial",false))
	var slot := 0
	if female:
		slot = 4 if initial < 39 else 5
	elif initial >= 61:
		slot = 3
	elif initial < 32:
		slot = 0
	elif initial < 44:
		slot = 1
	else:
		slot = 2
	# The young and mature ceremonial designs depict the same sitters in dress uniform.
	if ceremonial and not female and slot != 3:
		slot = 6 if slot == 0 else 7
	if int(opts.get("plate",-1)) in range(COUNT):
		slot = int(opts.plate)
	return [variation,slot,clampi(floori((age-43)/4.0),0,8),ceremonial]


## Distinguish recurring faces with small permanent marks tied to the sitter,
## before mirroring. Never place a mark on the background, hair or a collar.
static func _complexion(face: Image, m: Array, variant: int) -> void:
	var feature := (variant>>10)%8
	if feature>=5:
		return
	var side := 2*((variant>>15)&1)
	var x := int(m[side])
	var y := int(m[side+1])
	var outer := 1 if side==2 else -1
	if feature in [0,1]:
		var spot := Vector2i(x+outer*(2+(variant%6)),y+12+variant%7)
		for dx in 3:
			for dy in 3:
				_freckle(face,spot+Vector2i(dx,dy),0.72 if dx==1 or dy==1 else 0.22)
	elif feature==2:
		for i in 28:
			var v := hash(str(variant)+"-speck-"+str(i)) & 0x7fffffff
			var p := Vector2i(int(m[i%2*2])+v%21-10,int(m[i%2*2+1])+10+(v>>6)%11)
			_freckle(face,p,0.25)
			_freckle(face,p+Vector2i.RIGHT,0.14)
	else:
		for crease in 2:
			for i in 7:
				var p := Vector2i(x+outer*(10+i),y+3+crease*3+roundi(i*0.36))
				_freckle(face,p,0.38-i*0.036)


static func _freckle(img: Image, p: Vector2i, strength: float) -> void:
	if p.x<0 or p.x>=W:
		return
	var skin := img.get_pixelv(p)
	if skin.r>0.48 and skin.r>skin.g*1.16 and skin.g>skin.b*1.15:
		img.set_pixelv(p,skin.lerp(Color("522c24"),strength))


@warning_ignore("shadowed_global_identifier")
static func make(seed: int, nation: String, era: int, opts: Dictionary = {}) -> Image:
	var traits := _identity(seed,opts)
	var variant: int = traits[0]
	var face := original(nation,era,traits[1])
	Expressions.paint(face,nation,era,traits[1],str(opts.get("expression","neutral")))
	_complexion(face,Expressions.landmarks(nation,era,traits[1]),variant)
	if variant & 1:
		face.flip_x()
	var dye := Color.hex((DYES[(variant>>1)%DYES.size()] << 8) | 255)
	var silver := Color("aca69c")
	var grey := float(traits[2])*0.081
	var fabric_y := 142 if not traits[3] else 136
	if traits[3]:
		dye = Color("84312a")
	var warmth := ((variant>>6)%9-4)*0.009
	# Preserve embroidered highlights and skin. Cool grey strands accumulate
	# along the temples and chin; keep eyes and the headdress out of the mask.
	for y in range(42,H):
		for x in W:
			var c := face.get_pixel(x,y)
			var v := c.v
			var dx := absf(x-79.5)
			if y > fabric_y and dx > (H-y)*0.52 and c.s>0.26 and (c.b>c.r or c.g>c.r or c.g<c.r*0.57):
				c = c.lerp(dye * (v / dye.v),0.56)
			elif grey>0 and v<0.38 and ((y<102 and dx>39 and dx<60) or (y>116 and y<157 and dx<31 and traits[1] in [1,2,3,7])):
				if (x*7+floori(y/4.0)+variant)%11 < 6:
					c = c.lerp(silver,grey*(0.45+v))
			elif y<135 and dx<45 and c.r>c.g and c.g>c.b and v>0.38:
				c.r += warmth
				c.b -= warmth
			else:
				continue
			face.set_pixel(x,y,c)
	return face


@warning_ignore("shadowed_global_identifier")
static func texture(seed: int, nation: String, era: int, opts: Dictionary = {}) -> ImageTexture:
	var width := clampi(int(opts.get("width",W)),40,W)
	var key := str([nation,era,_identity(seed,opts),width,opts.get("expression","neutral")])
	if not _cache.has(key):
		var img := make(seed,nation,era,opts)
		if width != W:
			img.resize(width,roundi(width*1.2),Image.INTERPOLATE_LANCZOS)
		if _cache.size() >= 128:
			_cache.erase(_cache.keys()[0])
		_cache[key] = ImageTexture.create_from_image(img)
	return _cache[key] as ImageTexture


## Only use visible city facts. Never inspect a pending, unannounced event.
static func report_mood(w: World, issues: Array[Dictionary]) -> String:
	if not w.disaster.is_empty() or MilitarySys.raid_active(w) or w.raid.get("warned",false):
		return "alert"
	var work := false
	for issue in issues:
		if not issue.urgent:
			continue
		if issue.action=="fire":
			return "alert"
		if issue.action in ["finance","water","food","market"]:
			return "worried"
		work = true
	if w.sentiment < 40:
		return "worried"
	if work:
		return "resolved"
	return "pleased" if w.sentiment>=70 else "neutral"


static func officer_mood(person: Dictionary) -> String:
	if str(person.get("post","")).is_empty() and not person.has("loyalty"):
		return "neutral"
	var loyalty := float(person.get("loyalty",50))
	if loyalty < 40:
		return "worried"
	if loyalty >= 80:
		return "pleased"
	return "resolved" if not str(person.get("post","")).is_empty() else "neutral"


## Shared by the adviser, profiles, journal and event letters.
static func sitter(person: Dictionary, setting: String, fallback: int, width: int, expression: String = "neutral") -> ImageTexture:
	var plate := int(person.get("portrait_slot",-1))
	if person.is_empty():
		plate = OfficerSys.clerk_plate(setting)
	var age := int(person.get("age",OfficerSys.CAST_AGE[plate] if plate in range(COUNT) else 51))
	return texture(int(person.get("seed",fallback)),SettingDB.nation_of(setting),SettingDB.era_of(setting),
		{"age":age,"plate":plate,"female":person.get("female",false),
		"martial":person.get("post","") in ["army","navy"],"width":width,"expression":expression})


## Keep the new expression as the base, with the old pose fading above it.
## Bound to the texture rect so closing a letter also cancels the transition.
static func transition(rect: TextureRect, previous: Texture2D, current: Texture2D) -> void:
	if rect.texture == current and previous == current:
		return
	var old := rect.get_node_or_null("PreviousExpression")
	if old != null:
		rect.remove_child(old)
		old.queue_free()
	rect.texture = current
	if previous == null or previous == current:
		return
	var layer := TextureRect.new()
	layer.name = "PreviousExpression"
	layer.texture = previous
	layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	layer.stretch_mode = rect.stretch_mode
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.add_child(layer)
	var fade := layer.create_tween()
	fade.tween_property(layer,"modulate:a",0.0,0.19).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	fade.tween_callback(layer.queue_free)
