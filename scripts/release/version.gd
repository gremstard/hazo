class_name HazoVersion
extends RefCounted

const STAGES := ["delta", "alpha", "gamma", "omega"]
const SYMBOLS := ["Δ", "α", "γ", "Ω"]

static func current() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "delta.0.0"))

static func parse(v: String) -> Array:
	var parts := v.strip_edges().to_lower().split(".")
	if parts.size() != 3:
		return []
	var stage := STAGES.find(parts[0])
	if stage < 0 or not parts[1].is_valid_int() or not parts[2].is_valid_int():
		return []
	return [stage, parts[1].to_int(), parts[2].to_int()]

static func compare(a: String, b: String) -> int:
	var pa := parse(a)
	var pb := parse(b)
	if pa.is_empty() or pb.is_empty():
		return int(not pa.is_empty()) - int(not pb.is_empty())
	for i in 3:
		if pa[i] != pb[i]:
			return 1 if pa[i] > pb[i] else -1
	return 0

static func numeric(v: String) -> String:
	var p := parse(v)
	if p.is_empty():
		return "0.0.0"
	return "%d.%d.%d" % p

static func pretty(v: String = current()) -> String:
	var p := parse(v)
	if p.is_empty():
		return v
	return "%s.%d.%d" % [SYMBOLS[p[0]], p[1], p[2]]
