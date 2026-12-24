class_name DesignedRoom
extends WorldPlace
## A room somebody designed in the editor: the scene [code]<room id>.tscn[/code] in [constant FOLDER] is used instead of the simple room
## as soon as it is there. Its [Marker3D]s say where things are; a marker's -Z is the way somebody there looks. docs/WORLD_PLACES.md.

const FOLDER: String = "res://scenes/world/places/"
const SPOT: String = "Spot_"
const STAND: String = "Stand"
const START: String = "Start"
const SCREEN: String = "Screen"
## A designed scene's script may have this; it gets the same facts as the built rooms.
const SHOW: StringName = &"show_facts"
const EYES: float = 1.4

var scene: PackedScene
var root: Node3D
var _environment: Environment


static func path_of(room: String) -> String:
	return FOLDER + room + ".tscn"


func _init(from: PackedScene = null) -> void:
	scene = from


func _build() -> void:
	root = scene.instantiate() as Node3D
	add_child(root)
	for found: Node in root.find_children("*", "WorldEnvironment", true, false):
		# The world has one environment; it takes over what the room's says.
		_environment = (found as WorldEnvironment).environment
		found.queue_free()
	var labels: Dictionary[StringName, String] = {}
	for entry: Dictionary in (_facts["doors"] as Array) + (_facts["things"] as Array):
		labels[entry["id"] as StringName] = str(entry["label"])
	for found: Node in root.find_children("*", "Marker3D", true, false):
		var marker := found as Marker3D
		var at := to_local(marker.global_position)
		var here := {"at": at, "look": at - marker.global_basis.z.normalized() + Vector3.UP * EYES}
		if marker.name.begins_with(SPOT):
			var id := StringName(String(marker.name).trim_prefix(SPOT))
			if labels.has(id):
				spots.append(here.merged({"id": id, "label": labels[id]}))
		elif marker.name.begins_with(STAND):
			stands.append(here.merged({"kind": str(marker.get_meta(&"kind", ""))}))
		elif marker.name == START:
			start = here
	for id: StringName in labels:
		if spot(id).is_empty():
			push_warning("%s has no marker %s%s: %s cannot be used there" % [scene.resource_path, SPOT, id, id])
	if root.has_method(SHOW):
		root.call(SHOW, _facts)


func screen() -> MeshInstance3D:
	return root.find_child(SCREEN, true, false) as MeshInstance3D


func air() -> Dictionary:
	return super.air().merged({"environment": _environment}) if _environment != null else super.air()
