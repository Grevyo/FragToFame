extends "res://tools/map_author_base.gd"
## Afterhours. Author with --headless --script res://tools/author_afterhours.gd,
## then run tools/bake_sim_maps.gd with -- --only=map_f2f_afterhours.
## Coordinates are metres. +X points down the railway towards the police box.
const ROSE := "neon_rose"
const BLUE := "neon_aqua"
const UV := "neon_iris"
const FIRE := "neon_amber"
const MINT := "neon_jade"
const GOLD := "neon_lemon"
const INK := "night_ink"
const ROAD := "night_road"
const TILE := "night_tile"
const HIGH := "night_tower"
const IRON := "rail_iron"
const WOOD := "keep_oak"
const RED := "estate_claret"
const PAPER := "lamp_glass"
const GLASS := "glass"
const WALL := "concrete"
const LINE := "plaster_white"
const LEVEL := 4.0
var batch: Array[Dictionary] = []


func _official_id() -> String:
	return "map_f2f_afterhours"


# Use the studio's multi-piece command so a run of lights is a single edit.
func put(type: String, position: Vector3, size: Vector3 = Vector3.ZERO, rotation: float = 0.0,
		props: Dictionary = {}, material: String = "") -> String:
	var piece := MapDocument.make_piece(type,position,rotation,size)
	piece["layer"] = studio.get("active_layer")
	piece["material"] = material
	(piece["props"] as Dictionary).merge(props,true)
	batch.append(piece)
	return ""


func _build() -> void:
	controller.set_metadata("Afterhours","F2F official","Midnight in a Japanese entertainment district. Fight through a stopped train or under its tracks. The violet Helix club holds A. Past the lanterns and noodle counters, B sits under the festival drum.")
	controller.set_lighting({"sun_yaw": 215.0,"sun_pitch": 52.0,"sun_energy": 0.48,"sun_color":"aebcff",
		"ambient_color":"8492d8","ambient_energy":1.25,"haze":0.48,"sky":"neon_night"})
	layer("City blocks")
	_streets()
	layer("The last train")
	_train()
	layer("Helix")
	_club()
	layer("Festival")
	_market()
	layer("Gameplay")
	_match()
	layer("Tactics")
	_tactics()
	_dress()
	controller.add_pieces(batch, "Build Afterhours")


func _box(x: float,z: float,w: float,d: float,h: float,mat: String,y: float=0.0,yaw: float=0.0) -> void:
	put("block",Vector3(x,y,z),Vector3(w,h,d),yaw,{},mat)


func _wall(x1: float,x2: float,z1: float,z2: float,h: float,mat: String=IRON) -> void:
	mass("building",x1,x2,z1,z2,h,mat)


func _streets() -> void:
	# The edge follows the blocks, leaving no traversable perimeter path.
	mass("floor",-48,-32,-6,26,0.5,TILE,-0.5)
	mass("floor",-32,-16,-29,26,0.5,ROAD,-0.5)
	mass("floor",-16,34,-36,33,0.5,ROAD,-0.5)
	mass("floor",34,42,-20,10,0.5,TILE,-0.5)
	for r: Array in [[-49,-48,-7,27],[-48,-32,-7,-6],[-48,-16,26,27],[-33,-32,-30,-6],
			[-32,-16,-30,-29],[-17,-16,-37,-29],[-16,35,-37,-36],[34,35,-36,-20],
			[34,43,-21,-20],[42,43,-20,11],[34,42,10,11],[34,35,10,34],[-17,34,33,34],[-17,-16,26,33]]:
		_wall(r[0],r[1],r[2],r[3],11,"deck_seam")
	# West fork. The northern branch goes through the video arcade.
	_wall(-38,-32,4,16,9,"blue_zinc")
	_wall(-48,-43,-6,3,8,IRON)
	_wall(-48,-43,19,26,8,IRON)
	_wall(-29,-23,9,20,7,RED)
	_wall(-32,-26,24,26,7,IRON)
	_wall(-32,-26,-12,-2,8,"flaked_teal")
	_wall(-28,-20,-22,-16,9,"deck_vents")
	_wall(-32,-29,-29,-23,7,INK)
	_wall(-21,-12,-29,-25,12,IRON)
	_wall(-18,-12,-18,-6,12,INK)
	_box(-25,-7,2.8,4,2.4,"metal_painted",0,12)
	_box(-26,2,2.2,2.2,1.18,WALL)
	_box(-24,-25,2,2,1.24,IRON)
	_box(-15,-21,2.2,2,1.12,INK,0,-26)
	_box(-40,20,2.4,3,2.5,INK)
	# Boulevard runs diagonally below the train. It splits into two different site approaches.
	_wall(-16,-9,8,18,8,"rail_brick")
	_wall(-10,-4,-14,-6,7,"blue_zinc")
	_wall(1,10,6,13,8,"rail_louvers")
	_wall(4,11,-15,-6,10,IRON)
	_wall(-5,-1,17,26,9,WOOD)
	_wall(-16,-10,23,33,7,RED)
	_wall(-3,4,30,33,7,WOOD)
	_wall(5,11,19,27,7,RED)
	_box(-6,7,3.2,3.2,2.6,IRON,0,28)
	_box(0,-4,3.2,3,2.35,INK,0,-18)
	_box(-8,21,2.5,2,1.24,IRON)
	_box(-2,12,1.8,3,1.3,WALL)
	_box(1.7,21,1.7,3,2.35,WOOD,0,15)
	# Defender routes run behind the east stair. They diverge at the police box.
	_wall(34,38,-14,-5,9,"deck_seam")
	_wall(38,42,-20,-12,9,IRON)
	_wall(38,42,1,10,9,IRON)
	_wall(21,24,-14,-9,7,INK)
	_wall(22,29,-3,5,8,WALL)
	_wall(25,34,-36,-25,10,IRON)
	_wall(16,21,-31,-26,8,"deck_vents")
	_wall(13,18,5,12,8,"rail_brick")
	_wall(24,29,9,14,7,WOOD)
	_box(31,2,2.4,3,1.3,WALL,0,15)
	_box(27,-22,2.4,3.4,2.5,IRON,0,30)
	_box(20,3,1.6,1.6,1.2,WALL)


