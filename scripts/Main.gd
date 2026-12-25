extends Control
## Slime Jam Sort — main controller (v1.1 "quality pass").
## Everything is built from code: menu, chapter map, HUD, board, overlays.
## Designed for a CLI/CI-only workflow, so no .tscn sprawl and no editor needed.

const VialScript = preload("res://scripts/SlimeVial.gd")
const LEVELS_PATH := "res://assets/levels.json"

# ---------------------------------------------------------------- palette
const PALETTE: Array[Color] = [
	Color("ff6fa5"), # strawberry
	Color("5aa9ff"), # blueberry
	Color("7ed957"), # matcha
	Color("a77bff"), # grape
	Color("ffb347"), # mango
	Color("ff8c7a"), # peach
	Color("4fe3c1"), # mint
	Color("a5714b"), # cola
	Color("e4453a"), # cherry
	Color("ffe066"), # lemon
]
## Okabe-Ito inspired, colour-blind safe alternative palette
const PALETTE_CB: Array[Color] = [
	Color("e69f00"), Color("56b4e9"), Color("009e73"), Color("cc79a7"),
	Color("f0e442"), Color("0072b2"), Color("d55e00"), Color("999933"),
	Color("8e44ad"), Color("66c2a5"),
]
const INK := Color("2b1d3a")
const CREAM := Color("fff7fb")
const GOLD := Color("ffd76e")

# ---------------------------------------------------------------- state
var levels: Array = []
var chapter_names: Array = []
var levels_per_chapter := 10
var cap := 4

var bg: TextureRect
var hud: Control
var board: Control
var vial_layer: Control
var overlay: Control
var actionbar: Control

var vials: Array = []
var vial_nodes: Array = []
var vial_base: Array = []
var selected := -1
var moves := 0
var history: Array = []
var level_num := 1
var chapter := 1
var par := 20
var hints_left := 3
var undos_left := 5
var extra_jars := 0
var busy := false
var won := false
var screen := "menu"
var current_chapter_view := 1

var lbl_level: Label
var lbl_moves: Label
var lbl_coins: Label
var lbl_progress: Label
var bar_fill: ColorRect
var bar_track: ColorRect
var btn_undo: Button
var btn_hint: Button
var btn_jar: Button
var toast: Label
var _toast_tw: Tween

const COST_JAR := 30
const COST_HINT := 15

# ---------------------------------------------------------------- boot
func _ready() -> void:
	randomize()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_load_levels()
	Sfx.apply_settings(Progress.sound_on, Progress.music_on)
	show_menu()

func _load_levels() -> void:
	var txt := FileAccess.get_file_as_string(LEVELS_PATH)
	var data: Variant = JSON.parse_string(txt)
	if data is Dictionary:
		var d: Dictionary = data
		cap = int(d.get("cap", 4))
		levels = d.get("levels", [])
		chapter_names = d.get("chapters", ["Chapter 1"])
		levels_per_chapter = int(d.get("levels_per_chapter", 10))
	Progress.levels_per_chapter = levels_per_chapter
	if levels.is_empty():
		push_error("levels.json missing or invalid")
		levels = [{"id": 1, "par": 4, "vials": [[0, 1], [1, 0], [], []]}]

func _palette() -> Array[Color]:
	return PALETTE_CB if Progress.colorblind else PALETTE

func _clear_ui() -> void:
	_kill_tweens()
	for child in get_children():
		child.queue_free()
	vial_nodes.clear()
	vial_base.clear()
	overlay = null
	hud = null
	board = null
	actionbar = null

func _kill_tweens() -> void:
	if not is_inside_tree():
		return
	for tw in get_tree().get_processed_tweens():
		if tw is Tween and (tw as Tween).is_valid():
			(tw as Tween).kill()

# ---------------------------------------------------------------- safe area
func _is_mobile() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")

func _safe_frac_top() -> float:
	if not _is_mobile():
		return 0.0
	var screen_px := DisplayServer.screen_get_size()
	var safe := DisplayServer.get_display_safe_area()
	if screen_px.y <= 0:
		return 0.0
	return clampf(float(safe.position.y) / float(screen_px.y), 0.0, 0.07)

func _safe_frac_bottom() -> float:
	if not _is_mobile():
		return 0.0
	var screen_px := DisplayServer.screen_get_size()
	var safe := DisplayServer.get_display_safe_area()
	if screen_px.y <= 0:
		return 0.0
	return clampf(float(screen_px.y - safe.end.y) / float(screen_px.y), 0.0, 0.07)

func _safe_top() -> float:
	return _size_of().y * _safe_frac_top()

func _safe_bottom() -> float:
	return _size_of().y * _safe_frac_bottom()

# ---------------------------------------------------------------- background
func _make_bg() -> void:
	bg = TextureRect.new()
	bg.texture = load("res://assets/background.png")
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var tint := ColorRect.new()
	tint.color = Color(0.10, 0.06, 0.15, 0.14)
	tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tint)
	_make_ambient()

## Slow drifting bokeh + twinkles: cheap, but makes the screen feel alive.
func _make_ambient() -> void:
	var s := _size_of()
	var glow := _radial_glow()
	var layer := Control.new()
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layer)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	for i in range(9):
		var t := TextureRect.new()
		t.texture = glow
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var rad := rng.randf_range(s.x * 0.16, s.x * 0.46)
		t.size = Vector2(rad, rad)
		t.position = Vector2(rng.randf_range(-rad * 0.3, s.x - rad * 0.7),
			rng.randf_range(s.y * 0.02, s.y * 0.95))
		var hues: Array[Color] = [Color(1.0, 0.62, 0.85), Color(0.62, 0.80, 1.0),
			Color(0.75, 1.0, 0.88), Color(1.0, 0.88, 0.62)]
		var hue: Color = hues[i % 4]
		t.modulate = Color(hue.r, hue.g, hue.b, rng.randf_range(0.10, 0.22))
		layer.add_child(t)
		var drift := create_tween().set_loops()
		var dy := rng.randf_range(-26.0, -10.0)
		var dx := rng.randf_range(-14.0, 14.0)
		var dur := rng.randf_range(3.5, 7.0)
		drift.tween_property(t, "position", t.position + Vector2(dx, dy), dur) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		drift.tween_property(t, "position", t.position, dur) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		var tw := create_tween().set_loops()
		tw.tween_property(t, "modulate:a", t.modulate.a * 0.45, rng.randf_range(1.2, 2.4)) \
			.set_trans(Tween.TRANS_SINE)
		tw.tween_property(t, "modulate:a", t.modulate.a, rng.randf_range(1.2, 2.4)) \
			.set_trans(Tween.TRANS_SINE)

