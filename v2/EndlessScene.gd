extends Node2D

const Palette = preload("res://v2/ThemePalette.gd")
const Backdrop = preload("res://v2/ParallaxBackdrop.gd")
const Hero2D = preload("res://v2/Hero2D.gd")
const Enemy2D = preload("res://v2/Enemy2D.gd")
const DoveCompanion = preload("res://v2/DoveCompanion.gd")

signal run_ended(stats: Dictionary)
signal hud_updated(data: Dictionary)

const GROUND_Y := 520.0

var audio_ref
var font: Font
var haptic_enabled := true

var backdrop_layer := CanvasLayer.new()
var backdrop: Backdrop
var cam := Camera2D.new()
var hero: Hero2D
var dove: DoveCompanion
var theme_data: Dictionary = Palette.THEMES["nile"]

var elapsed := 0.0
var distance_m := 0
var coins_collected := 0
var kills := 0
var finished := false
var shake_strength := 0.0
var hit_stop_timer := 0.0
var next_chunk_x := 1100.0
var chunk_idx := 0

var ground_segments := []
var platforms := []
var coins := []
var powerups := []
var relic_data := {}
var enemies := []
var arrows := []
var particles := []
var popups := []

func build(p_audio, p_font: Font, p_upgrades := {}, p_skin := "classic", p_haptic := true):
	audio_ref = p_audio
	font = p_font
	haptic_enabled = p_haptic

	backdrop_layer.layer = -5
	add_child(backdrop_layer)
	backdrop = Backdrop.new()
	backdrop.setup("nile", "sunny")
	backdrop_layer.add_child(backdrop)

	# Initial safe runway
	_add_ground(-300.0, 1100.0)

	hero = Hero2D.new()
	hero.stage_ref = self
	hero.apply_upgrades(
		int(p_upgrades.get("hp", 0)),
		int(p_upgrades.get("dmg", 0)),
		int(p_upgrades.get("dash", 0))
	)
	add_child(hero)
	hero.apply_skin(p_skin)
	hero.reset_at(Vector2(180.0, GROUND_Y))
	hero.attacked.connect(_on_hero_attacked)
	hero.died.connect(_on_hero_died)

	dove = DoveCompanion.new()
	add_child(dove)
	dove.setup(hero, self, 150.0 + float(int(p_upgrades.get("dove", 0))) * 48.0)

	# Pre-generate first 3 chunks
	for i in 3:
		_spawn_chunk()

	cam.enabled = true
	cam.limit_left = 0
	cam.limit_top = -320
	cam.limit_bottom = 648
	cam.position = Vector2(576.0, 324.0)
	add_child(cam)

func _add_ground(x0: float, x1: float):
	var w := x1 - x0
	if w <= 10.0:
		return
	var h := 240.0
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.position = Vector2(x0 + w * 0.5, GROUND_Y + h * 0.5)
	add_child(body)
	var col := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(w, h)
	col.shape = rect
	body.add_child(col)
	ground_segments.append({"rect": Rect2(x0, GROUND_Y, w, h), "body": body})

func _spawn_chunk():
	chunk_idx += 1
	var gap_w := randf_range(160.0, minf(310.0, 190.0 + chunk_idx * 8.0))
	var seg_start := next_chunk_x + gap_w
	var seg_len := randf_range(620.0, 960.0)
	_add_ground(seg_start, seg_start + seg_len)

	# Coins arc over the gap
	for i in 3:
		var cx := next_chunk_x + gap_w * (0.25 + i * 0.25)
		var cy := GROUND_Y - 120.0 - (40.0 if i == 1 else 0.0)
		coins.append({"pos": Vector2(cx, cy), "taken": false, "phase": randf() * TAU})

	# Optional elevated ledge
	if randf() < 0.65:
		var lx := seg_start + seg_len * 0.45
		var ly := GROUND_Y - randf_range(115.0, 175.0)
		var lw := 210.0
		var body := StaticBody2D.new()
		body.collision_layer = 1
		body.position = Vector2(lx, ly)
		add_child(body)
		var col := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(lw, 26.0)
		col.shape = rect
		col.one_way_collision = true
		body.add_child(col)
		platforms.append({"kind": "ledge", "pos": Vector2(lx, ly), "size": Vector2(lw, 26.0), "body": body})
		coins.append({"pos": Vector2(lx - 40, ly - 52), "taken": false, "phase": randf() * TAU})
		coins.append({"pos": Vector2(lx + 40, ly - 52), "taken": false, "phase": randf() * TAU})

	# Enemy on segment
	var e_kinds := ["bandit", "archer", "shield", "kite"]
	var ek: String = e_kinds[randi() % e_kinds.size()]
	var foe := Enemy2D.new()
	add_child(foe)
	foe.setup(ek, Vector2(seg_start + seg_len * 0.65, GROUND_Y), 150.0, -1, self)
	enemies.append(foe)

	# Occasional power-up
	if chunk_idx % 3 == 0:
		var pts := ["jebena", "shield", "magnet"]
		powerups.append({"kind": pts[chunk_idx % 3], "pos": Vector2(seg_start + seg_len * 0.3, GROUND_Y - 110.0), "taken": false, "phase": float(chunk_idx)})

	next_chunk_x = seg_start + seg_len

