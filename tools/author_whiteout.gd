extends "res://tools/map_author_base.gd"
## Whiteout. The hotel stair rises along the outside of the lobby, while the
## baggage run doubles back beneath the piste. Rebuild in Creation Studio with
## godot --headless --script res://tools/author_whiteout.gd, then bake_sim_maps.

const SNOW := "alpine_snow"
const ICE := "alpine_ice"
const CEDAR := "alpine_cedar"
const RED := "alpine_red"
const BLUE := "alpine_blue"
const FIR := "alpine_fir"
const DARK := "metal_dark"
const LIGHT := "lamp_glass"
const OAK := "wood_dark"
const STONE := "ashlar_cold"


func _official_id() -> String:
	return "map_f2f_whiteout"


func _build() -> void:
	controller.set_metadata("Whiteout", "F2F official", "An Alpine hotel and a gondola station after a blizzard. Climb to the musicians' gallery over Grand Lobby A or cut under the frozen plaza to reach Boarding B. The red cabins mark the high route past the ticket office.")
	controller.set_lighting({"sun_yaw": 126.0, "sun_pitch": 47.0, "sun_energy": 1.12, "sun_color": "ffdec8",
		"ambient_color": "d4e6ff", "ambient_energy": 1.86, "haze": 0.46, "sky": "highland_afternoon"})
	layer("Piste and backstage")
	_ground()
	layer("Grand hotel")
	_hotel()
	layer("Glacier express")
	_station()
	layer("Promenade")
	_square()
	layer("Gameplay")
	_gameplay()
	layer("Tactics")
	_calls()
	_details()


func _box(x: float, z: float, w: float, d: float, h: float, mat: String, y: float = 0.0, yaw: float = 0.0) -> void:
	put("block", Vector3(x,y,z), Vector3(w,h,d), yaw, {}, mat)


func _solid(x: float, x2: float, z: float, z2: float, h: float, mat: String) -> void:
	mass("building", x, x2, z, z2, h, mat)
	mass("roof", x-0.12, x2+0.12, z-0.12, z2+0.12, 0.24, SNOW, h)


func _ground() -> void:
	mass("floor", -35,-12,-24,22,0.5,"planks",-0.5)
	mass("floor", 12,35,-24,0,0.5,"deck_alloy",-0.5)
	slab_with_holes("floor",-12,12,-32,33,0.5,SNOW,-0.5,[[3,8,15,25]])
	slab_with_holes("floor",12,35,0,33,0.5,SNOW,-0.5,[[15,20,0,10]])
	mass("floor",-35,-12,22,33,0.5,SNOW,-0.5)
	mass("floor",-17,12,33,48,0.5,"flagstones",-0.5)
	# The buried staff passage joins two stairs under different courtyards.
	mass("floor",3,20,10,15,0.5,"terrazzo",-4.1)
	put("stairs",Vector3(5.5,-3.6,20),Vector3(5,3.6,10),180,{},"steel_grating")
	put("stairs",Vector3(17.5,-3.6,5),Vector3(5,3.6,10),0,{},"steel_grating")
	for r: Array in [[2.5,3,9.5,25],[8,8.5,15,25],[3,15,9.5,10],[14.5,15,0,10],[20,20.5,0,15.5],[8,20,15,15.5]]:
		mass("wall",r[0],r[1],r[2],r[3],3.6,"rail_brick",-3.6)
	for x: int in [5,11,17]:
		lamp(Vector3(x,-1.0,12.5),2.3,8,"9ceaff")
		_box(x,12.5,2.2,0.32,0.1,LIGHT,-0.65)
	for z: float in [10.45,14.55]:
		_box(11.5,z,16,0.22,0.28,RED,-1.1)
	_box(11.6,11,2.4,2,2.45,BLUE,-3.6)
	# South: arrivals hall and the uphill fork.
	_solid(-18,-17,32,49,5,CEDAR)
	_solid(12,13,32,49,5,CEDAR)
	_solid(-17,12,48,49,5,STONE)
	_solid(-35,-17,33,35,5,STONE)
	_solid(12,35,33,35,5,STONE)
	_solid(-9,2,32,37,4,CEDAR)
	_solid(-17,-14,32,37,4,STONE)
	_solid(8,12,32,37,4,STONE)
	_box(-13,43,3,5,2.6,OAK)
	_box(8,40,4,2,2.4,OAK)
	# Patrol base. Both doors open to a dogleg behind the respective site.
	_solid(-13,-12,-33,-24,5,STONE)
	_solid(12,13,-33,-24,5,STONE)
	_solid(-12,12,-33,-32,5,STONE)
	_solid(-35,-12,-25,-24,8,OAK)
	_solid(12,35,-25,-24,8,BLUE)
	_solid(-6,5,-22,-17,5,STONE)
	_solid(-12,-8,-16,-10,5,CEDAR)
	_solid(8,12,-20,-12,5,BLUE)
	_box(1,-10,4,3.5,2.8,CEDAR,0,-22)


