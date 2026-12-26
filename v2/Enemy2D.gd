extends Node2D

const ENEMY_TEX = preload("res://art/v2/enemies_v2.png")
const SUDAN_TEX = preload("res://art/v2/enemies_sudan_v6.png")
const VOL_SHADER = preload("res://v2/volumetric_3d.gdshader")
const Palette = preload("res://v2/ThemePalette.gd")

const COL_MAP = {
	"bandit": 0,
	"archer": 1,
	"shield": 2,
	"kite": 0,
	"boss": 3,
	"king": 3
}

const SUDAN_COL_MAP = {
	"croc": 0,
	"scorpion": 1,
	"camel_rider": 2,
	"falcon": 3
}

var kind := "bandit"
var origin := Vector2.ZERO
var patrol_range := 180.0
var hp := 2
var max_hp := 2
var facing := -1
var state := "patrol"
var state_timer := 0.0
var age := 0.0
var hurt_flash := 0.0
var knock_vx := 0.0
var dead := false
var is_boss := false
var is_sudan_sheet := false
var base_scale := 0.48
var shadow_dist := 0.0
var has_shadow := true
var sprite: Sprite2D
var stage_ref

func setup(p_kind: String, p_pos: Vector2, p_range_px: float, p_hp := -1, p_stage = null):
	kind = p_kind
	position = p_pos
	origin = p_pos
	patrol_range = p_range_px
	stage_ref = p_stage
	is_boss = kind in ["boss", "king"]
	is_sudan_sheet = SUDAN_COL_MAP.has(kind)

	if p_hp > 0:
		hp = p_hp
	else:
		match kind:
			"bandit": hp = 2
			"archer": hp = 2
			"shield": hp = 3
			"kite": hp = 1
			"croc": hp = 2
			"scorpion": hp = 2
			"camel_rider": hp = 3
			"falcon": hp = 1
			"boss": hp = 5
			"king": hp = 8
	max_hp = hp

	match kind:
		"boss", "king": base_scale = 0.68
		"camel_rider": base_scale = 0.62
		"croc": base_scale = 0.54
		"scorpion": base_scale = 0.46
		"falcon": base_scale = 0.46
		_: base_scale = 0.48

	sprite = Sprite2D.new()
	sprite.texture = SUDAN_TEX if is_sudan_sheet else ENEMY_TEX
	sprite.hframes = 4
	sprite.vframes = 2
	sprite.frame = SUDAN_COL_MAP[kind] if is_sudan_sheet else COL_MAP.get(kind, 0)
	sprite.centered = true
	sprite.position = Vector2(0, -112.0 * base_scale)
	sprite.scale = Vector2(base_scale, base_scale)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var mat := ShaderMaterial.new()
	mat.shader = VOL_SHADER
	mat.set_shader_parameter("relief_strength", 0.92)
	mat.set_shader_parameter("rim_strength", 0.42)
	mat.set_shader_parameter("skin_soften", 0.0)
	sprite.material = mat
	add_child(sprite)

func set_lighting(light_dir: Vector2, light_col: Color, shadow_col: Color):
	if is_instance_valid(sprite) and sprite.material is ShaderMaterial:
		var m := sprite.material as ShaderMaterial
		m.set_shader_parameter("light_dir", light_dir)
		m.set_shader_parameter("light_color", light_col)
		m.set_shader_parameter("shadow_tint", shadow_col)

func get_hurt_rect() -> Rect2:
	match kind:
		"croc": return Rect2(global_position.x - 56.0, global_position.y - 68.0, 112.0, 68.0)
		"scorpion": return Rect2(global_position.x - 46.0, global_position.y - 76.0, 92.0, 76.0)
		"camel_rider": return Rect2(global_position.x - 58.0, global_position.y - 132.0, 116.0, 132.0)
		"falcon": return Rect2(global_position.x - 42.0, global_position.y - 84.0, 84.0, 84.0)
		_:
			var w := 88.0 if is_boss else 58.0
			var h := 136.0 if is_boss else 96.0
			return Rect2(global_position.x - w * 0.5, global_position.y - h, w, h)