func _train() -> void:
	# Platforms have open sides. Stairs run in opposite directions.
	mass("platform",-24,-17,-3,3,0.44,IRON,3.56)
	mass("platform",12,19,-3,3,0.44,IRON,3.56)
	put("stairs",Vector3(-20,0,8.5),Vector3(4.6,4,11),0,{},"steel_grating")
	put("stairs",Vector3(15,0,-8.5),Vector3(4.6,4,11),180,{},"steel_grating")
	for x: int in [-18,12]:
		for z: float in [-2.1,2.1]:
			_box(x,z,1.24,1.24,3.56,WALL)
	_box(-4,0,1.45,4.2,3.6,WALL)
	_box(6,-1.2,1.8,1.6,3.6,WALL)
	mass("platform",-17,12,-2.1,2.1,0.48,"deck_alloy",3.52)
	for side: int in [-1,1]:
		var z := float(side)*2
		_box(-2.5,z,29,0.23,0.28,INK,3.54)
		var ends := [-17,-10,-7,4,7,12] if side == -1 else [-17,-14,-11,0,3,12]
		for j: int in [0,2,4]:
			var a := float(ends[j])
			var b := float(ends[j+1])
			_box((a+b)/2,z,b-a,0.19,3.1,"deck_alloy",LEVEL)
		_box(-2.5,z,29,0.24,0.5,INK,6.6)
	_box(-2.5,0,29.4,4.32,0.29,"deck_seam",7.1)
	_box(-5,1.12,1.8,1.55,2.58,IRON,LEVEL)
	_box(0,-1.2,1.6,1.4,2.58,IRON,LEVEL)
	_box(-14,-1.4,3,0.96,0.86,IRON,LEVEL)
	_box(9,1.4,3.5,0.96,0.86,IRON,LEVEL)
	_box(-23.7,0,0.35,5.8,1.12,IRON,LEVEL)
	_box(18.7,0,0.35,5.8,1.12,IRON,LEVEL)


func _club() -> void:
	# A. A recessed stage facing a ring of booths and a split entrance at the east bar.
	_wall(-16,-10,-36,-29,9,IRON)
	_wall(-10,-7,-36,-26,8,INK)
	_wall(-10,-7,-21,-16,8,INK)
	_wall(-7,-3,-19,-16,8,INK)
	_wall(2,12,-20,-16,8,INK)
	_wall(12,16,-23,-16,8,INK)
	_wall(12,16,-36,-28,8,INK)
	mass("roof",-10,16,-36,-16,0.4,INK,8)
	_box(4,-33.3,11,5.4,0.74,"deck_seam")
	_box(4,-31.7,5,1.7,1.48,INK,0.74)
	_box(-2,-26,3.8,3.2,2.64,INK,0,30)
	_box(8.6,-23,3.4,2.8,1.17,INK,0,-18)
	_box(-3,-33,3.2,6,2.85,INK)
	_box(10.7,-32.4,2.6,7.2,2.85,INK)
	_box(11,-13,1.6,3,1.3,IRON)


func _market() -> void:
	# B. Open festival court, with a staggered hook around the back of the ramen stands.
	_wall(8,14,30,33,8,WOOD)
	_wall(15,18,17,24,6,WOOD)
	_wall(23,28,26,33,8,RED)
	_wall(31,34,15,23,7,WOOD)
	_box(26,18,4,2.4,2.65,RED,0,15)
	_box(20,25.4,3.3,2.4,1.2,WOOD)
	_box(26,23,2.3,2,1.26,WOOD)
	_box(20,13,2,2.3,1.18,WOOD)
	_box(15,27,1.65,1.65,2.1,RED)
	_box(31,30,2.3,2,1.2,WOOD)