# ---------------------------------------------------------------- helpers
func _label(text: String, size: int, color: Color = CREAM, align := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.12, 0.06, 0.18, 0.55))
	l.add_theme_constant_override("outline_size", max(0, int(size * 0.18)))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _button(text: String, size: int, bg_color: Color, fg: Color = CREAM) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", fg)
	b.add_theme_color_override("font_hover_color", fg)
	b.add_theme_color_override("font_pressed_color", fg.darkened(0.15))
	b.add_theme_color_override("font_outline_color", Color(0.10, 0.05, 0.16, 0.35))
	b.add_theme_constant_override("outline_size", 2)
	b.add_theme_stylebox_override("normal", _sb(bg_color, 26, 0, Color(0, 0, 0, 0), Color(0, 0, 0, 0.18), 6))
	b.add_theme_stylebox_override("hover", _sb(bg_color.lightened(0.08), 26, 0, Color(0, 0, 0, 0), Color(0, 0, 0, 0.18), 6))
	b.add_theme_stylebox_override("pressed", _sb(bg_color.darkened(0.12), 26, 0, Color(0, 0, 0, 0), Color(0, 0, 0, 0.2), 2))
	b.add_theme_stylebox_override("disabled", _sb(Color(0.55, 0.5, 0.6, 0.7), 26, 0, Color(0, 0, 0, 0), Color(0, 0, 0, 0.1), 2))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return b

func _sb(bg_col: Color, radius: int, border: int = 0, border_col: Color = Color(0, 0, 0, 0),
		shadow_col: Color = Color(0, 0, 0, 0), shadow: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.set_corner_radius_all(radius)
	sb.corner_detail = 8
	sb.anti_aliasing = true
	if border > 0:
		sb.set_border_width_all(border)
		sb.border_color = border_col
	if shadow > 0:
		sb.shadow_color = shadow_col
		sb.shadow_size = shadow
		sb.shadow_offset = Vector2(0, shadow * 0.6)
	return sb

func _panel(bg_col: Color, radius: int = 32, alpha_border: float = 0.5) -> Panel:
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", _sb(bg_col, radius, 3, Color(1, 1, 1, alpha_border), Color(0, 0, 0, 0.22), 14))
	return p

func _chip(text: String, size_px: float, bg_col: Color, fg: Color = CREAM) -> Panel:
	var p := _panel(bg_col, 22, 0.22)
	var l := _label(text, int(size_px * 0.42), fg)
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(l)
	p.size = Vector2(size_px * 2.6, size_px)
	return p

func _radial_glow() -> Texture2D:
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := Vector2(size * 0.5, size * 0.5)
	for y in range(size):
		for x in range(size):
			var d := Vector2(x, y).distance_to(c) / (size * 0.5)
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, pow(a, 2.2)))
	return ImageTexture.create_from_image(img)

func _size_of() -> Vector2:
	return get_viewport_rect().size