func _hotel() -> void:
	_solid(-36,-35,-24,33,8,STONE)
	_solid(-13,-12,-24,-21,7,OAK)
	_solid(-13,-12,-17,-6,7,OAK)
	_solid(-13,-12,-2,15,6,OAK)
	_solid(-13,-12,19,24,6,OAK)
	# Full-height hearth, reception desk and freestanding display.
	_box(-29,-12,4,4,8,STONE)
	_box(-19,-17,5,2.3,2.55,CEDAR)
	_box(-25,-7,4,1.3,1.15,OAK)
	_box(-17,-8,2.3,3,2.4,OAK)
	_box(-30,-20,4,2.5,1.25,CEDAR)
	# Open gallery, with sight to the hearth but no view of the CT crossing.
	mass("platform",-35,-26,-4,2,0.42,OAK,2.78)
	put("stairs",Vector3(-32.5,0,6.5),Vector3(5,3.2,9),0,{},"planks")
	_box(-32.5,-3.85,5,0.3,1.08,OAK,3.2)
	_box(-26.2,-0.7,0.4,5.4,1.05,OAK,3.2)
	_solid(-30,-26,2,12,6,OAK)
	_solid(-26,-19,-2,2,6,CEDAR)
	_solid(-23,-12,7,11,6,STONE)
	_solid(-35,-31,16,22,6,CEDAR)
	_solid(-27,-20,16,24,6,CEDAR)
	_solid(-32,-23,29,33,6,STONE)
	_solid(-18,-12,22,27,4,STONE)
	_box(-22,5,2,2,1.3,CEDAR)
	_box(-17,14,2.2,2.2,2.35,OAK)
	_box(-29,25,2.7,2.7,2.4,OAK,0,18)
	_box(-21,29,2.5,2,1.25,CEDAR)


func _station() -> void:
	_solid(35,36,-24,33,6,BLUE)
	_solid(12,13,-24,-21,7,BLUE)
	_solid(12,13,-17,-10,7,BLUE)
	_solid(12,13,-6,3,7,BLUE)
	_solid(13,20,-6,-3,6,"rail_louvers")
	_solid(24,29,-5,4,6,BLUE)
	_solid(33,35,-8,6,5,"rail_iron")
	_box(19,-16,3.4,3.4,2.5,BLUE)
	_box(27,-11,3,3,2.7,RED)
	_box(16,-12,2,3,1.3,DARK)
	_box(30,-19,4,1.6,2.6,DARK)
	# Switchback past a ski hut above the service stairs.
	_solid(12,15,3,16,4.5,STONE)
	_solid(20,23,2,11,4,BLUE)
	_solid(28,35,10,15,5,STONE)
	_solid(16,27,17,22,4,CEDAR)
	_solid(31,35,24,33,5,CEDAR)
	_solid(22,31,30,33,4,STONE)
	_solid(10,16,27,33,5,BLUE)
	_box(19,26,3.6,3,2.55,RED,0,-23)
	_box(29,22,1.8,3,1.2,DARK)
	_box(26,7.5,2,2,1.25,DARK)


