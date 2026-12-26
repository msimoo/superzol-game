extends CanvasLayer

const Palette = preload("res://v2/ThemePalette.gd")
const BG_NILE = preload("res://art/v2/bg_nile.jpg")
const BG_MEROE = preload("res://art/v2/bg_meroe.jpg")
const BG_OMDURMAN = preload("res://art/v2/bg_omdurman.jpg")
const HERO_TEX = preload("res://art/v2/hero_v3.png")
const DOVE_TEX = preload("res://art/v2/dove_v3.png")

signal finished()

const DURATION := 15.0

var elapsed := 0.0
var font: Font
var canvas: Node2D
var skip_btn: Button
var done := false

func setup(p_font: Font):
	font = p_font
	layer = 20

	canvas = Node2D.new()
	canvas.draw.connect(_on_draw)
	add_child(canvas)

	skip_btn = Button.new()
	skip_btn.text = "تخطي ⏭"
	skip_btn.size = Vector2(144, 46)
	skip_btn.focus_mode = Control.FOCUS_NONE
	skip_btn.add_theme_font_override("font", font)
	skip_btn.add_theme_font_size_override("font_size", 19)
	skip_btn.add_theme_stylebox_override("normal", Palette.make_panel_style(Color(Palette.INK, 0.72), 18, Palette.GOLD, 2, 4))
	skip_btn.add_theme_stylebox_override("hover", Palette.make_panel_style(Color("1f3b52", 0.9), 18, Palette.GOLD, 2, 4))
	skip_btn.add_theme_color_override("font_color", Palette.GOLD)
	skip_btn.pressed.connect(_finish)
	add_child(skip_btn)
	_place_skip()

func _place_skip():
	if is_instance_valid(skip_btn) and get_viewport():
		var vw := get_viewport().get_visible_rect().size.x
		skip_btn.position = Vector2(vw - 170.0, 22.0)

func _finish():
	if done:
		return
	done = true
	finished.emit()
	queue_free()

func _process(dt: float):
	if done:
		return
	elapsed += dt
	_place_skip()
	canvas.queue_redraw()
	if elapsed >= DURATION:
		_finish()

func _unhandled_input(e):
	if e is InputEventKey and e.pressed and e.keycode in [KEY_ESCAPE, KEY_SPACE, KEY_ENTER]:
		_finish()
		get_viewport().set_input_as_handled()

func _draw_pan_bg(tex: Texture2D, zoom: float, pan_x: float, pan_y: float, alpha := 1.0):
	var vs := canvas.get_viewport_rect().size
	var vw := vs.x
	var vh := vs.y
	var base_w := maxf(vw, vh * (16.0 / 9.0))
	var base_h := maxf(vh, base_w * (9.0 / 16.0))
	var w := base_w * zoom
	var h := base_h * zoom
	var x := (vw - w) * 0.5 + pan_x
	var y := (vh - h) * 0.5 + pan_y
	canvas.draw_texture_rect(tex, Rect2(x, y, w, h), false, Color(1, 1, 1, alpha))