# ---------------------------------------------------------------- MENU
func show_menu() -> void:
	screen = "menu"
	busy = false
	won = false
	_clear_ui()
	_make_bg()
	var s := _size_of()
	var top := _safe_top()
	var margin := s.x * 0.07

	var title := _label("SLIME", int(s.x * 0.150), CREAM)
	title.position = Vector2(0, top + s.y * 0.075)
	title.size = Vector2(s.x, s.x * 0.19)
	title.add_theme_color_override("font_outline_color", Color("8a4dff"))
	title.add_theme_constant_override("outline_size", int(s.x * 0.022))
	add_child(title)

	var title2 := _label("JAM SORT", int(s.x * 0.112), GOLD)
	title2.position = Vector2(0, top + s.y * 0.075 + s.x * 0.165)
	title2.size = Vector2(s.x, s.x * 0.15)
	title2.add_theme_color_override("font_outline_color", Color("ff5c9e"))
	title2.add_theme_constant_override("outline_size", int(s.x * 0.018))
	add_child(title2)

	var sub := _label("cosy slime pouring • asmr squish", int(s.x * 0.038), Color(1, 1, 1, 0.85))
	sub.position = Vector2(0, top + s.y * 0.075 + s.x * 0.295)
	sub.size = Vector2(s.x, 36)
	add_child(sub)

	# mascot + halo
	var halo := TextureRect.new()
	halo.texture = _radial_glow()
	halo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	halo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	halo.size = Vector2(s.x * 0.74, s.x * 0.74)
	halo.position = Vector2((s.x - halo.size.x) * 0.5, s.y * 0.295 - s.x * 0.06)
	halo.modulate = Color(1.0, 0.62, 0.84, 0.34)
	halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(halo)

	var mascot := TextureRect.new()
	mascot.texture = load("res://assets/mascot.png")
	mascot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mascot.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mascot.size = Vector2(s.x * 0.40, s.x * 0.40)
	mascot.position = Vector2((s.x - mascot.size.x) * 0.5, s.y * 0.305)
	mascot.modulate = Color(1, 1, 1, 1)
	mascot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mascot.pivot_offset = mascot.size * 0.5
	add_child(mascot)
	var bob := create_tween().set_loops()
	bob.tween_property(mascot, "position:y", mascot.position.y - 14.0, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	bob.tween_property(mascot, "position:y", mascot.position.y, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var breathe := create_tween().set_loops()
	breathe.tween_property(mascot, "scale", Vector2(1.05, 0.95), 1.1).set_trans(Tween.TRANS_SINE)
	breathe.tween_property(mascot, "scale", Vector2.ONE, 1.1).set_trans(Tween.TRANS_SINE)

	# currency chips
	var coins := _chip("◈ %d" % Progress.coins, s.x * 0.075, Color(0.35, 0.22, 0.52, 0.8), GOLD)
	coins.position = Vector2(s.x * 0.06, s.y * 0.585)
	add_child(coins)
	var star_chip := _chip("★ %d" % Progress.star_total(), s.x * 0.075, Color(0.35, 0.22, 0.52, 0.8), GOLD)
	star_chip.position = Vector2(s.x - s.x * 0.06 - star_chip.size.x, s.y * 0.585)
	add_child(star_chip)

	var lvl := clampi(Progress.unlocked_level, 1, levels.size())
	var play := _button("PLAY  •  LEVEL %d" % lvl, int(s.x * 0.060), Color("ff5c9e"))
	play.size = Vector2(s.x - margin * 2.0, s.x * 0.16)
	play.position = Vector2(margin, s.y * 0.645)
	play.pressed.connect(func() -> void:
		Sfx.play("select")
		start_level(lvl))
	add_child(play)
	_pulse(play)

	var chapters_btn := _button("CHAPTERS", int(s.x * 0.048), Color("6a4bd6"))
	chapters_btn.size = Vector2((s.x - margin * 2.0) * 0.52, s.x * 0.13)
	chapters_btn.position = Vector2(margin, s.y * 0.645 + s.x * 0.185)
	chapters_btn.pressed.connect(func() -> void:
		Sfx.play("click")
		show_chapters())
	add_child(chapters_btn)

	var settings_btn := _button("SETTINGS", int(s.x * 0.040), Color("3f2b63"))
	settings_btn.size = Vector2((s.x - margin * 2.0) * 0.44, s.x * 0.13)
	settings_btn.position = Vector2(margin + (s.x - margin * 2.0) * 0.56, s.y * 0.645 + s.x * 0.185)
	settings_btn.pressed.connect(func() -> void:
		Sfx.play("click")
		show_settings())
	add_child(settings_btn)

	var done := maxi(0, Progress.unlocked_level - 1)
	var foot := _label("v1.1  •  %d/%d levels  •  %d moves poured" % [done, levels.size(), Progress.total_moves],
		int(s.x * 0.030), Color(1, 1, 1, 0.5))
	foot.position = Vector2(0, s.y - _safe_bottom() - 46.0)
	foot.size = Vector2(s.x, 30)
	add_child(foot)

func _pulse(node: Control) -> void:
	node.pivot_offset = node.size * 0.5
	var tw := create_tween().set_loops()
	tw.tween_property(node, "scale", Vector2(1.03, 1.03), 0.75).set_trans(Tween.TRANS_SINE)
	tw.tween_property(node, "scale", Vector2.ONE, 0.75).set_trans(Tween.TRANS_SINE)

# ---------------------------------------------------------------- CHAPTERS
func show_chapters() -> void:
	screen = "chapters"
	_clear_ui()
	_make_bg()
	var s := _size_of()
	var top := _safe_top()

	var back := _button("‹", int(s.x * 0.07), Color("3f2b63"))
	back.size = Vector2(s.x * 0.13, s.x * 0.13)
	back.position = Vector2(s.x * 0.05, top + s.y * 0.025)
	back.pressed.connect(func() -> void:
		Sfx.play("click")
		show_menu())
	add_child(back)

	var head := _label("CHAPTERS", int(s.x * 0.058), CREAM)
	head.position = Vector2(0, top + s.y * 0.035)
	head.size = Vector2(s.x, 56)
	add_child(head)

	var n := chapter_names.size()
	var cols := 2
	var rows := int(ceil(float(n) / float(cols)))
	var pad := s.x * 0.055
	var gap := s.x * 0.035
	var cell_w := (s.x - pad * 2.0 - gap) / float(cols)
	var grid_top := top + s.y * 0.115
	var grid_bottom := s.y - _safe_bottom() - s.y * 0.05
	var cell_h: float = minf(s.x * 0.36, (grid_bottom - grid_top - gap * float(rows - 1)) / float(rows))
	for i in range(n):
		var ch := i + 1
		var unlocked := Progress.chapter_unlocked(ch)
		var col := i % cols
		var row := i / cols
		var card := _panel(Color("ff5c9e") if unlocked else Color("4a3b63"), 26, 0.3)
		card.size = Vector2(cell_w, cell_h)
		card.position = Vector2(pad + float(col) * (cell_w + gap), grid_top + float(row) * (cell_h + gap))
		add_child(card)

		var title := _label("%d" % ch, int(s.x * 0.052), CREAM if unlocked else Color(1, 1, 1, 0.45))
		title.position = card.position + Vector2(0, cell_h * 0.10)
		title.size = Vector2(cell_w, cell_h * 0.34)
		add_child(title)

		var name_lbl := _label(chapter_names[i], int(s.x * 0.029), Color(1, 1, 1, 0.92 if unlocked else 0.4))
		name_lbl.position = card.position + Vector2(0, cell_h * 0.46)
		name_lbl.size = Vector2(cell_w, cell_h * 0.24)
		add_child(name_lbl)

		var st := Progress.stars_in_chapter(ch)
		var star_txt := "★  %d/%d" % [st, levels_per_chapter * 3] if unlocked else "LOCKED"
		var star_lbl := _label(star_txt, int(s.x * 0.028), GOLD if unlocked else Color(1, 1, 1, 0.4))
		star_lbl.position = card.position + Vector2(0, cell_h * 0.70)
		star_lbl.size = Vector2(cell_w, cell_h * 0.24)
		add_child(star_lbl)

		var btn := Button.new()
		btn.flat = true
		btn.focus_mode = Control.FOCUS_NONE
		btn.size = card.size
		btn.position = card.position
		btn.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		btn.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
		btn.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
		var ch_n := ch
		btn.pressed.connect(func() -> void:
			if not Progress.chapter_unlocked(ch_n):
				Sfx.play("nope", 0.02)
				_flash_hint("Finish the previous chapter first")
				return
			Sfx.play("select")
			show_levels(ch_n))
		add_child(btn)

func _flash_hint(text: String) -> void:
	var s := _size_of()
	var l := _label(text, int(s.x * 0.038), GOLD)
	l.position = Vector2(0, s.y * 0.5)
	l.size = Vector2(s.x, 40)
	add_child(l)
	var tw := create_tween()
	tw.tween_interval(0.8)
	tw.tween_property(l, "modulate:a", 0.0, 0.4)
	tw.tween_callback(func() -> void:
		if is_instance_valid(l):
			l.queue_free())

# ---------------------------------------------------------------- LEVELS
func show_levels(ch: int) -> void:
	screen = "levels"
	current_chapter_view = clampi(ch, 1, max(1, chapter_names.size()))
	_clear_ui()
	_make_bg()
	var s := _size_of()
	var top := _safe_top()

	var back := _button("‹", int(s.x * 0.07), Color("3f2b63"))
	back.size = Vector2(s.x * 0.13, s.x * 0.13)
	back.position = Vector2(s.x * 0.05, top + s.y * 0.025)
	back.pressed.connect(func() -> void:
		Sfx.play("click")
		show_chapters())
	add_child(back)

	var head := _label("%d. %s" % [current_chapter_view, chapter_names[current_chapter_view - 1]],
		int(s.x * 0.046), CREAM)
	head.position = Vector2(0, top + s.y * 0.028)
	head.size = Vector2(s.x, 60)
	add_child(head)

	var stars := _label("★ %d / %d" % [Progress.stars_in_chapter(current_chapter_view), levels_per_chapter * 3],
		int(s.x * 0.034), GOLD)
	stars.position = Vector2(0, top + s.y * 0.028 + s.x * 0.075)
	stars.size = Vector2(s.x, 34)
	add_child(stars)

	var cols := 5
	var rows := 2
	var pad := s.x * 0.055
	var gap := s.x * 0.028
	var grid_top := top + s.y * 0.16
	var grid_bottom := s.y - _safe_bottom() - s.y * 0.42
	var cell_w := (s.x - pad * 2.0 - gap * float(cols - 1)) / float(cols)
	var cell_h: float = minf(cell_w * 1.05, (grid_bottom - grid_top - gap) / float(rows))
	var cell: float = minf(cell_w, cell_h)
	var grid_w := float(cols) * cell + float(cols - 1) * gap
	var x0 := (s.x - grid_w) * 0.5
	for i in range(levels_per_chapter):
		var n := (current_chapter_view - 1) * levels_per_chapter + i + 1
		if n > levels.size():
			break
		var col := i % cols
		var row := i / cols
		var unlocked := Progress.level_unlocked(n)
		var col_btn := Color("ff5c9e") if unlocked else Color("4a3b63")
		var b := _button(str(n), int(cell * 0.38), col_btn)
		b.size = Vector2(cell, cell)
		b.position = Vector2(x0 + float(col) * (cell + gap), grid_top + float(row) * (cell + gap))
		b.disabled = not unlocked
		var lvl_n := n
		b.pressed.connect(func() -> void:
			Sfx.play("select")
			start_level(lvl_n))
		add_child(b)
		var st := int(Progress.stars.get(n, 0))
		if st > 0:
			var sl := _label("★%d" % st, int(cell * 0.22), GOLD)
			sl.position = b.position + Vector2(0, cell * 0.64)
			sl.size = Vector2(cell, cell * 0.32)
			add_child(sl)

	var hint := _label("tap a jar, then tap where it should pour", int(s.x * 0.030), Color(1, 1, 1, 0.5))
	hint.position = Vector2(0, s.y - _safe_bottom() - 60.0)
	hint.size = Vector2(s.x, 30)
	add_child(hint)

# ---------------------------------------------------------------- SETTINGS
func show_settings() -> void:
	screen = "settings"
	_clear_ui()
	_make_bg()
	var s := _size_of()
	var top := _safe_top()

	var back := _button("‹", int(s.x * 0.07), Color("3f2b63"))
	back.size = Vector2(s.x * 0.13, s.x * 0.13)
	back.position = Vector2(s.x * 0.05, top + s.y * 0.025)
	back.pressed.connect(func() -> void:
		Sfx.play("click")
		show_menu())
	add_child(back)

	var head := _label("SETTINGS", int(s.x * 0.055), CREAM)
	head.position = Vector2(0, top + s.y * 0.03)
	head.size = Vector2(s.x, 56)
	add_child(head)

	var rows := [
		["Sound effects", "sound_on"],
		["Music", "music_on"],
		["Haptics", "haptics_on"],
		["Colour-blind palette", "colorblind"],
	]
	var y := top + s.y * 0.13
	for row in rows:
		var label_txt: String = row[0]
		var key: String = row[1]
		var card := _panel(Color(0.22, 0.14, 0.34, 0.72), 24, 0.2)
		card.size = Vector2(s.x * 0.86, s.x * 0.14)
		card.position = Vector2(s.x * 0.07, y)
		add_child(card)
		var l := _label(label_txt, int(s.x * 0.038), CREAM, HORIZONTAL_ALIGNMENT_LEFT)
		l.position = card.position + Vector2(s.x * 0.04, s.x * 0.035)
		l.size = Vector2(card.size.x * 0.62, s.x * 0.08)
		add_child(l)
		var value := bool(Progress.get(key))
		var toggle := _button("ON" if value else "OFF", int(s.x * 0.036),
			Color("22a2a2") if value else Color("5a4a72"))
		toggle.size = Vector2(card.size.x * 0.24, s.x * 0.09)
		toggle.position = card.position + Vector2(card.size.x - card.size.x * 0.28, s.x * 0.025)
		var k := key
		toggle.pressed.connect(func() -> void:
			var cur := bool(Progress.get(k))
			Progress.set(k, not cur)
			Progress.save_game()
			Sfx.apply_settings(Progress.sound_on, Progress.music_on)
			Sfx.play("click")
			show_settings())
		add_child(toggle)
		y += s.x * 0.165

	var reset := _button("RESET ALL PROGRESS", int(s.x * 0.038), Color("8e2f52"))
	reset.size = Vector2(s.x * 0.86, s.x * 0.135)
	reset.position = Vector2(s.x * 0.07, y + s.x * 0.04)
	reset.pressed.connect(func() -> void:
		Sfx.play("nope", 0.02)
		_confirm_reset())
	add_child(reset)

	var cred := _label("Slime Jam Sort v1.1  •  Godot 4.4.1\nart: AI-generated & post-processed  •  audio: procedural NumPy\nbuilt headless with GitHub Actions",
		int(s.x * 0.028), Color(1, 1, 1, 0.5))
	cred.position = Vector2(0, s.y - _safe_bottom() - 110.0)
	cred.size = Vector2(s.x, 100)
	add_child(cred)

func _confirm_reset() -> void:
	var s := _size_of()
	var dim := ColorRect.new()
	dim.color = Color(0.06, 0.03, 0.10, 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var card := _panel(Color("2b1d3a"), 30, 0.3)
	card.size = Vector2(s.x * 0.82, s.y * 0.30)
	card.position = Vector2(s.x * 0.09, s.y * 0.35)
	add_child(card)
	var t := _label("Erase everything?\nStars, coins and unlocks.", int(s.x * 0.042), CREAM)
	t.position = card.position + Vector2(0, s.y * 0.03)
	t.size = Vector2(card.size.x, s.y * 0.10)
	add_child(t)
	var yes := _button("YES, RESET", int(s.x * 0.042), Color("8e2f52"))
	yes.size = Vector2(card.size.x * 0.42, s.x * 0.135)
	yes.position = card.position + Vector2(card.size.x * 0.05, s.y * 0.15)
	yes.pressed.connect(func() -> void:
		Progress.reset_all()
		Sfx.play("click")
		show_menu())
	add_child(yes)
	var no := _button("CANCEL", int(s.x * 0.042), Color("3f2b63"))
	no.size = Vector2(card.size.x * 0.42, s.x * 0.135)
	no.position = card.position + Vector2(card.size.x * 0.53, s.y * 0.15)
	no.pressed.connect(func() -> void:
		Sfx.play("click")
		show_settings())
	add_child(no)

# ---------------------------------------------------------------- GAME
func start_level(n: int) -> void:
	screen = "game"
	level_num = clampi(n, 1, levels.size())
	chapter = Progress.chapter_of(level_num)
	won = false
	busy = false
	selected = -1
	moves = 0
	history.clear()
	hints_left = 3
	undos_left = 5
	extra_jars = 0
	_clear_ui()
	_make_bg()

	var s := _size_of()
	var top := _safe_top()
	var data: Dictionary = levels[level_num - 1]
	par = int(data.get("par", 20))
	vials.clear()
	for v in (data.get("vials", []) as Array):
		var arr: Array = []
		for c in (v as Array):
			arr.append(int(c))
		vials.append(arr)

	# ---------- HUD
	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hud)

	var back := _button("‹", int(s.x * 0.062), Color("3f2b63"))
	back.size = Vector2(s.x * 0.115, s.x * 0.115)
	back.position = Vector2(s.x * 0.04, top + s.y * 0.022)
	back.pressed.connect(func() -> void:
		Sfx.play("click")
		show_levels(chapter))
	hud.add_child(back)

	var pill := _panel(Color(0.24, 0.15, 0.38, 0.78), 24, 0.22)
	pill.size = Vector2(s.x * 0.50, s.x * 0.175)
	pill.position = Vector2((s.x - pill.size.x) * 0.5, top + s.y * 0.020)
	hud.add_child(pill)

	lbl_level = _label("LEVEL %d" % level_num, int(s.x * 0.042), GOLD)
	lbl_level.position = pill.position + Vector2(0, s.x * 0.010)
	lbl_level.size = Vector2(pill.size.x, 38)
	hud.add_child(lbl_level)

	lbl_moves = _label("MOVES 0  •  PAR %d" % par, int(s.x * 0.030), Color(1, 1, 1, 0.85))
	lbl_moves.position = pill.position + Vector2(0, s.x * 0.062)
	lbl_moves.size = Vector2(pill.size.x, 30)
	hud.add_child(lbl_moves)

	# chapter progress bar
	bar_track = ColorRect.new()
	bar_track.color = Color(1, 1, 1, 0.16)
	bar_track.size = Vector2(pill.size.x * 0.80, 6)
	bar_track.position = pill.position + Vector2(pill.size.x * 0.10, s.x * 0.126)
	hud.add_child(bar_track)
	bar_fill = ColorRect.new()
	bar_fill.color = GOLD
	bar_fill.size = Vector2(0, 6)
	bar_fill.position = bar_track.position
	hud.add_child(bar_fill)

	var coins_chip := _chip("◈ %d" % Progress.coins, s.x * 0.072, Color(0.35, 0.22, 0.52, 0.75), GOLD)
	lbl_coins = coins_chip.get_child(0) as Label
	coins_chip.position = Vector2(s.x - s.x * 0.04 - coins_chip.size.x, top + s.y * 0.020)
	hud.add_child(coins_chip)

	# ---------- board
	board = Control.new()
	board.set_anchors_preset(Control.PRESET_FULL_RECT)
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(board)

	var board_panel := _panel(Color(0.20, 0.12, 0.30, 0.30), 34, 0.16)
	board_panel.position = Vector2(s.x * 0.045, top + s.y * 0.145)
	board_panel.size = Vector2(s.x * 0.91, s.y * 0.655)
	board_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.add_child(board_panel)

	vial_layer = Control.new()
	vial_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	vial_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.add_child(vial_layer)

	_build_vials()

	# ---------- action bar
	actionbar = Control.new()
	actionbar.set_anchors_preset(Control.PRESET_FULL_RECT)
	actionbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(actionbar)
	var gap_b := s.x * 0.026
	var bw := (s.x - s.x * 0.08 - gap_b * 3.0) / 4.0
	var by := s.y - _safe_bottom() - s.x * 0.20
	var labels := ["UNDO", "HINT", "+ JAR", "RESET"]
	var colors := [Color("6a4bd6"), Color("22a2a2"), Color("ff8a3d"), Color("3f2b63")]
	var callables: Array[Callable] = [_on_undo, _on_hint, _on_add_jar, _on_reset]
	for i in range(4):
		var b := _button(labels[i], int(s.x * 0.033), colors[i])
		b.size = Vector2(bw, s.x * 0.125)
		b.position = Vector2(s.x * 0.04 + float(i) * (bw + gap_b), by)
		b.pressed.connect(callables[i])
		actionbar.add_child(b)
		if i == 0:
			btn_undo = b
		elif i == 1:
			btn_hint = b
		elif i == 2:
			btn_jar = b

	_show_intro()

	toast = _label("", int(s.x * 0.038), CREAM)
	toast.position = Vector2(0, by - s.x * 0.075)
	toast.size = Vector2(s.x, 34)
	toast.modulate.a = 0.0
	actionbar.add_child(toast)
	_update_hud(true)

func _build_vials() -> void:
	var s := _size_of()
	var top := _safe_top()
	var n := vials.size()
	var rows := 1
	if n > 5:
		rows = 2
	if n > 10:
		rows = 3
	var cols := int(ceil(float(n) / float(rows)))
	var avail_w := s.x - s.x * 0.12
	var gap_x := s.x * 0.026
	var vial_w: float = minf(108.0, (avail_w - gap_x * float(cols - 1)) / float(cols))
	var area_top := top + s.y * 0.185
	var area_bottom := s.y * 0.785
	var row_h := (area_bottom - area_top) / float(rows)
	var vial_h: float = minf(292.0, row_h * 0.88)
	for i in range(n):
		var node: SlimeVial = VialScript.new()
		node.setup(i, cap, _palette())
		node.size = Vector2(vial_w, vial_h)
		var row := i / cols
		var col := i % cols
		var count_in_row: int = mini(cols, n - row * cols)
		var row_width := float(count_in_row) * vial_w + float(count_in_row - 1) * gap_x
		var x := (s.x - row_width) * 0.5 + float(col) * (vial_w + gap_x)
		var y := area_top + float(row) * row_h + (row_h - vial_h) * 0.5
		node.position = Vector2(x, y)
		node.pivot_offset = Vector2(vial_w * 0.5, vial_h)
		node.set_cells(vials[i])
		node.tapped.connect(_on_vial_tapped)
		vial_layer.add_child(node)
		vial_nodes.append(node)
		vial_base.append(node.position)

func _show_intro() -> void:
	var s := _size_of()
	var holder := Control.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.modulate.a = 0.0
	board.add_child(holder)
	var ch_name: String = chapter_names[chapter - 1] if chapter - 1 < chapter_names.size() else "Chapter %d" % chapter
	var scrim := _panel(Color(0.12, 0.07, 0.19, 0.55), 30, 0.14)
	scrim.size = Vector2(s.x * 0.74, s.x * 0.40)
	scrim.position = Vector2(s.x * 0.13, s.y * 0.385)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(scrim)
	var t1 := _label("LEVEL %d" % level_num, int(s.x * 0.085), CREAM)
	t1.position = Vector2(0, s.y * 0.42)
	t1.size = Vector2(s.x, s.x * 0.12)
	t1.add_theme_color_override("font_outline_color", Color("8a4dff"))
	t1.add_theme_constant_override("outline_size", int(s.x * 0.018))
	holder.add_child(t1)
	var t2 := _label(ch_name, int(s.x * 0.038), GOLD)
	t2.position = Vector2(0, s.y * 0.42 + s.x * 0.115)
	t2.size = Vector2(s.x, 40)
	holder.add_child(t2)
	var tw := create_tween()
	tw.tween_property(holder, "modulate:a", 1.0, 0.20)
	tw.tween_interval(0.35)
	tw.tween_property(holder, "modulate:a", 0.0, 0.32)
	tw.tween_callback(func() -> void:
		if is_instance_valid(holder):
			holder.queue_free())

# ---------------------------------------------------------------- pouring
func _top_run(arr: Array) -> int:
	if arr.is_empty():
		return 0
	var c: Variant = arr[arr.size() - 1]
	var k := 0
	for i in range(arr.size() - 1, -1, -1):
		if arr[i] == c:
			k += 1
		else:
			break
	return k

func _can_pour(s: int, t: int) -> bool:
	if s == t:
		return false
	var src: Array = vials[s]
	var dst: Array = vials[t]
	if src.is_empty() or dst.size() >= cap:
		return false
	if dst.is_empty():
		if src.size() == cap and _top_run(src) == cap:
			return false
		return true
	return dst[dst.size() - 1] == src[src.size() - 1]

func _on_vial_tapped(i: int) -> void:
	if busy or won:
		return
	if selected == -1:
		if (vials[i] as Array).is_empty():
			Sfx.play("nope", 0.02)
			return
		selected = i
		(vial_nodes[i] as SlimeVial).set_selected(true)
		Sfx.play("select")
		_lift(i, true)
		return
	if selected == i:
		(vial_nodes[i] as SlimeVial).set_selected(false)
		_lift(i, false)
		selected = -1
		Sfx.play("click")
		return
	if _can_pour(selected, i):
		var s := selected
		selected = -1
		_do_pour(s, i)
	else:
		Sfx.play("nope", 0.02)
		(vial_nodes[selected] as SlimeVial).set_selected(false)
		_lift(selected, false)
		selected = -1
		if not (vials[i] as Array).is_empty():
			selected = i
			(vial_nodes[i] as SlimeVial).set_selected(true)
			_lift(i, true)

func _lift(i: int, up: bool) -> void:
	var node: SlimeVial = vial_nodes[i]
	if busy:
		return
	var tw := create_tween()
	tw.tween_property(node, "position", vial_base[i] + Vector2(0, -18 if up else 0), 0.12) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _do_pour(s: int, t: int) -> void:
	busy = true
	won = false
	var src_node: SlimeVial = vial_nodes[s]
	var dst_node: SlimeVial = vial_nodes[t]
	src_node.set_selected(false)
	history.append({"vials": _clone_board(), "moves": moves})
	moves += 1
	_update_hud()
	var color_idx := int((vials[s] as Array)[(vials[s] as Array).size() - 1])
	Sfx.pour_for_color(color_idx)
	Sfx.haptic(12)

	var amount: int = mini(_top_run(vials[s]), cap - (vials[t] as Array).size())
	src_node.z_index = 20
	dst_node.z_index = 10
	var start: Vector2 = vial_base[s]
	var dst_size: Vector2 = (dst_node as Control).size
	var hover := Vector2(vial_base[t].x + (-vial_base[t].x + vial_base[s].x) * 0.12,
		vial_base[t].y - dst_size.y * 0.55)

	var tw := create_tween()
	tw.tween_property(src_node, "position", start + Vector2(0, -26), 0.11) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(src_node, "position", hover, 0.20).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void: _transfer(s, t, amount, dst_node, color_idx))
	tw.tween_interval(0.16)
	tw.tween_property(src_node, "position", start, 0.24) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func() -> void:
		src_node.z_index = 0
		dst_node.z_index = 0
		busy = false
		_check_state())

	var rot := create_tween()
	var dir := 1.0 if vial_base[t].x >= vial_base[s].x else -1.0
	rot.tween_property(src_node, "rotation", deg_to_rad(22.0) * dir, 0.22).set_trans(Tween.TRANS_SINE)
	rot.tween_property(src_node, "rotation", 0.0, 0.30).set_trans(Tween.TRANS_SINE)

