extends Node2D

const Palette = preload("res://v2/ThemePalette.gd")
const Backdrop = preload("res://v2/ParallaxBackdrop.gd")
const Hero2D = preload("res://v2/Hero2D.gd")
const Enemy2D = preload("res://v2/Enemy2D.gd")
const DoveCompanion = preload("res://v2/DoveCompanion.gd")

signal stage_finished(won: bool, stats: Dictionary)
signal hud_updated(data: Dictionary)

const TILE := 64.0
const GROUND_Y := 520.0

var spec: Dictionary
var theme_data: Dictionary
var audio_ref
var font: Font
var haptic_enabled := true

var backdrop_layer := CanvasLayer.new()
var backdrop: Backdrop
var cam := Camera2D.new()
var hero: Hero2D
var dove: DoveCompanion

var end_x := 6400.0
var spawn_pos := Vector2(180.0, GROUND_Y)
var active_checkpoint := Vector2(180.0, GROUND_Y)
var elapsed := 0.0
var shake_strength := 0.0
var hit_stop_timer := 0.0

var coins_collected := 0
var total_coins := 0
var bonus_gold := 0
var super_meter := 0.0
var relic_collected := false
var kills := 0
var combo_count := 0
var max_combo := 0
var combo_timer := 0.0
var finished := false
var boss_locked := false
var boss_node: Enemy2D = null
var boss_title := ""
var arena_left := 0.0
var arena_right := 99999.0

const SUDAN_HYPE = ["يا سلام عليك يا زول!", "أبشر بالخير!", "ما بتتفوت!", "بطل والله!", "سوبر زول يا ملك!"]

var ground_segments := []
var platforms := []
var ropes := []
var boulders := []
var crates := []
var checkpoints := []
var coins := []
var loot_coins := []
var chests := []
var super_waves := []
var powerups := []
var relic_data := {}
var enemies := []
var arrows := []
var particles := []
var popups := []
var decor_props := []

func build(p_spec: Dictionary, p_audio, p_font: Font, p_checkpoint := Vector2.ZERO, p_upgrades := {}, p_skin := "classic", p_haptic := true):
	spec = p_spec
	audio_ref = p_audio
	font = p_font
	haptic_enabled = p_haptic
	theme_data = Palette.THEMES.get(spec.get("theme", "nile"), Palette.THEMES["nile"])
	end_x = float(spec.end) * TILE
	arena_right = end_x + 220.0

	backdrop_layer.layer = -5
	add_child(backdrop_layer)
	backdrop = Backdrop.new()
	backdrop.setup(spec.get("theme", "nile"), spec.get("weather", "sunny"))
	backdrop_layer.add_child(backdrop)

	var cur := -4.0
	for gap in spec.get("gaps", []):
		var gx0 := float(gap[0])
		var gx1 := float(gap[1])
		_add_ground_segment(cur * TILE, gx0 * TILE)
		cur = gx1
	_add_ground_segment(cur * TILE, (float(spec.end) + 8.0) * TILE)

	for p in spec.get("platforms", []):
		_add_platform_obj(p)

	for cx in spec.get("checkpoints", []):
		checkpoints.append({"pos": Vector2(float(cx) * TILE, GROUND_Y), "lit": false})

	for c in spec.get("coins", []):
		coins.append({"pos": Vector2(float(c[0]) * TILE, GROUND_Y - float(c[1]) * TILE), "taken": false, "phase": randf() * TAU})
	total_coins = coins.size()

	# Place 4 Sudanese Power-ups including Camel Rush Mount!
	var p_types := ["jebena", "shield", "magnet", "camel"]
	for i in 4:
		var px := clampf(end_x * (0.18 + i * 0.21), 580.0, end_x - 560.0)
		powerups.append({"kind": p_types[(i + int(spec.id)) % 4], "pos": Vector2(px, GROUND_Y - 128.0), "taken": false, "phase": i * 2.0})

	# Place 2 Hidden Sudanese Treasure Chests on elevated ledges!
	var chest_count := 0
	for pl in platforms:
		if pl.kind == "ledge" and chest_count < 2 and pl.base_pos.x > 1200.0:
			chests.append({"pos": Vector2(pl.base_pos.x, pl.base_pos.y - 16.0), "opened": false})
			chest_count += 1
	if chest_count == 0:
		chests.append({"pos": Vector2(end_x * 0.45, GROUND_Y), "opened": false})

	if spec.has("relic") and spec.relic != null:
		relic_data = {"pos": Vector2(float(spec.relic[0]) * TILE, GROUND_Y - float(spec.relic[1]) * TILE), "taken": false}

	_populate_decor()

	hero = Hero2D.new()
	hero.stage_ref = self
	hero.apply_upgrades(
		int(p_upgrades.get("hp", 0)),
		int(p_upgrades.get("dmg", 0)),
		int(p_upgrades.get("dash", 0))
	)
	add_child(hero)
	hero.apply_skin(p_skin)
	spawn_pos = p_checkpoint if p_checkpoint != Vector2.ZERO else Vector2(180.0, GROUND_Y)
	active_checkpoint = spawn_pos
	hero.reset_at(spawn_pos)
	var l_cfg := _stage_light_config()
	hero.set_lighting(l_cfg[0], l_cfg[1], l_cfg[2])
	hero.attacked.connect(_on_hero_attacked)
	hero.super_triggered.connect(_on_super_triggered)
	hero.died.connect(_on_hero_died)

	# White Dove Companion!
	dove = DoveCompanion.new()
	add_child(dove)
	var dove_reach := 145.0 + float(int(p_upgrades.get("dove", 0))) * 48.0
	dove.setup(hero, self, dove_reach)

	for cp in checkpoints:
		if cp.pos.x <= active_checkpoint.x + 10.0:
			cp.lit = true

	for e in spec.get("enemies", []):
		var ex := float(e.x) * TILE
		var ey := GROUND_Y
		for pl in platforms:
			if pl.kind == "ledge" and absf(pl.base_pos.x - ex) <= pl.size.x * 0.45:
				ey = minf(ey, pl.base_pos.y - pl.size.y * 0.5)
		var foe := Enemy2D.new()
		add_child(foe)
		foe.setup(e.kind, Vector2(ex, ey), float(e.range) * TILE, int(e.get("hp", -1)), self)
		foe.set_lighting(l_cfg[0], l_cfg[1], l_cfg[2])
		enemies.append(foe)
		if foe.is_boss:
			boss_node = foe

	if spec.get("boss_arena") != null:
		boss_title = spec.boss_arena.get("title", "الزعيم")

	cam.enabled = true
	cam.limit_left = 0
	cam.limit_right = int(end_x + 360.0)
	cam.limit_top = -320
	cam.limit_bottom = 648
	cam.position = Vector2(maxf(576.0, hero.position.x + 140.0), 324.0)
	add_child(cam)