func _square() -> void:
	_solid(-9,-3,20,28,4,CEDAR)
	_solid(-12,-6,4,11,5,STONE)
	_solid(6,12,6,12,5,CEDAR)
	_solid(8,12,15,23,4,BLUE)
	_solid(2.5,3,15,25,1.18,STONE)
	_solid(-3,3,11,15,3.6,CEDAR)
	_solid(-5,-2,-7,-3,2.8,STONE)
	_box(6,0,3,4,2.65,BLUE,0,25)
	_box(-7,15,2,2,1.22,OAK)
	_box(0,28,2.5,2.5,1.2,OAK)
	# Octagonal ice fountain.
	put("column", Vector3(0,0,3),Vector3(6,1.05,6),0,{},STONE)
	put("column", Vector3(0,1.05,3),Vector3(5.9,0.18,5.9),0,{},ICE)
	put("column", Vector3(0,1.23,3),Vector3(2.5,2.3,2.5),0,{},ICE)


func _gameplay() -> void:
	spawns("attack",Vector3(-3,0,41.6),0,Vector3(15,3,8))
	spawns("defence",Vector3(2.2,0,-28),180,Vector3(17,3,7))
	put("bombsite",Vector3(-23,0,-12),Vector3(8,3,7),0,{"site":"A"})
	put("bombsite",Vector3(23,0,-13),Vector3(8,3,7),0,{"site":"B"})


func _calls() -> void:
	area("Arrivals",-17,12,37,48)
	area("Bellhop",-17,-9,30,37)
	area("Shuttle",2,8,30,37)
	area("Car Park",-34,-17,22,32)
	area("Chalet",-20,-13,11,22)
	area("Rentals",-35,-24,11,22)
	area("Music Stair",-35,-30,2,11)
	area("Gallery",-35,-26,-4,2,"entrance_a",3.2)
	area("Cloakroom",-26,-13,2,7)
	area("Velvet Rope",-19,-13,-3,2,"entrance_a")
	area("Grand Lobby",-35,-13,-24,-3)
	area("Hearth",-34,-27,-16,-7)
	area("Bar",-14,-9,-6,-2,"entrance_a")
	area("Patrol",-12,12,-32,-22)
	area("Wine Cellar",-13,-6,-22,-17)
	area("Dispatch",5,13,-22,-17)
	area("North Arch",-8,8,-17,-8)
	area("Frozen Fountain",-6,6,-3,10,"mid")
	area("Post Office",-12,-3,12,19)
	area("Kiosk",-3,3,15,26)
	area("Baggage",3,8,15,25,"",-2)
	area("Staff Only",3,20,10,15,"",-3.6)
	area("Belt",15,20,0,10,"",-2)
	area("Concourse",15,24,-3,0)
	area("Turnstile",20,24,-6,-2,"entrance_b")
	area("Ticket Desk",9,15,-10,-6,"entrance_b")
	area("Boarding",13,35,-24,-6)
	area("Garage",29,33,-5,4,"entrance_b")
	area("Ski Run",23,35,4,10)
	area("Switchback",15,28,11,17)
	area("Ski Hut",27,35,15,24)
	area("Red Cabin",8,31,23,33)
	anchor("Fire side","plant",Vector3(-25,0,-12))
	anchor("Front desk","plant",Vector3(-21,0,-10))
	anchor("Express","plant",Vector3(24,0,-15))
	anchor("Platform edge","plant",Vector3(21,0,-11))
	anchor("Ice","default",Vector3(-4,0,4))
	anchor("Luggage","default",Vector3(6,0,28))
	anchor("Boot room","default",Vector3(-23,0,13))
	anchor("Fire smoke","utility",Vector3(-16,0,4))
	anchor("Station smoke","utility",Vector3(24,0,8))
	anchor("Clock flash","utility",Vector3(0,0,18))
	hint("ai_hold",Vector3(-32,0,-17),195,"A")
	hint("ai_hold",Vector3(-20,0,-20),170,"A")
	hint("ai_hold",Vector3(26,0,-18),180,"B")
	hint("ai_hold",Vector3(16,0,-16),210,"B")
	hint("ai_cover",Vector3(1,0,-13),180,"")
	hint("ai_angle",Vector3(-7,0,-7),180,"")