func _transfer(s: int, t: int, amount: int, dst_node: SlimeVial, color_idx: int) -> void:
	for _i in range(amount):
		(vials[t] as Array).append((vials[s] as Array).pop_back())
	(dst_node as SlimeVial).set_cells(vials[t], true)
	(vial_nodes[s] as SlimeVial).set_cells(vials[s])
	dst_node.squash(0.13)
	var col: Color = _palette()[color_idx % _palette().size()]
	_burst(dst_node.position + Vector2(dst_node.size.x * 0.5, dst_node.size.y * 0.55), col, 9, 150.0)
	var dst: Array = vials[t]
	if dst.size() == cap and _top_run(dst) == cap:
		Sfx.play("combo", 0.03)
		Sfx.haptic(22)
		_celebrate(dst_node, _palette()[int(dst[0]) % _palette().size()])
		_float_text(dst_node.position + Vector2(dst_node.size.x * 0.5, dst_node.size.y * 0.35), "+1 JAM", GOLD)
		_shake(7.0)

func _check_state() -> void:
	if _is_solved():
		won = true
		var earned := 1
		if moves <= int(ceil(float(par) * 1.15)):
			earned = 3
		elif moves <= int(ceil(float(par) * 1.6)):
			earned = 2
		var coins_earned := Progress.complete_level(level_num, earned, moves, par)
		_update_hud(true)
		Sfx.play("win", 0.02)
		Sfx.haptic(60)
		_show_win(earned, moves, coins_earned)

