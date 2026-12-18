@tool
class_name HazoMonument
extends Node3D

enum Size { LARGE, MEDIUM, SMALL, MINI }

@export var size := Size.LARGE:
	set(v):
		size = v
		_refresh_preview()

@export var title := ""

var _pad: MeshInstance3D

static var show_helpers := false

static func helpers_on() -> bool:
	return Engine.is_editor_hint() or show_helpers

func pad_radius() -> float:
	return float(HazoRoads.TIERS[tier()]["radius"])

func tier() -> HazoRoads.Tier:
	return tier_of(size)

static func tier_of(s: int) -> HazoRoads.Tier:
	return [HazoRoads.Tier.LARGE, HazoRoads.Tier.MEDIUM, HazoRoads.Tier.SMALL, HazoRoads.Tier.MINI][s]

func _ready() -> void:
	_refresh_preview()

func _refresh_preview() -> void:
	if not helpers_on() or not is_inside_tree():
		return
	if _pad == null:
		_pad = MeshInstance3D.new()
		_pad.name = "_PadPreview"
		_pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_pad, false, Node.INTERNAL_MODE_FRONT)
	var r := pad_radius()
	var mat := StandardMaterial3D.new()
	if Engine.is_editor_hint():
		mat.albedo_color = Color(0.36, 0.46, 0.27)
		mat.roughness = 1.0
		var disc := CylinderMesh.new()
		disc.top_radius = r
		disc.bottom_radius = r
		disc.height = 0.2
		disc.radial_segments = 64
		_pad.mesh = disc
		_pad.position = Vector3(0, -0.1, 0)
	else:
		mat.albedo_color = Color(1.0, 0.84, 0.1)
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var ring := TorusMesh.new()
		ring.inner_radius = r - 0.15
		ring.outer_radius = r + 0.15
		ring.rings = 128
		ring.ring_segments = 6
		_pad.mesh = ring
		_pad.position = Vector3(0, 0.05, 0)
	_pad.material_override = mat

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