func _match() -> void:
	for offset: int in [-4,-2,0,2,4]:
		put("spawn_attack",Vector3(-44.2,0,13.3+offset),Vector3.ZERO,-90)
		put("spawn_defence",Vector3(30,0,-10+offset),Vector3.ZERO,90)
	put("buy_zone",Vector3(-43,0,13.3),Vector3(9,3,11),0,{"team":"attack"})
	put("buy_zone",Vector3(30,0,-10),Vector3(7,3,11),0,{"team":"defence"})
	put("bombsite",Vector3(4,0,-26),Vector3(8,3,7),0,{"site":"A"})
	put("bombsite",Vector3(22,0,21),Vector3(7.8,3,7.4),0,{"site":"B"})


func _tactics() -> void:
	area("Taxi Rank",-48,-38,4,19)
	area("Record Shop",-43,-32,-6,4)
	area("Game Centre",-32,-23,-2,8)
	area("Capsules",-26,-18,-14,-3)
	area("Backstreet",-32,-28,-28,-12)
	area("Karaoke",-28,-12,-25,-18)
	area("Coat Check",-13,-7,-25,-21,"entrance_a")
	area("Velvet",-3,2,-20,-15,"entrance_a")
	area("Helix",-7,12,-36,-20)
	area("Stage",-2,10,-36,-30)
	area("Green Room",12,21,-28,-21)
	area("Loading",16,30,-36,-21)
	area("Fire Exit",16,21,-21,-12)
	area("West Platform",-24,-17,-3,3,"",4)
	area("Last Train",-17,12,-2,2,"",4)
	area("East Platform",12,19,-3,3,"",4)
	area("Underpass",-16,-5,-3,3)
	area("Crossing",-3,5,-2,5,"mid")
	area("Koban",26,34,-15,-5)
	area("Posters",24,33,-20,-14)
	area("East Gate",19,28,-9,-3)
	area("Riverside",29,38,-3,9)
	area("South Exit",-43,-31,16,26)
	area("Love Hotel",-31,-16,20,26)
	area("Vending",-16,-5,18,23)
	area("Noren",-10,4,26,33)
	area("Plum Lane",0,11,13,19)
	area("Lottery",5,15,27,30)
	area("Drum Gate",11,16,14,17,"entrance_b")
	area("Ramen Bend",15,21,25,30,"entrance_b")
	area("Lanterns",18,31,15,26)
	area("Sake Bar",28,34,23,33)
	area("Kitchen",18,24,5,14)
	anchor("Left speaker","plant",Vector3(1,0,-27))
	anchor("Booth","plant",Vector3(6,0,-25))
	anchor("Open market","plant",Vector3(20,0,20))
	anchor("Drum side","plant",Vector3(23,0,22))
	anchor("Under rail","default",Vector3(-10,0,0))
	anchor("Blue stair","default",Vector3(-20,0,16))
	anchor("Arcade","default",Vector3(-28,0,5))
	anchor("Front flash","utility",Vector3(0,0,-12))
	anchor("Drum smoke","utility",Vector3(10,0,15))
	anchor("Train smoke","utility",Vector3(-12,0,5))
	hint("ai_hold",Vector3(9.7,0,-27),120,"A")
	hint("ai_hold",Vector3(-5,0,-28),205,"A")
	hint("ai_hold",Vector3(28,0,20),80,"B")
	hint("ai_hold",Vector3(22,0,16),145,"B")
	hint("ai_angle",Vector3(8,0,3),90,"")
	hint("ai_cover",Vector3(26,0,8),120,"")


func _dress() -> void:
	layer("Tower district")
	_skyline()
	layer("Shopfronts")
	_shops()
	layer("Midnight express")
	_railway()
	layer("Dance floor")
	_helix()
	layer("Paper lanterns")
	_festival()
	layer("Street furniture")
	_city()
	_extras()


const COLOURS := {ROSE:"ff3273",BLUE:"1ccfff",UV:"a257ff",MINT:"2dffcd",FIRE:"ff6420",GOLD:"ffd249"}
const NAMES := [
	["カラオケ","ECHO   /   7F",ROSE],["ゲーム","PIXEL   CLUB",BLUE],["ラーメン","MIDNIGHT   RAMEN",FIRE],
	["レコード","VINYL   ROOM",MINT],["ホテル","LUNA    HOTEL",UV],["居酒屋","SAKE   HOUSE",GOLD],
	["喫茶店","KISSA   24",BLUE],["焼き鳥","YAKITORI",FIRE],["シネマ","CINEMA   88",ROSE],
	["麻雀","JADE   TABLE",MINT],["写真館","FLASH   STUDIO",UV],["寿司","SUSHI   BAR",GOLD],
	["音楽","SOUND   WAVE",UV],["夜市","NIGHT   MARKET",FIRE],["花屋","BLOOM",ROSE],
]