func _is_solved() -> bool:
	for v in vials:
		var arr: Array = v
		if arr.is_empty():
			continue
		if arr.size() != cap:
			return false
		if _top_run(arr) != cap:
			return false
	return true

# ---------------------------------------------------------------- fx
func _shake(amount: float) -> void:
	if board == null:
		return
	var tw := create_tween()
	for i in range(3):
		tw.tween_property(board, "position", Vector2(randf_range(-amount, amount), randf_range(-amount, amount) * 0.6), 0.035)
	tw.tween_property(board, "position", Vector2.ZERO, 0.06)

func _float_text(pos: Vector2, text: String, color: Color) -> void:
	if board == null:
		return
	var s := _size_of()
	var l := _label(text, int(s.x * 0.042), color)
	l.position = pos - Vector2(s.x * 0.2, s.x * 0.06)
	l.size = Vector2(s.x * 0.4, 40)
	board.add_child(l)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y - s.x * 0.10, 0.7).set_trans(Tween.TRANS_SINE)
	tw.tween_property(l, "modulate:a", 0.0, 0.7).set_delay(0.15)
	tw.chain().tween_callback(func() -> void:
		if is_instance_valid(l):
			l.queue_free())

func _burst(pos: Vector2, color: Color, amount: int, speed: float) -> void:
	var p := CPUParticles2D.new()
	p.position = pos
	p.amount = amount
	p.lifetime = 0.65
	p.one_shot = true
	p.explosiveness = 0.92
	p.direction = Vector2(0, -1)
	p.spread = 58.0
	p.initial_velocity_min = speed * 0.35
	p.initial_velocity_max = speed
	p.gravity = Vector2(0, 540)
	p.scale_amount_min = 3.0
	p.scale_amount_max = 7.5
	p.color = color
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.6).timeout.connect(func() -> void:
		if is_instance_valid(p):
			p.queue_free())

