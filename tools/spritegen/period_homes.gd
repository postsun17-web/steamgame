extends RefCounted
## Alternative residential plans. The original Silla, Tang and Edo plans
## live in SpriteCatalog. All coordinates use the existing 32-unit parcel.
static func draw(c: IsoCanvas, s: Dictionary, v: int, t: int) -> bool:
	var era := int(s.era)
	if (s.nation == "japan" and era == 3) or (s.nation != "japan" and era == 0):
		return false
	var end := 30 if t <= 3 else 62
	Kit.yard(c,2,2,end,end,s["dirt"],2)
	match s.nation:
		"korea": _korea(c,s,v,t,era)
		"china": _china(c,s,v,t,era)
		"japan": _japan(c,s,v,t,era)
	return true


static func _wing(c: IsoCanvas,s: Dictionary,x: int,y: int,w: int,d: int,h: int,rise: int,wall: String,roof: String,paint := false,base := 2) -> void:
	var opt := {"roof":roof,"walls":wall,"base":base,"wall":h,"rise":rise,"paint":paint,
		"eave":clampf(mini(w,d)*0.26,1.8,5.0),"door_l":[[w*0.29,w*0.71]],"win_r":[[d*0.24,d*0.66]]}
	Kit.hall(c,s,x,y,x+w,y+d,opt)


static func _korea(c: IsoCanvas,s: Dictionary,v: int,t: int,e: int) -> void:
	if t < 4:
		var tiled := t == 3
		var roof := "tile" if tiled else "thatch"
		var wall := "plaster" if tiled else "mud"
		match e:
			1: # Raised side-on house with an exposed wooden porch.
				_wing(c,s,5+v,5,10+t*2,12+t*3,4+t*3,6+t*3,wall,roof,tiled,2+t)
				c.box(15+t*2+v,6,0,20+t*2+v,16+t*3,t+2,s.wood,s.deck,false)
				Kit.jars(c,s,23,8+v*3,t+1,c.sd)
			2: # Low earthen enclosure, bent return wing.
				_wing(c,s,5,5+v,11+t*4,10,4+t*3,5+t*3,wall,roof)
				Kit.stone_wall(c,s,1,1,31,31,[1,2,3],3+t,[2,10,17])
				if t > 1:
					_wing(c,s,18,16,9,11,5+t,4+t*2,wall,roof)
				Kit.jars(c,s,5,20,2+v,c.sd)
			3: # Street-facing gate and a deep side kitchen.
				_wing(c,s,5,5,8+t*4,11+v,5+t*3,6+t*3,wall,roof)
				_wing(c,s,4,17+v,7+t,8,4+t,5+t,"wood","thatch")
				Kit.stone_wall(c,s,1,1,30,30,[1,2],4,[2,16,24])
				if tiled:
					_wing(c,s,15,23,12,5,8,6,"open","tile")
				Kit.jar(c,s,26,18)
		return
	var rank := t-4
	Kit.stone_wall(c,s,1,1,63,63,[0,1,2,3],4+rank,[2,23,38])
	match e:
		1: # Broad blue-green main roof and an elevated waterside gallery.
			Kit.yard(c,28,31,58,55,s.water_still,2,0.3)
			_wing(c,s,7,7,18,39,12+rank*6,13+rank*3,"plaster","tile",true,4+rank)
			if rank != 2:
				_wing(c,s,29,9,24,15,9+rank*4,10+rank*2,"plaster","tile_hip",true)
			Kit.pine(c,s,12,52,20+v*7,c.sd)
			if rank > 0:
				_wing(c,s,37,36,17,14,10+rank*3,11+rank,"open","tile_hip",true,5)
				c.box(23,36,0,38,42,4,s.wood,s.deck,false)
			if rank == 2:
				_wing(c,s,22,52,18,8,13,10,"open","tile",true)
				_wing(c,s,29,7,25,18,30,16,"plaster","tile",true,6)
		2: # White plaster, a long horizontal ridge and a quiet inner court.
			_wing(c,s,8,7,47,15,11+rank*5,11+rank*3,"plaster","tile",false,3+rank)
			c.box(7,22,0,56,28,3+rank,s.wood,s.deck,false)
			_wing(c,s,41,32,14,21,9+rank*4,10+rank*2,"plaster","tile")
			Kit.tree(c,s,10+v*4,40,22+rank*3,c.sd,true)
			Kit.jars(c,s,25,33,5,c.sd)
			if rank > 0:
				_wing(c,s,6,48,24,10,10,9,"wood","tile")
			if rank == 2:
				_wing(c,s,5,27,16,17,24,15,"open","tile_hip",false,7)
				_wing(c,s,31,52,15,8,15,10,"open","tile")
		3: # Densely occupied compound with a separate street range.
			_wing(c,s,7,7,16,36,12+rank*6,12+rank*3,"plaster","tile")
			_wing(c,s,28,7,26,14,11+rank*6,11+rank*3,"plaster","tile")
			_wing(c,s,6,48,31,11,9+rank*2,8+rank*2,"wood","thatch" if t==4 else "tile")
			Kit.jars(c,s,29,32+v*5,5,c.sd)
			if rank > 0:
				_wing(c,s,42,28,14,30,13+rank*3,12,"plaster","tile",false,4)
			else:
				Kit.pine(c,s,49,38,21,c.sd)
			if rank == 2:
				_wing(c,s,21,45,20,13,21,14,"open","tile",true,4)
				c.box(20,44,10,42,59,12,s.wood,s.deck,false)