# Local axes on the face of a shop. Positive depth comes out towards the street.
var front := Vector2.ZERO
var along := Vector2.RIGHT
var out := Vector2.DOWN
var yaw := 0.0


func _face(x: float,z: float,angle: float) -> void:
	front = Vector2(x,z)
	yaw = angle
	along = Vector2.from_angle(deg_to_rad(-angle))
	out = -along.orthogonal()


func _trim(t: float,y: float,w: float,h: float,mat: String,depth: float=0.1,thick: float=0.1) -> void:
	var p := front+along*t+out*depth
	_box(p.x,p.y,w,thick,h,mat,y,yaw)


func _text(words: String,t: float,y: float,w: float,h: float,mat: String=INK,depth: float=0.22) -> void:
	var p := front+along*t+out*depth
	put("enamel_sign",Vector3(p.x,y,p.y),Vector3(w,h,0.09),yaw,{"text":words},mat)


func _lit(t: float,y: float,colour: String,energy: float=2.4,reach: float=9,depth: float=1.9) -> void:
	var p := front+along*t+out*depth
	lamp(Vector3(p.x,y,p.y),energy,reach,COLOURS.get(colour,colour))


func _skyline() -> void:
	# Window bands, rooftop beacons and setback office towers.
	for side: int in [-1,1]:
		for i: int in 10:
			var u := i*12-56
			var h := 15 + (i*13 + 19*side+40)%31
			for axis: int in 2:
				var x := u if axis==0 else side*59
				var z := side*47 if axis==0 else u
				var top := h+axis*8
				_box(x,z,11,11,top,HIGH)
				_box(x,z,11.2,11.2,0.22,ROSE if i%3==0 else BLUE,top-1)
				_box(x,z,5,5,3,IRON,top)
				_box(x,z,0.24,0.24,6,IRON,top+3)
				_box(x,z,0.37,0.37,0.39,ROSE,top+9)
	for r: Array in [[-35,10,6,11,9,15],[-26,14,5,10,7,18],[-15,-12,6,11,12,19],[7,-10,6,8,10,12],
			[5,9,8,6,8,18],[25,1,6,8,8,14],[36,-9,4,9,9,12],[-12,13,6,9,8,11],[-25,-19,7,6,9,10]]:
		_box(r[0],r[1],r[2],r[3],r[5],HIGH,r[4])


func _shop(x: float,z: float,angle: float,width: float,n: int) -> void:
	_face(x,z,angle)
	var data: Array = NAMES[n%NAMES.size()]
	var colour := str(data[2])
	var rail := width*0.5-0.24
	var accent := n%3
	_trim(0,0,width,4.8,INK,0.035)
	_trim(0,0.4,width-0.45,2.36,"rail_louvers" if accent==1 else GLASS,0.12)
	_trim(0,0.11,width-0.12,0.15,colour,0.14)
	for i: int in [-1,1]:
		_trim(rail*i,0,0.24,4.9,IRON,0.16,0.26)
		_trim(rail*i,0.1,0.075,4.6,colour,0.32)
		_trim(rail*i*0.4,0.4,0.12,2.5,"brass",0.21)
	_trim(0,2.68,width,0.23,INK,0.38,0.84)
	_trim(0,2.8,width,0.095,colour,0.83)
	_trim(0,3,width-0.18,1.64,colour,0.18)
	_text(data[0],0,3.5,width-0.36,1.06,INK,0.26)
	_text(data[1],0,3.08,width-0.36,0.45,INK,0.26)
	if accent==0:
		for i: int in 5:
			_trim((i-2)*width*0.169,2.02,width*0.159,0.63,RED,0.42)
		_text("営 業 中",0,1.13,1.49,0.55,INK,0.28)
		_trim(0,1.04,1.65,0.72,colour,0.23)
	elif accent==2:
		_trim(0,2.17,width-0.4,0.09,PAPER,0.21)
		_trim(-width*0.32,0.7,width*0.17,1.15,"cloth_red",0.22)
		_text("24",width*0.3,1.26,0.86,0.78,colour,0.25)
	_trim(0,4.75,width+0.12,0.25,"deck_seam",0.22,0.62)
	for i: int in [-1,1]:
		_trim(i*width*0.23,5.2,width*0.39,1.35,GLASS,0.08)
		_trim(i*width*0.23,6.45,width*0.39,0.08,PAPER if i==1 else colour,0.15)
	_lit(0,2.8,colour,2.65,8,1.35)
	if n%2==0:
		_blade(rail-0.5,5.1,n+3)


