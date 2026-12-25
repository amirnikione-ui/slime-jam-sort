extends Control
## Slime Jam Sort — main game controller.
## Everything (menu, board, HUD, overlays) is built from code so the project can
## be edited 100% from the CLI / CI and still look hand-polished.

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
const INK := Color("2b1d3a")
const CREAM := Color("fff7fb")
const GOLD := Color("ffd76e")

# ---------------------------------------------------------------- state
var levels: Array = []
var cap := 4
var bg: TextureRect
var root_ui: Control
var hud: Control
var board: Control
var vial_layer: Control
var overlay: Control

var vials: Array = []
var vial_nodes: Array = []
var vial_base: Array = []
var selected := -1
var moves := 0
var history: Array = []
var level_num := 1
var par := 20
var hints_left := 3
var undos_left := 5
var busy := false
var won := false
var screen := "menu"
var lbl_level: Label
var lbl_moves: Label
var lbl_stars: Label
var btn_undo: Button
var btn_hint: Button
var toast: Label
var _toast_tw: Tween

# ---------------------------------------------------------------- boot
func _ready() -> void:
	randomize()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_load_levels()
	Sfx.set_muted(not Progress.sound_on)
	show_menu()

func _load_levels() -> void:
	var txt := FileAccess.get_file_as_string(LEVELS_PATH)
	var data: Variant = JSON.parse_string(txt)
	if data is Dictionary:
		cap = int((data as Dictionary).get("cap", 4))
		levels = (data as Dictionary).get("levels", [])
	if levels.is_empty():
		push_error("levels.json missing or invalid")
		levels = [{"id": 1, "par": 4, "vials": [[0, 1], [1, 0], [], []]}]

func _kill_tweens() -> void:
	if not is_inside_tree():
		return
	for tw in get_tree().get_processed_tweens():
		if tw is Tween and (tw as Tween).is_valid():
			(tw as Tween).kill()

func _clear_ui() -> void:
	_kill_tweens()
	for child in get_children():
		child.queue_free()
	vial_nodes.clear()
	vial_base.clear()
	overlay = null
	hud = null
	board = null