func _celebrate(node: SlimeVial, color: Color) -> void:
	var tw := create_tween()
	node.pivot_offset = node.size * 0.5
	tw.tween_property(node, "scale", Vector2(1.13, 0.88), 0.09)
	tw.tween_property(node, "scale", Vector2(0.93, 1.12), 0.11)
	tw.tween_property(node, "scale", Vector2.ONE, 0.18)
	node.shine()
	_burst(node.position + node.size * Vector2(0.5, 0.4), color, 24, 250.0)
	_burst(node.position + node.size * Vector2(0.5, 0.4), Color(1, 1, 1, 0.9), 9, 190.0)

func _show_toast(text: String) -> void:
	if toast == null:
		return
	toast.text = text
	toast.modulate.a = 1.0
	if _toast_tw and _toast_tw.is_valid():
		_toast_tw.kill()
	_toast_tw = create_tween()
	_toast_tw.tween_interval(0.9)
	_toast_tw.tween_property(toast, "modulate:a", 0.0, 0.5)

# ---------------------------------------------------------------- hud
func _update_hud(rebuild_bar: bool = false) -> void:
	if lbl_moves:
		lbl_moves.text = "MOVES %d  •  PAR %d" % [moves, par]
	if lbl_coins:
		lbl_coins.text = "◈ %d" % Progress.coins
	if btn_undo:
		btn_undo.text = "UNDO %d" % undos_left
		btn_undo.disabled = history.is_empty() or undos_left <= 0 or won
	if btn_hint:
		btn_hint.text = "HINT %d" % hints_left if hints_left > 0 else "HINT ◈%d" % COST_HINT
		btn_hint.disabled = won or (hints_left <= 0 and Progress.coins < COST_HINT)
	if btn_jar:
		btn_jar.text = "+ JAR ◈%d" % COST_JAR
		btn_jar.disabled = won or Progress.coins < COST_JAR
	if bar_track and bar_fill:
		var first := (chapter - 1) * levels_per_chapter + 1
		var done_in_chapter := clampi(level_num - first, 0, levels_per_chapter)
		var ratio := float(done_in_chapter) / float(max(1, levels_per_chapter))
		var tw := create_tween()
		tw.tween_property(bar_fill, "size:x", bar_track.size.x * ratio, 0.5).set_trans(Tween.TRANS_SINE)

