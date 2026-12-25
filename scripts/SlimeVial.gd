class_name SlimeVial
extends Control
## One glass jar of slime. 100% code-drawn with cached StyleBoxes so it stays
## crisp on every phone density, animates the fill, jiggles like jelly and
## never allocates per frame.

signal tapped(vial_index: int)

const INSET := 8.0
const LIP := 18.0
const BOTTOM := 14.0

# StyleBox cache: key -> StyleBoxFlat (shared, never mutated after creation)
static var _sb_cache: Dictionary = {}

var index := 0
var cap := 4
var cells: Array = []
var palette: Array[Color] = []
var selected := false
var hinting := false
var wobble := 0.0
var top_fill := 1.0
var _glow := 0.0
var _shimmer := 0.0

func setup(i: int, capacity: int, colors: Array[Color]) -> void:
	index = i
	cap = capacity
	palette = colors
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	resized.connect(queue_redraw)

func refresh_palette(colors: Array[Color]) -> void:
	palette = colors
	queue_redraw()

func set_cells(new_cells: Array, animate_fill: bool = false) -> void:
	var grew := new_cells.size() > cells.size()
	cells = new_cells.duplicate()
	if animate_fill and grew:
		top_fill = 0.25
		var tw := create_tween()
		tw.tween_property(self, "top_fill", 1.0, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		top_fill = 1.0
	queue_redraw()

func set_selected(v: bool) -> void:
	selected = v
	var tw := create_tween()
	tw.tween_property(self, "_glow", 1.0 if v else 0.0, 0.14)
	queue_redraw()

func flash() -> void:
	var tw := create_tween()
	tw.tween_property(self, "_glow", 1.0, 0.16)
	tw.tween_property(self, "_glow", 0.15, 0.16)
	tw.tween_property(self, "_glow", 0.9, 0.16)
	tw.tween_property(self, "_glow", 0.0, 0.22)

func squash(strength: float = 0.18) -> void:
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2(1.0 + strength * 0.55, 1.0 - strength), 0.06)
	tw.tween_property(self, "scale", Vector2(1.0 - strength * 0.3, 1.0 + strength * 0.4), 0.10)
	tw.tween_property(self, "scale", Vector2.ONE, 0.13)
	var tw2 := create_tween()
	tw2.tween_property(self, "wobble", 1.0, 0.02)
	tw2.tween_property(self, "wobble", 0.0, 0.5)

func shine() -> void:
	_shimmer = 1.0
	var tw := create_tween()
	tw.tween_property(self, "_shimmer", 0.0, 0.45)

func _process(_delta: float) -> void:
	if wobble > 0.01 or _shimmer > 0.01:
		queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			tapped.emit(index)
			accept_event()