func _blade(t: float,y: float,n: int) -> void:
	var data: Array = NAMES[n%NAMES.size()]
	var colour := str(data[2])
	var p := front+along*t+out*1.04
	var old := front
	var degrees := yaw
	var h := len(str(data[0]))*1.2+0.66
	for off: float in [0.25,h-0.42]:
		_trim(t,y+off,0.18,0.17,IRON,0.75,1.54)
	_trim(t,y,0.23,h,colour,1.18,1.53)
	for side: int in [-1,1]:
		_face(p.x,p.y,degrees+90*side)
		_text("\n".join(str(data[0]).split("")),0.14*side,y+0.11,1.37,h-0.22,INK,0.16)
	_face(old.x,old.y,degrees)


func _shops() -> void:
	for r: Array in [
		[-48,10,90,8,4],[-35,16,0,6,8],
		[-35,4,180,6,1],[-32,10,90,9,10],[-29,14,-90,8,6],[-26,20,0,6,14],
		[-23,14,90,9,4],[-16,13,-90,9,0],[-12.5,18,0,7,11],[-9,13,90,8,14],
		[-29,-2,0,6,1],[-26,-8,90,7,8],[-32,-19,90,8,2],[-24,-16,0,8,0],
		[-24,-22,180,7,4],[-18,-12,-90,9,12],[-15,-6,0,6,6],[-12,-11,90,7,8],
		[-7,-6,0,6,10],[-4,-10,90,7,9],[4,-11,-90,7,3],[7.5,-6,0,7,4],
		[5.5,6,180,8,1],[1,9.5,-90,6.5,0],[5.5,13,0,8,2],[10,9.5,90,6,5],
		[25.5,-3,180,7,6],[22,1,-90,7,10],[29,1,90,7,8],[34,-10,-90,7,9],
		[24,-11,90,5,1],[21,-11,-90,5,4],[28,-25,0,6,10],[34,-29,-90,6,3],
		[-5,21,-90,8,7],[-1,22,90,7,5],[-10,28,90,7,2],[8,19,180,6,5],[8,27,0,6,7],
		[15.5,12,0,5,11],[25.5,26,180,5,2],[31,19,-90,7,5],[26,9,180,4,7],
		[-21,26,180,8,9],[-31,26,180,7.5,6],[-39,26,180,7,2],[42,-5,-90,8,0]]:
		_shop(r[0],r[1],r[2],r[3],r[4])


func _railway() -> void:
	for side: int in [-1,1]:
		_face(-2.5,side*2,0 if side>0 else 180)
		_trim(0,6.64,29,0.14,BLUE,0.16)
		_trim(0,3.61,29,0.16,ROSE,0.16)
		var panes := [-16,-9.3,-7.1,-4.9,-2.7,4.5,6.7,9.0,11] if side>0 else [-15.5,-13.3,-11.2,-5.6,-3.3,-1.1,1.1,8.2,10.7]
		for x: float in panes:
			var t := (x+2.5)*side
			_trim(t,4.98,1.76,1.41,GLASS,0.12)
			_trim(t,6.25,1.65,0.08,PAPER,0.19)
			_trim(t,4.47,1.83,0.18,BLUE,0.12)
		_text("終電   /   LAST TRAIN",0,6.76,5,0.48,INK,0.22)
		_box(-2.5,side*1.43,28,0.15,0.09,PAPER,6.97)
		_box(-2.5,side*1.16,28,0.19,0.12,BLUE,3.43)
		_box(-2.5,side*0.69,28,0.13,0.09,INK,3.43)
	for x: int in [-15,-9,-3,3,9]:
		lamp(Vector3(x,6.25,0),2,7,"b8f1ff")
		lamp(Vector3(x,2.84,0),2.4,8,"5aabff" if x<0 else "ee6dfc")
		_box(x,0,0.21,4.25,0.24,IRON,3.29)
		for z: float in [-1.15,1.15]:
			_box(x,z,0.08,0.08,2.45,"brass",4)
	for x: int in [-20,15]:
		_box(x,0,7,6.2,0.23,IRON,7.84)
		for side: int in [-1,1]:
			_box(x+2.58*side,2.55*side,0.32,0.32,3.86,IRON,4)
			_box(x+2.58*side,2.55*side,0.34,0.34,0.16,ROSE,5.3)
			_box(x,2.93*side,6.9,0.15,0.13,BLUE,7.67)
		_face(x,2.93 if x<0 else -2.93,0 if x<0 else 180)
		_text("02    夜行線  /  NIGHT LINE",0,6.83,5.7,0.92,INK,0.15)
		_trim(0,6.75,5.7,0.08,GOLD,0.16)
		lamp(Vector3(x,7,0),3.3,9,"b1e8ff")
		lamp(Vector3(x,3,9 if x<0 else -9),2.9,10,"77cbff")
	for x: int in [-4,6]:
		_box(x,0 if x==-4 else -1.2,1.54 if x==-4 else 1.89,4.29 if x==-4 else 1.68,0.18,ROSE,2.6)
	_face(-4,2.1,0)
	_text("B  ›",0,1.21,1.3,0.85,INK)
	_face(-4,-2.1,180)
	_text("‹  A",0,1.21,1.3,0.85,INK)


