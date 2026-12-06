extends RefCounted
## Per-portrait pixel registration. All coordinates are in unmirrored source space.
const MARKS := {
	"korea":preload("res://src/view/face_korea.gd").POINTS,
	"china":preload("res://src/view/face_china.gd").POINTS,
	"japan":preload("res://src/view/face_japan.gd").POINTS
}
## Medial brow lift, outer brow lift, lower lid lift, upper lid lift,
## mouth corner lift, lip extension and cheek highlight in native pixels.
const POSES := {
	"pleased":[0.8,0.6,0.85,-0.25,3.35,1.5,0.095],
	"worried":[3.3,-0.75,0.1,0.35,-2.2,-0.5,-0.035],
	"alert":[2.9,2.7,-0.45,1.15,-0.7,0.0,0.0],
	"resolved":[-1.6,1.4,0.35,-0.32,0.3,-1.2,-0.015]
}


## Cosine-like easing at the edge of each overlapping patch. The outline, dress
## and paper are never resampled. One source pixel per destination pixel.
static func _brush(x: float,y: float) -> float:
	var k := maxf(0.0,1.0-x*x-y*y)
	return k*k*(3.0-2.0*k)


static func paint(img: Image,nation: String,era: int,slot: int,mood: String) -> void:
	if not POSES.has(mood):
		return
	var m: Array = MARKS.get(nation,MARKS.korea)[clampi(era,0,3)*8+slot]
	var pose: Array = POSES[mood]
	var src := img.duplicate() as Image
	for side in 2:
		var i := side*2
		var outer := -1 if side==0 else 1
		var px := int(m[i])
		var py := int(m[i+1])
		var bx := int(m[8+i])
		var by := int(m[9+i])
		var mx := int(m[4+i])
		var my := int(m[5+i])
		var mid := floori((m[8]+m[10])*0.5)
		var lips := floori((m[4]+m[6])*0.5)
		for y in range(maxi(0,by-15),mini(192,py+20)):
			for x in range(maxi(0,px-25),mini(160,px+26)):
				if (x<=mid) != (side==0):
					continue
				var u := float(x-px)*outer
				var inner := _brush((x-bx)/18.0,(y-by)/10.0)
				var edge := _brush((u-9.0)/17.0,(y-by)/11.0)
				var lift: float = pose[0]*inner + pose[1]*edge*(1.0-inner)
				var lid := _brush(u/15.0,(y-py)/7.0)
				var lid_lift := lerpf(pose[3],pose[2],smoothstep(-2.0,2.0,float(y-py)))
				lift = lerpf(lift,lid_lift,lid)
				var cheek := _brush((u-3.0)/16.0,(y-py-10.0)/9.0)
				var iy := clampi(y+roundi(lift),0,191)
				var c := src.get_pixel(x,iy)
				if cheek>0.0 and c.r>c.g and c.g>c.b and c.r>0.42:
					c = c.lerp(Color("ffb077") if pose[6]>0.0 else Color("723525"),absf(pose[6])*cheek)
				img.set_pixel(x,y,c)
		for y in range(maxi(0,my-16),mini(192,my+17)):
			for x in range(maxi(0,mx-16),mini(160,mx+17)):
				if (x<=lips) != (side==0):
					continue
				var weight := _brush((x-mx)/15.0,(y-my)/15.0)
				weight *= smoothstep(0.0,13.0,absf(x-lips))
				if weight>0:
					var sx := clampi(x-roundi(outer*pose[5]*weight),0,159)
					var sy := clampi(y+roundi(pose[4]*weight),0,191)
					img.set_pixel(x,y,src.get_pixel(sx,sy))
