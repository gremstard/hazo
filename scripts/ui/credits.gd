class_name HazoCredits
extends RefCounted

const SECTIONS := [
	["Visual effects", [
		["Stylized grass, water, sky and toon shaders", "Binbun3D", "CC0"],
	]],
	["Animation", [
		["Universal Animation Library 1 & 2", "Quaternius", "CC0"],
		["Human Basic Motions, Melee, Archer, Crafting (FREE)", "Kevin Iglesias", "Royalty free"],
	]],
	["Models", [
		["Ultimate Nature Pack", "Quaternius", "CC0"],
		["Modular Terrain Collection (shells, flowers, rocks...)", "Loafbrr", "CC0"],
		["Metal fence gate (map-edge barricade)", "All Fences pack", "CC0"],
		["Crate, army chest, barrel, cardboard boxes (roadside loot)", "Quaternius", "CC0"],
		["Ultimate Animated Animals (land animals)", "Quaternius", "CC0"],
		["Animated Fish Pack (sea animals)", "Quaternius", "CC0"],
		["Farm Animals Animated (cow, sheep)", "Quaternius", "CC0"],
		["American Robin (Low Poly Birds sample)", "Soltorch Games", "free sample licence"],
		["Oil drum (roadside loot)", "3dmodelscc0", "CC0"],
		["Player character (CNT)", "the HAZO developer", ""],
	]],
	["Textures", [
		["Tiny Texture Packs 1, 2 and 3", "Screaming Brain Studios", "CC0"],
		["Skyboxes", "Kenney", "CC0"],
		["Foliage Sprites (reeds, tumbleweed)", "Kenney", "CC0"],
	]],
	["Type and music", [
		["Not Jam Font Pack (Mono Clean, Giant UI)", "Not Jam", "CC0"],
		["Not Jam Music Packs 1 and 2", "Not Jam", "CC0"],
	]],
	["Sounds", [
		["Universal UI Soundpack (menus)", "Nathan Gibson", "CC BY 4.0"],
		["40 Free PSX Footsteps (footsteps)", "", "royalty free"],
		["FreeSFX (pickup, landing, splash)", "", "CC0"],
		["Snake's Authentic Gun Sounds 1 and 2 (guns)", "F8 Studios", ""],
	]],
	["Code", [
		["Made with Claude (AI) for code", "Anthropic", ""],
	]],
	["Technology", [
		["Godot Engine", "Juan Linietsky, Ariel Manzur and contributors", "MIT"],
		["Voxel Tools (terrain)", "Marc Gilleron (Zylann)", "MIT"],
	]],
]

const NOTICES := [
	["Voxel Tools", "Copyright (c) 2016-2024 Marc Gilleron"],
]

const MIT_TEXT := "Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the \"Software\"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:\n\nThe above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.\n\nTHE SOFTWARE IS PROVIDED \"AS IS\", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE."

static func build() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for section in SECTIONS:
		box.add_child(UiKit.spacer(8))
		box.add_child(UiKit.title(section[0], 22))
		for e in section[1]:
			var line: String = str(e[0]) if str(e[1]).is_empty() else "%s  -  %s" % [e[0], e[1]]
			if not str(e[2]).is_empty():
				line += "  (%s)" % e[2]
			box.add_child(_line(line))
	box.add_child(UiKit.spacer(14))
	box.add_child(UiKit.title("Licences", 22))
	for n in NOTICES:
		box.add_child(UiKit.caption("%s - %s" % n))
	box.add_child(UiKit.caption(MIT_TEXT))
	box.add_child(UiKit.spacer(8))
	box.add_child(UiKit.caption(Engine.get_license_text()))
	box.add_child(UiKit.caption(_godot_third_party()))
	return UiKit.scroll(box)

static func _line(text: String) -> Label:
	var l := UiKit.caption(text)
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", UiKit.TEXT)
	return l

static func _godot_third_party() -> String:
	var parts: PackedStringArray = ["Godot Engine third-party components:"]
	for c in Engine.get_copyright_info():
		for p in c["parts"]:
			parts.append("%s - %s (%s)" % [c["name"], ", ".join(p["copyright"]), p["license"]])
	return "\n".join(parts)