# A neon circle in a vertical plane.
func _ring(x: float,y: float,z: float,r: float,mat: String) -> void:
	var vertices: Array = []
	var faces: Array = []
	for i: int in 40:
		var a := i*TAU/40
		for radius: float in [r,r*0.93]:
			vertices.append([x+cos(a)*radius,y+sin(a)*radius,z])
		var j := i*2
		var k := (j+2)%80
		faces.append_array([j,k,k+1,j,k+1,j+1])
	var piece := BrushGeometry.piece(vertices,faces,true)
	piece["layer"] = studio.get("active_layer")
	piece["material"] = mat
	batch.append(piece)


func _helix() -> void:
	_face(4,-36,0)
	_trim(0,0,15,7.94,INK,0.1)
	_ring(4,4.62,-35.73,3.18,UV)
	_ring(4,4.62,-35.7,2.75,ROSE)
	_ring(4,4.62,-35.67,2.37,BLUE)
	_text("H E L I X",0,4,7.6,1.4,INK,0.51)
	_text("ナイトクラブ",0,3.28,4,0.75,INK,0.51)
	_text("A",0,5.48,1.62,1.44,INK,0.52)
	for i: int in 19:
		var t := (i-9)*0.81
		if absf(t)<3.6:
			continue
		_trim(t,1.1,0.38,2.7+2.7*absf(sin(i*23.1)),BLUE if i%3==0 else ROSE,0.31)
	_face(4,-30.85,0)
	_trim(0,1.92,5.12,0.17,ROSE)
	for i: int in 23:
		_trim(i*0.21-2.31,0.82,0.14,0.22+(i*3%8)*0.095,UV if i%2 else BLUE)
	for i: int in 5:
		var r := 3.4+i*1.05
		for side: int in [-1,1]:
			_box(3,-26+side*r,r*2,0.12,0.11,UV if i%2 else ROSE,7.76)
			_box(3+side*r,-26,0.12,r*2,0.11,UV if i%2 else ROSE,7.76)
	for x: float in [-3,10.7]:
		for y: float in [1.1,3.05,5.0]:
			_ring(x,y,-28.68,0.79,UV)
			_ring(x,y,-28.65,0.49,ROSE)
		_box(x,-29.43,2.22,1.38,3.36,INK,2.76)
	for i: int in 7:
		_box(3.9,-29.65+1.22*i,8.5,0.06,0.06,UV,-0.046)
		_box(0.18+1.25*i,-26,0.068,8,0.06,ROSE,-0.046)
	_face(6,-16,0)
	_text("H E L I X",0,3.58,7.5,1.75,INK)
	_trim(0,3.38,7.6,0.16,UV,0.21)
	_face(-5,-16,0)
	_text("A    ‹",0,1.23,3.3,1.48,ROSE)
	_face(-10,-19,-90)
	_text("A   /   HELIX",0,2.9,3.9,1.04,UV)
	for r: Array in [[-4,-24,UV],[3,-29,ROSE],[8,-25,BLUE],[6,-32,UV],[0,-20,BLUE],[12,-26,ROSE],[-4,-31,ROSE]]:
		lamp(Vector3(r[0],4,r[1]),4.2,12,COLOURS[r[2]])
	for x: int in [-4,0,4,8,12]:
		_box(x,-16.45,0.31,0.95,0.16,ROSE,4.4)


func _lantern(x: float,z: float,y: float,mat: String) -> void:
	put("column",Vector3(x,y,z),Vector3(0.54,0.72,0.54),0,{},mat)
	for off: float in [-0.09,0.72]:
		put("column",Vector3(x,y+off,z),Vector3(0.33,0.095,0.33),0,{},INK)


func _festival() -> void:
	for z: int in [16,21,25]:
		_box(22,z,23.8,0.1,0.12,INK,6.4)
		for i: int in 14:
			var x := 11.7+1.61*i
			if z == 21 and absf(x-22) < 1.8:
				continue
			var drop := 0.3+absf(sin(PI*i/13))*1.43
			_box(x,z,0.06,0.06,drop,INK,6.44-drop)
			_lantern(x,z,5.65-drop,PAPER if i%3==0 else FIRE)
	for x: int in [13,22,30]:
		for z: int in [16,21,26]:
			lamp(Vector3(x,3.25,z),3.5,10,"ff9963" if x<30 else "ff5663")
	for x: int in [12,29]:
		for z: int in [14,24]:
			_box(x,z,0.53,0.53,5,RED)
			_box(x,z,0.65,0.65,0.71,INK)
		_box(x,19,0.64,12,0.44,RED,4.6)
		_box(x,19,0.84,13,0.29,INK,5.04)
		_box(x,19,0.28,11,0.28,RED,3.85)
		_face(x,19,-90)
		_text("夜 市",0,3.35,2.6,1.25,INK,0.39)
	_face(15,20.5,-90)
	_text("B",0,1.1,2.1,2.16,FIRE)
	_text("祭    /    YOI",0,3.7,5.6,1,INK)
	_face(18,20.5,90)
	_text("B    /    夜市",0,2,5,1.12,INK)
	_trim(0,3.2,6.6,0.18,FIRE,0.22)
	# Festival drum and gold hoops.
	put("column",Vector3(22,4.65,21),Vector3(2.7,2.1,2.7),0,{},RED)
	for y: float in [4.55,6.69]:
		put("column",Vector3(22,y,21),Vector3(2.88,0.19,2.88),0,{},"brass")
	_box(22,21,0.2,13,0.22,WOOD,7.23)
	_box(22,21,20,0.2,0.22,WOOD,7.23)
	_box(22,21,0.23,0.23,0.53,IRON,6.82)
	_face(22,22.38,0)
	_text("祭",0,4.98,1.56,1.49,FIRE)
	for z: int in [17,19,21,23]:
		_box(31,z,0.97,1.8,0.86,WOOD)
		_box(31,z,1.12,1.9,0.09,"brass",0.86)


