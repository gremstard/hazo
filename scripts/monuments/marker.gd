@tool
class_name HazoMonumentMarker
extends Marker3D

enum Kind {
	LOOT,
	INTERACTABLE,
	ROAD_LINK,
}

const COLOURS := {
	Kind.LOOT: Color(0.95, 0.75, 0.15),
	Kind.INTERACTABLE: Color(0.25, 0.7, 0.95),
	Kind.ROAD_LINK: Color(0.55, 0.55, 0.55),
}

@export var kind := Kind.LOOT:
	set(v):
		kind = v
		_refresh_preview()

@export var table := ""

@export_range(0.0, 1440.0, 1.0) var respawn_minutes := 30.0

@export_range(0.0, 20.0, 0.25) var scatter := 0.0

var _post: MeshInstance3D

func _ready() -> void:
	_refresh_preview()

func _refresh_preview() -> void:
	if not HazoMonument.helpers_on() or not is_inside_tree():
		return
	if _post == null:
		_post = MeshInstance3D.new()
		add_child(_post, false, Node.INTERNAL_MODE_FRONT)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = COLOURS[kind]
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_post.material_override = mat
	if kind == Kind.ROAD_LINK:
		var prism := PrismMesh.new()
		prism.size = Vector3(3.0, 4.0, 0.15)
		_post.mesh = prism
		_post.rotation_degrees = Vector3(-90, 0, 0)
		_post.position = Vector3(0, 0.1, -2.0)
	else:
		var box := BoxMesh.new()
		box.size = Vector3(0.35, 1.2, 0.35)
		_post.mesh = box
		_post.rotation_degrees = Vector3.ZERO
		_post.position = Vector3(0, 0.6, 0)
