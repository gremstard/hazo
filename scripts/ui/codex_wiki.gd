class_name HazoCodexWiki
extends HBoxContainer

const BASE := "https://hazo.web.app/wiki/"
static var base_url := BASE
const CACHE := "user://wiki/"

var _list: VBoxContainer
var _text: RichTextLabel
var _http: HTTPRequest
var _pages: Array = []

func _ready() -> void:
	add_theme_constant_override("separation", 28)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 4)
	var side := UiKit.scroll(_list)
	side.custom_minimum_size.x = 250
	add_child(side)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text.add_theme_color_override("default_color", UiKit.WHITE)
	_text.add_theme_font_size_override("normal_font_size", 15)
	_text.add_theme_font_size_override("bold_font_size", 15)
	_text.meta_clicked.connect(_on_link)
	add_child(_text)
	_http = HTTPRequest.new()
	_http.timeout = 8.0
	add_child(_http)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CACHE))
	_load_index()

func _load_index() -> void:
	var body := await _fetch("index.json")
	var data: Variant = JSON.parse_string(body) if not body.is_empty() else null
	_pages = (data as Dictionary).get("pages", []) if data is Dictionary else []
	for c in _list.get_children():
		c.queue_free()
	if _pages.is_empty():
		_list.add_child(UiKit.caption("-"))
		return
	var section := ""
	for p in _pages:
		if str(p.get("section", "")) != section:
			section = str(p.get("section", ""))
			var h := UiKit.title(section.to_upper(), 15)
			_list.add_child(h)
		var b := UiKit.button(str(p.get("title", p.get("slug", ""))), open.bind(str(p["slug"])), 230)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y = 30
		b.add_theme_font_size_override("font_size", 16)
		_list.add_child(b)
	open(str(_pages[0]["slug"]))

func open(slug: String) -> void:
	var md := await _fetch("raw/%s.md" % slug)
	if not is_inside_tree():
		return
	_text.text = to_bbcode(md) if not md.is_empty() else "-"
	_text.scroll_to_line(0)

func _on_link(meta: Variant) -> void:
	var m := str(meta)
	if m.begins_with("/wiki/"):
		open(m.trim_prefix("/wiki/").get_slice("#", 0))
	elif HazoOffline.on():
		return
	elif m.begins_with("/"):
		OS.shell_open(BASE.get_slice("/wiki/", 0) + m)
	elif m.begins_with("http"):
		OS.shell_open(m)

func _fetch(rel: String) -> String:
	var kept := CACHE + rel.replace("/", "_")
	if not HazoOffline.on():
		if _http.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
			_http.cancel_request()
		if _http.request(base_url + rel) == OK:
			var r: Array = await _http.request_completed
			if int(r[0]) == HTTPRequest.RESULT_SUCCESS and int(r[1]) == 200:
				var text := (r[3] as PackedByteArray).get_string_from_utf8()
				var f := FileAccess.open(kept, FileAccess.WRITE)
				if f != null:
					f.store_string(text)
				return text
	return FileAccess.get_file_as_string(kept) if FileAccess.file_exists(kept) else ""

static func to_bbcode(md: String) -> String:
	var out := PackedStringArray()
	var table: Array = []
	for raw in md.split("\n"):
		var line := raw.strip_edges(false, true)
		if line.begins_with("|"):
			var cells := line.trim_prefix("|").trim_suffix("|").split("|")
			if not line.replace("|", "").replace("-", "").replace(":", "").strip_edges().is_empty():
				table.append(cells)
			continue
		if not table.is_empty():
			out.append(_table(table))
			table = []
		if line.begins_with("### "):
			out.append("[font_size=17][color=#%s][b]%s[/b][/color][/font_size]" % [UiKit.TEXT.to_html(false), _inline(line.substr(4))])
		elif line.begins_with("## "):
			out.append("\n[font_size=20][color=#%s]%s[/color][/font_size]" % [UiKit.TEXT.to_html(false), _inline(line.substr(3))])
		elif line.begins_with("# "):
			out.append("[font_size=26][color=#%s]%s[/color][/font_size]" % [UiKit.TEXT.to_html(false), _inline(line.substr(2))])
		elif line.begins_with("- "):
			out.append("  •  " + _inline(line.substr(2)))
		else:
			out.append(_inline(line))
	if not table.is_empty():
		out.append(_table(table))
	return "\n".join(out)

static func _table(rows: Array) -> String:
	var cols := 0
	for r in rows:
		cols = maxi(cols, (r as PackedStringArray).size())
	var s := "[table=%d]" % cols
	for i in rows.size():
		var r: PackedStringArray = rows[i]
		for c in cols:
			var cell := _inline(r[c].strip_edges()) if c < r.size() else ""
			if i == 0:
				cell = "[color=#%s]%s[/color]" % [UiKit.TEXT.to_html(false), cell]
			s += "[cell padding=0,2,18,2]%s[/cell]" % cell
	return s + "[/table]"

static func _inline(t: String) -> String:
	var re := RegEx.new()
	re.compile("\\[([^\\]]+)\\]\\(([^)]+)\\)")
	var links := []
	for m in re.search_all(t):
		t = t.replace(m.get_string(), "\u0001%d\u0001" % links.size())
		links.append([m.get_string(1), m.get_string(2)])
	t = t.replace("[", "\u0002").replace("]", "[rb]").replace("\u0002", "[lb]")
	for i in links.size():
		t = t.replace("\u0001%d\u0001" % i, "[url=%s][color=#%s]%s[/color][/url]"
				% [links[i][1], UiKit.NEON_ORANGE.to_html(false), links[i][0]])
	re.compile("`([^`]+)`")
	t = re.sub(t, "[code]$1[/code]", true)
	re.compile("\\*\\*([^*]+)\\*\\*")
	t = re.sub(t, "[b]$1[/b]", true)
	re.compile("\\*([^*]+)\\*")
	t = re.sub(t, "[i]$1[/i]", true)
	return t
