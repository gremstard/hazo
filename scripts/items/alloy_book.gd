class_name HazoAlloyBook
extends RefCounted

var seed := 0
var names := {}
var finder := {}
var known := {}
var mine := {}
var to_name := {}
var views := 0

signal changed

func traits(key: String) -> Dictionary:
	return HazoAlloys.traits(key, seed)

func my_name(key: String) -> String:
	return HazoAlloys.name_for(key, mine)

func i_know(key: String) -> bool:
	return HazoAlloys.common_name(key) != "" or mine.has(key)

func learn(who: String, key: String) -> bool:
	if who.is_empty() or not HazoAlloys.is_key(key) or HazoAlloys.common_name(key) != "":
		return false
	var k: Dictionary = known.get(who, {})
	if k.has(key):
		return false
	k[key] = true
	known[who] = k
	if not names.has(key) and not finder.has(key):
		finder[key] = who
	return true

func give_name(who: String, key: String, raw: String) -> String:
	if names.has(key) or str(finder.get(key, "")) != who:
		return ""
	var n := HazoAlloys.clean_name(raw)
	if n == "":
		return ""
	for k in names:
		if str(names[k]).to_lower() == n.to_lower():
			return ""
	for k in HazoAlloys.STAPLES:
		if str(HazoAlloys.STAPLES[k]["name"]).to_lower() == n.to_lower():
			return ""
	for m in HazoAlloys.METALS:
		if str(HazoAlloys.METALS[m]["name"]).to_lower() == n.to_lower():
			return ""
	names[key] = n
	return n

func view_of(who: String) -> Array:
	var out := {}
	for key in known.get(who, {}):
		out[key] = str(names.get(key, ""))
	var naming := []
	for key in finder:
		if str(finder[key]) == who and not names.has(key):
			naming.append(key)
	return [out, naming]

func knowers(key: String) -> Array:
	var out := []
	for who in known:
		if (known[who] as Dictionary).has(key):
			out.append(who)
	return out

func set_mine(view: Dictionary, naming: Array) -> void:
	mine = view.duplicate()
	to_name = {}
	for k in naming:
		to_name[str(k)] = true
	views += 1
	changed.emit()

func to_save() -> Dictionary:
	var k := {}
	for who in known:
		k[who] = (known[who] as Dictionary).keys()
	return {"names": names, "finder": finder, "known": k}

func from_save(d: Dictionary) -> void:
	names = {}
	for key in d.get("names", {}):
		if HazoAlloys.is_key(str(key)):
			names[str(key)] = str(d["names"][key])
	finder = {}
	for key in d.get("finder", {}):
		finder[str(key)] = str(d["finder"][key])
	known = {}
	var k: Dictionary = d.get("known", {})
	for who in k:
		var set := {}
		for key in k[who]:
			set[str(key)] = true
		known[str(who)] = set
