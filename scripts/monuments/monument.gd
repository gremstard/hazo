@tool
class_name HazoMonument
extends Node3D

enum Size { MAJOR, MINOR }

@export var size := Size.MAJOR:
	set(v):
		size = v
		_refresh_preview()

@export var title := ""

var _pad: MeshInstance3D

func pad_radius() -> float:
	return HazoRoads.MAJOR_RADIUS if size == Size.MAJOR else HazoRoads.MINOR_RADIUS

func _ready() -> void:
	_refresh_preview()

func _refresh_preview() -> void:
	if not Engine.is_editor_hint() or not is_inside_tree():
		return
	if _pad == null:
		_pad = MeshInstance3D.new()
		_pad.name = "_PadPreview"
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.36, 0.46, 0.27)
		mat.roughness = 1.0
		_pad.material_override = mat
		add_child(_pad, false, Node.INTERNAL_MODE_FRONT)
	var r := pad_radius()
	var disc := CylinderMesh.new()
	disc.top_radius = r
	disc.bottom_radius = r
	disc.height = 0.2
	disc.radial_segments = 64
	_pad.mesh = disc
	_pad.position = Vector3(0, -0.1, 0)

func markers(kind: int) -> Array[HazoMonumentMarker]:
	var out: Array[HazoMonumentMarker] = []
	for n in find_children("*", "HazoMonumentMarker", true, false):
		var m := n as HazoMonumentMarker
		if m.kind == kind:
			out.append(m)
	return out

func zones() -> Array[HazoMonumentZone]:
	var out: Array[HazoMonumentZone] = []
	for n in find_children("*", "HazoMonumentZone", true, false):
		out.append(n as HazoMonumentZone)
	return out

func floors() -> Array[HazoMonumentFloor]:
	var out: Array[HazoMonumentFloor] = []
	for n in find_children("*", "HazoMonumentFloor", true, false):
		out.append(n as HazoMonumentFloor)
	return out