func _details() -> void:
	layer("Roofs - hide in plan")
	_roofs()
	layer("Cedar and fire")
	_lodge()
	layer("Cable railway")
	_express()
	layer("Ice and lanterns")
	_plaza()
	layer("Peaks and firs")
	_backdrop()
	_finish()

# Sharp folded silhouettes. All triangles are editable brushes, including the
# ridgeline, the fountain's crystal and the alternating snow and branch skirts.
func _peak(x: float, z: float, y: float, radius: float, height: float, mat: String, lean: float = 0.0, jagged: float = 0.0) -> void:
	var points: Array = [[x+lean,y+height,z]]
	var faces: Array = []
	for i: int in 10:
		var a := TAU*i/10
		var r := radius*(1.0 if i%2 == 0 else 0.76)
		points.append([x+cos(a)*r,y+jagged*(i%3),z+sin(a)*r])
		faces.append_array([0,i+1,(i+1)%10+1])
	studio.call("draw_brushes",[{"vertices":points,"faces":faces,"material":mat,"two_sided":true}])


func _fir(x: float,z: float,y: float,h: float) -> void:
	_box(x,z,0.39,0.39,h*0.81,OAK,y)
	for i: int in 3:
		var level := y+h*(0.13+0.21*i)
		var w := h*(0.23-0.041*i)
		_peak(x,z,level,w,h*0.42,FIR)
		_peak(x,z,level+0.082*h,w*0.9,h*0.36,SNOW,0,0.024*h)


func _backdrop() -> void:
	for i: int in 17:
		var a := TAU*i/17.0
		var h := 35.0 + (i*19)%46
		var x := cos(a)*104
		var z := sin(a)*104
		var lean := 13*sin(i*13.0)
		_peak(x,z,-18,47,h+18,STONE,lean,2)
		_peak(x+lean*0.51,z,h*0.36,34,h*0.65,SNOW,lean*0.49,4.3)
	for i: int in 10:
		_fir(-39,-29+i*7,0,11+(i*7)%6)
		_fir(39,-28+i*7,0,10+(i*5)%9)
		_fir(-30+i*7,-36,0,9+(i*5)%8)
	for row: Array in [[-9,8,5,5.8],[9,9,5,4.4],[-5,25,4,5],[13,30,5,6],[31,13,5,6],[1,-20,5,6],[-10,-13,5,4.1]]:
		_fir(row[0],row[1],row[2],row[3])


func _roofs() -> void:
	for r: Array in [[-35,-12,-24,1,8],[-35,-12,1,22,6],[12,35,-24,0,8],[-17,12,33,48,5],[-12,12,-32,-24,5]]:
		var y := float(r[4])
		mass("roof",r[0],r[1],r[2],r[3],0.35,OAK if r[0] < 0 else DARK,y)
		gable(r[0]-0.5,r[1]+0.5,r[2]-0.6,r[3]+0.6,y+0.35,y+4.4,SNOW)
		for z: int in range(int(r[2])+2,int(r[3]),5):
			mass("block",r[0],r[1],z-0.17,z+0.17,0.38,CEDAR if r[0] < 0 else BLUE,y-0.38)
			var x := (float(r[0])+float(r[1]))*0.5
			_box(x,z,5,0.18,0.09,LIGHT,y-0.48)
	for r: Array in [[-12,-21,-17,8],[-12,-6,-2,8],[-12,15,19,6],[12,-21,-17,8],[12,-10,-6,8]]:
		_box(r[0],(r[1]+r[2])*0.5,0.9,4,r[3]-3.6,CEDAR if r[0]<0 else BLUE,3.6)
	# Fill high walls above the door line. Leave the south entrance to each hall open.
	_box(-12.5,-11,1,26,1.8,OAK,6.2)
	_box(12.5,-12,1,24,0.8,BLUE,7.2)
	_box(35.5,-12,1,24,2,BLUE,6)
	_box(-23.5,22,23,0.55,2.4,CEDAR,3.6)
	_box(23.5,0,23,0.55,4.3,BLUE,3.7)
	_box(-2.5,33,29,0.55,1.6,CEDAR,3.4)
	_box(0,-24,24,0.55,1.4,CEDAR,3.6)