func _add_ground_segment(x0: float, x1: float):
	var w := x1 - x0
	if w <= 4.0:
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
	ground_segments.append(Rect2(x0, GROUND_Y, w, h))

func _stage_light_config() -> Array:
	match str(spec.get("weather", "sunny")):
		"sunset", "dusk": return [Vector2(-0.78, -0.55), Color("ffcf8a"), Color("3a1f36")]
		"storm": return [Vector2(-0.35, -0.92), Color("b8d4ff"), Color("182236")]
		"night", "lantern_night": return [Vector2(0.45, -0.82), Color("ffda85"), Color("141b33")]
		_: return [Vector2(-0.55, -0.82), Color("fff6de"), Color("2a2b42")]

func _add_platform_obj(p: Dictionary):
	var kind: String = p.kind
	var px := float(p.x) * TILE
	var py := GROUND_Y - float(p.y) * TILE
	var pw := float(p.get("w", 3.0)) * TILE

	if kind == "rope":
		var length := float(p.get("len", 4.6)) * TILE
		ropes.append({"top": Vector2(px, py - length), "length": length, "angle": 0.0, "swing_vel": 0.0})
		return
	if kind == "boulder":
		boulders.append({"origin_x": px, "pos": Vector2(px, GROUND_Y - 28.0), "range": float(p.get("range", 7.0)) * TILE, "speed": float(p.get("speed", 210.0)), "dir": -1.0, "rot": 0.0})
		return
	if kind == "crate":
		var body := StaticBody2D.new()
		body.collision_layer = 1
		body.position = Vector2(px, py - 24.0)
		add_child(body)
		var col := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(48.0, 48.0)
		col.shape = rect
		body.add_child(col)
		crates.append({"pos": Vector2(px, py - 24.0), "broken": false, "body": body})
		return

	var entry := {"kind": kind, "base_pos": Vector2(px, py), "pos": Vector2(px, py), "size": Vector2(pw, 30.0), "timer": -1.0, "active": true, "body": null, "range": float(p.get("range", 2.0)) * TILE, "speed": float(p.get("speed", 1.8)), "dir": float(p.get("dir", 1.0)), "angle": 0.0, "spring_bounce": 0.0, "sag": 0.0}

	if kind in ["ledge", "raft", "break", "bridge"]:
		var body: PhysicsBody2D = AnimatableBody2D.new() if kind == "raft" else StaticBody2D.new()
		body.collision_layer = 1
		body.position = Vector2(px, py)
		add_child(body)
		var col := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(pw, 28.0)
		col.shape = rect
		col.one_way_collision = (kind in ["ledge", "bridge"])
		body.add_child(col)
		entry.body = body
	platforms.append(entry)

func _populate_decor():
	for seg: Rect2 in ground_segments:
		var x: float = seg.position.x + 160.0
		while x < seg.position.x + seg.size.x - 160.0:
			if x > 260.0 and x < end_x - 180.0:
				decor_props.append({"x": x, "kind": int(fmod(x, 3.0))})
			x += 380.0

func add_shake(amount: float):
	shake_strength = maxf(shake_strength, amount)
	if haptic_enabled and amount >= 6.0:
		Input.vibrate_handheld(int(minf(65.0, amount * 4.5)))

func hit_stop(duration: float):
	hit_stop_timer = maxf(hit_stop_timer, duration)

func play_sfx(key: String):
	if audio_ref:
		audio_ref.play_effect(key)

func spawn_dust(pos: Vector2, count := 5):
	for i in count:
		particles.append({
			"pos": pos + Vector2(randf_range(-14, 14), randf_range(-6, 0)),
			"vel": Vector2(randf_range(-90, 90), randf_range(-110, -25)),
			"r": randf_range(4.0, 8.5),
			"col": Color(Palette.CREAM, 0.72),
			"life": randf_range(0.24, 0.42),
			"max_life": 0.42
		})

func spawn_burst(pos: Vector2, col: Color, count := 10):
	for i in count:
		var ang := randf() * TAU
		var spd := randf_range(80.0, 290.0)
		particles.append({
			"pos": pos,
			"vel": Vector2(cos(ang), sin(ang)) * spd,
			"r": randf_range(3.5, 7.5),
			"col": col,
			"life": randf_range(0.22, 0.48),
			"max_life": 0.48
		})

func spawn_popup(pos: Vector2, text: String, col: Color):
	popups.append({"pos": pos, "text": text, "col": col, "life": 0.95, "max_life": 0.95})

func spawn_arrow(pos: Vector2, vel: Vector2):
	arrows.append({"pos": pos, "vel": vel, "life": 3.0})

func collect_coin(c: Dictionary):
	if c.taken:
		return
	c.taken = true
	coins_collected += 1
	super_meter = minf(100.0, super_meter + 5.0)
	spawn_burst(c.pos, Palette.GOLD, 8)
	play_sfx("coin")

func trigger_nile_fury():
	if super_meter < 100.0 or not is_instance_valid(hero) or hero.dead:
		return
	super_meter = 0.0
	hero.trigger_super()