func vibrate(ms: int):
	if haptic_enabled:
		Input.vibrate_handheld(ms)

func add_shake(amount: float):
	shake_strength = maxf(shake_strength, amount)

func hit_stop(duration: float):
	hit_stop_timer = maxf(hit_stop_timer, duration)

func play_sfx(key: String):
	if audio_ref:
		audio_ref.play_effect(key)

func spawn_dust(pos: Vector2, count := 5):
	for i in count:
		particles.append({"pos": pos, "vel": Vector2(randf_range(-80, 80), randf_range(-100, -25)), "r": randf_range(4, 8), "col": Color(Palette.CREAM, 0.7), "life": 0.36, "max_life": 0.36})

func spawn_burst(pos: Vector2, col: Color, count := 10):
	for i in count:
		var ang := randf() * TAU
		var spd := randf_range(80, 260)
		particles.append({"pos": pos, "vel": Vector2(cos(ang), sin(ang)) * spd, "r": randf_range(3.5, 7), "col": col, "life": 0.4, "max_life": 0.4})

func spawn_popup(pos: Vector2, text: String, col: Color):
	popups.append({"pos": pos, "text": text, "col": col, "life": 0.9, "max_life": 0.9})

func spawn_arrow(pos: Vector2, vel: Vector2):
	arrows.append({"pos": pos, "vel": vel, "life": 3.0})

func collect_coin(c: Dictionary):
	if c.taken:
		return
	c.taken = true
	coins_collected += 1
	spawn_burst(c.pos, Palette.GOLD, 6)
	play_sfx("coin")

func _on_hero_attacked(hitbox: Rect2, heavy: bool, dir: int, bonus_dmg: int):
	for foe in enemies.duplicate():
		if is_instance_valid(foe) and not foe.dead and hitbox.intersects(foe.get_hurt_rect()):
			foe.receive_hit(dir, heavy, false, bonus_dmg)
			vibrate(35 if heavy else 18)
	for i in range(arrows.size() - 1, -1, -1):
		if hitbox.has_point(arrows[i].pos):
			play_sfx("clang")
			vibrate(20)
			spawn_burst(arrows[i].pos, Palette.GOLD, 8)
			arrows.remove_at(i)

func on_enemy_killed(foe):
	kills += 1
	coins_collected += 2
	if audio_ref:
		audio_ref.kill(foe.kind)
	vibrate(40)
	spawn_burst(foe.global_position + Vector2(0, -50), Palette.GOLD, 16)

func _on_hero_died():
	if finished:
		return
	finished = true
	vibrate(80)
	await get_tree().create_timer(0.6).timeout
	run_ended.emit({"distance": distance_m, "coins": coins_collected, "kills": kills})