func _vendor(x: float,z: float,angle: float,mat: String) -> void:
	_face(x,z,angle)
	_trim(0,0,2.2,2.44,RED if mat==ROSE else "alpine_blue",0,1.08)
	_trim(0,1.08,2,1.22,GLASS,0.55)
	_trim(0,0.28,1.4,0.31,INK,0.54)
	_trim(0.81,0.67,0.27,0.19,MINT,0.56)
	for i: int in 3:
		for j: int in 7:
			_trim(j*0.27-0.81,1.22+i*0.34,0.16,0.245,[mat,BLUE,GOLD,MINT,ROSE][(i+j)%5],0.6)
		_trim(0,1.13+i*0.34,1.9,0.06,PAPER,0.62)
	_text("ラムネ   /   SODA",0,0.65,1.35,0.33,INK,0.56)
	_lit(0,1.8,mat,1.55,5,1.38)


func _city() -> void:
	_vendor(-32.6,0.4,-90,ROSE)
	_vendor(18.8,-5.8,90,BLUE)
	_vendor(-8,24.5,0,ROSE)
	_vendor(30.1,7,0,BLUE)
	# A zebra crossing and paired yellow kerb lines under the viaduct.
	for i: int in 9:
		_box(-2.3+i*0.81,2.3,0.34,4.25,0.06,LINE,-0.05)
	for z: float in [5.03,5.36]:
		_box(-6,z,19,0.09,0.06,"rail_safety",-0.05)
	for r: Array in [[-42,11],[-39,1],[-32,20],[-18,22],[-12,27],[-6,30],[-26,-19],[-15,-22],[-5,-12],[1,-10],[14,-18],[22,-23],[31,-17],[30,-8],[34,2],[14,6],[1,16],[-16,4],[-22,5],[5,30],[19,29],[29,30]]:
		lamp(Vector3(r[0],3.9,r[1]),2.65,12,"adc8ff")
	# Taxi rank and the station departure boards.
	_marquee()
	_face(34,-9.5,-90)
	_text("交番    /    POLICE",0,5.45,7.1,1.25,INK,0.39)
	# The district clock over the north exit.
	_face(7.5,-6,0)
	_ring(7.5,10.5,-5.63,2.98,ROSE)
	_ring(7.5,10.5,-5.59,2.63,UV)
	_text("00 : 17",0,9.81,4.67,1.5,INK,0.55)
	_face(-18,-10,-90)
	_text("A    ↑",0,1.15,2.8,1.21,INK,0.52)
	_face(-12,18,0)
	_text("B    ›",0,1.1,2,1.13,INK,0.55)


func _marquee() -> void:
	_face(-38,10,-90)
	_trim(0,0,11.95,8.9,INK,0.05)
	_trim(0,2.06,11.6,1.86,ROSE,0.15)
	_text("A F T E R H O U R S",0,2.16,11.43,1.66,INK,0.26)
	_text("‹   A     H E L I X",-2.9,0.77,5.5,1.13,INK,0.26)
	_text("B    夜 市    ›",2.9,0.77,5.5,1.13,INK,0.26)
	_trim(-2.9,0.68,5.52,0.1,UV,0.3)
	_trim(2.9,0.68,5.52,0.1,FIRE,0.3)
	_text("不\n夜\n城",-4,4.24,1.87,4.36,INK)
	_text("夜\n遊\nび",4,4.24,1.87,4.36,INK)
	for i: int in [-1,1]:
		_trim(i*5.76,0.66,0.15,7.83,BLUE,0.32)
		_trim(i*2.86,4.33,0.08,4.12,ROSE,0.32)
		_lit(i*3.5,3.7,ROSE if i<0 else BLUE,2.0,8)
	_cat(0,4.24,0.31)


