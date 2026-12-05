class_name HazoGameType
extends RefCounted

enum Type { LOCAL = 1, PRIVATE = 2, PUBLIC = 3 }
enum Access { INVITE, WHITELIST, OPEN }
enum Spawn { DEDICATED, RANDOM_SHARED, RANDOM_COAST }

const ENET_MAX_PEERS := 4095

const RULES := {
	Type.LOCAL: {
		"name": "Local", "max_players": 10, "access": Access.INVITE,
		"spawn": Spawn.DEDICATED, "in_base_game": true,
		"blurb": "Your world, hosted by you while you play. Invite only, up to 10 players.",
	},
	Type.PRIVATE: {
		"name": "Private", "max_players": 100, "access": Access.WHITELIST,
		"spawn": Spawn.RANDOM_SHARED, "in_base_game": false,
		"blurb": "Self-hosted or on a hosting service. Whitelisted, up to 100 players.",
	},
	Type.PUBLIC: {
		"name": "Public", "max_players": ENET_MAX_PEERS, "access": Access.OPEN,
		"spawn": Spawn.RANDOM_COAST, "in_base_game": false,
		"blurb": "Open servers, no player limit. Everyone washes up somewhere on the coast.",
	},
}

static func rules(t: int) -> Dictionary:
	return RULES.get(t, RULES[Type.LOCAL])

static func is_available(t: int) -> bool:
	return bool(rules(t).get("in_base_game", false))

static func max_clients(t: int) -> int:
	return clampi(int(rules(t)["max_players"]) - 1, 1, ENET_MAX_PEERS)

static func display_name(t: int) -> String:
	return "Type %d - %s" % [t, rules(t)["name"]]

static func new_invite_code(rng: RandomNumberGenerator) -> String:
	const ALPHABET := "ABCDEFGHJKMNPQRSTUVWXYZ23456789"
	var s := ""
	for i in 6:
		s += ALPHABET[rng.randi_range(0, ALPHABET.length() - 1)]
	return s
