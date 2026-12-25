class_name SlimeVial
extends Control
## One glass jar of slime. Fully code-drawn (no sprite needed) so it stays
## crisp on every phone density and can be squashed / jiggled at runtime.

signal tapped(vial_index: int)

const INSET := 8.0
const LIP := 16.0
const BOTTOM := 12.0

var index := 0
var cap := 4
var cells: Array = []              # color indices, bottom -> top
var palette: Array[Color] = []
var selected := false
var wobble := 0.0                  # 0..1 jiggle amount for the slime surface
var _glow := 0.0

func setup(i: int, capacity: int, colors: Array[Color]) -> void:
	index = i
	cap = capacity
	palette = colors
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	resized.connect(queue_redraw)

func set_cells(new_cells: Array) -> void:
	cells = new_cells.duplicate()
	queue_redraw()

func set_selected(v: bool) -> void:
	selected = v
	var tw := create_tween()
	tw.tween_property(self, "_glow", 1.0 if v else 0.0, 0.15)
	queue_redraw()

func squash(strength: float = 0.18) -> void:
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2(1.0 + strength * 0.5, 1.0 - strength), 0.07)
	tw.tween_property(self, "scale", Vector2(1.0 - strength * 0.25, 1.0 + strength * 0.35), 0.11)
	tw.tween_property(self, "scale", Vector2.ONE, 0.12)
	var tw2 := create_tween()
	tw2.tween_property(self, "wobble", 1.0, 0.02)
	tw2.tween_property(self, "wobble", 0.0, 0.45)

func _process(_delta: float) -> void:
	if wobble > 0.01:
		queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			tapped.emit(index)
			accept_event()

func _draw() -> void:
	var w := size.x
	var h := size.y
	if w <= 1.0 or h <= 1.0:
		return
	# soft drop shadow under the jar
	_rrect(Rect2(w * 0.10, h - 4.0, w * 0.80, 16.0), 8.0, Color(0.04, 0.02, 0.08, 0.22))

	var inner := Rect2(INSET, LIP, w - INSET * 2.0, h - LIP - BOTTOM)
	var cell_h := inner.size.y / float(cap)
	var radius := minf(cell_h * 0.48, 16.0)

	# ---- creamy slime column (bottom -> top)
	for i in range(cells.size()):
		var c: Color = palette[int(cells[i]) % palette.size()]
		var y := inner.position.y + inner.size.y - cell_h * float(i + 1)
		var is_top := i == cells.size() - 1
		var rect := Rect2(inner.position.x, y + 0.5, inner.size.x, cell_h - 1.5)
		if is_top:
			var t := float(Time.get_ticks_msec()) * 0.006 + float(index) * 1.7
			var bulge := sin(t) * wobble * cell_h * 0.16
			rect.position.y -= 3.0 + bulge
			rect.size.y += 3.0 + bulge
		# body
		_rrect(rect, radius, c)
		# glossy upper band (jelly volume)
		_rrect(Rect2(rect.position.x + 1.5, rect.position.y + 1.0, rect.size.x - 3.0, rect.size.y * 0.62),
			radius * 0.9, c.lightened(0.30))
		# bright specular dab
		_rrect(Rect2(rect.position.x + rect.size.x * 0.16, rect.position.y + rect.size.y * 0.13,
			rect.size.x * 0.30, maxf(4.0, rect.size.y * 0.16)), radius * 0.6, Color(1, 1, 1, 0.62))
		# deep shadow line at the bottom of every blob
		_rrect(Rect2(rect.position.x + 1.5, rect.position.y + rect.size.y - 4.0,
			rect.size.x - 3.0, 3.5), 2.0, c.darkened(0.42))
		if is_top:
			# rounded jelly dome on the surface
			var cx := rect.position.x + rect.size.x * 0.5
			var cy := rect.position.y + rect.size.y * 0.30
			draw_set_transform(Vector2(cx, cy), 0.0, Vector2(1.0, 0.42))
			draw_circle(Vector2.ZERO, rect.size.x * 0.5, c.lightened(0.10))
			draw_circle(Vector2(-rect.size.x * 0.10, -rect.size.x * 0.06), rect.size.x * 0.30, Color(1, 1, 1, 0.30))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# ---- the glass jar itself
	var glass_border := Color(1, 1, 1, 0.38 + 0.5 * _glow)
	var glass_fill := Color(0.92, 0.88, 1.0, 0.05 + 0.07 * _glow)
	_rrect(Rect2(0, 0, w, h), minf(w * 0.34, 26.0), glass_fill, 3.0, glass_border)
	# left + right glass reflections
	_rrect(Rect2(w * 0.11, h * 0.09, w * 0.10, h * 0.74), w * 0.05, Color(1, 1, 1, 0.26))
	_rrect(Rect2(w * 0.78, h * 0.13, w * 0.06, h * 0.50), w * 0.03, Color(1, 1, 1, 0.14))
	# inner rim shadow near the top
	_rrect(Rect2(INSET * 0.6, LIP - 5.0, w - INSET * 1.2, 5.0), 2.5, Color(0, 0, 0, 0.16))
	# rim
	_rrect(Rect2(-1.5, -3.0, w + 3.0, 8.0), 4.0, Color(1, 1, 1, 0.34 + 0.40 * _glow))

	# selection glow ring
	if _glow > 0.01:
		_rrect(Rect2(-8, -8, w + 16, h + 16), minf(w * 0.38, 30.0),
			Color(0, 0, 0, 0), 3.0, Color(1.0, 0.93, 0.55, 0.9 * _glow))

func _rrect(rect: Rect2, radius: float, color: Color, border_w: float = 0.0, border_color: Color = Color(0, 0, 0, 0)) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(int(maxf(1.0, radius)))
	sb.corner_detail = 6
	sb.anti_aliasing = true
	sb.anti_aliasing_size = 1.0
	if border_w > 0.0:
		sb.set_border_width_all(int(border_w))
		sb.border_color = border_color
	draw_style_box(sb, rect)