func _window(x: float,z: float,y: float,side: bool = false) -> void:
	var rot := 90 if side else 0
	_box(x,z,2.5,0.18,2.05,OAK,y,rot)
	_box(x,z,2.18,0.22,1.75,LIGHT,y+0.15,rot)
	_box(x,z,0.11,0.27,1.8,OAK,y+0.1,rot)
	_box(x,z,2.28,0.26,0.12,OAK,y+1.26,rot)
	_box(x,z,2.65,0.44,0.16,SNOW,y,rot)


func _letter(x: float,z: float,y: float,b: bool,side: bool = false) -> void:
	var rot := 90 if side else 0
	_box(x,z,2.5,0.15,2.8,BLUE if b else RED,y,rot)
	if side and b:
		rot = -90
	_sign("B" if b else "A",x+(0.14*signi(rot) if side else 0.0),y+0.05,z if side else z+0.14,2.38,2.7,rot,BLUE if b else RED)


func _lodge() -> void:
	# A freestanding stone chimney with brass trim and a log fire.
	for y: float in [0.08,2.5,5.9]:
		_box(-29,-12,4.45,4.45,0.21,"brass",y)
	_box(-27,-12,0.2,3.4,1.9,DARK,0.32)
	_box(-26.87,-12,0.13,3,0.8,"embers",0.43)
	for i: int in 8:
		_peak(-26.74,-13.22+i*0.35,0.5,0.25,0.75+i*7%5*0.18,LIGHT,0.12)
	_letter(-27,-12,2.94,false,true)
	lamp(Vector3(-25.75,1.65,-12),4,9,"ff792c")
	for x: int in [-32,-27,-22,-17]:
		_window(x,-24,3.4)
		_box(x-2,-23.8,0.38,0.43,8,CEDAR)
	for z: int in [-21,-15,-9,-3,4,12]:
		_window(-35,z,3.85,true)
		_box(-34.8,z-1.9,0.41,0.4,6,CEDAR)
	# Chandelier, slatted walnut reception and red leather benches.
	for x: int in [-22,-31]:
		_box(x,-12,0.16,0.16,2.8,"brass",5.2)
		for i: int in 8:
			var d := Vector2.from_angle(i*PI/4)*1.38
			_box(x+d.x,-12+d.y,1.2,0.13,0.14,"brass",5.24,90-i*45)
			_box(x+d.x,-12+d.y,0.2,0.2,0.45,LIGHT,5.31)
		lamp(Vector3(x,4.9,-12),3.1,12,"ffba72")
	_box(-25,-7,4.25,1.6,0.14,"terrazzo_black",1.15)
	for i: int in 12:
		_box(-26.82+0.33*i,-7.67,0.14,0.12,1.03,CEDAR,0.12)
	_box(-25,-7.72,3.85,0.12,0.09,LIGHT,1.03)
	_box(-30,-20,4.1,2.6,0.15,"keep_banner",1.25)
	_box(-30,-21.1,4.1,0.38,0.75,"keep_banner",1.4)
	for row: Array in [[-17,-4],[-28,6],[-23,13],[-17,18],[-10,39],[5,39],[0,-26]]:
		lamp(Vector3(row[0],3.8,row[1]),2.8,11,"ffb663")
	for x: int in [-13,-7,-1,5,10]:
		_window(x,48,1.3)
	_letter(-21.8,2,2.1,false)
	_letter(-12,-9,2.5,false,true)
	_letter(-23,24,2,false)
	for z: int in [4,8,12,16]:
		_box(-12,z,0.24,0.25,5.8,CEDAR)