func _on_super_triggered(origin: Vector2, dir: int):
	play_sfx("heavy")
	play_sfx("powerup")
	add_shake(15.0)
	hit_stop(0.06)
	super_waves.append({"pos": origin, "dir": float(dir), "life": 0.85, "max_life": 0.85})
	spawn_burst(origin, Palette.GOLD, 28)
	spawn_popup(origin + Vector2(0, -76), "⚡ غضب النيل! " + SUDAN_HYPE.pick_random(), Palette.GOLD)

func _on_hero_attacked(hitbox: Rect2, heavy: bool, dir: int, bonus_dmg: int):
	for foe in enemies.duplicate():
		if is_instance_valid(foe) and not foe.dead:
			if hitbox.intersects(foe.get_hurt_rect()):
				foe.receive_hit(dir, heavy, false, bonus_dmg)
	# Open Hidden Sudanese Treasure Chests!
	for ch in chests:
		if not ch.opened:
			var cr := Rect2(ch.pos.x - 28, ch.pos.y - 44, 56, 44)
			if hitbox.intersects(cr):
				ch.opened = true
				play_sfx("powerup")
				hero.heal(1)
				spawn_burst(ch.pos + Vector2(0, -24), Palette.GOLD, 24)
				spawn_popup(ch.pos + Vector2(0, -68), "كنز سوداني! +8 ذهب وقلب ❤️", Palette.GOLD)
				for k in 8:
					loot_coins.append({"pos": ch.pos + Vector2(0, -28), "vel": Vector2(randf_range(-210, 210), randf_range(-460, -260)), "life": 10.0})
	for cr in crates:
		if not cr.broken:
			var r := Rect2(cr.pos.x - 28, cr.pos.y - 28, 56, 56)
			if hitbox.intersects(r):
				cr.broken = true
				if is_instance_valid(cr.body):
					cr.body.queue_free()
				play_sfx("clang")
				add_shake(5.5)
				spawn_burst(cr.pos, Color("b87333"), 16)
				for k in 3:
					loot_coins.append({"pos": cr.pos, "vel": Vector2(randf_range(-160, 160), randf_range(-380, -200)), "life": 8.0})
	for i in range(arrows.size() - 1, -1, -1):
		if hitbox.has_point(arrows[i].pos):
			play_sfx("clang")
			spawn_burst(arrows[i].pos, Palette.GOLD, 8)
			arrows.remove_at(i)

func on_enemy_killed(foe):
	kills += 1
	combo_count += 1
	max_combo = maxi(max_combo, combo_count)
	combo_timer = 4.5
	super_meter = minf(100.0, super_meter + 20.0)
	if audio_ref:
		audio_ref.kill(foe.kind)
	spawn_burst(foe.global_position + Vector2(0, -50), Palette.GOLD, 18)

	var drop_count := 6 if foe.is_boss else (2 + mini(3, combo_count - 1))
	for i in drop_count:
		loot_coins.append({
			"pos": foe.global_position + Vector2(0, -48),
			"vel": Vector2(randf_range(-190, 190), randf_range(-440, -240)),
			"life": 8.0
		})

	if combo_count >= 2:
		spawn_popup(foe.global_position + Vector2(0, -135), "كومبو x%d 🔥 %s" % [combo_count, SUDAN_HYPE.pick_random()], Palette.GOLD)

	if foe.is_boss:
		boss_locked = false
		arena_left = 0.0
		arena_right = end_x + 220.0
		spawn_popup(foe.global_position + Vector2(0, -155), "انتصار عظيم! يا سلام عليك يا زول!", Palette.GOLD)

func _on_hero_died():
	if finished:
		return
	finished = true
	await get_tree().create_timer(0.65).timeout
	stage_finished.emit(false, _build_stats())

func _build_stats() -> Dictionary:
	var coin_ratio := float(coins_collected) / float(maxi(1, total_coins))
	var stars := 1
	if coin_ratio >= 0.55:
		stars = 2
	if coin_ratio >= 0.80 or relic_collected:
		stars = 3
	return {
		"coins": coins_collected,
		"bonus_gold": bonus_gold,
		"total_gold_earned": coins_collected + bonus_gold + (5 if relic_collected else 0),
		"total_coins": total_coins,
		"kills": kills,
		"max_combo": max_combo,
		"time": elapsed,
		"no_damage": not hero.took_damage_in_stage,
		"relic": relic_collected,
		"stars": stars,
		"checkpoint": active_checkpoint
	}