func _make_bg() -> void:
	bg = TextureRect.new()
	bg.texture = load("res://assets/background.png")
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var tint := ColorRect.new()
	tint.color = Color(0.10, 0.06, 0.15, 0.18)
	tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tint)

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
	b.add_theme_stylebox_override("disabled", _sb(Color(0.55, 0.5, 0.6, 0.75), 26, 0, Color(0, 0, 0, 0), Color(0, 0, 0, 0.1), 2))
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
	var margin := s.x * 0.07

	var title := _label("SLIME", int(s.x * 0.155), Color("fff7fb"))
	title.position = Vector2(0, s.y * 0.10)
	title.size = Vector2(s.x, s.x * 0.19)
	title.pivot_offset = title.size * 0.5
	title.add_theme_color_override("font_outline_color", Color("8a4dff"))
	title.add_theme_constant_override("outline_size", int(s.x * 0.022))
	add_child(title)

	var title2 := _label("JAM SORT", int(s.x * 0.115), GOLD)
	title2.position = Vector2(0, s.y * 0.10 + s.x * 0.17)
	title2.size = Vector2(s.x, s.x * 0.15)
	title2.add_theme_color_override("font_outline_color", Color("ff5c9e"))
	title2.add_theme_constant_override("outline_size", int(s.x * 0.018))
	add_child(title2)

	var sub := _label("cosy slime pouring • asmr squish", int(s.x * 0.040), Color(1, 1, 1, 0.85))
	sub.position = Vector2(0, s.y * 0.10 + s.x * 0.30)
	sub.size = Vector2(s.x, 40)
	add_child(sub)

	# mascot glow (soft coloured halo so the pale slime reads clearly)
	var halo := TextureRect.new()
	halo.texture = _radial_glow()
	halo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	halo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	halo.size = Vector2(s.x * 0.78, s.x * 0.78)
	halo.position = Vector2((s.x - s.x * 0.78) * 0.5, s.y * 0.31 - s.x * 0.13)
	halo.modulate = Color(1.0, 0.55, 0.80, 0.55)
	halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(halo)

	# mascot
	var mascot := TextureRect.new()
	mascot.modulate = Color(1.0, 0.92, 0.98, 1.0)
	mascot.texture = load("res://assets/slime_blob.png")
	mascot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mascot.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mascot.size = Vector2(s.x * 0.46, s.x * 0.38)
	mascot.position = Vector2((s.x - s.x * 0.46) * 0.5, s.y * 0.31)
	mascot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mascot.pivot_offset = mascot.size * 0.5
	add_child(mascot)
	var bob := create_tween().set_loops()
	bob.tween_property(mascot, "position:y", mascot.position.y - 16.0, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	bob.tween_property(mascot, "position:y", mascot.position.y, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var breathe := create_tween().set_loops()
	breathe.tween_property(mascot, "scale", Vector2(1.04, 0.96), 1.1).set_trans(Tween.TRANS_SINE)
	breathe.tween_property(mascot, "scale", Vector2.ONE, 1.1).set_trans(Tween.TRANS_SINE)

	# continue button
	var lvl := clampi(Progress.unlocked_level, 1, levels.size())
	var play := _button("PLAY  •  LEVEL %d" % lvl, int(s.x * 0.062), Color("ff5c9e"))
	play.size = Vector2(s.x - margin * 2.0, s.x * 0.165)
	play.position = Vector2(margin, s.y * 0.63)
	play.pressed.connect(func() -> void:
		Sfx.play("select")
		start_level(lvl))
	add_child(play)
	_pulse(play)

	var levels_btn := _button("LEVEL SELECT", int(s.x * 0.050), Color("6a4bd6"))
	levels_btn.size = Vector2((s.x - margin * 2.0) * 0.62, s.x * 0.13)
	levels_btn.position = Vector2(margin, s.y * 0.63 + s.x * 0.19)
	levels_btn.pressed.connect(func() -> void:
		Sfx.play("click")
		show_levels())
	add_child(levels_btn)

	var sound_btn := _button("SOUND %s" % ("ON" if Progress.sound_on else "OFF"), int(s.x * 0.042), Color("3f2b63"))
	sound_btn.size = Vector2((s.x - margin * 2.0) * 0.34, s.x * 0.13)
	sound_btn.position = Vector2(margin + (s.x - margin * 2.0) * 0.66, s.y * 0.63 + s.x * 0.19)
	sound_btn.pressed.connect(func() -> void:
		Progress.sound_on = not Progress.sound_on
		Progress.save_game()
		Sfx.set_muted(not Progress.sound_on)
		sound_btn.text = "SOUND %s" % ("ON" if Progress.sound_on else "OFF")
		Sfx.play("click"))
	add_child(sound_btn)

	var stars_label := _label("★  %d     •     LEVELS DONE  %d/%d" % [Progress.star_total(), max(0, Progress.unlocked_level - 1), levels.size()],
		int(s.x * 0.038), Color(1, 1, 1, 0.8))
	stars_label.position = Vector2(0, s.y * 0.63 + s.x * 0.36)
	stars_label.size = Vector2(s.x, 40)
	add_child(stars_label)

	var foot := _label("v1.0  •  built with Godot 4 + GitHub Actions", int(s.x * 0.030), Color(1, 1, 1, 0.45))
	foot.position = Vector2(0, s.y - 52)
	foot.size = Vector2(s.x, 30)
	add_child(foot)

func _pulse(node: Control) -> void:
	var tw := create_tween().set_loops()
	tw.tween_property(node, "scale", Vector2(1.03, 1.03), 0.7).set_trans(Tween.TRANS_SINE)
	tw.tween_property(node, "scale", Vector2.ONE, 0.7).set_trans(Tween.TRANS_SINE)
	node.pivot_offset = node.size * 0.5

# ---------------------------------------------------------------- LEVEL SELECT
func show_levels() -> void:
	screen = "levels"
	_clear_ui()
	_make_bg()
	var s := _size_of()
	var back := _button("‹", int(s.x * 0.07), Color("3f2b63"))
	back.size = Vector2(s.x * 0.13, s.x * 0.13)
	back.position = Vector2(s.x * 0.05, s.y * 0.035)
	back.pressed.connect(func() -> void:
		Sfx.play("click")
		show_menu())
	add_child(back)

	var head := _label("CHOOSE A JAR SET", int(s.x * 0.058), CREAM)
	head.position = Vector2(0, s.y * 0.05)
	head.size = Vector2(s.x, 60)
	add_child(head)

	var cols := 5
	var pad := s.x * 0.045
	var gap := s.x * 0.024
	var rows := int(ceil(float(levels.size()) / float(cols)))
	var grid_top := s.y * 0.145
	var grid_bottom := s.y * 0.955
	var cell_w := (s.x - pad * 2.0 - gap * float(cols - 1)) / float(cols)
	var cell_h := (grid_bottom - grid_top - gap * float(rows - 1)) / float(rows)
	var cell: float = minf(cell_w, cell_h)
	var grid_w := float(cols) * cell + float(cols - 1) * gap
	var x0 := (s.x - grid_w) * 0.5
	for i in range(levels.size()):
		var n := i + 1
		var col := i % cols
		var row := i / cols
		var unlocked := n <= Progress.unlocked_level
		var col_btn := Color("ff5c9e") if unlocked else Color("4a3b63")
		var b := _button(str(n), int(cell * 0.40), col_btn)
		b.size = Vector2(cell, cell)
		b.position = Vector2(x0 + float(col) * (cell + gap), grid_top + float(row) * (cell + gap))
		b.disabled = not unlocked
		var lvl_n := n
		b.pressed.connect(func() -> void:
			Sfx.play("select")
			start_level(lvl_n))
		add_child(b)
		if Progress.stars.has(n):
			var st := _label("★%d" % int(Progress.stars[n]), int(cell * 0.22), GOLD)
			st.position = b.position + Vector2(0, cell * 0.66)
			st.size = Vector2(cell, cell * 0.3)
			add_child(st)

# ---------------------------------------------------------------- GAME
func start_level(n: int) -> void:
	screen = "game"
	level_num = clampi(n, 1, levels.size())
	won = false
	busy = false
	selected = -1
	moves = 0
	history.clear()
	hints_left = 3
	undos_left = 5
	_clear_ui()
	_make_bg()

	var s := _size_of()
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
	back.size = Vector2(s.x * 0.12, s.x * 0.12)
	back.position = Vector2(s.x * 0.045, s.y * 0.030)
	back.pressed.connect(func() -> void:
		Sfx.play("click")
		show_menu())
	hud.add_child(back)

	var pill := _panel(Color(0.24, 0.15, 0.38, 0.72), 26, 0.25)
	pill.size = Vector2(s.x * 0.52, s.x * 0.155)
	pill.position = Vector2((s.x - s.x * 0.52) * 0.5, s.y * 0.028)
	hud.add_child(pill)

	lbl_level = _label("JAR SET %d" % level_num, int(s.x * 0.042), GOLD)
	lbl_level.position = pill.position + Vector2(0, s.x * 0.012)
	lbl_level.size = Vector2(pill.size.x, 40)
	hud.add_child(lbl_level)

	lbl_moves = _label("MOVES 0  •  PAR %d" % par, int(s.x * 0.032), Color(1, 1, 1, 0.85))
	lbl_moves.position = pill.position + Vector2(0, s.x * 0.070)
	lbl_moves.size = Vector2(pill.size.x, 34)
	hud.add_child(lbl_moves)

	lbl_stars = _label("★ %d" % Progress.star_total(), int(s.x * 0.038), GOLD)
	lbl_stars.position = Vector2(s.x * 0.78, s.y * 0.038)
	lbl_stars.size = Vector2(s.x * 0.17, 40)
	hud.add_child(lbl_stars)

	# ---------- board
	board = Control.new()
	board.set_anchors_preset(Control.PRESET_FULL_RECT)
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(board)

	var board_panel := _panel(Color(0.20, 0.12, 0.30, 0.30), 34, 0.16)
	board_panel.position = Vector2(s.x * 0.045, s.y * 0.165)
	board_panel.size = Vector2(s.x * 0.91, s.y * 0.68)
	board_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.add_child(board_panel)

	vial_layer = Control.new()
	vial_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	vial_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.add_child(vial_layer)

	_build_vials()

	# ---------- action bar
	var bar := Control.new()
	bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bar)
	var bw := (s.x - s.x * 0.09 - s.x * 0.05 * 2.0) / 3.0
	var by := s.y * 0.885
	btn_undo = _button("UNDO 5", int(s.x * 0.040), Color("6a4bd6"))
	btn_undo.size = Vector2(bw, s.x * 0.135)
	btn_undo.position = Vector2(s.x * 0.045, by)
	btn_undo.pressed.connect(_on_undo)
	bar.add_child(btn_undo)

	btn_hint = _button("HINT 3", int(s.x * 0.040), Color("22a2a2"))
	btn_hint.size = Vector2(bw, s.x * 0.135)
	btn_hint.position = Vector2(s.x * 0.045 + bw + s.x * 0.05, by)
	btn_hint.pressed.connect(_on_hint)
	bar.add_child(btn_hint)

	var reset := _button("RESET", int(s.x * 0.040), Color("3f2b63"))
	reset.size = Vector2(bw, s.x * 0.135)
	reset.position = Vector2(s.x * 0.045 + (bw + s.x * 0.05) * 2.0, by)
	reset.pressed.connect(func() -> void:
		Sfx.play("click")
		start_level(level_num))
	bar.add_child(reset)

	toast = _label("", int(s.x * 0.040), CREAM)
	toast.position = Vector2(0, s.y * 0.815)
	toast.size = Vector2(s.x, 40)
	toast.modulate.a = 0.0
	bar.add_child(toast)

func _build_vials() -> void:
	var s := _size_of()
	var n := vials.size()
	var rows := 1 if n <= 5 else 2
	var cols := int(ceil(float(n) / float(rows)))
	var avail_w := s.x - s.x * 0.10
	var gap_x := s.x * 0.030
	var vial_w: float = minf(112.0, (avail_w - gap_x * float(cols - 1)) / float(cols))
	var top_area := s.y * 0.19
	var bottom_area := s.y * 0.855
	var row_h := (bottom_area - top_area) / float(rows)
	var vial_h: float = minf(300.0, row_h * 0.86)
	for i in range(n):
		var node: SlimeVial = VialScript.new()
		node.setup(i, cap, PALETTE)
		node.size = Vector2(vial_w, vial_h)
		var row := i / cols
		var col := i % cols
		var count_in_row := mini(cols, n - row * cols)
		var row_width := float(count_in_row) * vial_w + float(count_in_row - 1) * gap_x
		var x := (s.x - row_width) * 0.5 + float(col) * (vial_w + gap_x)
		var y := top_area + float(row) * row_h + (row_h - vial_h) * 0.5
		node.position = Vector2(x, y)
		node.pivot_offset = Vector2(vial_w * 0.5, vial_h)
		node.set_cells(vials[i])
		node.tapped.connect(_on_vial_tapped)
		vial_layer.add_child(node)
		vial_nodes.append(node)
		vial_base.append(node.position)

# ---------------------------------------------------------------- pouring
func _top_run(arr: Array) -> int:
	if arr.is_empty():
		return 0
	var c = arr[arr.size() - 1]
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
		# never dump a finished jar into an empty jar (wasted move)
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
	history.append({
		"vials": _clone_board(),
		"moves": moves,
	})
	moves += 1
	_update_hud()
	Sfx.play("pour", 0.1)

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
	tw.tween_callback(func() -> void: _transfer(s, t, amount, dst_node))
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

func _transfer(s: int, t: int, amount: int, dst_node: SlimeVial) -> void:
	var color_idx: int = int((vials[s] as Array)[(vials[s] as Array).size() - 1])
	for _i in range(amount):
		(vials[t] as Array).append((vials[s] as Array).pop_back())
	(dst_node as SlimeVial).set_cells(vials[t])
	(vial_nodes[s] as SlimeVial).set_cells(vials[s])
	dst_node.squash(0.14)
	_burst(dst_node.position + Vector2(dst_node.size.x * 0.5, dst_node.size.y * 0.55),
		PALETTE[color_idx % PALETTE.size()], 10, 150.0)
	var dst: Array = vials[t]
	if dst.size() == cap and _top_run(dst) == cap:
		Sfx.play("fill", 0.04)
		_celebrate(dst_node, PALETTE[int(dst[0]) % PALETTE.size()])
		# little floating "+1" feeling via toast
		_show_toast("Jar complete!  ★")

func _check_state() -> void:
	if _is_solved():
		won = true
		var earned := 1
		if moves <= int(ceil(float(par) * 1.15)):
			earned = 3
		elif moves <= int(ceil(float(par) * 1.6)):
			earned = 2
		Progress.complete_level(level_num, earned, moves)
		lbl_stars.text = "★ %d" % Progress.star_total()
		Sfx.play("win", 0.02)
		_show_win(earned, moves)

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
func _burst(pos: Vector2, color: Color, amount: int, speed: float) -> void:
	var p := CPUParticles2D.new()
	p.position = pos
	p.amount = amount
	p.lifetime = 0.65
	p.one_shot = true
	p.explosiveness = 0.9
	p.direction = Vector2(0, -1)
	p.spread = 55.0
	p.initial_velocity_min = speed * 0.35
	p.initial_velocity_max = speed
	p.gravity = Vector2(0, 520)
	p.scale_amount_min = 3.0
	p.scale_amount_max = 7.0
	p.color = color
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.6).timeout.connect(func() -> void:
		if is_instance_valid(p):
			p.queue_free())