func _cabin(x: float,z: float,y: float,wire: float) -> void:
	_box(x,z,3.15,2.35,0.26,DARK,y)
	_box(x,z,3.4,2.6,0.87,RED,y+0.26)
	_box(x,z,3.18,2.35,1.31,"glass",y+1.13)
	_box(x,z,3.4,2.6,0.21,RED,y+2.44)
	_box(x,z,3.48,2.72,0.14,SNOW,y+2.65)
	for offset: float in [-1.55,0,1.55]:
		_box(x+offset,z,0.13,2.51,1.34,DARK,y+1.11)
	_box(x,z,3.43,2.63,0.11,SNOW,y+0.6)
	_box(x,z,0.16,0.24,wire-y-2.74,DARK,y+2.74)
	_box(x,z,1,0.32,0.28,DARK,wire-0.14)


func _express() -> void:
	for z: int in [-18,-10]:
		_box(24,z,22,0.48,0.51,DARK,6.8)
		_box(24,z,21,0.55,0.1,"rail_safety",6.84)
		for x: int in [17,23,30]:
			_box(x,z,0.28,0.28,1.1,DARK,7.1)
	_cabin(18,-18,3.65,6.9)
	_cabin(27,-10,3.46,6.9)
	_cabin(33,-18,3.2,6.9)
	for z: int in [-15,-7]:
		lamp(Vector3(23,5,z),3.1,13,"bcefff")
		lamp(Vector3(31,4,z),2.4,10,"a7e8ff")
	for x: int in [15,21,27,33]:
		_box(x,-23.8,0.38,0.48,7.92,DARK)
		_box(x,-23.5,0.26,0.12,4.5,ICE,2.3)
		_box(x,-23.4,3.2,0.32,0.19,LIGHT,6.6)
	for z: int in [-20,-14,-8]:
		_box(34.9,z,0.25,4.1,3.2,"rail_louvers",1)
		_box(34.71,z,0.25,4.5,0.36,RED,4.2)
	_letter(17,-3,2.5,true)
	_letter(26.5,4,2.45,true)
	_letter(12,-14,2.25,true,true)
	_letter(13,33,1.4,true)
	for x: int in [19,27]:
		var z := -16 if x==19 else -11
		_box(x,z,3.5,3.5,0.16,"rail_safety",1.1)
		_box(x,z,3.5,3.5,0.18,DARK,2.42)
	# The cable spans the entire resort. Cabins never move or change sightlines.
	for z: int in [6,10]:
		_box(0,z,104,0.13,0.13,DARK,11.5)
		for x: int in [-49,48,21,-28]:
			_box(x,z,0.46,0.46,11.6,DARK)
			_box(x,z,1.5,0.7,0.3,RED,10.9)
	_cabin(-4,6,7.7,11.5)
	_cabin(14,10,7.4,11.5)
	_cabin(32,6,7.3,11.5)
	_cabin(-20,10,7.3,11.5)