func _physics_process(dt: float):
	if hit_stop_timer > 0.0:
		hit_stop_timer -= dt
		return

	elapsed += dt
	if combo_timer > 0.0:
		combo_timer -= dt
		if combo_timer <= 0.0:
			combo_count = 0

	hero.wind_push = 0.0
	hero.in_quicksand = false
	for p in platforms:
		match p.kind:
			"raft":
				p.pos.x = p.base_pos.x + sin(elapsed * p.speed) * p.range
				p.body.position = p.pos
			"bridge":
				var on_br: bool = hero.is_on_floor() and absf(hero.global_position.x - float(p.pos.x)) < float(p.size.x) * 0.52 and absf(hero.global_position.y - (float(p.pos.y) - 14.0)) < 18.0
				p.sag = lerpf(float(p.sag), 16.0 if on_br else 0.0, minf(1.0, dt * 8.0))
			"quicksand":
				if absf(hero.global_position.x - p.pos.x) < p.size.x * 0.5 and absf(hero.global_position.y - GROUND_Y) < 42.0:
					hero.in_quicksand = true
					if fmod(elapsed, 0.25) < dt:
						spawn_dust(hero.global_position, 2)
			"geyser":
				var jet_active := fmod(elapsed + float(p.base_pos.x) * 0.005, 3.2) < 1.5
				p.active = jet_active
				if jet_active and absf(hero.global_position.x - p.pos.x) < 38.0 and hero.global_position.y <= p.pos.y + 10.0 and hero.global_position.y >= p.pos.y - 260.0:
					hero.velocity.y = minf(hero.velocity.y, -780.0)
					if fmod(elapsed, 0.12) < dt:
						spawn_burst(Vector2(p.pos.x, p.pos.y - 40.0), Color("7de6ff"), 4)
			"break":
				if p.timer < 0.0 and p.active:
					if hero.is_on_floor() and absf(hero.global_position.x - p.pos.x) < p.size.x * 0.52 and absf(hero.global_position.y - (p.pos.y - 14.0)) < 16.0:
						p.timer = 0.0
				elif p.timer >= 0.0:
					p.timer += dt
					if p.timer < 0.55 and fmod(p.timer, 0.1) < dt:
						spawn_dust(p.pos + Vector2(randf_range(-40, 40), 10), 2)
					if p.timer >= 0.55 and p.active:
						p.active = false
						p.body.collision_layer = 0
						spawn_dust(p.pos, 10)
					elif p.timer >= 3.2:
						p.active = true
						p.body.collision_layer = 1
						p.timer = -1.0
			"spring":
				p.spring_bounce = maxf(0.0, p.spring_bounce - dt * 5.0)
				if absf(hero.global_position.x - p.pos.x) < 42.0 and absf(hero.global_position.y - p.pos.y) < 34.0 and hero.velocity.y >= -40.0:
					hero.bounce(-1140.0)
					p.spring_bounce = 1.0
					spawn_burst(p.pos + Vector2(0, -18), Palette.EMERALD, 12)
					play_sfx("spring")
			"spikes":
				if absf(hero.global_position.x - p.pos.x) < 36.0 and hero.global_position.y > p.pos.y - 34.0 and hero.global_position.y <= p.pos.y + 12.0:
					hero.take_damage(-hero.facing, 1)
			"pendulum":
				p.angle = sin(elapsed * 2.1) * 0.92
				var bob_pos: Vector2 = p.base_pos + Vector2(sin(p.angle) * 265.0, cos(p.angle) * 265.0)
				if bob_pos.distance_to(hero.global_position + Vector2(0, -45.0)) < 44.0:
					hero.take_damage(1.0 if hero.global_position.x > bob_pos.x else -1.0, 1)
			"wind":
				if absf(hero.global_position.x - p.pos.x) < p.size.x * 0.5:
					hero.wind_push += p.dir * 165.0

	var want_grab := Input.is_action_pressed("ui_up") or Input.is_key_pressed(KEY_W) or hero.joy_axis_y < -0.35 or (not hero.is_on_floor())
	for r in ropes:
		var ang: float = r.angle
		var vel: float = r.swing_vel
		vel += (-5.2 * sin(ang) - 1.4 * vel) * dt
		ang = clampf(ang + vel * dt, -0.75, 0.75)
		r.angle = ang
		r.swing_vel = vel
		if want_grab and hero.on_rope.is_empty() and hero.rope_detach_cd <= 0.0 and not hero.dead:
			var top: Vector2 = r.top
			var length: float = r.length
			var mid_x := top.x + sin(ang) * (length * 0.5)
			if absf(hero.global_position.x - mid_x) < 38.0 and hero.global_position.y - 44.0 >= top.y and hero.global_position.y - 44.0 <= top.y + length + 20.0:
				hero.grab_rope(r)

	for b in boulders:
		b.pos.x += float(b.dir) * float(b.speed) * dt
		b.rot += float(b.dir) * float(b.speed) * dt / 28.0
		if absf(b.pos.x - float(b.origin_x)) > float(b.range):
			b.dir = -float(b.dir)
		if b.pos.distance_to(hero.global_position + Vector2(0, -38.0)) < 46.0:
			hero.take_damage(float(b.dir), 1)

	for cp in checkpoints:
		if not cp.lit and hero.global_position.x >= cp.pos.x - 24.0:
			cp.lit = true
			active_checkpoint = cp.pos + Vector2(0, -4)
			spawn_burst(cp.pos + Vector2(0, -76), Palette.EMERALD, 16)
			spawn_popup(cp.pos + Vector2(0, -110), "نقطة حفظ!", Palette.EMERALD)
			play_sfx("checkpoint")

	# Coins + Magnet pull
	var hero_center := hero.global_position + Vector2(0, -44.0)
	for c in coins:
		if c.taken:
			continue
		if hero.magnet_timer > 0.0 and c.pos.distance_to(hero_center) < 280.0:
			c.pos = c.pos.move_toward(hero_center, 540.0 * dt)
		if c.pos.distance_to(hero_center) < 46.0:
			collect_coin(c)

	# Physics bouncing enemy loot coins
	for i in range(loot_coins.size() - 1, -1, -1):
		var lc: Dictionary = loot_coins[i]
		lc.life -= dt
		lc.vel.y += 1250.0 * dt
		lc.pos += lc.vel * dt
		if lc.pos.y >= GROUND_Y - 12.0:
			lc.pos.y = GROUND_Y - 12.0
			lc.vel.y = -absf(lc.vel.y) * 0.45
			lc.vel.x *= 0.78
		if hero.magnet_timer > 0.0 and lc.pos.distance_to(hero_center) < 280.0:
			lc.pos = lc.pos.move_toward(hero_center, 560.0 * dt)
		if lc.pos.distance_to(hero_center) < 48.0 or (is_instance_valid(dove) and lc.pos.distance_to(dove.global_position) < 42.0):
			bonus_gold += 1
			spawn_burst(lc.pos, Palette.GOLD, 6)
			play_sfx("coin")
			loot_coins.remove_at(i)
		elif lc.life <= 0.0:
			loot_coins.remove_at(i)

	# Power-ups
	for pu in powerups:
		if not pu.taken and pu.pos.distance_to(hero_center) < 52.0:
			pu.taken = true
			hero.activate_powerup(pu.kind)
			play_sfx("powerup")
			var msg := {"jebena": "فنجان جبنة • سرعة خارقة! ☕", "shield": "درع النيل مفعّل! 🛡", "magnet": "مغناطيس الذهب! 🧲", "camel": "انطلاقة الهجّان! 🐪"}[pu.kind] as String
			spawn_burst(pu.pos, Palette.GOLD, 18)
			spawn_popup(pu.pos + Vector2(0, -32), msg, Palette.GOLD)

	# Super Move "Nile Fury" sweeping energy waves!
	for i in range(super_waves.size() - 1, -1, -1):
		var sw: Dictionary = super_waves[i]
		sw.pos.x += sw.dir * 860.0 * dt
		sw.life -= dt
		var wr := Rect2(sw.pos.x - 56, sw.pos.y - 110, 112, 220)
		for foe in enemies.duplicate():
			if is_instance_valid(foe) and not foe.dead and wr.intersects(foe.get_hurt_rect()):
				foe.receive_hit(int(sw.dir), true, false, 4)
		for j in range(arrows.size() - 1, -1, -1):
			if wr.has_point(arrows[j].pos):
				arrows.remove_at(j)
		if sw.life <= 0.0:
			super_waves.remove_at(i)

	if relic_data.has("pos") and not relic_data.taken:
		if relic_data.pos.distance_to(hero_center) < 52.0:
			relic_data.taken = true
			spawn_burst(relic_data.pos, Palette.EMERALD, 20)
			spawn_popup(relic_data.pos + Vector2(0, -30), "جوهرة سرّية! (+5 ذهب)", Palette.EMERALD)
			play_sfx("powerup")

	for i in range(arrows.size() - 1, -1, -1):
		var a: Dictionary = arrows[i]
		a.pos += a.vel * dt
		a.life -= dt
		if a.pos.distance_to(hero_center) < 32.0:
			hero.take_damage(signf(a.vel.x), 1)
			arrows.remove_at(i)
		elif a.life <= 0.0:
			arrows.remove_at(i)

	if spec.get("boss_arena") != null and not boss_locked and is_instance_valid(boss_node) and not boss_node.dead:
		var ba: Dictionary = spec.boss_arena
		var bx_left := float(ba.left) * TILE
		if hero.global_position.x >= bx_left + 40.0:
			boss_locked = true
			arena_left = bx_left
			arena_right = float(ba.right) * TILE
			spawn_popup(hero.global_position + Vector2(0, -120), boss_title, Palette.CRIMSON)

	hero.position.x = clampf(hero.position.x, arena_left + 28.0, arena_right - 28.0)

	if not hero.dead and hero.position.y > GROUND_Y + 260.0:
		hero.hp = 0
		hero.hp_changed.emit(0, hero.max_hp)
		hero.dead = true
		_on_hero_died()

	if not finished and not hero.dead and hero.position.x >= end_x and not boss_locked:
		if not is_instance_valid(boss_node) or boss_node.dead:
			finished = true
			spawn_burst(Vector2(end_x, GROUND_Y - 120), Palette.GOLD, 32)
			stage_finished.emit(true, _build_stats())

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
	var half_w := vw * 0.5
	var target_x: float
	if boss_locked:
		target_x = (arena_left + arena_right) * 0.5
	else:
		target_x = clampf(hero.position.x + hero.facing * 135.0, half_w, maxf(half_w, end_x - half_w + 260.0))
	var target_y := clampf(hero.position.y - 110.0, 120.0, 324.0)
	cam.position.x = lerpf(cam.position.x, target_x, minf(1.0, dt * 6.5))
	cam.position.y = lerpf(cam.position.y, target_y, minf(1.0, dt * 5.0))
	shake_strength = maxf(0.0, shake_strength - dt * 36.0)
	cam.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake_strength

	backdrop.update_scroll(cam.position.x - half_w, dt, clampf(hero.position.x / end_x, 0.0, 1.0))

	var boss_hp := boss_node.hp if (boss_locked and is_instance_valid(boss_node) and not boss_node.dead) else 0
	var boss_max := boss_node.max_hp if (boss_locked and is_instance_valid(boss_node)) else 0
	hud_updated.emit({
		"hp": hero.hp,
		"max_hp": hero.max_hp,
		"coins": coins_collected + bonus_gold,
		"total_coins": total_coins,
		"relic": relic_collected,
		"time": elapsed,
		"combo": combo_count,
		"super_meter": super_meter,
		"jebena": hero.jebena_timer > 0.0,
		"shield": hero.shield_active,
		"magnet": hero.magnet_timer > 0.0,
		"camel": hero.mount_timer > 0.0,
		"progress": clampf(hero.position.x / end_x, 0.0, 1.0),
		"dash_ready": hero.dash_cd <= 0.0,
		"boss_hp": boss_hp,
		"boss_max": boss_max,
		"boss_title": boss_title
	})
	queue_redraw()

