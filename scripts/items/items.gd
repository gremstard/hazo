class_name HazoItems
extends RefCounted

enum Kind { RESOURCE, TOOL, WEAPON, USABLE }

const LOAF := "res://assets/packs/loafbrr_assets/"
const NATURE := "res://assets/Ultimate Nature Pack by Quaternius/OBJ/"

const DEFS := {
	&"rock": {"name": "Rock", "kind": Kind.TOOL, "stack": 1,
			"model": NATURE + "Rock_1.obj", "size": 0.28, "tint": Color(1, 1, 1)},
	&"pebble": {"name": "Pebble", "kind": Kind.RESOURCE, "stack": 64,
			"model": NATURE + "Rock_3.obj", "size": 0.12, "tint": Color(1.05, 1.05, 1.05)},
	&"twig": {"name": "Twig", "kind": Kind.RESOURCE, "stack": 64,
			"model": LOAF + "Hilly_Prop_Branch_3.obj", "size": 0.5, "tint": Color(1, 1, 1)},
	&"branch": {"name": "Branch", "kind": Kind.RESOURCE, "stack": 16,
			"model": LOAF + "Hilly_Prop_Branch_1.obj", "size": 1.3, "tint": Color(1, 1, 1)},
}

static func exists(id: StringName) -> bool:
	return DEFS.has(id)

static func def(id: StringName) -> Dictionary:
	return DEFS.get(id, {})

static func display_name(id: StringName) -> String:
	return str(def(id).get("name", id))

static func max_stack(id: StringName) -> int:
	return int(def(id).get("stack", 1))

static func kind(id: StringName) -> int:
	return int(def(id).get("kind", Kind.RESOURCE))

static func prefers_hotbar(id: StringName) -> bool:
	return kind(id) != Kind.RESOURCE

static var _meshes := {}

static func look(id: StringName) -> Dictionary:
	if _meshes.has(id):
		return _meshes[id]
	var d := def(id)
	var out := {}
	var raw: Mesh = load(str(d.get("model", ""))) if d.has("model") else null
	if raw != null:
		var mesh := HazoPackImport.prepare(raw, false, not str(d["model"]).begins_with(LOAF))
		var tint: Color = d.get("tint", Color(1, 1, 1))
		if tint != Color(1, 1, 1):
			for si in mesh.get_surface_count():
				var m := mesh.surface_get_material(si) as ShaderMaterial
				if m != null and m.get_shader_parameter("albedo_color") != null:
					m.set_shader_parameter("albedo_color",
							(m.get_shader_parameter("albedo_color") as Color) * tint)
		var ab := mesh.get_aabb()
		var longest := maxf(ab.size.x, maxf(ab.size.y, ab.size.z))
		out = {"mesh": mesh, "scale": float(d.get("size", 0.3)) / maxf(longest, 0.001),
				"aabb": ab}
	_meshes[id] = out
	return out