func _plaza() -> void:
	for i: int in 9:
		var d := Vector2.from_angle(i*TAU/9)*1.46
		_peak(d.x,3+d.y,1.18,0.88,1.52+i%4*0.58,ICE,d.x*0.53)
	_peak(0,3,3.3,1.2,3.1,ICE)
	lamp(Vector3(1,4,4),2.4,8,"63cfff")
	for r: Array in [[-3,13],[-6,8],[6,8],[-3,23],[12,18],[16,19],[-13,24],[-9,-12]]:
		_window(r[0],r[1],1.5,true)
	for x: int in [-4,0,4]:
		_window(x,-17,1.6)
	_box(0,-16.9,11.8,0.54,0.26,CEDAR,4.5)
	_box(0,-16.9,12.2,0.6,0.25,SNOW,4.76)
	gable(-6.5,5.5,-22.5,-16.5,5.2,8.8,SNOW,false)
	put("quay_clock",Vector3(-0.5,3.12,-16.7),Vector3(1.3,1.3,0.19))
	for x: int in [-7,7]:
		_box(x,0,0.17,0.17,5.1,DARK)
		_box(x,0,0.55,0.55,0.81,LIGHT,4.5)
		_peak(x,0,5.31,0.64,0.49,SNOW)
		lamp(Vector3(x,4.4,0),1.8,7,"ffc073")
	for r: Array in [[-14,28],[25,23],[30,17],[-20,26],[-8,17],[-2,19],[-4,-4]]:
		put("bollard",Vector3(r[0],0,r[1]))
	for r: Array in [[-9,-17],[10,-20],[-12,2],[3,15],[8,24],[16,17],[27,17],[31,24]]:
		_box(r[0],r[1],0.44,0.44,3.6,DARK)
		_box(r[0],r[1],0.48,0.48,0.38,RED,2.4)
		_box(r[0],r[1],0.48,0.48,0.38,SNOW,2.78)


func _sign(caption: String,x: float,y: float,z: float,w: float,h: float,yaw: float,mat: String) -> void:
	put("enamel_sign", Vector3(x,y,z), Vector3(w,h,0.1), yaw, {"text":caption}, mat)


