class_name RoomTemplate
extends RefCounted
## A scene to start designing a room from ([DesignedRoom]): the simple room ([PlainRoom]) with a marker for every door, every thing and
## everybody the game puts there. Used by tools/make_room_template.gd.

const SIZE: Vector2 = Vector2(9.0, 8.0)


static func make(id: String) -> PackedScene:
	var things: Dictionary[StringName, Dictionary] = {}
	for manager: bool in [true, false]:
		for thing: Dictionary in TownMap.things(id, manager, true):
			things[thing["id"] as StringName] = thing
	var room := PlainRoom.new()
	room.build({"template": true, "name": TownMap.ROOMS[id]["name"], "size": TownMap.ROOMS[id].get("plain", SIZE), "colour": Color("57d9df"), "minute": 12 * 60, "manager": false, "club": "",
		"doors": TownMap.doors(id, false, true), "things": things.values(), "room_for": TownMap.ROOMS[id]["people"]})
	var root := Node3D.new()
	root.name = id.to_pascal_case()
	for child: Node in room.get_children():
		room.remove_child(child)
		root.add_child(child)
	for spot: Dictionary in room.spots:
		_mark(root, DesignedRoom.SPOT + String(spot["id"] as StringName), spot)
	for index: int in room.stands.size():
		_mark(root, "%s%d" % [DesignedRoom.STAND, index + 1], room.stands[index])
	_mark(root, DesignedRoom.START, room.start)
	room.free()
	for node: Node in root.find_children("*", "", true, false):
		node.owner = root
	var scene := PackedScene.new()
	scene.pack(root)
	root.free()
	return scene


static func _mark(root: Node3D, title: String, where: Dictionary) -> void:
	var marker := Marker3D.new()
	marker.name = title
	marker.position = where["at"] as Vector3
	var away := (where["look"] as Vector3) - marker.position
	marker.rotation.y = atan2(-away.x, -away.z)
	root.add_child(marker)
