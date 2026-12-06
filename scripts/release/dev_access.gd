class_name HazoDev
extends RefCounted

const DEV_EMAIL_SHA256 := "b89d40e91dd550ad1c828d7f3e9c4e785bbbb81088509b91453a18063cdeee1e"
const SOURCE_MARKER := "res://tools/dev_window.gd"

static var _checked := false
static var _dev := false

static func is_dev() -> bool:
	if not _checked:
		_checked = true
		_dev = ResourceLoader.exists(SOURCE_MARKER) \
				or email_hash(token_email(OS.get_environment("HAZO_ID_TOKEN"))) == DEV_EMAIL_SHA256
	return _dev

static func powers() -> bool:
	return is_dev() and not Net.dedicated and (Engine.get_main_loop() as SceneTree).root \
			.multiplayer.is_server()

static func email_hash(email: String) -> String:
	if email.is_empty():
		return ""
	return email.strip_edges().to_lower().sha256_text()

static func token_email(token: String) -> String:
	var parts := token.split(".")
	if parts.size() != 3:
		return ""
	var b64 := parts[1].replace("-", "+").replace("_", "/")
	while b64.length() % 4 != 0:
		b64 += "="
	var raw := Marshalls.base64_to_raw(b64)
	var d = JSON.parse_string(raw.get_string_from_utf8())
	return str(d.get("email", "")) if d is Dictionary else ""