func _celebrate(node: SlimeVial, color: Color) -> void:
	var tw := create_tween()
	node.pivot_offset = node.size * 0.5
	tw.tween_property(node, "scale", Vector2(1.12, 0.9), 0.10)
	tw.tween_property(node, "scale", Vector2(0.94, 1.1), 0.12)
	tw.tween_property(node, "scale", Vector2.ONE, 0.18)
	_burst(node.position + node.size * Vector2(0.5, 0.4), color, 26, 260.0)
	_burst(node.position + node.size * Vector2(0.5, 0.4), Color(1, 1, 1, 0.9), 10, 200.0)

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

# ---------------------------------------------------------------- hud actions
func _update_hud() -> void:
	if lbl_moves:
		lbl_moves.text = "MOVES %d  •  PAR %d" % [moves, par]
	if btn_undo:
		btn_undo.text = "UNDO %d" % undos_left
		btn_undo.disabled = history.is_empty() or undos_left <= 0 or won
	if btn_hint:
		btn_hint.text = "HINT %d" % hints_left
		btn_hint.disabled = hints_left <= 0 or won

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
	_update_hud()
	_show_toast("Turned back time  ↩")

func _on_hint() -> void:
	if busy or won or hints_left <= 0:
		return
	var mv := _find_hint()
	if mv.size() != 2:
		_show_toast("No move left — try resetting")
		return
	hints_left -= 1
	_update_hud()
	Sfx.play("select")
	var a: SlimeVial = vial_nodes[int(mv[0])]
	var b: SlimeVial = vial_nodes[int(mv[1])]
	for node in [a, b]:
		var tw := create_tween()
		tw.tween_property(node, "_glow", 1.0, 0.18)
		tw.tween_property(node, "_glow", 0.0, 0.18)
		tw.tween_property(node, "_glow", 1.0, 0.18)
		tw.tween_property(node, "_glow", 0.0, 0.18)
		var lift := create_tween()
		lift.tween_property(node, "position:y", node.position.y - 12.0, 0.22).set_trans(Tween.TRANS_SINE)
		lift.tween_property(node, "position:y", node.position.y, 0.22).set_trans(Tween.TRANS_SINE)
	_show_toast("Try pouring these two jars")

