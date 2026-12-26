extends Node2D

const Palette = preload("res://v2/ThemePalette.gd")

var theme_key := "nile"
var weather := "sunny"
var bg_tex: Texture2D
var cam_x := 0.0
var stage_progress := 0.0
var elapsed := 0.0
var lightning := 0.0
var next_flash := 3.5

func setup(p_theme: String, p_weather: String):
	theme_key = p_theme if Palette.THEMES.has(p_theme) else "nile"
	weather = p_weather
	bg_tex = load(Palette.THEMES[theme_key].bg)
	queue_redraw()

func update_scroll(p_cam_x: float, dt: float, p_progress := 0.0):
	cam_x = p_cam_x
	stage_progress = clampf(p_progress, 0.0, 1.0)
	elapsed += dt
	if weather == "storm":
		next_flash -= dt
		if next_flash <= 0.0:
			lightning = 1.0
			next_flash = randf_range(3.2, 6.8)
		lightning = maxf(0.0, lightning - dt * 3.8)
	else:
		lightning = 0.0
	queue_redraw()

func _draw():
	var vs := get_viewport_rect().size
	var vw := maxf(1152.0, vs.x)
	var vh := maxf(648.0, vs.y)
	# Aspect-correct tile width: preserves natural wide panoramic ratio (e.g. 2560x720 Omdurman panoramas!)
	var tex_ratio := (float(bg_tex.get_width()) / float(maxi(1, bg_tex.get_height()))) if bg_tex else (16.0 / 9.0)
	var tile_w := maxf(vw, vh * tex_ratio)

	if bg_tex:
		var scroll_speed := 0.24 if tex_ratio > 2.5 else 0.14
		var base_tile := int(floor((cam_x * scroll_speed) / tile_w))
		for k in range(-1, 3):
			var tile_idx := base_tile + k
			var draw_x := tile_idx * tile_w - cam_x * scroll_speed
			if draw_x > vw + 12.0 or draw_x + tile_w < -12.0:
				continue
			var mirrored := (tile_idx % 2) != 0
			if mirrored:
				draw_set_transform(Vector2(draw_x + tile_w, 0.0), 0.0, Vector2(-1.0, 1.0))
				draw_texture_rect(bg_tex, Rect2(0, 0, tile_w, vh), false)
				draw_set_transform(Vector2.ZERO)
			else:
				draw_texture_rect(bg_tex, Rect2(draw_x, 0, tile_w, vh), false)

	var t: Dictionary = Palette.THEMES[theme_key]
	var tint: Color = t.tint
	if tint.a > 0.001:
		draw_rect(Rect2(0, 0, vw, vh), tint)

	# Dynamic Day-to-Sunset progression as hero advances through daytime stages!
	if weather in ["sunny", "windy"] and stage_progress > 0.2:
		var sunset_t := smoothstep(0.2, 1.0, stage_progress)
		draw_rect(Rect2(0, 0, vw, vh), Color(0.95, 0.42, 0.14, sunset_t * 0.24))

	match weather:
		"sunny":
			for i in 18:
				var px := fposmod(i * 93.0 - cam_x * 0.25 + elapsed * 14.0, vw + 40.0) - 20.0
				var py := 120.0 + fposmod(i * 67.0, vh * 0.58) + sin(elapsed * 1.4 + i) * 14.0
				draw_circle(Vector2(px, py), 2.2, Color(1.0, 0.95, 0.72, 0.35 + 0.2 * sin(elapsed * 2.5 + i)))
			for i in 4:
				var bx := fposmod(elapsed * (32.0 + i * 7.0) + i * 320.0 - cam_x * 0.18, vw + 140.0) - 70.0
				var by := 85.0 + i * 28.0 + sin(elapsed * 2.1 + i) * 12.0
				var wing := sin(elapsed * 7.5 + i * 1.7) * 6.0
				draw_polyline(PackedVector2Array([Vector2(bx - 10, by - wing), Vector2(bx, by + 2), Vector2(bx + 10, by - wing)]), Color(0.18, 0.22, 0.28, 0.55), 2.0, true)
		"sunset", "dusk":
			for i in 26:
				var px := fposmod(i * 81.0 - cam_x * 0.3 - elapsed * 28.0, vw + 40.0) - 20.0
				var py := 100.0 + fposmod(i * 73.0, vh * 0.65) + sin(elapsed * 1.8 + i) * 12.0
				draw_circle(Vector2(px, py), 2.4, Color(1.0, 0.78, 0.35, 0.42))
		"windy":
			for i in 12:
				var wx := fposmod(i * 140.0 + elapsed * 210.0 - cam_x * 0.35, vw + 260.0) - 130.0
				var wy := 90.0 + fposmod(i * 97.0, vh * 0.6) + sin(elapsed * 3.0 + i) * 18.0
				draw_line(Vector2(wx, wy), Vector2(wx + 72.0, wy - 4.0), Color(1.0, 0.98, 0.88, 0.28), 2.0, true)
			for i in 16:
				var lx := fposmod(i * 97.0 + elapsed * 135.0 - cam_x * 0.3, vw + 40.0) - 20.0
				var ly := fposmod(i * 53.0 + elapsed * 34.0, vh * 0.75)
				draw_circle(Vector2(lx, ly), 3.0, Color("c49633", 0.55))
		"storm":
			if lightning > 0.02:
				draw_rect(Rect2(0, 0, vw, vh), Color(0.78, 0.90, 1.0, lightning * 0.42))
			for i in 100:
				var rx := fposmod(i * 71.0 - elapsed * 240.0 - cam_x * 0.4, vw + 40.0) - 20.0
				var ry := fposmod(i * 137.0 + elapsed * 640.0, vh + 40.0) - 20.0
				draw_line(Vector2(rx, ry), Vector2(rx - 9.0, ry + 26.0), Color(0.80, 0.92, 1.0, 0.38), 1.6)
		"night", "lantern_night":
			for i in 32:
				var sx := fposmod(i * 61.0 - cam_x * 0.05, vw)
				var sy := 24.0 + fposmod(i * 43.0, vh * 0.35)
				var a := 0.35 + 0.45 * absf(sin(elapsed * 2.2 + i * 1.3))
				draw_circle(Vector2(sx, sy), 1.8, Color(1.0, 0.97, 0.85, a))
			var fireflies := 36 if weather == "lantern_night" else 22
			for i in fireflies:
				var fx := fposmod(i * 89.0 - cam_x * 0.28 + sin(elapsed * 0.8 + i) * 28.0, vw + 40.0) - 20.0
				var fy := 150.0 + fposmod(i * 77.0, vh * 0.56) + cos(elapsed * 1.4 + i) * 18.0
				var glow := 0.45 + 0.45 * sin(elapsed * 3.4 + i)
				draw_circle(Vector2(fx, fy), 6.0, Color(1.0, 0.78, 0.25, glow * 0.22))
				draw_circle(Vector2(fx, fy), 2.3, Color(1.0, 0.92, 0.55, glow))

	draw_rect(Rect2(0, vh - 160.0, vw, 160.0), Color(0.05, 0.07, 0.12, 0.18))