func _clone_board() -> Array:
	var out: Array = []
	for v in vials:
		out.append((v as Array).duplicate())
	return out

func _on_undo() -> void:
	if busy or won or history.is_empty() or undos_left <= 0:
		Sfx.play("nope", 0.02)
		return
	undos_left -= 1
	var snap: Dictionary = history.pop_back()
	vials.clear()
	for v in (snap["vials"] as Array):
		vials.append(v)
	moves = int(snap["moves"])
	selected = -1
	for i in range(vial_nodes.size()):
		var node: SlimeVial = vial_nodes[i]
		node.set_cells(vials[i])
		node.set_selected(false)
		node.position = vial_base[i]
		node.rotation = 0.0
	Sfx.play("click")
	Sfx.haptic(10)
	_update_hud()
	_show_toast("Turned back time  ↩")

func _on_hint() -> void:
	if busy or won:
		return
	if hints_left <= 0:
		if not Progress.spend_coins(COST_HINT):
			Sfx.play("nope", 0.02)
			_show_toast("Not enough coins for a hint")
			return
		Sfx.play("coin")
		_update_hud()
	var mv := _find_hint()
	if mv.size() != 2:
		_show_toast("No move left — try resetting")
		return
	if hints_left > 0:
		hints_left -= 1
	_update_hud()
	Sfx.play("select")
	for idx in [int(mv[0]), int(mv[1])]:
		(vial_nodes[idx] as SlimeVial).flash()
		var node: SlimeVial = vial_nodes[idx]
		var lift := create_tween()
		lift.tween_property(node, "position:y", node.position.y - 12.0, 0.20).set_trans(Tween.TRANS_SINE)
		lift.tween_property(node, "position:y", node.position.y, 0.20).set_trans(Tween.TRANS_SINE)
	_show_toast("Try pouring these two jars")

func _on_add_jar() -> void:
	if busy or won:
		return
	if vials.size() >= 14:
		_show_toast("Maximum jars for this level")
		return
	if not Progress.spend_coins(COST_JAR):
		Sfx.play("nope", 0.02)
		_show_toast("Need ◈%d for an extra jar" % COST_JAR)
		return
	extra_jars += 1
	vials.append([])
	_rebuild_board()
	Sfx.play("unlock", 0.02)
	Sfx.haptic(20)
	_update_hud()
	_show_toast("Extra jar added  +1")