# ------------------------------------------------------------------ drawing
func _draw() -> void:
	var w := size.x
	var h := size.y
	if w <= 1.0 or h <= 1.0:
		return

	# contact shadow (two soft layers)
	_rrect(Rect2(w * 0.06, h - 2.0, w * 0.88, 16.0), 8.0, Color(0.03, 0.01, 0.06, 0.18))
	_rrect(Rect2(w * 0.16, h - 1.0, w * 0.68, 9.0), 4.5, Color(0.03, 0.01, 0.06, 0.16))

	var inner := Rect2(INSET, LIP, w - INSET * 2.0, h - LIP - BOTTOM)
	var cell_h := inner.size.y / float(cap)
	var radius := minf(cell_h * 0.46, 15.0)
	var count := cells.size()

	for i in range(count):
		var c: Color = palette[int(cells[i]) % palette.size()]
		var is_top := i == count - 1
		var seg_h := cell_h
		if is_top:
			seg_h = cell_h * clampf(top_fill, 0.2, 1.0)
		var y := inner.position.y + inner.size.y - cell_h * float(i + 1) + (cell_h - seg_h)
		var rect := Rect2(inner.position.x, y + 0.6, inner.size.x, seg_h - 1.6)
		if is_top:
			var t := float(Time.get_ticks_msec()) * 0.006 + float(index) * 1.7
			var bulge := (sin(t) * 0.7 + sin(t * 1.7) * 0.3) * wobble * cell_h * 0.18
			rect.position.y -= 2.5 + bulge
			rect.size.y += 2.5 + bulge
		# jelly body: base + lighter crown + deep base + side shading
		_rrect(rect, radius, c)
		_rrect(Rect2(rect.position.x + 1.0, rect.position.y + 1.0, rect.size.x - 2.0, rect.size.y * 0.55),
			radius * 0.92, c.lightened(0.26))
		_rrect(Rect2(rect.position.x + 1.5, rect.position.y + rect.size.y - 5.0,
			rect.size.x - 3.0, 4.0), 2.0, c.darkened(0.34))
		_rrect(Rect2(rect.position.x + rect.size.x - 6.0, rect.position.y + 3.0,
			3.5, rect.size.y - 6.0), 1.8, c.darkened(0.18))
		# specular dab
		_rrect(Rect2(rect.position.x + rect.size.x * 0.17, rect.position.y + rect.size.y * 0.15,
			rect.size.x * 0.26, maxf(4.0, rect.size.y * 0.15)), radius * 0.55, Color(1, 1, 1, 0.68))
		_rrect(Rect2(rect.position.x + rect.size.x * 0.52, rect.position.y + rect.size.y * 0.12,
			rect.size.x * 0.10, maxf(3.0, rect.size.y * 0.09)), radius * 0.4, Color(1, 1, 1, 0.35))
		# separation line between colours
		if i < count - 1:
			_rrect(Rect2(rect.position.x + 2.0, rect.position.y - 1.0,
				rect.size.x - 4.0, 2.0), 1.0, Color(0, 0, 0, 0.14))
		if is_top:
			# rounded jelly dome + breathing highlight
			var cx := rect.position.x + rect.size.x * 0.5
			var cy := rect.position.y + rect.size.y * 0.32
			draw_set_transform(Vector2(cx, cy), 0.0, Vector2(1.0, 0.44))
			draw_circle(Vector2.ZERO, rect.size.x * 0.5, c.lightened(0.12))
			draw_circle(Vector2(-rect.size.x * 0.12, -rect.size.x * 0.05), rect.size.x * 0.26, Color(1, 1, 1, 0.28))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# ---------------- glass
	var glass_border := Color(1, 1, 1, 0.40 + 0.45 * _glow)
	var glass_fill := Color(0.93, 0.90, 1.0, 0.055 + 0.07 * _glow)
	_rrect(Rect2(0, 0, w, h), minf(w * 0.34, 26.0), glass_fill, 3.0, glass_border)
	# left reflection: three soft strips = fake gradient
	_rrect(Rect2(w * 0.10, h * 0.08, w * 0.11, h * 0.76), w * 0.055, Color(1, 1, 1, 0.20))
	_rrect(Rect2(w * 0.12, h * 0.10, w * 0.05, h * 0.70), w * 0.025, Color(1, 1, 1, 0.26))
	_rrect(Rect2(w * 0.79, h * 0.12, w * 0.055, h * 0.54), w * 0.028, Color(1, 1, 1, 0.13))
	# inner top shadow + rim
	_rrect(Rect2(INSET * 0.5, LIP - 7.0, w - INSET, 7.0), 3.5, Color(0, 0, 0, 0.14))
	_rrect(Rect2(-1.5, -3.0, w + 3.0, 9.0), 4.5, Color(1, 1, 1, 0.32 + 0.38 * _glow))
	_rrect(Rect2(w * 0.12, -1.2, w * 0.76, 2.0), 1.0, Color(1, 1, 1, 0.45))

	if _shimmer > 0.01:
		var sh := _shimmer
		_rrect(Rect2(w * 0.08, h * 0.05, w * 0.84, h * 0.9), minf(w * 0.32, 24.0),
			Color(0, 0, 0, 0), 2.0, Color(1, 1, 1, 0.55 * sh))

	# selection / hint ring
	if _glow > 0.01:
		var ring := Color(1.0, 0.93, 0.55, 0.92 * _glow)
		_rrect(Rect2(-9, -9, w + 18, h + 18), minf(w * 0.38, 30.0), Color(0, 0, 0, 0), 3.0, ring)
		_rrect(Rect2(-15, -15, w + 30, h + 30), minf(w * 0.44, 34.0),
			Color(1.0, 0.9, 0.5, 0.10 * _glow))

func _rrect(rect: Rect2, radius: float, color: Color, border_w: float = 0.0,
		border_color: Color = Color(0, 0, 0, 0)) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	draw_style_box(_style(radius, color, border_w, border_color), rect)

static func _style(radius: float, color: Color, border_w: float, border_color: Color) -> StyleBoxFlat:
	var r := int(maxf(1.0, round(radius)))
	var key := "%d|%s|%d|%s" % [r, color.to_html(true), int(border_w), border_color.to_html(true)]
	var cached: Variant = _sb_cache.get(key, null)
	if cached != null:
		return cached as StyleBoxFlat
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(r)
	sb.corner_detail = 8
	sb.anti_aliasing = true
	sb.anti_aliasing_size = 1.0
	if border_w > 0.0:
		sb.set_border_width_all(int(border_w))
		sb.border_color = border_color
	_sb_cache[key] = sb
	return sb