# Original pixel-art fortune cat. Contiguous pixels share one tube.
func _cat(t: float,y: float,step: float) -> void:
	var rows := ["..p.......p....","..pp.....pp....","..pwwwwwwwp....","..wwwwwwwww..w.",
		".wwwdwwwdwww.ww",".wppwwpwwppw.ww",".wwwwdddwww.ww.","..wwwwwwwww.ww.","...pppppppppp..",
		"...wwwggwww....","..wwwggggwww...","..wwwggdgwww...","..wwwggggwww...","..www.dd.www..."]
	for i: int in rows.size():
		var line := str(rows[i])
		var j := 0
		while j<line.length():
			var start := j
			var ch := line[j]
			j += 1
			while j<line.length() and line[j]==ch:
				j += 1
			if ch in ["w","g","p"]:
				_trim(t+((start+j)*0.5-7.5)*step,y+(rows.size()-i-1)*step,(j-start)*step,step,{"w":"neon_pearl","g":GOLD,"p":ROSE}[ch],0.36)


func _extras() -> void:
	layer("Station details")
	# Route maps, grab handles, windows, a bench and advertisements in the carriage.
	for s: int in [-1,1]:
		_face(-2.5,-s*2,0 if s>0 else 180)
		_trim(0,6.65,29,0.09,BLUE,0.21)
		_trim(0,6.01,27.6,0.095,IRON,0.86)
		for x: float in ([-15.5,-12,-4,-1.7,0.8,8.4,10.6] if s>0 else [-15.6,-9.4,-6.9,-3.3,-1.1,4.7,7.2,10]):
			var t := (x+2.5)*s
			_trim(t,5,1.69,1.28,INK,0.12)
			_trim(t,5.09,1.55,1.11,GLASS,0.18)
			_trim(t,5.95,1.51,0.06,BLUE,0.25)
			_trim(t,5.58,0.07,0.48,INK,0.86)
			_trim(t,5.48,0.29,0.1,"brass",0.86)
			_text("急行   /   EXPRESS" if x<0 else "終点    LAST STOP",t,6.35,1.85,0.29,INK,0.18)
	for x: int in [-14,9]:
		_box(x,1.41*signi(x),2.92,0.97,0.1,"cloth_red",4.87)
		_box(x,1.79*signi(x),2.92,0.16,0.52,"cloth_red",4.97)
	_face(-5,0.33,180)
	_text("A   ›",0,5,1.5,0.89,INK)
	_face(0,-0.5,0)
	_text("‹   B",0,5,1.36,0.95,INK)
	# Tiled routes and lamps above the lower crossing.
	for z: int in [-5,5]:
		_box(-2.5,z,38,0.08,0.08,INK,9.8)
	for x: int in [-19,-7,5,16]:
		_box(x,0,0.08,15,0.08,IRON,9.78)
		_box(x,-5,0.1,0.1,1.8,INK,8)
		_box(x,-5,1.2,0.19,0.13,PAPER,7.95)
	# Framed adverts and upper level service lights on blind corners.
	for r: Array in [[-26,9,180,0],[-29,-26,90,11],[5,23,-90,3],
			[22,-9,0,12],[18,8,90,10],[-12.5,8,180,0],[-36,-6,0,7],
			[21,33,180,2],[32,15,180,10],[39,10,180,5],[38,-17,-90,13],[21,-36,0,1]]:
		_face(r[0],r[1],r[2])
		var data: Array = NAMES[r[3]]
		_trim(0,0.57,2.35,3.44,data[2],0.14)
		_text(data[0],0,1.72,2.16,2.19,INK,0.25)
		_text(data[1],0,0.65,2.16,1.04,INK,0.25)
		_lit(0,2.48,data[2],1.4,6)
	# Drum supports, embroidered curtains, wooden stalls, ticket racks.
	for x: int in [12,29]:
		_box(x,21,0.17,0.17,2.15,WOOD,5.1)
	for z: int in [17,19,21,23]:
		_box(30.57,z,0.35,1.78,0.09,INK,0.96)
		for t: float in [-0.5,0.35]:
			put("column",Vector3(30.56,1.06,z+t),Vector3(0.27,0.19,0.27),0,{},"plaster_white")
	_face(18,20.5,90)
	for i: int in 8:
		_trim(i*0.8-2.8,3.68,0.75,1.14,RED if i%2==0 else "keep_banner",0.29)
		_trim(i*0.8-2.8,3.87,0.31,0.42,PAPER,0.36)
	_trim(0,4.79,7,0.31,WOOD,0.41,0.89)
	_face(22,19.62,180)
	_text("祭",0,4.98,1.56,1.49,INK)
	# The club's VIP booth and illuminated floor markers.
	_face(4,-30.7,0)
	_text("A   /   MAIN STAGE",0,0.25,4.5,0.51,INK)
	for x: int in [-5,1,10]:
		lamp(Vector3(x,2.4,-25),1.55,7,"fab0ff")