func _rebuild_board() -> void:
	for node in vial_nodes:
		if is_instance_valid(node):
			node.queue_free()
	vial_nodes.clear()
	vial_base.clear()
	_build_vials()
	for i in range(vial_nodes.size()):
		(vial_nodes[i] as SlimeVial).set_cells(vials[i])
	_float_text(Vector2(_size_of().x * 0.5, _size_of().y * 0.4), "MORE ROOM", GOLD)

func _on_reset() -> void:
	if busy:
		return
	Sfx.play("click")
	start_level(level_num)

func _find_hint() -> Array:
	var best: Array = []
	var best_score := -999
	for s in range(vials.size()):
		for t in range(vials.size()):
			if not _can_pour(s, t):
				continue
			var score := 0
			var dst: Array = vials[t]
			var src: Array = vials[s]
			if dst.is_empty():
				score = 1
				if _top_run(src) == src.size():
					score = 3
			else:
				score = 6
				if dst.size() + _top_run(src) == cap:
					score = 14
				if src.size() == _top_run(src):
					score += 3
			if score > best_score:
				best_score = score
				best = [s, t]
	return best

# ---------------------------------------------------------------- win screen
func _show_win(stars_earned: int, moves_used: int, coins_earned: int) -> void:
	var s := _size_of()
	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(overlay)

	var dim := ColorRect.new()
	dim.color = Color(0.08, 0.04, 0.13, 0.0)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(dim)
	var tw := create_tween()
	tw.tween_property(dim, "color:a", 0.66, 0.22)

	var card := _panel(Color("2b1d3a"), 40, 0.35)
	card.size = Vector2(s.x * 0.86, s.y * 0.50)
	card.position = Vector2(s.x * 0.07, s.y * 0.25)
	overlay.add_child(card)
	card.pivot_offset = card.size * 0.5
	card.scale = Vector2(0.72, 0.72)
	var pop := create_tween()
	pop.tween_property(card, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	var head := _label("LEVEL CLEARED!", int(s.x * 0.058), GOLD)
	head.position = card.position + Vector2(0, s.y * 0.026)
	head.size = Vector2(card.size.x, 58)
	overlay.add_child(head)

	# stars pop in one by one
	var star_row := Control.new()
	star_row.position = card.position + Vector2(0, s.y * 0.082)
	star_row.size = Vector2(card.size.x, s.x * 0.14)
	overlay.add_child(star_row)
	for i in range(3):
		var filled := i < stars_earned
		var st := _label("★" if filled else "☆", int(s.x * 0.105), GOLD if filled else Color(1, 1, 1, 0.25))
		st.position = Vector2(card.size.x * 0.5 - s.x * 0.16 + float(i) * s.x * 0.16, 0)
		st.size = Vector2(s.x * 0.16, s.x * 0.14)
		st.pivot_offset = st.size * 0.5
		st.scale = Vector2(0.2, 0.2)
		star_row.add_child(st)
		var stw := create_tween()
		stw.tween_interval(0.18 + float(i) * 0.16)
		stw.tween_callback(func() -> void:
			if filled:
				Sfx.play("star", 0.03))
		stw.tween_property(st, "scale", Vector2(1.25, 1.25), 0.16).set_trans(Tween.TRANS_BACK)
		stw.tween_property(st, "scale", Vector2.ONE, 0.14)

	var info := _label("%d moves  •  par %d  •  %s" % [moves_used, par,
		"perfect pour!" if stars_earned == 3 else "nice and cosy"], int(s.x * 0.038), Color(1, 1, 1, 0.85))
	info.position = card.position + Vector2(0, s.y * 0.185)
	info.size = Vector2(card.size.x, 36)
	overlay.add_child(info)

	var coins_lbl := _label("◈ +0", int(s.x * 0.048), GOLD)
	coins_lbl.position = card.position + Vector2(0, s.y * 0.222)
	coins_lbl.size = Vector2(card.size.x, 44)
	overlay.add_child(coins_lbl)
	# count-up reward
	var cw := create_tween()
	cw.tween_interval(0.55)
	for k in range(1, 6):
		var val := int(round(float(coins_earned) * float(k) / 5.0))
		cw.tween_callback(func() -> void: coins_lbl.text = "◈ +%d" % val)
		cw.tween_interval(0.05)
	cw.tween_callback(func() -> void:
		coins_lbl.text = "◈ +%d   (total %d)" % [coins_earned, Progress.coins]
		Sfx.play("coin", 0.03)
		_update_hud(true))

	var next_num := mini(level_num + 1, levels.size())
	var next := _button("NEXT LEVEL  ›" if next_num > level_num else "ALL LEVELS DONE  ★", int(s.x * 0.050), Color("ff5c9e"))
	next.size = Vector2(card.size.x * 0.82, s.x * 0.15)
	next.position = card.position + Vector2(card.size.x * 0.09, s.y * 0.285)
	next.pressed.connect(func() -> void:
		Sfx.play("select")
		if next_num > level_num:
			start_level(next_num)
		else:
			show_menu())
	overlay.add_child(next)

	var menu_btn := _button("MENU", int(s.x * 0.042), Color("3f2b63"))
	menu_btn.size = Vector2(card.size.x * 0.82, s.x * 0.12)
	menu_btn.position = card.position + Vector2(card.size.x * 0.09, s.y * 0.355)
	menu_btn.pressed.connect(func() -> void:
		Sfx.play("click")
		show_menu())
	overlay.add_child(menu_btn)

	var conf := CPUParticles2D.new()
	conf.position = Vector2(s.x * 0.5, -30)
	conf.amount = 80
	conf.lifetime = 2.8
	conf.one_shot = false
	conf.explosiveness = 0.3
	conf.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	conf.emission_rect_extents = Vector2(s.x * 0.5, 10)
	conf.direction = Vector2(0, 1)
	conf.spread = 30.0
	conf.initial_velocity_min = 80.0
	conf.initial_velocity_max = 240.0
	conf.gravity = Vector2(0, 210)
	conf.scale_amount_min = 3.5
	conf.scale_amount_max = 10.0
	conf.color = GOLD
	conf.angular_velocity_min = -200.0
	conf.angular_velocity_max = 200.0
	overlay.add_child(conf)
	conf.emitting = true

# ---------------------------------------------------------------- misc
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		match screen:
			"game":
				show_levels(chapter)
			"levels":
				show_chapters()
			"chapters", "settings":
				show_menu()