func _draw():
	var vw := get_viewport_rect().size.x
	var view_left := cam.position.x - vw * 0.65
	var view_right := cam.position.x + vw * 0.65

	for d in decor_props:
		if d.x < view_left or d.x > view_right:
			continue
		_draw_decor(d.x, d.kind)

	for seg: Rect2 in ground_segments:
		if seg.position.x + seg.size.x < view_left or seg.position.x > view_right:
			continue
		_draw_ground(seg)

	for p in platforms:
		if p.pos.x + 320.0 < view_left or p.pos.x - 320.0 > view_right:
			continue
		_draw_platform(p)

	for r in ropes:
		var top: Vector2 = r.top
		if top.x < view_left - 80.0 or top.x > view_right + 80.0:
			continue
		var length: float = r.length
		var ang: float = r.angle
		var tip := top + Vector2(sin(ang) * length, cos(ang) * length)
		draw_rect(Rect2(top.x - 22, top.y - 10, 44, 12), Color("5e3a1e"))
		draw_circle(top, 7.0, Palette.GOLD)
		draw_line(top, tip, Color("6b4322"), 9.0, true)
		draw_line(top, tip, Color("cfa05a"), 4.5, true)
		var steps := int(length / 36.0)
		for k in range(1, steps + 1):
			var kp := top.lerp(tip, float(k) / float(steps))
			draw_circle(kp, 6.0, Color("8c5828"))
			draw_circle(kp, 3.0, Palette.GOLD)

	for b in boulders:
		var bp: Vector2 = b.pos
		if bp.x < view_left - 80.0 or bp.x > view_right + 80.0:
			continue
		draw_set_transform(Vector2(bp.x, GROUND_Y + 2), 0.0, Vector2(1.0, 0.25))
		draw_circle(Vector2.ZERO, 30.0, Color(0, 0, 0, 0.35))
		draw_set_transform(bp, float(b.rot), Vector2.ONE)
		draw_circle(Vector2.ZERO, 28.0, Color("8c572b"))
		draw_circle(Vector2(-6, -6), 18.0, Color("c48546"))
		draw_circle(Vector2(10, 8), 8.0, Color("5c3618"))
		draw_arc(Vector2.ZERO, 28.0, 0, TAU, 24, Palette.INK, 2.5, true)
		draw_set_transform(Vector2.ZERO)

	for cr in crates:
		if cr.broken or cr.pos.x < view_left - 60.0 or cr.pos.x > view_right + 60.0:
			continue
		var r := Rect2(cr.pos - Vector2(24, 24), Vector2(48, 48))
		draw_rect(r, Color("9e612b"))
		draw_rect(r, Color("4a2810"), false, 3.0)
		draw_line(r.position, r.position + r.size, Color("5c3618"), 3.0)
		draw_line(r.position + Vector2(r.size.x, 0), r.position + Vector2(0, r.size.y), Color("5c3618"), 3.0)

	for cp in checkpoints:
		if cp.pos.x < view_left or cp.pos.x > view_right:
			continue
		_draw_checkpoint(cp)

	for c in coins:
		if c.taken or c.pos.x < view_left or c.pos.x > view_right:
			continue
		var bob := sin(elapsed * 4.2 + c.phase) * 5.0
		_draw_coin(c.pos + Vector2(0, bob), c.phase)

	for lc in loot_coins:
		_draw_coin(lc.pos, elapsed * 2.0)

	# Power-ups
	for pu in powerups:
		if pu.taken or pu.pos.x < view_left or pu.pos.x > view_right:
			continue
		var pp: Vector2 = pu.pos + Vector2(0, sin(elapsed * 3.8 + pu.phase) * 8.0)
		var pcol := Color("d96b27") if pu.kind == "jebena" else (Palette.EMERALD if pu.kind == "shield" else (Color("c98a3e") if pu.kind == "camel" else Palette.GOLD))
		draw_circle(pp, 26.0, Color(pcol, 0.24))
		draw_circle(pp, 18.0, Palette.INK)
		draw_circle(pp, 15.0, pcol)
		var sym := "☕" if pu.kind == "jebena" else ("🛡" if pu.kind == "shield" else ("🐪" if pu.kind == "camel" else "🧲"))
		if font:
			draw_string(font, pp + Vector2(-9, 7), sym, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Palette.CREAM)

	# Hidden Sudanese Treasure Chests
	for ch in chests:
		if ch.pos.x < view_left or ch.pos.x > view_right:
			continue
		var cp: Vector2 = ch.pos
		var c_col := Color("6b3e1d") if ch.opened else Color("9e5b24")
		draw_rect(Rect2(cp.x - 24, cp.y - 34, 48, 34), c_col)
		draw_rect(Rect2(cp.x - 24, cp.y - 34, 48, 10), Palette.GOLD if not ch.opened else Color("5c4a38"))
		draw_rect(Rect2(cp.x - 24, cp.y - 34, 48, 34), Palette.INK, false, 2.5)
		draw_circle(Vector2(cp.x, cp.y - 18), 5.0, Palette.GOLD)

	# Super Move "Nile Fury" golden crescent energy wave
	for sw in super_waves:
		var a := clampf(sw.life / sw.max_life, 0.0, 1.0)
		var f: float = sw.dir
		draw_arc(sw.pos, 96.0, (-1.1 if f > 0 else PI - 1.1), (1.1 if f > 0 else PI + 1.1), 24, Color(Palette.GOLD, a * 0.85), 26.0, true)
		draw_arc(sw.pos, 86.0, (-0.95 if f > 0 else PI - 0.95), (0.95 if f > 0 else PI + 0.95), 24, Color(Palette.CREAM, a), 10.0, true)

	if relic_data.has("pos") and not relic_data.taken:
		var rp: Vector2 = relic_data.pos + Vector2(0, sin(elapsed * 3.4) * 7.0)
		draw_circle(rp, 28.0, Color(Palette.EMERALD, 0.22))
		_draw_diamond(rp, 18.0, Palette.INK)
		_draw_diamond(rp, 14.0, Palette.EMERALD)
		_draw_diamond(rp + Vector2(-2, -3), 6.0, Palette.CREAM)

	_draw_finish_flag()

	if boss_locked:
		for bx in [arena_left, arena_right]:
			var pulse := 0.55 + 0.3 * sin(elapsed * 8.0)
			draw_line(Vector2(bx, GROUND_Y), Vector2(bx, GROUND_Y - 380.0), Color(Palette.GOLD, pulse), 6.0)
			draw_line(Vector2(bx, GROUND_Y), Vector2(bx, GROUND_Y - 380.0), Color(Palette.CREAM, pulse * 0.7), 2.0)

	for a in arrows:
		var dir: Vector2 = a.vel.normalized()
		var tail: Vector2 = a.pos - dir * 32.0
		draw_line(tail, a.pos, Color("5c3218"), 4.0)
		draw_line(tail, a.pos, Palette.GOLD, 2.0)
		draw_circle(a.pos, 4.5, Palette.CRIMSON)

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
			var sz := 22
			var w := font.get_string_size(pop.text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
			draw_string(font, pop.pos + Vector2(-w * 0.5 + 2, 2), pop.text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color(0, 0, 0, a * 0.7))
			draw_string(font, pop.pos + Vector2(-w * 0.5, 0), pop.text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)

func _draw_coin(cp: Vector2, phase: float):
	var spin_w := maxf(0.28, absf(cos(elapsed * 3.8 + phase)))
	draw_circle(cp, 19.0, Color(Palette.GOLD, 0.18))
	draw_set_transform(cp, 0.0, Vector2(spin_w, 1.0))
	draw_circle(Vector2.ZERO, 13.0, Palette.GOLD_DEEP)
	draw_circle(Vector2.ZERO, 10.0, Palette.GOLD)
	draw_circle(Vector2(-2, -3), 3.5, Palette.CREAM)
	draw_set_transform(Vector2.ZERO)

func _draw_diamond(c: Vector2, r: float, col: Color):
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), col)

