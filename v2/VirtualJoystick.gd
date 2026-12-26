extends Control

const Palette = preload("res://v2/ThemePalette.gd")

var axis_x := 0.0
var axis_y := 0.0
var active_touch := -1
var base_center := Vector2(128.0, 524.0)
var knob_offset := Vector2.ZERO
const OUTER_RADIUS := 74.0
const KNOB_RADIUS := 32.0
const ZONE_RECT := Rect2(0, 320, 420, 328)

func _ready():
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	reset()

func reset():
	active_touch = -1
	axis_x = 0.0
	axis_y = 0.0
	knob_offset = Vector2.ZERO
	var vh := get_viewport_rect().size.y if get_viewport() else 648.0
	base_center = Vector2(126.0, vh - 122.0)
	queue_redraw()

func _input(event):
	if not visible:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			if active_touch == -1 and ZONE_RECT.has_point(event.position):
				active_touch = event.index
				base_center = Vector2(
					clampf(event.position.x, 86.0, 260.0),
					clampf(event.position.y, 430.0, 560.0)
				)
				_update_knob(event.position)
		else:
			if event.index == active_touch:
				reset()
	elif event is InputEventScreenDrag:
		if event.index == active_touch:
			_update_knob(event.position)
	elif event is InputEventMouseButton and event.device != -1 and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if active_touch == -1 and ZONE_RECT.has_point(event.position):
				active_touch = -99
				base_center = Vector2(
					clampf(event.position.x, 86.0, 260.0),
					clampf(event.position.y, 430.0, 560.0)
				)
				_update_knob(event.position)
		else:
			if active_touch == -99:
				reset()
	elif event is InputEventMouseMotion and active_touch == -99:
		_update_knob(event.position)

func _update_knob(pos: Vector2):
	var delta := pos - base_center
	if delta.length() > OUTER_RADIUS:
		delta = delta.normalized() * OUTER_RADIUS
	knob_offset = delta
	var norm := delta / OUTER_RADIUS
	axis_x = norm.x if absf(norm.x) > 0.14 else 0.0
	axis_y = norm.y if absf(norm.y) > 0.25 else 0.0
	queue_redraw()

func _draw():
	var alpha := 0.85 if active_touch != -1 else 0.52
	# Outer translucent ring
	draw_circle(base_center, OUTER_RADIUS, Color(Palette.INK, 0.38 * alpha))
	draw_arc(base_center, OUTER_RADIUS, 0, TAU, 40, Color(Palette.GOLD, 0.72 * alpha), 3.0, true)
	# Subtle directional chevrons inside ring
	for dir in [-1.0, 1.0]:
		var c := base_center + Vector2(dir * 46.0, 0.0)
		draw_polyline(PackedVector2Array([
			c + Vector2(-dir * 8, -9),
			c + Vector2(dir * 6, 0),
			c + Vector2(-dir * 8, 9)
		]), Color(Palette.CREAM, 0.45 * alpha), 3.0, true)
	# Thumb knob
	var kp := base_center + knob_offset
	draw_circle(kp + Vector2(0, 3), KNOB_RADIUS, Color(0, 0, 0, 0.25 * alpha))
	draw_circle(kp, KNOB_RADIUS, Color(Palette.GOLD, 0.88 * alpha))
	draw_circle(kp, KNOB_RADIUS - 5.0, Color(Palette.CREAM, 0.65 * alpha))