func _draw_centered_text(text: String, y: float, size: int, col: Color):
	var vw := canvas.get_viewport_rect().size.x
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	canvas.draw_string(font, Vector2(vw * 0.5 - w * 0.5 + 2.0, y + 2.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0, 0, 0, col.a * 0.75))
	canvas.draw_string(font, Vector2(vw * 0.5 - w * 0.5, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

func _on_draw():
	var vs := canvas.get_viewport_rect().size
	var vw := vs.x
	var vh := vs.y
	canvas.draw_rect(Rect2(0, 0, vw, vh), Color.BLACK)

	var caption := ""
	var cap_alpha := 0.0

	if elapsed < 4.2:
		var t := elapsed / 4.2
		_draw_pan_bg(BG_MEROE, 1.05 + t * 0.14, -t * 50.0, 0.0, clampf(elapsed * 1.4, 0.0, 1.0))
		caption = "من قلب الحضارة... وأهرامات مروي الذهبية"
		cap_alpha = sin(clampf(t, 0.0, 1.0) * PI)
	elif elapsed < 8.2:
		var t := (elapsed - 4.2) / 4.0
		_draw_pan_bg(BG_OMDURMAN, 1.16 - t * 0.12, (t - 0.5) * 60.0, 0.0, 1.0)
		for i in 26:
			var px := fposmod(i * 77.0 + elapsed * 25.0, vw)
			var py := 120.0 + fposmod(i * 61.0, vh * 0.58) + sin(elapsed * 2.5 + i) * 14.0
			canvas.draw_circle(Vector2(px, py), 3.0, Color(Palette.GOLD, 0.55))
		caption = "وحتى ليالي أم درمان المضيئة بالفوانيس..."
		cap_alpha = sin(clampf(t, 0.0, 1.0) * PI)
	elif elapsed < 12.2:
		var t := (elapsed - 8.2) / 4.0
		_draw_pan_bg(BG_NILE, 1.08, -t * 70.0, 0.0, 1.0)
		var hx := lerpf(-120.0, vw * 0.55, smoothstep(0.0, 0.85, t))
		var base_y := vh * 0.70
		var hy := base_y - absf(sin(elapsed * 9.5)) * 22.0
		if t > 0.72:
			var jt := (t - 0.72) / 0.28
			hy = base_y - sin(jt * PI) * 145.0
		var sh_scale := clampf(1.0 - (base_y - hy) / 240.0, 0.3, 1.0)
		canvas.draw_set_transform(Vector2(hx, base_y + 42.0), 0.0, Vector2(sh_scale, 0.25 * sh_scale))
		canvas.draw_circle(Vector2.ZERO, 46.0, Color(0, 0, 0, 0.35 * sh_scale))
		canvas.draw_set_transform(Vector2.ZERO)

		var frame := 5 if t > 0.72 else (1 + int(elapsed * 11.0) % 4)
		var uv := Rect2(Vector2(frame % 4, int(frame / 4)) * Vector2(256, 256), Vector2(256, 256))
		canvas.draw_texture_rect_region(HERO_TEX, Rect2(hx - 108, hy - 140, 216, 216), uv)

		var dx := hx + 96.0 + sin(elapsed * 4.0) * 14.0
		var dy := hy - 110.0 + cos(elapsed * 5.0) * 16.0
		var df := int(elapsed * 10.0) % 2
		canvas.draw_texture_rect_region(DOVE_TEX, Rect2(dx - 44, dy - 44, 88, 88), Rect2(df * 256, 0, 256, 256))

		caption = "ينطلق بطل السودان ورفيقته في مغامرة لا تُنسى!"
		cap_alpha = sin(clampf(t, 0.0, 1.0) * PI)
	else:
		var t := (elapsed - 12.2) / 2.8
		_draw_pan_bg(BG_NILE, 1.12 - t * 0.06, 0.0, 0.0, 1.0)
		canvas.draw_rect(Rect2(0, 0, vw, vh), Color(Palette.INK, 0.55))
		var flash := maxf(0.0, 1.0 - t * 3.2)
		if flash > 0.01:
			canvas.draw_rect(Rect2(0, 0, vw, vh), Color(Palette.GOLD, flash * 0.65))

		var pop := smoothstep(0.0, 0.45, t)
		var uv := Rect2(256, 256, 256, 256)
		canvas.draw_texture_rect_region(HERO_TEX, Rect2(vw * 0.14, vh * 0.30 + (1.0 - pop) * 50.0, 290, 290), uv, Color(1, 1, 1, pop))
		canvas.draw_texture_rect_region(DOVE_TEX, Rect2(vw * 0.14 + 260, vh * 0.27 + sin(elapsed * 5.0) * 10.0, 108, 108), Rect2((int(elapsed * 8.0) % 2) * 256, 0, 256, 256), Color(1, 1, 1, pop))

		_draw_centered_text("SUPER ZOL", vh * 0.45, 74, Color(Palette.GOLD, pop))
		_draw_centered_text("سوبر زول", vh * 0.58, 56, Color(Palette.CREAM, pop))
		_draw_centered_text("مغامرة النيل ومروي وأم درمان", vh * 0.67, 24, Color(Palette.GOLD, pop * 0.9))

	var bar_h := 56.0
	canvas.draw_rect(Rect2(0, 0, vw, bar_h), Color(0.03, 0.05, 0.09, 0.94))
	canvas.draw_rect(Rect2(0, vh - bar_h, vw, bar_h), Color(0.03, 0.05, 0.09, 0.94))

	if caption != "" and cap_alpha > 0.02:
		_draw_centered_text(caption, vh - 20.0, 22, Color(Palette.CREAM, cap_alpha))

	canvas.draw_rect(Rect2(0, vh - 4.0, vw * clampf(elapsed / DURATION, 0.0, 1.0), 4.0), Palette.GOLD)