func _draw_ground(seg: Rect2):
	var fill: Color = theme_data.ground_fill
	var dark: Color = theme_data.ground_dark
	var top_col: Color = theme_data.ground_top
	var top_hi: Color = theme_data.ground_top_hi
	var trim: Color = theme_data.trim
	var acc: Color = theme_data.accent

	draw_rect(seg, dark)
	draw_rect(Rect2(seg.position.x + 2, seg.position.y + 18, seg.size.x - 4, seg.size.y - 18), fill)

	var bx := seg.position.x + 6.0
	while bx < seg.position.x + seg.size.x - 24.0:
		var bw := minf(56.0, seg.position.x + seg.size.x - bx - 6.0)
		draw_rect(Rect2(bx, seg.position.y + 42, bw - 4, 28), dark.lerp(fill, 0.55))
		draw_rect(Rect2(bx + 18, seg.position.y + 78, bw - 4, 28), dark.lerp(fill, 0.35))
		bx += 62.0

	draw_rect(Rect2(seg.position.x, seg.position.y + 16, seg.size.x, 18), trim)
	var dx := seg.position.x + 22.0
	while dx < seg.position.x + seg.size.x - 16.0:
		_draw_diamond(Vector2(dx, seg.position.y + 25), 6.5, acc)
		dx += 44.0

	draw_rect(Rect2(seg.position.x, seg.position.y - 18, seg.size.x, 20), Color(top_col, 0.16))
	draw_rect(Rect2(seg.position.x - 2, seg.position.y, seg.size.x + 4, 16), top_col)
	draw_rect(Rect2(seg.position.x - 2, seg.position.y, seg.size.x + 4, 5), top_hi)
	draw_line(Vector2(seg.position.x, seg.position.y + 16), Vector2(seg.position.x + seg.size.x, seg.position.y + 16), Color(0, 0, 0, 0.28), 2.0)

