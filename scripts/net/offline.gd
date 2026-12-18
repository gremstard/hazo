class_name HazoOffline
extends RefCounted

static func on() -> bool:
	return "--offline" in OS.get_cmdline_user_args() or OS.get_environment("HAZO_OFFLINE") == "1"