func receive_hit(from_facing: int, heavy: bool, stomp: bool, bonus_dmg := 0) -> bool:
	if dead or hurt_flash > 0.08:
		return false

	if kind == "shield" and not stomp and not heavy and (from_facing == -facing) and state != "recover":
		knock_vx = from_facing * 90.0
		if stage_ref:
			stage_ref.play_sfx("clang")
			stage_ref.spawn_burst(global_position + Vector2(facing * 26, -54), Palette.GOLD, 10)
			stage_ref.spawn_popup(global_position + Vector2(0, -108), "صدّ! اضرب بقوة", Palette.GOLD)
		return false

	var base_dmg := 2 if (heavy or (stomp and not is_boss)) else 1
	var dmg := base_dmg + (0 if stomp else bonus_dmg)
	hp -= dmg
	hurt_flash = 0.22
	knock_vx = from_facing * (140.0 if is_boss else 280.0)
	if stage_ref:
		stage_ref.add_shake(8.5 if heavy or is_boss else 5.0)
		stage_ref.hit_stop(0.045 if heavy or hp <= 0 else 0.028)
		stage_ref.spawn_burst(global_position + Vector2(0, -52), Palette.GOLD if heavy else Palette.CREAM, 14)
		stage_ref.spawn_popup(global_position + Vector2(0, -108), "-%d" % dmg, Palette.CRIMSON if heavy else Palette.GOLD)

	if hp <= 0:
		dead = true
		if stage_ref:
			stage_ref.on_enemy_killed(self)
		queue_free()
		return true
	return true

func _change(next_state: String):
	state = next_state
	state_timer = 0.0

func _update_shadow():
	var space := get_world_2d().direct_space_state
	var q := PhysicsRayQueryParameters2D.create(global_position + Vector2(0, -12), global_position + Vector2(0, 380), 1)
	var hit := space.intersect_ray(q)
	if hit.size() > 0:
		has_shadow = true
		shadow_dist = maxf(0.0, hit.position.y - global_position.y)
	else:
		has_shadow = false
		shadow_dist = 380.0

func _physics_process(dt: float):
	if dead or not stage_ref or not is_instance_valid(stage_ref.hero):
		return
	var hero = stage_ref.hero
	if hero.dead:
		return

	var dx: float = hero.global_position.x - global_position.x
	var dy: float = hero.global_position.y - global_position.y
	if absf(dx) > 1050.0:
		return

	age += dt
	state_timer += dt
	hurt_flash = maxf(0.0, hurt_flash - dt)

	var is_ranged := kind == "archer"
	var detect_dist := 540.0 if (is_ranged or is_boss or kind == "camel_rider") else 300.0

	if kind in ["kite", "falcon"]:
		var speed_mult := 2.1 if kind == "falcon" else 1.55
		position.x = origin.x + sin(age * speed_mult) * patrol_range
		facing = 1 if cos(age * speed_mult) > 0.0 else -1
		var target_y := origin.y - (185.0 if kind == "falcon" else 165.0) + sin(age * 3.0) * 32.0
		if absf(dx) < 260.0 and state == "patrol":
			_change("dive")
		if state == "dive":
			target_y = origin.y - 18.0 - absf(state_timer - 0.50) * 300.0
			if state_timer > 1.0:
				_change("patrol")
		position.y = lerpf(position.y, target_y, minf(1.0, dt * 7.5))
	else:
		match state:
			"patrol":
				var spd := 165.0 if kind == "camel_rider" else (95.0 if kind in ["shield", "croc"] else (130.0 if is_boss else 118.0))
				position.x += facing * spd * dt
				if absf(position.x - origin.x) > patrol_range:
					facing = 1 if position.x < origin.x else -1
				if absf(dx) < detect_dist and absf(dy) < 220.0:
					facing = 1 if dx > 0.0 else -1
					_change("windup")
			"windup":
				facing = 1 if dx > 0.0 else -1
				var windup_len := 0.42 if is_boss else (0.52 if is_ranged else 0.34)
				if state_timer >= windup_len:
					_change("attack")
					if is_ranged:
						stage_ref.spawn_arrow(global_position + Vector2(facing * 32, -56), Vector2(facing * 470.0, 0.0))
					elif is_boss:
						if kind == "king" and hp <= 5:
							stage_ref.spawn_arrow(global_position + Vector2(facing * 42, -74), Vector2(facing * 450.0, -30.0))
							if hp <= 3:
								stage_ref.spawn_arrow(global_position + Vector2(facing * 42, -96), Vector2(facing * 420.0, 45.0))
			"attack":
				if not is_ranged:
					var lunge := 380.0 if kind == "camel_rider" else ((390.0 if kind == "king" else 330.0) if is_boss else 275.0)
					position.x += facing * lunge * dt
					if is_boss:
						position.y = origin.y - sin(PI * minf(state_timer / 0.55, 1.0)) * 75.0
				if state_timer >= 0.55:
					position.y = origin.y
					_change("recover")
			"recover":
				var rec := 1.05 if is_boss else 0.72
				if state_timer >= rec:
					_change("patrol")

	position.x += knock_vx * dt
	knock_vx = move_toward(knock_vx, 0.0, 950.0 * dt)
	if not is_boss:
		position.x = clampf(position.x, origin.x - patrol_range - 24.0, origin.x + patrol_range + 24.0)
	else:
		position.x = clampf(position.x, origin.x - patrol_range, origin.x + patrol_range)

	_update_shadow()

	var col: int = SUDAN_COL_MAP[kind] if is_sudan_sheet else COL_MAP.get(kind, 0)
	sprite.flip_h = facing < 0
	var attack_pose := state in ["attack", "dive"] or (state == "windup" and is_ranged)
	sprite.frame = (col + 4) if attack_pose else col

	var bob := sin(age * (12.0 if state == "attack" else 7.5)) * 0.045
	var sx := base_scale * (1.08 if state == "attack" else (0.94 if state == "windup" else 1.0))
	var sy := base_scale * (0.94 if state == "attack" else (1.06 + bob if state == "patrol" else 1.0))
	sprite.scale = Vector2(sx, sy)
	sprite.position = Vector2(0, -112.0 * sy)
	sprite.rotation = facing * (0.09 if state == "attack" else (-0.06 if state == "windup" else sin(age * 7.5) * 0.03))

	if hurt_flash > 0.0:
		sprite.modulate = Color(2.2, 1.8, 1.5, 1.0)
	elif state == "windup":
		sprite.modulate = Color(1.25, 0.85, 0.75, 1.0)
	elif is_boss and state == "recover":
		sprite.modulate = Color(0.75, 0.92, 1.25, 1.0)
	else:
		sprite.modulate = Color.WHITE

	var rect := get_hurt_rect()
	var hero_feet: Vector2 = hero.global_position
	var hero_rect := Rect2(hero_feet.x - 24.0, hero_feet.y - 84.0, 48.0, 84.0)
	if rect.intersects(hero_rect):
		if hero.mount_timer > 0.0 and not is_boss:
			receive_hit(hero.facing, true, false, 3)
			return
		if hero.velocity.y > 40.0 and hero_feet.y <= rect.position.y + rect.size.y * 0.50:
			if receive_hit(hero.facing, hero.stomping, true, 0):
				hero.bounce(-690.0 if hero.stomping else -580.0)
				return
		hero.take_damage(1.0 if dx >= 0.0 else -1.0, 1)

	queue_redraw()