func _draw_platform(p: Dictionary):
	match p.kind:
		"ledge", "raft", "break":
			if not p.active:
				return
			var shake_off := Vector2(randf_range(-3, 3), 0) if (p.kind == "break" and p.timer >= 0.0) else Vector2.ZERO
			var r := Rect2(p.pos - p.size * 0.5 + shake_off, p.size)
			var base_col: Color = theme_data.ground_fill
			if p.kind == "raft":
				base_col = Color("8c5228")
			elif p.kind == "break":
				base_col = Color("c95a38") if p.timer < 0.0 else Color("ff5c38")
			draw_rect(Rect2(r.position + Vector2(0, 10), r.size), Color(0, 0, 0, 0.28))
			draw_rect(r, base_col)
			draw_rect(Rect2(r.position, Vector2(r.size.x, 8)), theme_data.ground_top_hi if p.kind == "ledge" else Palette.GOLD)
			draw_rect(r, Palette.INK, false, 2.5)
			var cx := r.position.x + 22.0
			while cx < r.position.x + r.size.x - 16.0:
				_draw_diamond(Vector2(cx, r.position.y + r.size.y * 0.62), 5.0, Palette.CREAM)
				cx += 38.0
		"spring":
			var h: float = 26.0 + float(p.spring_bounce) * 16.0
			var base: Vector2 = p.pos
			draw_rect(Rect2(base.x - 28, base.y - 10, 56, 10), Palette.INK)
			draw_line(Vector2(base.x - 16, base.y - 10), Vector2(base.x + 16, base.y - h + 6), Palette.GOLD, 4.0)
			draw_line(Vector2(base.x + 16, base.y - 10), Vector2(base.x - 16, base.y - h + 6), Palette.GOLD, 4.0)
			draw_rect(Rect2(base.x - 32, base.y - h, 64, 12), Palette.EMERALD)
			draw_rect(Rect2(base.x - 32, base.y - h, 64, 4), Palette.CREAM)
		"spikes":
			for j in 3:
				var sx: float = p.pos.x - 24.0 + j * 24.0
				var sy: float = p.pos.y
				draw_colored_polygon(PackedVector2Array([Vector2(sx - 12, sy), Vector2(sx, sy - 34), Vector2(sx + 12, sy)]), Color("8f212c"))
				draw_colored_polygon(PackedVector2Array([Vector2(sx - 4, sy), Vector2(sx, sy - 34), Vector2(sx + 4, sy)]), Palette.CREAM)
		"pendulum":
			var pivot: Vector2 = p.base_pos
			var bob: Vector2 = pivot + Vector2(sin(p.angle) * 265.0, cos(p.angle) * 265.0)
			draw_line(pivot, bob, Color("2e3542"), 5.0)
			draw_circle(pivot, 10.0, Palette.GOLD_DEEP)
			draw_circle(bob, 28.0, Color("383e4a"))
			draw_circle(bob, 20.0, Color("b8422a"))
			for k in 8:
				var a := k * TAU / 8.0 + elapsed * 2.0
				draw_line(bob + Vector2(cos(a), sin(a)) * 22.0, bob + Vector2(cos(a), sin(a)) * 34.0, Palette.CREAM, 3.0)
		"wind":
			for j in 8:
				var frac := fposmod(elapsed * 0.9 + j * 0.14, 1.0)
				var wx: float = p.pos.x + (frac - 0.5) * float(p.size.x) * float(p.dir)
				var wy := GROUND_Y - 40.0 - float(j % 4) * 58.0
				draw_line(Vector2(wx, wy), Vector2(wx + float(p.dir) * 64.0, wy), Color(Palette.CREAM, 0.45), 3.0, true)
		"bridge":
			var sag: float = float(p.sag)
			var left_p: Vector2 = p.pos - Vector2(p.size.x * 0.5, 0)
			var right_p: Vector2 = p.pos + Vector2(p.size.x * 0.5, 0)
			var planks := maxi(4, int(p.size.x / 32.0))
			for k in planks:
				var t := (float(k) + 0.5) / float(planks)
				var py_off := sin(t * PI) * (10.0 + sag)
				var px_c := lerpf(left_p.x, right_p.x, t)
				draw_rect(Rect2(px_c - 13, left_p.y + py_off - 6, 26, 14), Color("8c5228"))
				draw_rect(Rect2(px_c - 13, left_p.y + py_off - 6, 26, 14), Palette.INK, false, 2.0)
			draw_line(left_p + Vector2(0, -16), Vector2(p.pos.x, p.pos.y + sag - 4), Color("cfa05a"), 3.0)
			draw_line(Vector2(p.pos.x, p.pos.y + sag - 4), right_p + Vector2(0, -16), Color("cfa05a"), 3.0)
		"quicksand":
			var qr := Rect2(p.pos.x - p.size.x * 0.5, GROUND_Y - 6, p.size.x, 34)
			draw_rect(qr, Color("d49b4b"))
			for k in 6:
				var rx := qr.position.x + fposmod(elapsed * 28.0 + k * 42.0, qr.size.x - 24.0)
				draw_line(Vector2(rx, GROUND_Y + 6 + (k % 2) * 8), Vector2(rx + 22.0, GROUND_Y + 6 + (k % 2) * 8), Color("8a551e"), 3.0)
		"geyser":
			draw_circle(Vector2(p.pos.x, GROUND_Y), 24.0, Color("1f7a8c"))
			if p.active:
				var jet_h := 240.0 + sin(elapsed * 22.0) * 18.0
				draw_rect(Rect2(p.pos.x - 18, GROUND_Y - jet_h, 36, jet_h), Color("4fd8eb", 0.72))
				draw_rect(Rect2(p.pos.x - 8, GROUND_Y - jet_h, 16, jet_h), Color(Palette.CREAM, 0.85))
				draw_circle(Vector2(p.pos.x, GROUND_Y - jet_h), 24.0, Color("aef6ff", 0.85))