## A stepped party wall with a tiled cap on the exposed end of a roof.
static func _gable(c: IsoCanvas,s: Dictionary,x: int,y: int,d: int,h: int) -> void:
	for i in 5:
		var start := y+d*i/5.0
		var top := h+4*(2-absi(i-2))
		c.box(x,start,0,x+2,start+d/5.0,top,s.plaster,s.tile,false)
		c.box(x-1,start,top,x+3,start+d/5.0,top+1.5,s.tile,null,false)


static func _china(c: IsoCanvas,s: Dictionary,v: int,t: int,e: int) -> void:
	var big := t >= 4
	var r := t-4 if big else t-1
	var edge := 62 if big else 30
	var mid := 32 if big else 16
	var w := 42 if big else 17
	var d := 17 if big else 9
	var h := (13 if big else 6)+r*(7 if big else 4)
	var rise := (12 if big else 6)+r*2
	var x := 11 if big else 7
	Kit.stone_wall(c,s,1,1,edge,edge,[0,1,2,3],3+r+e,[2,mid-5,mid+5])
	match e:
		1: # Song wharf houses: a tall narrow rear range, gallery and awning.
			_wing(c,s,5,5,d+3,w,h+2,rise+1,"plaster","tile",true,3)
			if big:
				if r != 2:
					_wing(c,s,30,7,24,14,h-2,rise-1,"plaster","tile",true)
				Kit.stall(c,s,30,22,54,30,s.cloth_b,10)
				if r > 0:
					_wing(c,s,41,35,14,19,10+r*5,10,"open","tile",true)
				if r == 2:
					_wing(c,s,8,50,28,9,17,11,"open","tile",true)
					_wing(c,s,31,8,22,12,42,17,"plaster","tile",true)
					c.box(29,6,23,55,22,25,s.red,s.deck,false)
			else:
				if r > 0:
					Kit.stall(c,s,18,9,27,20,s.cloth_b,7+r*2)
				if r == 2:
					_wing(c,s,10,23,13,5,8,6,"open","tile",true)
		2: # Jiangnan: staggered white fire walls bracket the grey roof.
			_wing(c,s,x,6,w,d,h,rise,"plaster","tile")
			for end in [x-2,x+w]:
				_gable(c,s,end,4,d+4,h+rise-4)
			if big:
				for side in [6,43]:
					_wing(c,s,side,30,14,22,9+r*4,9+r*2,"plaster","tile")
					_gable(c,s,side+13,29,24,14+r*5)
				if r > 0:
					_wing(c,s,23,50,19,10,13+r*3,10,"open","tile")
				if r == 2:
					_wing(c,s,20,30,24,11,19,13,"plaster","tile")
			elif r > 0:
				_wing(c,s,5,18,7+r*3,9,6+r*2,5+r,"plaster","tile")
		3: # Pearl River merchant residence with covered frontage.
			_wing(c,s,x,5,w,d+2,h+2,rise,"mud","tile_hip",true)
			if big:
				for side in [7,43]:
					_wing(c,s,side,29,14,19,11+r*5,10+r*2,"mud","tile_hip",true)
				_wing(c,s,14,51,36,8,9+r*4,8+r,"open","tile",true)
				if r > 0:
					_wing(c,s,23,31,18,13,13+r*5,12,"open","tile_hip",true)
				if r == 2:
					for side in [6,45]:
						_wing(c,s,side,7,13,14,37,16,"plaster","tile_hip",true)
			else:
				_wing(c,s,4,20,10+5*r,6,5+3*r,5+r,"open","tile",true)
			for side in [mid-6,mid+6]:
				c.cyl(side,edge-2,1.6,5+r,9+r,s.red)
	Kit.jars(c,s,mid-3,edge-6-v,2+v,c.sd)