func _finish() -> void:
	layer("Wayfinding and ticket offices")
	# The arrivals wall is a resort directory. A and B keep their colours all the way in.
	_sign("W H I T E O U T",-3.5,1.92,37.09,9.5,1.42,0,FIR)
	_sign("ALPINE CLUB    /    2 4 8 0 m",-3.5,1.29,37.09,9.5,0.62,0,DARK)
	_sign("‹   A    GRAND HOTEL",-5.91,0.43,37.09,4.7,0.74,0,RED)
	_sign("B    GLACIER EXPRESS   ›",-1.09,0.43,37.09,4.7,0.74,0,BLUE)
	_box(-3.5,37.17,9.6,0.14,0.08,LIGHT,3.42)
	_sign("BAGGAGE   ↓",5.5,2.64,24.95,5.1,0.68,0,BLUE)
	_box(5.5,25,5.56,0.24,0.18,DARK,3.32)
	_box(8.12,25,0.21,0.21,3.4,DARK)
	_sign("FONTAINE",-0.1,1.35,15.09,5.7,0.92,0,FIR)
	_sign("‹  A      •      B  ›",0,0.45,15.09,5.7,0.82,0,DARK)
	_sign("PATROUILLE",0,0.62,-16.91,4.6,0.7,0,FIR)
	_sign("WHITEOUT   /   2480",23.5,3.97,0.36,10.6,1.35,0,DARK)
	_sign("PLATFORM   01",26.5,1.12,4.09,4.7,0.86,0,DARK)
	_sign("STAFF ONLY",11.6,-2.65,12.08,2.18,0.5,0,DARK)
	_sign("B    BOARDING    ›",17.5,1.25,-2.91,4.7,0.87,0,BLUE)
	_sign("A    LOBBY    ›",-18.5,1.4,11.08,6.7,0.96,0,RED)
	_sign("RECEPTION",-25,0.37,-6.27,3.6,0.56,0,DARK)
	_sign("GRAND HOTEL",-23.6,4.08,22.36,9.4,1.1,0,FIR)
	_sign("BELLEVUE",-24.4,1.2,-23.48,8,1.28,0,FIR)
	_sign("G L A C I E R    E X P R E S S",23.5,5.6,-23.25,14,0.86,0,DARK)
	for r: Array in [[18,-18,3.65],[27,-10,3.46],[33,-18,3.2],[-4,6,7.7],[14,10,7.4],[32,6,7.3],[-20,10,7.3]]:
		var x := float(r[0])
		var z := float(r[1])
		var h := float(r[2])
		for side: int in [-1,1]:
			_box(x+side*1.6,z,0.15,2.49,1.35,RED,h+1.12)
			_box(x,z+side*1.21,0.16,0.11,1.32,RED,h+1.12)
			_box(x+side*1.73,z,0.08,0.77,0.18,SNOW,h+0.77)
			_box(x+side*1.73,z,0.08,0.18,0.58,SNOW,h+0.55)
		_sign("W   /   0"+str(1+absi(int(x))%8),x,h+0.72,z+1.34,1.74,0.37,0,RED)
	# Ticket counters, lockers and the line of warm cabin lights.
	for i: int in 6:
		var x := 14.45+i*3.54
		_box(x,-23.85,3.32,0.22,2.89,"glass",0.5)
		_box(x,-23.52,3.34,0.77,0.14,"metal_painted",1.15)
		_box(x,-23.65,3.4,0.32,0.11,LIGHT,3.42)
		_sign("0"+str(i+1)+"   /   TICKETS",x,3.55,-23.34,3.35,0.65,0,BLUE)
	for z: int in [-1,-2,-3,-4,-5,-6,-7,-8]:
		_box(34.78,z,0.32,0.91,2.4,BLUE if z%2 else DARK)
		_box(34.58,z,0.11,0.7,0.48,"rail_louvers",1.66)
		_box(34.56,z,0.12,0.09,0.42,"brass",0.9)
	for x: int in [-33,-29,-25,-21,-17]:
		_box(x,21.86,0.2,0.25,0.8,LIGHT,4.8)
	# Snow ridges and icicles across the upper edges, clear of sightlines.
	for r: Array in [[-3,3,15,3.6],[-6,5,-17,5],[-9,-3,28,4],[16,27,22,4],[24,29,4,6],[-27,-20,24,6],[-23,-12,11,6]]:
		for i: int in 10:
			_peak(lerpf(r[0],r[1],(i+0.5)/10),r[2]+0.14,r[3]+0.15,0.105,-0.2-(i*7%9)*0.064,ICE)
	# Wall lamps and lower fill keep defenders visible in back corners.
	for r: Array in [[-32,-20],[-29,-6],[-16,-16],[-17,-5],[-32,13],[-15,26],[-31,25],[-7,33],[6,34],[-6,2],[9,-4],[0,-13],[16,-19],[31,-21],[22,-4],[31,1],[23,9],[25,25],[3,18]]:
		lamp(Vector3(r[0],3.1,r[1]),2.35,11,"ffcf93" if r[0]<-10 else "ceeaff")
	# A tight break in the straight run up to the fountain.
	_box(4.45,-12,2.2,2.5,2.2,STONE,0,22)
	_box(4.45,-12,2.3,2.6,0.2,SNOW,2.2,22)
	# Paired skis on the outside of Rentals. Leave the passage the same width as the sill.
	for i: int in 8:
		var x := -26.4+i*0.37
		_box(x,24.18,0.23,0.12,2.21,RED if i<4 else BLUE,0.1)
		_box(x,24.18,0.25,0.14,0.13,SNOW,1.96)
		_box(x,24.24,0.16,0.1,0.44,DARK,0.72)
	_box(-25.1,24.31,3.2,0.15,0.17,OAK,0.38)
	_box(-25.1,24.31,3.2,0.15,0.17,OAK,1.53)
	_sign("RENTALS",-23.5,2.6,24.09,4.8,0.9,0,FIR)
	# Directional chevrons on the return wall, brass footrail at the hotel.
	_sign("01    BOARDING   ›",11.6,-2.68,10.09,4.8,0.63,0,BLUE)
	_box(-25,-7.86,3.75,0.12,0.14,"brass",0.17)
	_box(-24.4,-23.73,8.1,0.47,1.4,OAK,1.14)