func _draw_checkpoint(cp: Dictionary):
	var p: Vector2 = cp.pos
	draw_rect(Rect2(p.x - 5, p.y - 96, 10, 96), Color("5e3a1e"))
	draw_rect(Rect2(p.x - 5, p.y - 96, 30, 8), Color("5e3a1e"))
	var lantern := Vector2(p.x + 18, p.y - 74)
	if cp.lit:
		draw_circle(lantern, 34.0, Color(Palette.EMERALD, 0.25 + 0.1 * sin(elapsed * 6.0)))
	draw_rect(Rect2(lantern.x - 10, lantern.y - 12, 20, 24), Palette.EMERALD if cp.lit else Color("4a5568"))
	draw_rect(Rect2(lantern.x - 10, lantern.y - 12, 20, 24), Palette.GOLD, false, 2.5)

func _draw_decor(x: float, kind: int):
	var p := Vector2(x, GROUND_Y)
	var is_dark: bool = str(spec.get("weather", "")) in ["storm", "night", "lantern_night"]
	if kind == 0 and is_dark:
		draw_rect(Rect2(p.x - 4, p.y - 106, 8, 106), Color("3d291c"))
		draw_rect(Rect2(p.x - 4, p.y - 106, 26, 6), Color("3d291c"))
		var lp := Vector2(p.x + 18, p.y - 88)
		var pulse := 0.24 + 0.08 * sin(elapsed * 5.0 + x)
		draw_circle(lp, 44.0, Color(Palette.GOLD, pulse))
		draw_rect(Rect2(lp.x - 7, lp.y - 10, 14, 20), Palette.GOLD)
		draw_rect(Rect2(lp.x - 7, lp.y - 10, 14, 20), Palette.INK, false, 2.0)
	elif kind == 1:
		draw_rect(Rect2(p.x - 3, p.y - 96, 6, 96), Color("5c361c"))
		var wave := sin(elapsed * 4.5 + x) * 5.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(p.x + 3, p.y - 90),
			Vector2(p.x + 44, p.y - 83 + wave),
			Vector2(p.x + 38, p.y - 66 + wave),
			Vector2(p.x + 3, p.y - 64)
		]), theme_data.trim)

func _draw_finish_flag():
	var fp := Vector2(end_x, GROUND_Y)
	draw_rect(Rect2(fp.x - 6, fp.y - 196, 12, 196), Palette.GOLD_DEEP)
	draw_circle(Vector2(fp.x, fp.y - 200), 10.0, Palette.GOLD)
	var wave := sin(elapsed * 5.0) * 6.0
	var fw := 96.0
	var fh := 20.0
	var top := fp.y - 190.0
	draw_colored_polygon(PackedVector2Array([Vector2(fp.x + 6, top), Vector2(fp.x + 6 + fw, top + wave), Vector2(fp.x + 6 + fw, top + fh + wave), Vector2(fp.x + 6, top + fh)]), Color("d21034"))
	draw_colored_polygon(PackedVector2Array([Vector2(fp.x + 6, top + fh), Vector2(fp.x + 6 + fw, top + fh + wave), Vector2(fp.x + 6 + fw, top + fh * 2 + wave), Vector2(fp.x + 6, top + fh * 2)]), Color.WHITE)
	draw_colored_polygon(PackedVector2Array([Vector2(fp.x + 6, top + fh * 2), Vector2(fp.x + 6 + fw, top + fh * 2 + wave), Vector2(fp.x + 6 + fw, top + fh * 3 + wave), Vector2(fp.x + 6, top + fh * 3)]), Color("111111"))
	draw_colored_polygon(PackedVector2Array([Vector2(fp.x + 6, top), Vector2(fp.x + 40, top + fh * 1.5 + wave * 0.4), Vector2(fp.x + 6, top + fh * 3)]), Color("007229"))