static func _japan(c: IsoCanvas,s: Dictionary,v: int,t: int,e: int) -> void:
	var big := t >= 4
	var r := t-4 if big else t-1
	var h := (12 if big else 5)+r*(6 if big else 5)
	var rise := (12 if big else 7)+r*2
	var end := 61 if big else 29
	var w := 19 if big else 10+r*2
	match e:
		0: # Timber platforms and detached pavilions around a garden.
			var length := 34 if big else 10+4*r
			var start := 13 if big else 6
			_wing(c,s,start,6,length,w,h-2 if big else h,rise-2 if big else rise,"wood","tile_hip" if t >= 3 else "thatch",false,3+r)
			if t == 1:
				Kit.fence(c,s,3,4,3,26,6)
				Kit.bush(c,s,22,9,4,c.sd)
			c.box(start-1,6+w,0,start+1+length,11+w,3+r,s.wood,s.deck,false)
			if big:
				Kit.yard(c,27,37,57,56,s.water_still,2,0.4)
				_wing(c,s,8,36,13,18,9+r*3,10,"open","tile_hip",false,4)
				if r > 0:
					_wing(c,s,49,10,10,30,13+r*3,11,"wood","tile",false,4)
				if r == 2:
					_wing(c,s,27,36,17,14,18,14,"open","tile_hip",true,5)
					c.box(29,25,0,36,37,4,s.wood,s.deck,false)
			elif r > 0:
				Kit.bush(c,s,26,23,3,c.sd)
		1: # Gable-end timber houses behind a tall board enclosure.
			Kit.fence(c,s,2,3,2,end,6+r)
			Kit.fence(c,s,2,end,end-12,end,6+r)
			_wing(c,s,6+v,5,w,38 if big else 16,h+1,rise+2,"wood","thatch")
			if big:
				_wing(c,s,32,6,17,24,h-3,rise,"wood","thatch")
				_wing(c,s,7,48,22,10,8+r*3,8,"wood","thatch")
				if r > 0:
					_wing(c,s,37,35,17,20,13+r*4,13,"wood","tile")
				if r == 2:
					_wing(c,s,28,45,10,14,35,14,"open","tile")
					c.box(26,44,18,40,60,20,s.wood_dark,s.deck,false)
			else:
				Kit.logs(c,s,24,8,2+r,10,false)
		2: # A narrow shop with a court behind the street range.
			_wing(c,s,6,6,w,44 if big else 15,h+2,rise,"wood","tile" if t>1 else "thatch")
			Kit.stall(c,s,5,end-9,w+7,end-2,s.cloth_a,7+r*2)
			if big:
				if r != 2:
					_wing(c,s,30,7,24,14,10+r*4,10,"plaster","tile")
				Kit.tree(c,s,44,32,16+v*6,c.sd)
				if r > 0:
					_wing(c,s,30,43,24,11,12+r*3,10,"wood","tile")
					Kit.stall(c,s,30,54,54,60,s.cloth_b,10)
				if r == 2:
					_gable(c,s,25,5,45,h+9)
					_wing(c,s,30,7,24,14,37,16,"plaster","tile")
					c.box(28,6,21,56,23,23,s.wood_dark,s.deck,false)
			elif r > 0:
				Kit.fence(c,s,27,3,27,24,6)
	Kit.barrel(c,s,end-4,7+v*5)