func _draw():
	if has_shadow:
		var h_frac := clampf(1.0 - shadow_dist / 360.0, 0.2, 1.0)
		var rad := (46.0 if (is_boss or kind in ["croc", "camel_rider"]) else 30.0) * h_frac
		draw_set_transform(Vector2(0, shadow_dist + 2.0), 0.0, Vector2(1.0, 0.26))
		draw_circle(Vector2.ZERO, rad, Color(0.03, 0.03, 0.07, 0.42 * h_frac))
		draw_set_transform(Vector2.ZERO)

	if kind == "kite":
		var wing_y := -116.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(-62, wing_y + 8), Vector2(0, wing_y - 26), Vector2(62, wing_y + 8), Vector2(0, wing_y + 2)
		]), Palette.GOLD_DEEP)
		draw_colored_polygon(PackedVector2Array([
			Vector2(-48, wing_y + 4), Vector2(0, wing_y - 18), Vector2(48, wing_y + 4)
		]), Palette.GOLD)
		draw_line(Vector2(-38, wing_y + 4), Vector2(-10, -76), Palette.INK, 2.5)
		draw_line(Vector2(38, wing_y + 4), Vector2(10, -76), Palette.INK, 2.5)

	if state == "windup":
		var top_y := -162.0 if is_boss else (-148.0 if kind == "camel_rider" else (-100.0 if kind in ["croc", "scorpion"] else -118.0))
		draw_circle(Vector2(0, top_y), 14.0, Palette.CRIMSON)
		draw_circle(Vector2(0, top_y), 11.0, Palette.GOLD)
		draw_line(Vector2(0, top_y - 6), Vector2(0, top_y + 1), Palette.INK, 3.5)
		draw_circle(Vector2(0, top_y + 6), 2.0, Palette.INK)

	if not is_boss and hp < max_hp:
		var bw := 48.0
		var by := -140.0 if kind == "camel_rider" else (-92.0 if kind in ["croc", "scorpion", "falcon"] else -116.0)
		draw_rect(Rect2(-bw * 0.5 - 1, by - 1, bw + 2, 8), Palette.INK)
		draw_rect(Rect2(-bw * 0.5, by, bw * (float(hp) / float(max_hp)), 6), Palette.CRIMSON)
