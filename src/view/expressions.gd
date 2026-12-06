extends RefCounted
## Per-portrait pixel registration. All coordinates are in unmirrored source space.
const MARKS := {
	"korea":preload("res://src/view/face_korea.gd").POINTS,
	"china":preload("res://src/view/face_china.gd").POINTS,
	"japan":preload("res://src/view/face_japan.gd").POINTS
}
const EXTRA := {
	"korea":preload("res://src/view/face_korea_extra.gd").POINTS,
	"china":preload("res://src/view/face_china_extra.gd").POINTS,
	"japan":preload("res://src/view/face_japan_extra.gd").POINTS
}


static func landmarks(nation: String,era: int,slot: int) -> Array:
	var guide := EXTRA if slot>=8 else MARKS
	return guide.get(nation,guide.korea)[clampi(era,0,3)*8+slot%8]


## Medial brow lift, outer brow lift, lower lid lift, upper lid lift,
## mouth corner lift, lip extension and cheek highlight in native pixels.
const POSES := {
	"pleased":[0.45,1.15,1.15,-0.25,3.85,1.75,0.20],
	"worried":[4.2,-1.2,0.30,0.55,-2.95,-0.45,-0.10],
	"alert":[3.6,3.1,-0.60,1.15,-0.40,-0.6,0.0],
	"resolved":[-2.3,1.85,0.72,-0.34,-0.7,-1.40,-0.035]
}


## Cosine-like easing at the edge of each overlapping patch. The outline, dress
## and paper are never resampled.
static func _brush(x: float,y: float) -> float:
	var k := maxf(0.0,1.0-x*x-y*y)
	return k*k*(3.0-2.0*k)


## Some new sitters have a broad, open smile in the master painting.
## Record the top and bottom edges of the teeth at the centre of each mouth.
## The original lips meet on serious news and part again for good news.
const SMILES := {
	"korea":[{8:[-2,6],9:[-2,5],13:[-3,5]},{8:[-2,7],14:[0,8]},{9:[-3,17]},{8:[-3,13],12:[-1,9]}],
	"china":[{8:[-2,5],12:[0,5],15:[-4,2]},{9:[-2,4]},{13:[-1,4]},{8:[0,7]}],
	"japan":[{14:[-5,5]},{},{},{10:[-3,4]}]
}


static func _close_smile(img: Image, m: Array, aperture: Array) -> void:
	var src := img.duplicate() as Image
	var half := (int(m[6])-int(m[4]))*0.5
	for x in range(m[4],m[6]+1):
		var t := (float(x)-float(m[4]))/maxf(1.0,2.0*half)
		var arc := maxf(0.0,1.0-pow(absf(2*t-1),3.3))
		var seam := roundi(lerpf(m[5],m[7],t))
		var top := floori((aperture[0]-0.8)*arc)
		var base := ceili((aperture[1]+0.8)*arc)
		for j in range(-12,37):
			var delta := top if j<0 else base
			var span := 12.0 if j<0 else 37.0
			var sy := seam+j+roundi(delta*maxf(0.0,1.0-absf(j)/span))
			var c := src.get_pixel(x,sy)
			if j==0:
				c = c.lerp(Color("391820"),0.85*minf(1.0,arc*4))
			elif j==-1:
				c = c.lerp(Color("79372a"),0.52*arc)
			img.set_pixel(x,seam+j,c)