func _find_hint() -> Array:
	# best move heuristics: complete a jar > merge onto same colour > free a jar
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
				# moving a whole single-colour jar off its place is good when it unblocks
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
func _show_win(stars_earned: int, moves_used: int) -> void:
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
	tw.tween_property(dim, "color:a", 0.62, 0.25)

	var card := _panel(Color("2b1d3a"), 40, 0.35)
	card.size = Vector2(s.x * 0.84, s.y * 0.46)
	card.position = Vector2(s.x * 0.08, s.y * 0.27)
	overlay.add_child(card)
	card.pivot_offset = card.size * 0.5
	card.scale = Vector2(0.7, 0.7)
	var pop := create_tween()
	pop.tween_property(card, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	var head := _label("JAR SET CLEARED!", int(s.x * 0.062), GOLD)
	head.position = card.position + Vector2(0, s.y * 0.030)
	head.size = Vector2(card.size.x, 60)
	overlay.add_child(head)

	var star_txt := ""
	for i in range(3):
		star_txt += "★ " if i < stars_earned else "☆ "
	var st := _label(star_txt, int(s.x * 0.10), GOLD)
	st.position = card.position + Vector2(0, s.y * 0.085)
	st.size = Vector2(card.size.x, 90)
	overlay.add_child(st)

	var info := _label("%d moves  •  par %d  •  %s" % [moves_used, par,
		"perfect pour!" if stars_earned == 3 else "nice and cosy"], int(s.x * 0.040), Color(1, 1, 1, 0.85))
	info.position = card.position + Vector2(0, s.y * 0.185)
	info.size = Vector2(card.size.x, 40)
	overlay.add_child(info)

	var next_num := mini(level_num + 1, levels.size())
	var next := _button("NEXT JAR SET  ›" if next_num > level_num else "ALL SETS DONE  ★", int(s.x * 0.052), Color("ff5c9e"))
	next.size = Vector2(card.size.x * 0.82, s.x * 0.155)
	next.position = card.position + Vector2(card.size.x * 0.09, s.y * 0.245)
	next.pressed.connect(func() -> void:
		Sfx.play("select")
		if next_num > level_num:
			start_level(next_num)
		else:
			show_menu())
	overlay.add_child(next)

	var menu_btn := _button("MENU", int(s.x * 0.044), Color("3f2b63"))
	menu_btn.size = Vector2(card.size.x * 0.82, s.x * 0.125)
	menu_btn.position = card.position + Vector2(card.size.x * 0.09, s.y * 0.315)
	menu_btn.pressed.connect(func() -> void:
		Sfx.play("click")
		show_menu())
	overlay.add_child(menu_btn)

	# confetti
	var conf := CPUParticles2D.new()
	conf.position = Vector2(s.x * 0.5, -30)
	conf.amount = 90
	conf.lifetime = 2.6
	conf.one_shot = false
	conf.explosiveness = 0.35
	conf.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	conf.emission_rect_extents = Vector2(s.x * 0.5, 10)
	conf.direction = Vector2(0, 1)
	conf.spread = 30.0
	conf.initial_velocity_min = 90.0
	conf.initial_velocity_max = 260.0
	conf.gravity = Vector2(0, 220)
	conf.scale_amount_min = 4.0
	conf.scale_amount_max = 11.0
	conf.color = GOLD
	conf.angular_velocity_min = -220.0
	conf.angular_velocity_max = 220.0
	overlay.add_child(conf)
	conf.emitting = true

# ---------------------------------------------------------------- misc
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if screen == "game":
			show_menu()
		elif screen == "levels":
			show_menu()