func _physics_process(dt: float):
	if hit_stop_timer > 0.0:
		hit_stop_timer -= dt
		return
	elapsed += dt

	# Gentle endless forward momentum + player can still control freely!
	if not hero.dead and hero.position.x + 1500.0 > next_chunk_x:
		_spawn_chunk()

	# Cycle Sudan world themes every 250m!
	var world_cycle := int(distance_m / 250) % 4
	var theme_names := ["nile", "meroe", "savanna", "omdurman"]
	var weathers := ["sunny", "sunset", "windy", "lantern_night"]
	var want_theme: String = theme_names[world_cycle]
	if backdrop.theme_key != want_theme:
		backdrop.setup(want_theme, weathers[world_cycle])
		theme_data = Palette.THEMES[want_theme]

	distance_m = maxi(distance_m, int((hero.position.x - 180.0) / 32.0))

	var hero_center := hero.global_position + Vector2(0, -44.0)
	for c in coins:
		if not c.taken:
			if hero.magnet_timer > 0.0 and c.pos.distance_to(hero_center) < 280.0:
				c.pos = c.pos.move_toward(hero_center, 540.0 * dt)
			if c.pos.distance_to(hero_center) < 46.0:
				collect_coin(c)

	for pu in powerups:
		if not pu.taken and pu.pos.distance_to(hero_center) < 52.0:
			pu.taken = true
			hero.activate_powerup(pu.kind)
			play_sfx("powerup")
			vibrate(25)
			spawn_burst(pu.pos, Palette.GOLD, 16)

	for i in range(arrows.size() - 1, -1, -1):
		var a: Dictionary = arrows[i]
		a.pos += a.vel * dt
		a.life -= dt
		if a.pos.distance_to(hero_center) < 32.0:
			hero.take_damage(signf(a.vel.x), 1)
			arrows.remove_at(i)
		elif a.life <= 0.0:
			arrows.remove_at(i)

	if not hero.dead and hero.position.y > GROUND_Y + 260.0:
		hero.hp = 0
		hero.dead = true
		_on_hero_died()

	for i in range(particles.size() - 1, -1, -1):
		var pt: Dictionary = particles[i]
		pt.pos += pt.vel * dt
		pt.vel.y += 420.0 * dt
		pt.life -= dt
		if pt.life <= 0.0:
			particles.remove_at(i)
	for i in range(popups.size() - 1, -1, -1):
		var pop: Dictionary = popups[i]
		pop.pos.y -= 48.0 * dt
		pop.life -= dt
		if pop.life <= 0.0:
			popups.remove_at(i)

	var vw := get_viewport_rect().size.x
	cam.position.x = lerpf(cam.position.x, maxf(vw * 0.5, hero.position.x + 140.0), minf(1.0, dt * 6.5))
	cam.position.y = lerpf(cam.position.y, clampf(hero.position.y - 110.0, 120.0, 324.0), minf(1.0, dt * 5.0))
	shake_strength = maxf(0.0, shake_strength - dt * 36.0)
	cam.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake_strength
	backdrop.update_scroll(cam.position.x - vw * 0.5, dt)

	hud_updated.emit({
		"hp": hero.hp,
		"max_hp": hero.max_hp,
		"coins": coins_collected,
		"distance": distance_m,
		"time": elapsed,
		"jebena": hero.jebena_timer > 0.0,
		"shield": hero.shield_active,
		"magnet": hero.magnet_timer > 0.0,
		"dash_ready": hero.dash_cd <= 0.0
	})
	queue_redraw()

func _draw():
	var vw := get_viewport_rect().size.x
	var view_left := cam.position.x - vw * 0.65
	var view_right := cam.position.x + vw * 0.65

	for g in ground_segments:
		var seg: Rect2 = g.rect
		if seg.position.x + seg.size.x < view_left or seg.position.x > view_right:
			continue
		draw_rect(seg, theme_data.ground_dark)
		draw_rect(Rect2(seg.position.x + 2, seg.position.y + 18, seg.size.x - 4, seg.size.y - 18), theme_data.ground_fill)
		draw_rect(Rect2(seg.position.x, seg.position.y + 16, seg.size.x, 18), theme_data.trim)
		draw_rect(Rect2(seg.position.x - 2, seg.position.y, seg.size.x + 4, 16), theme_data.ground_top)
		draw_rect(Rect2(seg.position.x - 2, seg.position.y, seg.size.x + 4, 5), theme_data.ground_top_hi)

	for p in platforms:
		var r := Rect2(p.pos - p.size * 0.5, p.size)
		if r.position.x + r.size.x < view_left or r.position.x > view_right:
			continue
		draw_rect(Rect2(r.position + Vector2(0, 8), r.size), Color(0, 0, 0, 0.25))
		draw_rect(r, theme_data.ground_fill)
		draw_rect(Rect2(r.position, Vector2(r.size.x, 7)), theme_data.ground_top_hi)
		draw_rect(r, Palette.INK, false, 2.0)

	for c in coins:
		if c.taken or c.pos.x < view_left or c.pos.x > view_right:
			continue
		var cp: Vector2 = c.pos + Vector2(0, sin(elapsed * 4.2 + c.phase) * 5.0)
		draw_circle(cp, 17.0, Color(Palette.GOLD, 0.18))
		draw_circle(cp, 12.0, Palette.GOLD_DEEP)
		draw_circle(cp, 9.0, Palette.GOLD)

	for pu in powerups:
		if pu.taken or pu.pos.x < view_left or pu.pos.x > view_right:
			continue
		var pp: Vector2 = pu.pos + Vector2(0, sin(elapsed * 3.8 + pu.phase) * 8.0)
		var pcol := Color("d96b27") if pu.kind == "jebena" else (Palette.EMERALD if pu.kind == "shield" else Palette.GOLD)
		draw_circle(pp, 24.0, Color(pcol, 0.24))
		draw_circle(pp, 16.0, pcol)

	for a in arrows:
		draw_line(a.pos - a.vel.normalized() * 30.0, a.pos, Palette.GOLD, 3.0)

	for pt in particles:
		var alpha := clampf(pt.life / pt.max_life, 0.0, 1.0)
		var col: Color = pt.col
		col.a *= alpha
		draw_circle(pt.pos, pt.r * alpha, col)

	if font:
		for pop in popups:
			var a := clampf(pop.life / pop.max_life, 0.0, 1.0)
			var col: Color = pop.col
			col.a = a
			draw_string(font, pop.pos, pop.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, col)