static func paint(img: Image,nation: String,era: int,slot: int,mood: String) -> void:
	var m := landmarks(nation,era,slot)
	var gap_table: Dictionary = SMILES.get(nation,SMILES.korea)[clampi(era,0,3)]
	if mood!="pleased" and gap_table.has(slot):
		_close_smile(img,m,gap_table[slot])
	if not POSES.has(mood):
		return
	var pose: Array = POSES[mood]
	var src := img.duplicate() as Image
	var glasses := (nation=="japan" and era==3 and slot==11) or (nation=="china" and era==3 and slot==10)
	var mid := floori((m[8]+m[10])*0.5)
	var eye_slope := float(m[3]-m[1])/maxf(1.0,m[2]-m[0])
	var lips := floori((m[4]+m[6])*0.5)
	var radius := maxf(7.0,(m[6]-m[4])*0.5)
	var slope: float = (m[7]-m[5])/(2.0*radius)
	var lip_y: float = (m[5]+m[7])*0.5
	# Locate the painted lip seam, which curves above or below the line
	# between the corners. Prefer dark ink with a warm lower lip beneath it
	# over the similarly dark but flatter colour of a moustache.
	var best := -INF
	var bend := 0
	for offset in range(-4,5):
		var score := -0.085*absf(offset)
		for dx in range(-4,5):
			var y := roundi(lip_y+slope*dx)+offset
			var seam := src.get_pixel(lips+dx,y)
			var below := src.get_pixel(lips+dx,y+2)
			score += 0.65*(below.r-seam.r) + 0.45*(below.r-below.g) - 0.4*seam.g
		if score>best:
			best = score
			bend = offset
	for side in 2:
		var i := side*2
		var outer := -1 if side==0 else 1
		var px := int(m[i])
		var py := int(m[i+1])
		var bx := int(m[8+i])
		var by := int(m[9+i])
		var mx := int(m[4+i])
		var my := int(m[5+i])
		for y in range(maxi(0,by-15),mini(192,py+20)):
			for x in range(maxi(0,px-25),mini(160,px+26)):
				if (x<=mid) != (side==0):
					continue
				var u := float(x-px)*outer
				var inner := _brush((x-bx)/19.0,(y-by)/12.0)
				var edge := _brush((u-9.0)/18.0,(y-by)/12.0)
				var lift: float = pose[0]*inner + pose[1]*edge*(1.0-inner)
				# Protect the iris and canthi from brow movement, even on tilted faces.
				var dy := y-py-eye_slope*(x-px)
				var lid := _brush(u/14.0,dy/7.5)
				var lid_lift := lerpf(pose[3],pose[2],smoothstep(-3.0,3.0,dy))
				# Spread an upward stretch over the newly exposed skin, not the
				# few pixels between the original brow and the upper lashes.
				lift *= smoothstep(2.7,11.0,-dy) if lift>0.0 else smoothstep(0.5,6.0,-dy)
				lift += lid_lift*lid
				var cheek := _brush((u-4.0)/17.0,(dy-11.0)/9.5)
				if mood=="pleased":
					lift += 1.25*cheek
				if glasses:
					# Glasses and their bridge remain fixed below the lower lashes.
					lift *= 1.0-smoothstep(1.0,4.0,dy)
					if dy>=4.0:
						continue
				var iy := clampi(y+floori(lift),0,190)
				var c := src.get_pixel(x,iy)
				var fraction := lift-floorf(lift)
				if fraction>0.0:
					c = c.lerp(src.get_pixel(x,iy+1),smoothstep(0.05,0.95,fraction))
				if cheek>0.0 and c.r>c.g and c.g>c.b and c.r>0.42:
					c = c.lerp(Color("e47756") if pose[6]>0.0 else Color("673525"),absf(pose[6])*cheek)
					if mood=="pleased":
						c = c.lerp(Color("ffdb9c"),0.26*_brush((u-5.0)/9.0,(dy-8.0)/3.5))
				if mood=="resolved" and c.v<0.5 and inner>0.0:
					c = c.darkened(0.28*inner)
				img.set_pixel(x,y,c)
		for y in range(maxi(0,my-16),mini(192,my+17)):
			for x in range(maxi(0,mx-16),mini(160,mx+17)):
				if (x<=lips) != (side==0):
					continue
				var weight := _brush((x-mx)/15.0,(y-my)/15.0)
				weight *= smoothstep(0.0,radius,absf(x-lips))
				if weight>0:
					var sx := clampi(x-roundi(outer*pose[5]*weight),0,159)
					var sy := clampi(y+roundi(pose[4]*weight),0,191)
					img.set_pixel(x,y,src.get_pixel(sx,sy))
	# Work from the posed lips, rather than drawing a replacement mouth.
	# The opening tapers to zero inside the corners so beard ends stay intact.
	var span := roundi(0.78*radius)
	for dx in range(-span,span+1):
		var x := lips+dx
		var t := absf(dx)/radius
		var curve := bend*(1.0-t*t) - float(pose[4])*smoothstep(0.0,1.0,t)
		var y := roundi(lip_y+slope*dx+curve)
		var strength := 1.0-smoothstep(0.15,0.78,t)
		if mood=="alert":
			var gap := roundi(4.1*strength)
			if gap==0:
				continue
			for j in range(13,gap,-1):
				var shift := roundi(gap*(1.0-smoothstep(float(gap),14.0,float(j))))
				img.set_pixel(x,y+j,img.get_pixel(x,y+j-shift))
			var ink := img.get_pixel(x,y).lerp(Color("36171b"),0.8)
			for j in gap:
				var tone := ink if j<gap-1 else ink.lerp(Color("9c4941"),0.55)
				img.set_pixel(x,y+j,tone)
		elif mood=="pleased":
			var lip := img.get_pixel(x,y+2)
			if lip.r>lip.g*1.25 and lip.r>0.42:
				img.set_pixel(x,y+2,lip.lerp(Color("ffc794"),0.38*strength))
		elif mood=="resolved":
			var c := img.get_pixel(x,y)
			img.set_pixel(x,y,c.darkened(0.28*strength))
